-- 切片 rev 31：Dialog 框寬放得下按鈕列（dialogFit）。契約見 smoke_harness.lua 的切片載入器註解。
-- 起因：自由建造 1212 實機 E2E（RU 960x540、遊戲字級 5），確認框固定寬 360，取消鈕蓋在確認鈕上，
-- 真點「捨棄」點到「繼續規劃」（交接 handoff-20261212-dialog-width.md）。同 rev：danger 框手把預設焦點在取消。
local ctx = ...
local ok, UI = ctx.check, ctx.UI
print("情境 rev31：Dialog 框寬放得下按鈕（大字級放寬、consumer 寬是下限、夾畫面寬、上下疊）、danger 手把預設取消")

local n = 0
local function check(cond, label)
    n = n + 1
    ok(cond, label)
end

local K, F, press = Keyboard, UI.Focus, ctx.press
local PAD, GAP = 12, 8
local keepTM, keepCore, keepJoy = getTextManager, getCore, ctx.joy[1]
ctx.joy[1] = nil

-- 字高 fh、每位元組 px 寬；畫面 sw×sh
local function env(fh, px, sw, sh)
    getTextManager = function()
        return { MeasureStringX = function(_, _, text) return string.len(text or "") * px end,
            getFontHeight = function() return fh end }
    end
    getCore = function()
        return { getScreenWidth = function() return sw end, getScreenHeight = function() return sh end }
    end
end
local function body(d)
    for _, c in ipairs(d.children) do
        if c.lines then return c end
    end
end
-- 兩顆鈕都在內距裡、不重疊（橫排：取消在確認左邊 GAP 以外；上下疊：取消在上）
local function apart(d)
    local c, x = d._confirm, d._cancel
    local inside = c:getX() >= PAD and c:getX() + c.width <= d.width - PAD
    if x == nil then return inside end
    inside = inside and x:getX() >= PAD and x:getX() + x.width <= d.width - PAD
    if x:getY() == c:getY() then
        return inside and x:getX() + x.width + GAP <= c:getX()
    end
    return inside and x:getY() + x.height + GAP <= c:getY()
end
local function linesFit(d, px)
    local b = body(d)
    for i = 1, #b.lines do
        if string.len(b.lines[i]) * px > b.width then return false end
    end
    return b.width == d.width - PAD * 2
end
local function show(o)
    o.title = o.title or "T"
    return UI.Dialog.show(o)
end

-- ---------- 旗標 ----------
check(UI.API_REVISION >= 31 and UI.CAPABILITIES.dialogFit == true and UI.CAPABILITIES.dialog == true,
    "API_REVISION 至少 31，Window.lua 載入後 dialogFit 與 dialog 一起翻 true")
local saved = MinidoracatUI
MinidoracatUI = nil
dofile(ctx.MOD_LUA .. "V1.lua")
local fresh = MinidoracatUI.v1
local before = fresh.CAPABILITIES.dialogFit == false and fresh.CAPABILITIES.navListLock == false
dofile(ctx.MOD_LUA .. "Widgets/Window.lua") -- Controls 沒載入（require 在 harness 找不到）
check(before and fresh.CAPABILITIES.dialogFit == false and fresh.CAPABILITIES.dialog == false,
    "V1 預設 dialogFit = false、navListLock = false；Controls 缺席時 dialogFit 跟 dialog 一起維持 false")
MinidoracatUI = saved

-- ---------- 字高 <= 16：外觀不變 ----------
env(12, 10, 1920, 1080)
local d = show{ text = "Plain words here", confirmText = "OK", cancelText = "Cancel" }
check(d.width == 360 and d:getX() == math.floor((1920 - 360) / 2) and body(d).width == 336 and apart(d),
    "字高 12、按鈕放得下：預設寬照舊 360、置中、內寬 336")
UI.Dialog.close(d)
d = show{ text = "Plain words here", confirmText = "OK", cancelText = "Cancel", width = 420 }
check(d.width == 420, "consumer 給的寬放得下按鈕時照用（420）")
UI.Dialog.close(d)

-- ---------- 自由建造的實例：RU 字級 5 的短句（字高 38）----------
-- 「Сбросить」「Планировать дальше」用 ASCII 長度代替；每位元組 20px（量級同實機西里爾大字）
env(38, 20, 960, 540)
d = show{ text = "Discard the unsaved plan rows", confirmText = "Planirovat dalshe", cancelText = "Sbrosit",
    danger = true }
check(d.width == math.floor(336 * 38 / 16) + 24 and apart(d) and linesFit(d, 20),
    "字高 38：預設寬照字高放大（822）、兩顆鈕不重疊、內文照最後的寬換行")
check(d:getX() >= 0 and d:getX() + d.width <= 960 and d._cancel:getY() == d._confirm:getY(),
    "960x540 放得下：仍是橫排、框在畫面內")
UI.Dialog.close(d)
d = show{ text = "Discard the unsaved plan rows", confirmText = "Planirovat dalshe", cancelText = "Sbrosit",
    width = 360 }
