-- 切片 rev 30：NavList 的列尾分段選擇 items[i].choice（navListChoice）——正規化、狀態快取、版面與精簡模式退路、
-- 滑鼠、提示、鍵盤／手把停點、focusRect／focusLabel、set 裡重建列、零配置。契約見 smoke_harness.lua 的切片載入器註解。
-- 起因：自由建造管理面板每列「所有人／管理員／關」三段（Builder 交接 handoff-20261130-navlist-choice.md）。
local ctx = ...
local ok, UI, nearly = ctx.check, ctx.UI, ctx.nearly
print("情境 rev30：NavList 分段選擇")

local n = 0
local function check(cond, label)
    n = n + 1
    ok(cond, label)
end

local F, K = UI.Focus, Keyboard

-- ---------- 載入自檢 ----------
local saved = MinidoracatUI
local fh = io.open(ctx.MOD_LUA .. "V1.lua", "rb")
local src = fh:read("*a")
fh:close()
MinidoracatUI = nil -- V1 是 `MinidoracatUI = MinidoracatUI or {}`：不清掉會把共用表的 .v1 換成新 facade
load(src, "@V1.lua")()
local fresh = MinidoracatUI.v1
check(fresh.API_REVISION >= 30 and fresh.CAPABILITIES.navListChoice == false, "V1：API_REVISION 至少 30，navListChoice 預設 false")
local keepPanel = ISPanel
ISPanel = nil
local okN = pcall(dofile, ctx.MOD_LUA .. "Widgets/NavList.lua")
ISPanel = keepPanel
check(okN and fresh.CAPABILITIES.navListChoice == false and fresh.NavList == nil, "原生 ISPanel 缺席：navListChoice 維持 false")
MinidoracatUI = saved
UI.CAPABILITIES.navListChoice = false
dofile(ctx.MOD_LUA .. "Widgets/NavList.lua")
check(MinidoracatUI.v1 == UI and UI.CAPABILITIES.navListChoice == true and UI.CAPABILITIES.navList == true,
    "全域 facade 還原；NavList.lua 載入後 navListChoice 翻 true")

-- ---------- 共用 ----------
local function reset(el)
    el.rects, el.borders, el.texts = {}, {}, {}
end
local function findText(el, text)
    for _, t in ipairs(el.texts) do if t.text == text then return t end end
    return nil
end
local function findRect(el, x, y, w, h, list)
    for _, r in ipairs(list or el.rects) do
        if r.x == x and r.y == y and r.w == w and r.h == h then return r end
    end
    return nil
end

-- harness：每字 10px、字高 12、列高 24。All 段寬 46、Admins 76、Off 46，fullW 168
local OPTS = { { id = "all", label = "All" }, { id = "admin", label = "Admins" }, { id = "off", label = "Off" } }
local TWO = { { id = "all", label = "All" }, { id = "admin", label = "Admins" } }
local state, sets, lastSet, getsA, rejectB = {}, 0, nil, 0, false
local function resetState()
    state = { a = "admin", b = "all", two = "admin" }
    sets, lastSet, getsA, rejectB = 0, nil, 0, false
end
resetState()
local swOn = true
local selects = 0
local function groups()
    return { { title = "G", items = {
        { id = "a", label = "Alpha", choice = { options = OPTS,
            get = function() getsA = getsA + 1 return state.a end,
            set = function(v) sets = sets + 1; lastSet = v; state.a = v end } },
        { id = "b", label = "Beta", choice = { options = OPTS, get = function() return state.b end,
            set = function(v) sets = sets + 1; lastSet = v; if not rejectB then state.b = v end end } },
        { id = "sw", label = "Sw", switch = { get = function() return swOn end, set = function(v) swOn = v end } },
        { id = "two", label = "Two", choice = { options = TWO, get = function() return state.two end,
            set = function(v) sets = sets + 1; state.two = v end } },
        { id = "dis", label = "Dis", choice = { options = OPTS, get = function() return "off" end,
            set = function() sets = sets + 1 end, enabled = function() return false end } },
        { id = "bad", label = "Bad", choice = { options = OPTS, get = function() error("boom") end,
            set = function() error("boom") end } },
    } } }