local need = (17 * 20 + 20) + GAP + (7 * 20 + 20) + PAD * 2
check(d.width == need and apart(d) and linesFit(d, 20),
    "consumer 給 360 但按鈕列放不下：放寬到剛好放得下（修正前取消鈕蓋在確認鈕上）")
UI.Dialog.close(d)
d = show{ text = "Wide", confirmText = "OK", cancelText = "No", width = 5000 }
check(d.width == 960 and d:getX() == 0, "consumer 給的寬比畫面寬：夾到畫面寬")
UI.Dialog.close(d)

-- ---------- 畫面寬也放不下：上下疊 ----------
local longOk = string.rep("C", 40) -- 820px
local longNo = string.rep("N", 30) -- 620px
d = show{ text = "Stacked buttons case", confirmText = longOk, cancelText = longNo }
local c, x = d._confirm, d._cancel
check(d.width == 960 and c.width == 936 and x.width == 936 and c:getX() == PAD and x:getX() == PAD and apart(d),
    "兩顆加起來比畫面寬：框寬＝畫面寬，兩顆都滿內寬、上下疊不重疊")
check(x:getY() < c:getY() and c:getY() + c.height + PAD == d.height and linesFit(d, 20),
    "上下疊：取消在上、確認在下，高度含兩列按鈕")
c:prerender() -- 截字在 Button 的 prerender（refitTitle）
check(c._fitTitle == longOk and c.tooltip == nil, "滿內寬放得下的標題不截字、不加提示")
UI.Dialog.close(d)
d = show{ text = "Single", confirmText = string.rep("W", 60) } -- 1220px，比畫面寬
c = d._confirm
c:prerender()
check(d.width == 960 and c.width == 936 and d._cancel == nil and c._fitTitle ~= c.title and c.tooltip == c.title,
    "只有一顆也比畫面寬：滿內寬、標題截字、全名進提示")
UI.Dialog.close(d)

-- 上下疊時游標在右下角開框：框整個在游標上方（按鈕區是兩列的高）
ctx.setMouse(955, 535)
d = show{ text = "Corner", confirmText = longOk, cancelText = longNo, modal = false, anchor = "mouse" }
check(d:getY() >= 0 and d:getY() + d.height <= 535 and d:getX() == 0,
    "上下疊＋anchor = mouse 在右下角：框夾回畫面、整個在游標上方（游標不在任何一顆鈕上）")
UI.Dialog.close(d)

-- 上下疊、游標在按鈕區但上方放不下整個框：不往上移（夾到 y = 0 時游標會換到確認鈕上）
ctx.setMouse(480, 200)
d = show{ text = "Corner", confirmText = longOk, cancelText = longNo, modal = false, anchor = "mouse" }
check(d:getY() == 200 - math.floor(d.height / 2) and 200 - d.height - 10 < 0,
    "上下疊＋anchor = mouse、游標上方放不下：框不移，留在對準游標的位置")
UI.Dialog.close(d)

-- 內文比畫面高：截行、最後一行接 "..."，按鈕留在畫面內。setter 換成原版語意（沒有 parent 就夾回
-- 畫面，ISUIElement.lua:188-193,209-220）：按鈕先 addChild 再定位才不會被當成螢幕座標夾
local keepSetX, keepSetY = ISPanel.setX, ISPanel.setY
ISPanel.setX = function(self, v)
    if not self.parent then v = math.max(0, math.min(v, getCore():getScreenWidth() - self.width)) end
    self.x = v
end
ISPanel.setY = function(self, v)
    if not self.parent then v = math.max(0, math.min(v, getCore():getScreenHeight() - self.height)) end
    self.y = v