end
-- 列：標題 0..18、a 18、b 42、sw 66、two 90、dis 114、bad 138；內容高 162
local nav = UI.NavList.new{ x = 0, y = 0, width = 400, groups = groups(), onSelect = function() selects = selects + 1 end }
local rows = nav._rows

-- ---------- 正規化 ----------
local norm = UI.NavList.new{ width = 400, groups = { { items = {
    { id = "one", label = "One", choice = { options = { { id = "x" } }, get = function() return "x" end } },
    { id = "noget", label = "NoGet", choice = { options = OPTS, get = "x" } },
    { id = "noopt", label = "NoOpt", choice = { options = "x", get = function() end } },
    { id = "junk", label = "Junk", choice = { get = function() return 1 end, set = function() end,
        options = { "junk", { label = "no id" }, { id = 1 }, { id = 1, label = "dup" }, { id = 2, label = 5 } } } },
    { id = "both", label = "Both", switch = { get = function() return true end, set = function() end },
        choice = { options = OPTS, get = function() return "all" end, set = function() end } },
    { id = "badch", label = "BadCh", switch = { get = function() return true end, set = function() end },
        choice = { options = { { id = "x" } }, get = function() return "x" end } },
} } } }
local nr = norm._rows
check(nr[1].choice == nil and nr[2].choice == nil and nr[3].choice == nil,
    "choice 無效（有效選項不到 2 個、get 不是函式、options 不是 table）：當作沒有")
local jc = nr[4].choice
check(jc and jc.n == 2 and jc[1].id == 1 and jc[1].label == "1" and jc[2].id == 2 and jc[2].label == "2" and nr[4].sel == 1,
    "略過非 table 與沒有 id 的選項、id 重複取第一個；label 不是字串用 tostring(id)")
check(nr[5].choice ~= nil and nr[5].switch == nil and nr[6].choice == nil and nr[6].switch ~= nil,
    "同時給 switch 與 choice：choice 生效；choice 無效時退回 switch")

-- ---------- 狀態快取 ----------
check(rows[2].sel == 2 and rows[3].sel == 1 and rows[5].sel == 2 and rows[6].sel == 3 and rows[6].swEn == false
    and rows[7].sel == nil and rows[7].swEn == true and rows[2].swEn == true,
    "get 對到第幾個選項；get 拋錯＝沒有選中段、不炸；choice.enabled 回 false 時控制項停用")
local g0 = getsA
nav:prerender()
nav:prerender()
check(getsA == g0, "沒呼叫 refresh：每幀不重讀 get")
state.a = "off"
nav:refresh()
nav:prerender()
check(getsA == g0 + 1 and rows[2].sel == 3, "refresh()：下一幀重讀一次")
state.a = "nope"
nav:refresh()
nav:prerender()
check(rows[2].sel == nil, "get 回不在選項裡的值：沒有選中段")
state.a = "admin"
nav:refresh()

-- ---------- 版面（寬 400，完整模式） ----------
local colors = nav.theme.colors
reset(nav)
nav:prerender()
local c = rows[2].choice
local well = findRect(nav, 224, 20, 168, 20)
local selFill = findRect(nav, 272, 22, 72, 16)
local under = findRect(nav, 276, 36, 64, 2)
check(not c.compact and c.x == 224 and c.w == 168 and well and well.r == colors.well.r
    and findRect(nav, 224, 20, 168, 20, nav.borders) ~= nil,
    "完整模式：段寬＝字寬＋16、靠右（右內距 8），框高＝列高－4，well 底＋border")
check(selFill and selFill.r == colors.selected.r and under and under.r == colors.accent.r,
    "選中段：selected 底（內縮 2）＋2px accent 底線（不只靠顏色）")
local tAll, tAdm, tOff = nil, nil, nil
for _, t in ipairs(nav.texts) do
    if t.y == 24 then
        if t.text == "All" then tAll = t elseif t.text == "Admins" then tAdm = t elseif t.text == "Off" then tOff = t end
    end
end
check(tAll and tAll.x == 232 and tAll.r == colors.textMuted.r and tAdm and tAdm.x == 278 and tAdm.r == colors.text.r
    and tOff and tOff.x == 354 and tOff.r == colors.textMuted.r,
    "段名置中：選中段 text、其餘 textMuted")
check(rows[2].fit == "Alpha" and not rows[2].cut, "名稱可用寬＝列寬－名稱起點－8－控制項寬－6（188）")
local disWell = findRect(nav, 224, 116, 168, 20)
local disOff = nil
for _, t in ipairs(nav.texts) do if t.y == 120 and t.text == "Off" then disOff = t end end
check(disWell and nearly(disWell.a, (colors.well.a or 1) * 0.45) and disOff and disOff.r == colors.textDisabled.r,
    "停用的分段：chrome 淡化 0.45、段名 textDisabled（選中段照畫）")
local badSel = nil
for _, r in ipairs(nav.rects) do if r.y == 142 and r.r == colors.selected.r then badSel = r end end
check(badSel == nil, "沒有選中段的列（get 出錯）：不畫選中底")
local twoC = rows[5].choice
check(twoC.x == 270 and twoC.w == 122 and findRect(nav, 360, 68, 32, 20) ~= nil,
    "兩段列各自靠右；開關列照舊畫在 x＝寬－40")

-- hover
nav._mouseOver = true
ctx.setMouse(360, 30)
reset(nav)
nav:prerender()
local hov = findRect(nav, 348, 22, 42, 16)
check(hov and hov.r == colors.hover.r, "滑鼠停在可用的非選中段：hover 底")
ctx.setMouse(300, 126)
reset(nav)
nav:prerender()
check(findRect(nav, 272, 118, 72, 16) == nil, "停用的分段：不畫 hover")
nav._mouseOver = false

-- 退路：臨界寬與精簡模式
nav:setWidth(260)
nav:prerender()
check(not c.compact, "寬 260：名稱可用寬剛好 4 個字高（48），完整模式")
nav:setWidth(259)
nav:prerender()
check(c.compact, "寬 259：名稱放不下 4 個字高，改精簡模式")
nav:setWidth(160)
reset(nav)
nav:prerender()
local cut = c[2]
check(c.compact and c.w == 68 and c.x == 84 and rows[2].fit == "A..." and cut.fit == "A..." and cut.cut,
    "寬 160：精簡框寬＝min(最寬選項＋2 個字高, max(可用－4 個字高, 可用/2))；名稱與選項名各自截字")
local lt, gt, cur = nil, nil, nil
for _, t in ipairs(nav.texts) do
    if t.y == 24 then
        if t.text == "<" then lt = t elseif t.text == ">" then gt = t elseif t.text == "A..." and t.x > 84 then cur = t end
    end
end
check(findRect(nav, 84, 20, 68, 20) and lt and lt.x == 85 and gt and gt.x == 141 and cur and cur.x == 98
    and cur.r == colors.text.r, "精簡模式：一個框畫 \"<\" 目前選項 \">\"，控制項在名稱右邊、不出列")
nav:setWidth(400)
nav:prerender()
check(not c.compact and c.x == 224, "寬度變回 400：回到完整模式")
local tiny = UI.NavList.new{ width = 44, groups = groups() }
reset(tiny)
local okTiny = pcall(tiny.prerender, tiny)
local inside = true
for _, r in ipairs(tiny.rects) do if r.x < 0 or r.x + r.w > 44 then inside = false end end
for _, r in ipairs(tiny.borders) do if r.x < 0 or r.x + r.w > 44 then inside = false end end
for _, t in ipairs(tiny.texts) do if t.x < 0 or t.x > 44 then inside = false end end
check(okTiny and inside and tiny._rows[2].choice.w == 0, "寬 44：控制項寬 0 不畫，不炸、沒有東西畫出列")