end
local tall = string.rep("line.\n", 30) .. "end" -- 句點結尾的行截斷後是 "line..."，不是 "line...."
for _, o in ipairs({
    { label = "橫排", confirmText = "Planirovat dalshe", cancelText = "Sbrosit" },
    { label = "上下疊", confirmText = longOk, cancelText = longNo },
}) do
    d = show{ text = tall, confirmText = o.confirmText, cancelText = o.cancelText }
    local b = body(d)
    c, x = d._confirm, d._cancel
    check(d.height <= 540 and d:getY() >= 0 and b.lines[#b.lines] == "line..." and #b.lines * 38 == b.height
        and c:getY() + c.height + PAD == d.height and apart(d),
        o.label .. "：內文比畫面高時截行、最後一行接 ...，框在畫面內，按鈕在框底且不重疊（原版 setter 語意）")
    UI.Dialog.close(d)
end
ISPanel.setX, ISPanel.setY = keepSetX, keepSetY

-- 鍵盤：上下疊時 Tab 照閱讀順序先到取消
d = show{ text = "Keys", confirmText = longOk, cancelText = longNo }
press(d, K.KEY_TAB)
check(F.focused() == d._cancel, "上下疊：Tab 先到上面的取消（閱讀順序同橫排）")
UI.Dialog.close(d)

-- ---------- danger 框的手把預設焦點 ----------
env(12, 10, 1920, 1080)
local results = {}
local function record(v) results[#results + 1] = v end
ctx.joy[1] = { focus = nil }
d = show{ text = "Delete?", confirmText = "Delete", cancelText = "Keep", danger = true, onResult = record }
check(F.focused() == d._cancel and F.isKeyboardFocused(d._cancel), "danger 框：手把預設焦點在「取消」")
d:onJoypadDown(Joypad.AButton, ctx.joy[1])
check(results[1] == false and not d.inUIManager, "danger 框直接按 A＝取消（連按兩下 A 不會確認）")
d = show{ text = "Delete?", confirmText = "Delete", cancelText = "Keep", danger = true, onResult = record }
press(d, K.KEY_RETURN)
check(results[2] == false and not d.inUIManager, "手把接手的 danger 框：鍵盤 Enter 按焦點下的取消")
d = show{ text = "Delete?", confirmText = "Delete", danger = true, onResult = record }
check(F.focused() == d._confirm, "danger 但沒有取消鈕（單鈕提示）：焦點在唯一的確認鈕")
UI.Dialog.close(d)
d = show{ text = "Save?", confirmText = "Save", cancelText = "Later" }
check(F.focused() == d._confirm, "不是 danger：手把預設焦點照舊在「確認」")
UI.Dialog.close(d)

-- ---------- NavList 列尾鎖頭（navListLock）----------
-- 起因：小地圖設定視窗，伺服器沙盒關掉的分類左欄用鎖頭取代開關（MiniMap 2026-12-12 審核頁定案）
check(UI.CAPABILITIES.navListLock == true and UI.NavList ~= nil, "NavList.lua 載入後 navListLock 翻 true")
local keepGT = getTexture
getTexture = function(p) return { path = p } end
UI.Skin._resetForTests()
local toggles = 0
local function bump() toggles = toggles + 1 end
local LONG = string.rep("L", 30) -- 300px，放不下
local nl = UI.NavList.new{ x = 0, y = 0, width = 300, groups = { { items = {
    { id = "locked", label = LONG, lock = true,
        switch = { get = function() return true end, set = bump, enabled = function() return false end } },
    { id = "plain", label = LONG, switch = { get = function() return false end, set = bump } },
    { id = "lockch", label = "Choice", lock = true, choice = { options = { { id = "a", label = "A" }, { id = "b", label = "B" } },
        get = function() return "a" end, set = bump } },
} } } }
local tex = {}
nl.drawTextureScaled = function(_, t, tx, ty, tw) tex[#tex + 1] = { path = t.path, x = tx, y = ty, w = tw } end
nl:prerender()
local locks = 0
for _, t in ipairs(tex) do
    if t.path == "media/ui/MinidoracatUI/mui_icon_lock.png" and t.x == 300 - 8 - 32 + 8 and t.w == 16 then
        locks = locks + 1
    end
end
local r1, r2, r3 = nl._rows[1], nl._rows[2], nl._rows[3]
check(locks == 2 and r1.switch == nil and r3.choice == nil and r2.switch ~= nil,
    "lock = true：開關的位置畫 16px 鎖頭（兩列），switch／choice 都不生效；沒帶 lock 的列照舊是開關")
check(r1.fit == r2.fit and r1.cut, "鎖頭佔開關的位置：名稱截字寬度和開關列相同")
nl:onMouseDown(270, 12)
nl:onMouseUp(270, 12)
check(toggles == 0 and nl:getSelected() == "locked", "點鎖頭：不呼叫 set，照常選取那一列")
nl:onMouseDown(270, 36)
nl:onMouseUp(270, 36)
check(toggles == 1, "沒帶 lock 的開關照舊切換")
nl._cursor, nl._onSwitch = 1, false
check(nl:onFocusKey(Keyboard.KEY_RIGHT) == false and not nl._onSwitch, "鎖頭列沒有列尾停點：右鍵不進控制項")
getTexture = keepGT
UI.Skin._resetForTests()

-- ---------- 視窗比畫面大（Knox Pass 1212 交接第 2 件；不加 rev） ----------
env(12, 10, 960, 540)
local resized = {}
local big = UI.Window.new{ x = 100, y = 50, width = 1000, height = 700, title = "W", resizable = true,
    onResize = function(_, w, h) resized[#resized + 1] = w .. "x" .. h end }
big:prerender()
check(big.width == 960 and big.height == 540 and big:getX() == 0 and big:getY() == 0
    and #resized == 1 and resized[1] == "960x540",
    "可縮放的視窗比畫面寬高都大：縮到 960x540、貼左上，onResize 呼叫一次")
big:prerender()
check(#resized == 1, "縮好之後下一幀不再呼叫 onResize")
local floor = UI.Window.new{ x = 0, y = 0, width = 300, height = 700, title = "W", resizable = true, minHeight = 600 }
floor:prerender()
check(floor.height == 600 and floor:getY() == 0, "下限比畫面高：只縮到 minHeight，標題列留在畫面內")
local fixed = UI.Window.new{ x = 0, y = 100, width = 300, height = 700, title = "W" }
fixed:prerender()
check(fixed.height == 700 and fixed:getY() == 0, "不可縮放的視窗不改尺寸，標題列夾在畫面上緣（高度由 consumer 夾）")

getTextManager, getCore = keepTM, keepCore
ctx.joy[1] = keepJoy
return n