-- ---------- 滑鼠 ----------
local function click(x, y, x2, y2)
    nav:onMouseDown(x, y)
    nav:onMouseUp(x2 or x, y2 or y)
end
resetState()
nav:refresh()
nav:prerender()
click(360, 30)
check(sets == 1 and lastSet == "off" and rows[2].sel == 3 and nav:getSelected() == nil and selects == 0
    and nav._cursor == 2 and nav._onSwitch == true and nav._seg == 3,
    "點非目前段：set(那段的 id) 一次、讀回；不改選取、不呼叫 onSelect；游標停在那一段")
click(360, 30)
check(sets == 1, "點目前段：不呼叫 set")
click(300, 30, 360, 30)
check(sets == 1, "按下與放開在不同段：不算")
click(300, 30, 300, 54)
check(sets == 1, "按下與放開在不同列：不算")
click(221, 30)
check(sets == 2 and lastSet == "all", "控制項左側 4px 也算第一段")
click(219, 30)
check(sets == 2 and nav:getSelected() == "a" and selects == 1, "再往左＝名稱區：選取列")
click(397, 30)
check(sets == 3 and lastSet == "off", "右內距歸最後一段")
click(269, 30)
check(sets == 4 and lastSet == "all", "段界：x 269 還是第 1 段")
click(270, 30)
check(sets == 5 and lastSet == "admin", "段界：x 270 是第 2 段")
click(345, 30)
check(sets == 5, "段界：x 345 還是第 2 段（目前段，不呼叫）")
click(346, 30)
check(sets == 6 and lastSet == "off", "段界：x 346 是第 3 段")
rejectB = true
click(300, 54)
check(sets == 7 and lastSet == "admin" and rows[3].sel == 1, "set 被 consumer 拒絕：讀回舊值，畫面不變")
rejectB = false
click(300, 126)
check(sets == 7, "停用的分段：點了不動")
local okBad = pcall(click, 300, 150)
check(okBad and rows[7].sel == nil, "set／get 拋錯：pcall 攔下、不炸")
-- 精簡模式：左半＝上一個、右半＝下一個，循環
nav:setWidth(160)
state.a = "all"
nav:refresh()
nav:prerender()
click(90, 30)
check(lastSet == "off" and rows[2].sel == 3, "精簡模式：第 1 個按左半（上一個）循環到最後一個")
click(140, 30)
check(lastSet == "all" and rows[2].sel == 1, "精簡模式：最後一個按右半（下一個）循環到第 1 個")
click(117, 30)
check(lastSet == "off", "精簡模式：中點左邊 1px 是上一個")
click(118, 30)
check(lastSet == "all", "精簡模式：中點（x＋w／2）起是下一個")
state.b = "nope"
nav:refresh()
nav:prerender()
click(90, 54)
check(lastSet == "off" and rows[3].sel == 3, "沒有選中段時按上一個：到最後一個")
state.b = "nope"
nav:refresh()
nav:prerender()
click(140, 54)
check(lastSet == "all" and rows[3].sel == 1, "沒有選中段時按下一個：到第 1 個")
check(selects == 1, "精簡模式的點擊也不改選取")
nav:setWidth(400)

-- ---------- 提示 ----------
local Tip = {}
Tip.__index = Tip
function Tip:setOwner(o) self.owner = o end
function Tip:setVisible(v) self.visible = v end
function Tip:getIsVisible() return self.visible end
function Tip:setAlwaysOnTop() end
function Tip:addToUIManager() self.inUI = true end
function Tip:removeFromUIManager() self.inUI = false end
function Tip:setDesiredPosition(x, y) self.desiredX, self.desiredY = x, y end
function Tip:doLayout() self.width, self.height = 200, 40 end
local keepUpdate = ISButton.updateTooltip
function ISButton.updateTooltip(el)
    if el:isMouseOver() and el.tooltip then
        if not el.tooltipUI then
            el.tooltipUI = setmetatable({ width = 0, height = 0, visible = false }, Tip)
        end
        local tip = el.tooltipUI
        if not tip:getIsVisible() then
            tip:addToUIManager()
            tip:setVisible(true)
        end
        tip.description = el.tooltip
    elseif el.tooltipUI and el.tooltipUI:getIsVisible() then
        el.tooltipUI:setVisible(false)
        el.tooltipUI:removeFromUIManager()
    end
end
local function shown(el)
    local tip = el.tooltipUI
    return tip ~= nil and tip.visible and tip.inUI and tip.description or nil
end
local noop = function() end
local function mute(el)
    el.drawRect, el.drawRectBorder, el.drawText = noop, noop, noop
end
local LONG = "Very long label for the row"
local tipNav = UI.NavList.new{ width = 400, groups = { { items = {
    { id = "l", label = LONG, choice = { options = OPTS, get = function() return "admin" end, set = noop } },
} } } }
mute(tipNav)
tipNav._mouseOver = true
ctx.setMouse(50, 12)
tipNav:prerender()
check(tipNav._rows[1].cut and shown(tipNav) == LONG, "完整模式：滑鼠在被截字的名稱上顯示全名")
ctx.setMouse(300, 12)
tipNav:prerender()
check(shown(tipNav) == nil and tipNav.tooltip == nil, "滑鼠在分段上：不顯示列全名，元件不留 tooltip 欄位")
tipNav:setWidth(160)
tipNav:prerender()
check(shown(tipNav) == "Admins", "精簡模式：目前選項被截字時，滑鼠在控制項上顯示選項全名")
ctx.setMouse(50, 12)
tipNav:prerender()
check(shown(tipNav) == LONG, "精簡模式的名稱區：照舊顯示列全名")

-- ---------- 鍵盤／手把 ----------
resetState()
local win = UI.Window.new{ x = 0, y = 0, width = 600, height = 400, title = "T" }
local fnav = UI.NavList.new{ x = 10, y = 30, width = 400, groups = groups() }
win:addChild(fnav)
local after = UI.Button.new{ x = 10, y = 300, title = "After" }
win:addChild(after)
win:addToUIManager()
F.focusControl(fnav, true)
local function rect() return fnav:focusRect() end
local x0, y0, w0, h0 = rect()
check(fnav._cursor == 2 and x0 == 0 and y0 == 18 and w0 == 400 and h0 == 24, "落點：第一個可用列，焦點框框整列")
ctx.press(win, K.KEY_RIGHT)
x0, y0, w0, h0 = rect()
check(fnav._onSwitch and x0 == 224 and y0 == 20 and w0 == 46 and h0 == 20, "右：從列進到第 1 段，焦點框只框那一段")
ctx.press(win, K.KEY_RIGHT)
ctx.press(win, K.KEY_RIGHT)
x0 = rect()
check(x0 == 346 and sets == 0, "右：往右一段，只移游標、不改值")
local consumed = ctx.press(win, K.KEY_RIGHT)
check(consumed and F.focused() == fnav and rect() == 346, "最後一段再按右：鍵盤焦點留在導覽（按鍵照樣消耗）")
ctx.press(win, K.KEY_RETURN)
check(sets == 1 and lastSet == "off" and fnav._rows[2].sel == 3 and fnav:getSelected() == nil,
    "Enter：選游標那一段，不改選取列")
ctx.press(win, K.KEY_SPACE)
check(sets == 1, "已選中的段上按 Space：不呼叫 set")
ctx.press(win, K.KEY_LEFT)
ctx.press(win, K.KEY_RETURN)
check(sets == 2 and lastSet == "admin" and rect() == 270, "左：往左一段；Enter 選它")
ctx.press(win, K.KEY_RIGHT)
ctx.press(win, K.KEY_DOWN)
x0, y0 = rect()
check(fnav._cursor == 3 and fnav._onSwitch and x0 == 346 and y0 == 44, "下：換列時留在控制項的同一格")
ctx.press(win, K.KEY_DOWN)
x0, y0, w0, h0 = rect()
check(fnav._cursor == 4 and x0 == 360 and y0 == 68 and w0 == 32 and h0 == 20, "下到開關列：停在開關（1 格）")
ctx.press(win, K.KEY_DOWN)
x0, y0, w0 = rect()
check(fnav._cursor == 5 and x0 == 316 and y0 == 92 and w0 == 76, "下到兩段列：夾成第 2 段")
ctx.press(win, K.KEY_UP)
ctx.press(win, K.KEY_UP)
check(fnav._cursor == 3 and rect() == 346, "經過格數較少的列再回三段列：游標回原來的第 3 段")
ctx.press(win, K.KEY_DOWN)
ctx.press(win, K.KEY_DOWN)
ctx.press(win, K.KEY_DOWN)
x0, y0, w0 = rect()
check(fnav._cursor == 6 and not fnav._onSwitch and x0 == 0 and w0 == 400, "下到控制項停用的列：回到列停點")
consumed = ctx.press(win, K.KEY_LEFT)
check(consumed and F.focused() == fnav and not fnav._onSwitch, "列上按左：沒有動作，鍵盤焦點留在導覽")
ctx.press(win, K.KEY_RIGHT)
check(not fnav._onSwitch, "控制項停用的列按右：不進控制項")
-- 手把
ctx.press(win, K.KEY_HOME)
check(fnav._cursor == 2 and fnav._onSwitch == false, "Home：第一個可用列")
F.onJoypadDir(win, "right", nil)
F.onJoypadDir(win, "right", nil)
F.onJoypadDir(win, "right", nil)
check(F.focused() == fnav and rect() == 346, "手把右三次：走到第 3 段")
F.onJoypadDown(win, Joypad.AButton, nil)
check(lastSet == "off" and fnav._rows[2].sel == 3, "手把 A：選游標那一段")
F.onJoypadDir(win, "right", nil)
check(F.focused() == after, "手把：最後一段再往右，移到下一個目標")
F.onJoypadDir(win, "left", nil)
check(F.focused() == fnav and rect() == 346, "手把往左回到導覽：游標還在第 3 段")
F.onJoypadDir(win, "left", nil)
F.onJoypadDir(win, "left", nil)
F.onJoypadDir(win, "left", nil)
check(F.focused() == fnav and not fnav._onSwitch, "手把左：一段一段回到列")
F.onJoypadDir(win, "left", nil)
check(F.focused() ~= fnav, "列上再往左：離開導覽")
-- 精簡模式的停點與說明
fnav:setWidth(160)
F.focusControl(fnav, true)
fnav._cursor, fnav._onSwitch, fnav._seg = 2, true, 1
x0, y0, w0, h0 = rect()
local x1 = nil
fnav._seg = 2
x1 = rect()
check(x0 == 84 and y0 == 20 and w0 == 12 and h0 == 20 and x1 == 140, "精簡模式：2 格，焦點框框住 \"<\" 或 \">\"")
state.a = "all"
fnav:refresh()
fnav:prerender()
ctx.press(win, K.KEY_RETURN)
check(lastSet == "admin" and fnav:focusLabel() == "Admins", "精簡模式在 \">\" 上按 Enter：下一個；目前選項被截字時說明給全名")
ctx.press(win, K.KEY_LEFT)
ctx.press(win, K.KEY_RETURN)
check(lastSet == "all" and fnav:focusLabel() == "Alpha", "\"<\" 上按 Enter：上一個；選項名放得下時說明回到列全名（列名被截字）")
ctx.press(win, K.KEY_LEFT)
check(not fnav._onSwitch and fnav:focusLabel() == "Alpha", "回到列：名稱被截字時說明給列全名")
win:close()

-- ---------- set 裡重建列 ----------
local rnav
rnav = UI.NavList.new{ x = 0, y = 0, width = 400, groups = { { items = {
    { id = "z", label = "Z", choice = { options = OPTS, get = function() return "all" end,
        set = function() rnav:setGroups({ { items = { { id = "x", label = "X" } } } }) end } },
    { id = "y", label = "Y" },
} } } }
rnav._cursor, rnav._onSwitch, rnav._seg = 1, true, 3
local okR = pcall(function()
    rnav:onFocusKey(K.KEY_RETURN)
    rnav:focusRect()
    rnav:onFocusKey(K.KEY_RIGHT)
    rnav:onFocusKey(K.KEY_LEFT)
    rnav:onFocusKey(K.KEY_RETURN)
    rnav:focusLabel()
end)
check(okR and #rnav._rows == 1, "set 裡呼叫 setGroups（列變少）：之後的 focusRect、Enter、左右都不炸")

-- 滑鼠點段、set 裡把列變少：游標用 setGroups 定的，不留在不存在的列上
local mnav
mnav = UI.NavList.new{ x = 0, y = 0, width = 400, groups = { { items = {
    { id = "p", label = "P" }, { id = "q", label = "Q" }, { id = "r", label = "R" },
    { id = "s", label = "S", choice = { options = OPTS, get = function() return "all" end,
        set = function() mnav:setGroups({ { items = { { id = "x", label = "X" }, { id = "y", label = "Y" } } } }) end } },
} } } }
mnav:onMouseDown(300, 84)
mnav:onMouseUp(300, 84)
local mrow = mnav._rows[mnav._cursor or 0]
check(#mnav._rows == 2 and mrow ~= nil and mrow.en and not mnav._onSwitch and mnav:focusRect() ~= nil
    and mnav:onFocusKey(K.KEY_DOWN) == true and mnav._cursor == 2,
    "滑鼠點段時 set 裡呼叫 setGroups（列變少）：游標在可用列上、上下鍵照常")

-- 整列停用的分段列：控制項停用、點了不動、游標跳過
local rdSets = 0
local rd = UI.NavList.new{ x = 0, y = 0, width = 400, groups = { { items = {
    { id = "x", label = "X", choice = { options = OPTS, get = function() return "all" end, set = function() rdSets = rdSets + 1 end } },
    { id = "y", label = "Y", enabled = function() return false end,
        choice = { options = OPTS, get = function() return "all" end, set = function() rdSets = rdSets + 1 end } },
} } } }
rd:prerender()
rd:onMouseDown(300, 36)
rd:onMouseUp(300, 36)
check(rd._rows[2].swEn == false and rdSets == 0 and rd:onFocusKey(K.KEY_DOWN) == false and rd._cursor == 1,
    "整列停用的分段列：控制項停用、點了不呼叫 set、上下鍵跳過它")

-- ---------- 零配置 ----------
resetState()
local zn = UI.NavList.new{ width = 400, groups = groups() }
local zc = UI.NavList.new{ width = 160, groups = groups() }
mute(zn)
mute(zc)
zn._mouseOver, zc._mouseOver = true, true
zc._cursor, zc._onSwitch, zc._seg = 2, true, 2
local keepTM, keepCore = getTextManager, getCore
local tm, core = keepTM(), keepCore()
getTextManager = function() return tm end
getCore = function() return core end
ctx.setMouse(300, 30)
zn:prerender()
zc:prerender()
local grew = ctx.allocGrowth(function()
    zn:refresh()
    zn:prerender()
    zc:refresh()
    zc:prerender()
    zc:focusRect()
    zc:focusLabel()
end)
getTextManager, getCore = keepTM, keepCore
check(grew == 0 and shown(zc) == "Admins", "分段（完整＋精簡、hover 在段上、精簡的選項提示顯示中）＋refresh＋focusRect／focusLabel 50 輪不配置記憶體")
ISButton.updateTooltip = keepUpdate

return n
