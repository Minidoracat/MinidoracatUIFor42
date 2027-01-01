-- rev 27：工具列的玩家設定（Widgets/Dock.lua＋Widgets/DockSettings.lua，2026-11-12 設計稿四項照建議）：
-- 閒置時不透明度（選項下拉、把手右鍵子選單、徽章與警示不變淡、用著的時候回 100%）、逐個入口顯示／隱藏
-- （Dock.ini、藏起的仍算已停靠、還有入口被藏時把手一定留著）、設定視窗（鍵盤從把手進去）、register 回原因、
-- 直排／橫排超出螢幕換行。DockSettings 缺席時的退路（選單照舊 4 項、把手不是焦點目標）由 rev13_dock／rev21_dock 守。
-- 契約見 smoke_harness.lua 的切片載入器註解與 ARCHITECTURE §3.16。
local ctx = ...
local ok, UI = ctx.check, ctx.UI
local F, K = UI.Focus, Keyboard
local n = 0
local function check(cond, label)
    n = n + 1
    ok(cond, label)
end
print("情境 rev27：工具列不透明度／入口顯示與隱藏／把手保留／設定視窗與鍵盤路徑／register 原因／溢出換行／零配置")

-- ---------- 本切片自備的全域（用完全部還原） ----------
local SETTINGS_MOD = "MinidoracatUI/Widgets/DockSettings"
local keep = {
    getCore = getCore, getText = getText, getSpecificPlayer = getSpecificPlayer, Events = Events,
    ISLayoutManager = ISLayoutManager, ISToolTip = ISToolTip, PZAPI = PZAPI, ISContextMenu = ISContextMenu,
    absX = ISPanel.getAbsoluteX, absY = ISPanel.getAbsoluteY, Dock = UI.Dock, dockCap = UI.CAPABILITIES.dock,
    prefsCap = UI.CAPABILITIES.dockPrefs, KEY_PERIOD = K.KEY_PERIOD, getTexture = getTexture,
    drawTextureScaled = ISPanel.drawTextureScaled, getFileReader = getFileReader, getFileWriter = getFileWriter,
    preload = package.preload[SETTINGS_MOD], loaded = package.loaded[SETTINGS_MOD],
}

local screenW, screenH = 1920, 1080
local core = {
    getScreenWidth = function() return screenW end,
    getScreenHeight = function() return screenH end,
    getOptionMoodleSize = function() return 1 end,
    getOptionFontSizeReal = function() return 1 end,
    getKey = function(_, name) if name == "MinidoracatUI_Dock" then return 52 end return 0 end,
    isKey = function(_, name, key) return name == "MinidoracatUI_Dock" and key == 52 end,
}
getCore = function() return core end
K.KEY_PERIOD = 52
local playerObj = {}
getSpecificPlayer = function() return playerObj end
getText = function(key) return "[" .. tostring(key) .. "]" end

ISPanel.getAbsoluteX = function(self)
    local x, p = self.x, self.parent
    while p do x, p = x + p.x, p.parent end
    return x
end
ISPanel.getAbsoluteY = function(self)
    local y, p = self.y, self.parent
    while p do y, p = y + p.y, p.parent end
    return y
end

local handlers = {}
Events = setmetatable({}, { __index = function(t, name)
    local ev = { Add = function(fn) handlers[name] = fn end }
    rawset(t, name, ev)
    return ev
end })

local store = {}
local function res() return screenW .. "x" .. screenH end
ISLayoutManager = { windows = {} }
function ISLayoutManager.RegisterWindow(name, funcs, target)
    ISLayoutManager.windows[name] = { funcs = funcs, target = target }
    ISLayoutManager.TryRestore(name)
end
function ISLayoutManager.TryRestore(name)
    local w, saved = ISLayoutManager.windows[name], store[res()]
    if w and saved and saved[name] then w.funcs.RestoreLayout(w.target, name, saved[name]) end
end
function ISLayoutManager.OnPostSave()
    store[res()] = store[res()] or {}
    for name, w in pairs(ISLayoutManager.windows) do
        local layout = {}
        w.funcs.SaveLayout(w.target, name, layout)
        for k, v in pairs(layout) do layout[k] = tostring(v) end
        store[res()][name] = layout
    end
end

ISToolTip = {}
ISToolTip.__index = ISToolTip
function ISToolTip:new()
    local t = setmetatable({ visible = false, description = "", width = 0, height = 0 }, ISToolTip)
    ISToolTip.last = t
    return t
end
function ISToolTip:setOwner(o) self.owner = o end
function ISToolTip:setVisible(v) self.visible = v end
function ISToolTip:getIsVisible() return self.visible end
function ISToolTip:setAlwaysOnTop() end
function ISToolTip:addToUIManager() end
function ISToolTip:removeFromUIManager() end
function ISToolTip:doLayout() self.width, self.height = 200, 30 end
function ISToolTip:setDesiredPosition(x, y) self.px, self.py = x, y end

-- PZAPI.ModOptions：同 rev21_dock，另記 dockOpacity
local ini, loads, saves = {}, 0, 0
PZAPI = { ModOptions = { Dict = {} } }
function PZAPI.ModOptions:create(id, name)
    local page = { modOptionsID = id, name = name, dict = {}, apply = function() end }
    function page:addTickBox(oid, label, value, tooltip)
        local o = { type = "tickbox", id = oid, name = label, tooltip = tooltip, value = value }
        function o:getValue() return self.value end
        function o:setValue(v) self.value = v end
        self.dict[oid] = o
        return o
    end
    function page:addComboBox(oid, label, tooltip)
        local o = { type = "combobox", id = oid, name = label, tooltip = tooltip, values = {}, selected = 1 }
        function o:addItem(item, isSelected)
            self.values[#self.values + 1] = getText(item)
            if isSelected then self.selected = #self.values end
        end
        function o:getValue() return self.selected end
        function o:setValue(v) self.selected = v end
        self.dict[oid] = o
        return o
    end
    self.Dict[id] = page
    return page
end
function PZAPI.ModOptions:getOptions(id) return self.Dict[id] end
function PZAPI.ModOptions:load()
    loads = loads + 1
    local page = self.Dict.MinidoracatUIFor42
    for key, value in pairs(ini) do
        local o = page and page.dict[key]
        if o then o[o.type == "tickbox" and "value" or "selected"] = value end
    end
end
function PZAPI.ModOptions:save()
    saves = saves + 1
    for key, o in pairs(self.Dict.MinidoracatUIFor42.dict) do ini[key] = o:getValue() end
end

-- ISContextMenu：原版的子選單寫法（getNew＋addSubMenu，ISChat.lua:274-287）
local menus = {}
local function newMenu(player, x, y)
    local m = { player = player, x = x, y = y, width = 150, options = {}, visible = true }
    function m:addOption(name, target, fn, p1)
        local o = { name = name, target = target, fn = fn, p1 = p1 }
        self.options[#self.options + 1] = o
        return o
    end
    function m:setOptionChecked(o, v) o.checkMark = v end
    function m:setX(v) self.x = v end
    function m:getIsVisible() return self.visible end
    function m:getNew(parent)
        local s = newMenu(parent.player, parent.x, parent.y)
        s.parentMenu = parent
        return s
    end
    function m:addSubMenu(option, sub) option.sub = sub end
    return m
end
ISContextMenu = {}
function ISContextMenu.get(player, x, y)
    local last = menus[#menus]
    if last then last.visible = false end
    local m = newMenu(player, x, y)
    menus[#menus + 1] = m
    return m
end
local function pick(m, i)
    local top = m.parentMenu or m
    top.visible = false -- 原版選了先 closeAll 再呼叫（ISContextMenu.lua:66-70）
    m.options[i].fn(m.options[i].target, m.options[i].p1)
end

-- 記憶體檔案系統（同 rev24）：寫入一開就截斷、close 時落盤；讀取照 readLine
local disk, writes, readerThrows = {}, 0, false
local PREFS = "MinidoracatUI/Dock.ini"
local keepExists, keepStorage = cacheFileExists, getModStorage
-- 42.23 起框架只走 getModStorage：舊全域一被呼叫就記下，檔尾斷言為 0
local legacyCalls = 0
local function legacy() legacyCalls = legacyCalls + 1 end
getFileReader, getFileWriter, cacheFileExists = legacy, legacy, legacy
local function diskWriter(name)
    local buf = {}
    return {
        write = function(_, s) buf[#buf + 1] = s end,
        close = function()
            disk[name] = table.concat(buf)
            writes = writes + 1
        end,
    }
end
local function diskReader(name)
    if readerThrows then error("disk read failed") end
    local s = disk[name]
    if s == nil then return nil end
    local lines, i = {}, 0
    for line in string.gmatch(s, "([^\r\n]*)\r?\n") do lines[#lines + 1] = line end
    return {
        readLine = function()
            i = i + 1
            return lines[i]
        end,
        close = function() end,
    }
end
local function diskStorage()
    return {
        exists = function(_, name) return disk[name] ~= nil end,
        reader = function(_, name) return diskReader(name) end,
        writer = function(_, name) return diskWriter(name) end,
    }
end
getModStorage = diskStorage

-- 貼圖：每一張都載得到；繪製記在元件的 draws（含 alpha）
getTexture = function(path) return { path = path, getWidthOrig = function() return 32 end } end
ISPanel.drawTextureScaled = function(self, tex, x, y, w, h, a)
    self.draws = self.draws or {}
    self.draws[#self.draws + 1] = { path = tex.path, a = a, w = w }
end
local function clearDraws(el) el.rects, el.borders, el.texts, el.draws = {}, {}, {}, {} end

-- ---------- 小工具 ----------
local DOCK_LUA = ctx.MOD_LUA .. "Widgets/Dock.lua"
package.preload[SETTINGS_MOD] = function() return dofile(ctx.MOD_LUA .. "Widgets/DockSettings.lua") end
package.loaded[SETTINGS_MOD] = nil
local function spec(id, order)
    return { id = id, order = order, iconKey = "gauge", label = function() return "N" .. id end, onClick = function() end }
end
local function panel()
    local w = ISLayoutManager.windows.MinidoracatUIDock
    return w and w.target
end
local function handleOf(p)
    for _, c in ipairs(p.children) do
        if c._rec == nil then return c end
    end
end
local function button(p, id)
    for _, c in ipairs(p.children) do
        if c._rec and c._rec.spec.id == id then return c end
    end
end
local function at(el) return el:getAbsoluteX() .. "," .. el:getAbsoluteY() end
local function tick() if handlers.OnTickEvenPaused then handlers.OnTickEvenPaused() end end
local function register(from, to)
    for i = from, to do UI.Dock.register(spec("e" .. i, i)) end
    tick()
end
local function frame(p)
    clearDraws(p)
    p:prerender()
    return p.rects[1].a, p.borders[1].a
end
local function near(a, b) return math.abs(a - b) < 1e-9 end

-- ---------- 載入：旗標、選項頁 ----------
UI.Toast._resetForTests()
F.clear()
UI.CAPABILITIES.dock, UI.CAPABILITIES.dockPrefs, UI.Dock = false, false, nil
dofile(DOCK_LUA)
local D = UI.Dock
local S = require(SETTINGS_MOD)
local page = PZAPI.ModOptions.Dict.MinidoracatUIFor42
local opacity = page and page.dict.dockOpacity
check(UI.API_REVISION >= 27 and UI.CAPABILITIES.dockPrefs == true and type(S) == "table" and S.open ~= nil,
    "API_REVISION 進到 27；Dock 載入後 dockPrefs 翻 true，設定視窗模組載得到")
check(opacity ~= nil and opacity.name == "IGUI_MinidoracatUI_Dock_OpacityOption"
    and opacity.tooltip == "IGUI_MinidoracatUI_Dock_Opacity_tooltip" and #opacity.values == 4
    and opacity.values[1] == "[IGUI_MinidoracatUI_Dock_Opacity100]" and opacity.values[4] == "[IGUI_MinidoracatUI_Dock_Opacity25]"
    and opacity.selected == 1 and loads == 0,
    "選項 → MODS：框架頁多一個「閒置時不透明度」下拉（100／75／50／25%，預設 100%）；載入時不讀 ini")

-- ---------- register：失敗時多回原因 ----------
local function reason(s)
    local r, why = D.register(s)
    return r == false and why
end
local noLabel, badBadge, noIcon = spec("x", 1), spec("x", 1), spec("x", 1)
noLabel.label = "Name"
badBadge.getBadge = 3
noIcon.iconKey = nil
check(reason(nil) == "spec must be a table" and reason({}) == "id must be a non-empty string"
    and reason({ id = "x" }) == "order must be a number" and reason(noLabel) == "label must be a function"
    and reason(noIcon) == "icon, iconKey or drawIcon is required" and reason(badBadge) == "getBadge must be a function",
    "register 不合法：回 false 與原因（哪一欄、該是什麼型別）")
check(select("#", D.register(spec("x", 1))) == 1 and D.register(spec("x", 1)) == true,
    "register 合法：照舊只回 true 一個值")
D.unregister("x")

-- ---------- 閒置時不透明度：ini 存了 50% ----------
ini.dockOpacity = 3
PZAPI.ModOptions:load() -- 原版 MainOptions
local drawArgs
local e1, e2, e3 = spec("e1", 1), spec("e2", 2), spec("e3", 3)
e1.isActive = function() return true end
e2.getBadge = function() return 3 end
e2.getState = function() return "warn" end
e3.iconKey = nil
e3.drawIcon = function(...) drawArgs = { ... } end
D.register(e1)
D.register(e2)
D.register(e3)
handlers.OnGameStart()
local p = panel()
local h = handleOf(p)
ctx.setMouse(0, 0)
local fillA, borderA = frame(p)
check(loads == 1 and near(fillA, 0.8 * 0.5) and near(borderA, 0.5),
    "原版已載入 50%：建立時不重讀；游標不在工具列上，底與框都乘 0.5")
local b1, b2, b3 = button(p, "e1"), button(p, "e2"), button(p, "e3")
clearDraws(b1)
b1:prerender()
check(near(b1.draws[1].a, 0.5) and near(b1.rects[1].a, 0.12 * 0.5) and near(b1.rects[2].a, 0.5),
    "入口的圖示、選中底與 accent 細條跟著變淡")
clearDraws(b2)
b2:prerender()
local warnFrame, badgeFill = b2.borders[1], b2.rects[#b2.rects]
check(near(b2.draws[1].a, 0.5) and warnFrame.a == 1 and badgeFill.a == 1 and b2.texts[#b2.texts].text == "3",
    "警示框、「!」與徽章不變淡（半透明時仍看得到有事）")
b3:prerender()
check(drawArgs[1] == b3 and drawArgs[4] == 28 and near(drawArgs[5], 0.5),
    "自己畫圖示的入口：drawIcon 多收第 5 個參數（這一幀的不透明度）")
clearDraws(h)
h:prerender()
check(near(h.draws[1].a, 0.5), "把手的圖也跟著變淡")
ctx.setMouse(p.x + 10, p.y + 60)
local overA = frame(p)
ctx.setMouse(0, 0)
handlers.OnKeyPressed(52)
local sessionA = frame(p)
ctx.press(p, K.KEY_ESCAPE)
check(near(overA, 0.8) and near(sessionA, 0.8) and near(frame(p), 0.4),
    "游標移到工具列上、快捷鍵工作階段中：回到 100%；結束後又變淡")

-- ---------- 把手右鍵選單：不透明度子選單與「工具列設定...」 ----------
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
local m = menus[#menus]
local sub = m.options[4].sub
check(#m.options == 7 and m.options[4].name == "[IGUI_MinidoracatUI_Dock_Opacity]" and sub ~= nil
    and m.options[5].name == "[IGUI_MinidoracatUI_Dock_SettingsMenu]"
    and m.options[6].name == "[IGUI_MinidoracatUI_Dock_ResetPosition]" and m.options[1].checkMark == true,
    "把手按右鍵：排版三項之後是「閒置時不透明度」（子選單）、「工具列設定...」、恢復預設位置")
check(#sub.options == 4 and sub.options[1].name == "[IGUI_MinidoracatUI_Dock_Opacity100]"
    and sub.options[3].checkMark == true and not sub.options[1].checkMark,
    "子選單四個值，目前的 50% 打勾")
local menuA = frame(p)
pick(sub, 2)
check(near(menuA, 0.8) and opacity.selected == 2 and saves == 1 and ini.dockOpacity == 2 and near(frame(p), 0.8 * 0.75),
    "選單開著時不變淡；選 75%：立刻寫 ModOptions.ini，下一幀就照 75% 畫")
opacity.selected = 4
page:apply()
check(near(frame(p), 0.8 * 0.25) and loads == 1, "選項頁套用 25%：直接讀選好的值，不重讀 ini")
opacity.selected = 9
page:apply()
check(near(frame(p), 0.8), "選項值不認得：當 100%")
opacity.selected = 3
page:apply()

-- ---------- 設定視窗：從選單打開 ----------
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 5)
local win = S._windowForTests()
check(win ~= nil and win:getIsVisible() and win.inUIManager == true and win.x + win.width == p.x - 8
    and #win._boxes == 3 and win._boxes[2].label == "Ne2" and win._boxes[2].checked == true
    and win.ddLayout:getSelected() == 1 and win.ddOpacity:getSelected() == 3,
    "「工具列設定...」：視窗開在工具列靠畫面中間那側，三個入口各一個勾選框，兩個下拉是目前的值")
check(win.btnAll._enabled == false or win.btnAll.enable == false,
    "沒有入口被藏起時「全部顯示」不能按")

-- 勾掉 e2：立刻從工具列消失、寫進 Dock.ini，仍算已停靠
local hAt = at(h)
win._boxes[2]:forceClick()
tick()
win:prerender(); win.body:prerender()
check(not b2:getIsVisible() and p.height == 48 + 2 * 44 and at(h) == hAt and b3.y == 92
    and disk[PREFS] ~= nil and string.find(disk[PREFS], "hidden=e2\r\n", 1, true) ~= nil and D.isDocked("e2") == true,
    "勾掉一個入口：下一次輪詢就從工具列消失、其他入口補位、把手不動；Dock.ini 多一行；isDocked 照舊是 true")
check(win:getIsVisible() and win._boxes[2].checked == false and (win.btnAll._enabled == true or win.btnAll.enable == true),
    "視窗不關、那一列變成沒勾，「全部顯示」可以按")
h._mouseOver = true
ctx.advance(600)
p:prerender()
local tip = ISToolTip.last
check(string.find(tip.description, "[IGUI_MinidoracatUI_Dock_Hidden]", 1, true) ~= nil
    and string.sub(tip.description, -36) == "[IGUI_MinidoracatUI_Dock_HandleHint]",
    "把手提示多一行「已隱藏 N 個入口」，最後一行照舊是右鍵說明")
h._mouseOver = false
p:prerender()

-- 再勾掉 e1：只剩 1 個看得到的入口，把手照樣在
win._boxes[1]:forceClick()
tick()
check(h:getIsVisible() and at(h) == hAt and p.height == 48 + 44 and b3:getIsVisible(),
    "只剩 1 個入口但有入口被藏起：把手留著（平常 1 個入口不畫把手）")
-- 全部勾掉：整條不消失，剩把手
win._boxes[3]:forceClick()
tick()
check(p:getIsVisible() and h:getIsVisible() and at(h) == hAt and p.width == 48 and p.height == 48,
    "入口全部藏起：工具列不消失，剩把手一格、位置不變（設定找得回來）")

-- ---------- 鍵盤：沒有入口時快捷鍵落在把手，Enter 開設定 ----------
win:close()
handlers.OnKeyPressed(52)
local onHandle = F.focused() == h
h._mouseOver = false
ctx.advance(600)
p:prerender()
local focusTip = ISToolTip.last.description
ctx.press(p, K.KEY_RETURN)
check(onHandle and string.sub(focusTip, 1, 34) == "[IGUI_MinidoracatUI_Dock_Settings]" and win:getIsVisible()
    and p._kb == nil and F.focused() == win.ddLayout,
    "沒有看得到的入口：快捷鍵把焦點放在把手、提示寫「工具列設定」；Enter 開設定視窗，焦點框到第一個控制項")
win.btnAll:forceClick()
tick()
win:prerender(); win.body:prerender()
check(b1:getIsVisible() and b2:getIsVisible() and b3:getIsVisible() and p.height == 48 + 3 * 44
    and string.find(disk[PREFS], "hidden=", 1, true) == nil and win._boxes[1].checked == true,
    "「全部顯示」：三個入口都回來，Dock.ini 沒有 hidden 行，視窗的勾選跟著更新")

-- ---------- 鍵盤：把手是入口旁邊的一格 ----------
win:close()
F.clear()
local function key(k)
    ctx.press(p, k)
    local f = F.focused()
    if f == h then return "handle" end
    return f and f._rec and f._rec.spec.id
end
handlers.OnKeyPressed(52)
local first = F.focused() == b1
local up1, up2 = key(K.KEY_UP), key(K.KEY_UP)
local down1, down2 = key(K.KEY_DOWN), key(K.KEY_DOWN)
check(first and up1 == "handle" and up2 == "e3" and down1 == "handle" and down2 == "e1",
    "直排：第一個入口往上是把手，再往上繞到最後一個；最後一個往下是把手，再往下是第一個")
-- 工作階段中用滑鼠點把手：照舊是收合，不是開設定
h:onMouseDown(1, 1)
h:onMouseUp(1, 1)
check(p.collapsed == true and not win:getIsVisible(), "工作階段中用滑鼠點把手：照舊收合，不開設定")
h:onMouseDown(1, 1)
h:onMouseUp(1, 1)
ctx.press(p, K.KEY_ESCAPE)
F.clear()

-- 方格（4 個入口，2 欄）：上到把手；把手上左右鍵不動
D.register(spec("e4", 4))
tick()
page.dict.dockLayout.selected = 3
page:apply()
handlers.OnKeyPressed(52)
F.focusControl(button(p, "e2"), true)
local gridUp = key(K.KEY_UP)
local gridSide = key(K.KEY_LEFT)
local gridDown = key(K.KEY_DOWN)
F.focusControl(button(p, "e1"), true)
local gridRight = key(K.KEY_RIGHT)
check(gridUp == "handle" and gridSide == "handle" and gridDown == "e1" and gridRight == "e2",
    "方格：最上面一列往上是把手；把手上按左右不動、往下回到第一個入口；同一列的左右照舊在列內繞")
ctx.press(p, K.KEY_ESCAPE)
F.clear()
page.dict.dockLayout.selected = 1
page:apply()
D.unregister("e4")

-- ---------- 設定視窗的下拉與「恢復預設位置」 ----------
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 5)
local savesBefore = saves
win.ddLayout:setSelected(2)
check(p.layout == 2 and page.dict.dockLayout.selected == 2 and saves == savesBefore + 1,
    "視窗的排版下拉：立刻換成橫排並寫 ModOptions.ini")
win.ddOpacity:setSelected(1)
check(opacity.selected == 1 and near(frame(p), 0.8), "視窗的不透明度下拉：選 100% 立刻生效")
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 1)
win:prerender(); win.body:prerender()
check(win.ddLayout:getSelected() == 1, "視窗開著時從選單換排版：視窗的下拉跟著變")
ctx.setMouse(1842, 144)
h:onMouseDown(1, 1)
ctx.setMouse(400, 700)
h:onMouseMoveOutside(0, 0)
h:onMouseUpOutside(0, 0)
local movedAt = at(h)
win.btnReset:forceClick()
check(movedAt ~= "1822,124" and at(h) == "1822,124", "視窗的「恢復預設位置」：鍵盤也按得到，把手回到預設位置")
ctx.setMouse(0, 0)

-- ---------- 重開：照 Dock.ini 藏起；沒載入的 MOD 的 id 留在檔裡；讀檔出錯不擋工具列 ----------
disk[PREFS] = "# header\r\nhidden=ghost\r\nhidden=e3\r\nhidden=\r\njunk\r\n"
D._resetForTests()
register(1, 3)
handlers.OnGameStart()
p = panel()
h = handleOf(p)
check(button(p, "e3") == nil and p.height == 48 + 2 * 44 and D.isDocked("e3") == true,
    "重開：Dock.ini 列出的入口一開始就不顯示（行尾的 \\r、空值與不認得的行不影響）")
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 5)
win = S._windowForTests()
win._boxes[1]:forceClick()
check(string.find(disk[PREFS], "hidden=ghost\r\n", 1, true) ~= nil and string.find(disk[PREFS], "hidden=e1\r\n", 1, true) ~= nil
    and string.find(disk[PREFS], "hidden=e3\r\n", 1, true) ~= nil,
    "再藏一個：檔裡留著這次沒載入的 MOD 的 id（它回來時仍然是藏起的）")
local before = disk[PREFS]
readerThrows = true
D._resetForTests()
register(1, 3)
handlers.OnGameStart()
p = panel()
readerThrows = false
check(p:getIsVisible() and button(p, "e1") ~= nil and button(p, "e3") ~= nil and p.height == 48 + 3 * 44,
    "讀 Dock.ini 出錯：不拋錯，當成沒有入口被藏起")
h = handleOf(p)
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 5)
S._windowForTests()._boxes[2]:forceClick()
check(disk[PREFS] == before, "讀取失敗時仍可操作，但不覆蓋原偏好")
local private = "ui/" .. PREFS
getModStorage = function()
    return {
        exists = function(_, name) return name == PREFS end,
        reader = function() return diskReader(disk[private] and private or PREFS) end,
        writer = function() return diskWriter(private) end,
    }
end
D._resetForTests()
register(1, 3)
handlers.OnGameStart()
p = panel()
h = handleOf(p)
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 5)
S._windowForTests()._boxes[2]:forceClick()
check(disk[PREFS] == before and disk[private]:find("hidden=ghost", 1, true) and disk[private]:find("hidden=e2", 1, true),
    "工具列從舊根載入，寫新根時保留未載入的入口")
D._resetForTests()
register(1, 3)
handlers.OnGameStart()
check(button(panel(), "e2") == nil, "重開優先讀 UI 私檔而不是舊根")
disk[private], disk[PREFS] = nil, nil
local dropping = true
getModStorage = function()
    return {
        exists = function() return disk[private] ~= nil end,
        reader = function() return diskReader(private) end,
        writer = function()
            local w = diskWriter(private)
            if dropping then w.write = function() end end
            return w
        end,
    }
end
D._resetForTests()
register(1, 3)
handlers.OnGameStart()
h = handleOf(panel())
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 5)
win = S._windowForTests()
win._boxes[1]:forceClick()
check(disk[private] == "", "Dock 首次寫入被丟，只留下空檔")
dropping = false
win._boxes[2]:forceClick()
check(disk[private]:find("hidden=e1", 1, true) and disk[private]:find("hidden=e2", 1, true),
    "Dock 同場再次修改能存回兩次偏好")
-- 42.22 引擎沒有 getModStorage，或它回 nil：照樣能操作，但不寫
for i, gm in ipairs({ false, function() return nil end }) do
    getModStorage = gm or nil
    local w0 = writes
    D._resetForTests()
    register(1, 3)
    handlers.OnGameStart()
    h = handleOf(panel())
    h:onRightMouseDown(1, 1)
    h:onRightMouseUp(1, 1)
    pick(menus[#menus], 5)
    S._windowForTests()._boxes[1]:forceClick()
    check(writes == w0, (i == 1 and "沒有 getModStorage" or "getModStorage() 回 nil") .. "：Dock 可操作、不寫")
end
getModStorage = diskStorage

-- ---------- 入口多到超出螢幕：直排、橫排自動換行 ----------
disk[PREFS] = nil
D._resetForTests()
screenH = 400
register(1, 12)
handlers.OnGameStart()
p = panel()
check(p.width == 92 and p.height == 48 + 6 * 44 and p.height <= screenH,
    "直排 12 個、螢幕高 400（放得下 8 個）：排成 2 欄 6 列，整條在螢幕內")
screenH, screenW = 1080, 500
handlers.OnResolutionChange()
page.dict.dockLayout.selected = 2
page:apply()
check(p.width == 48 + 6 * 44 and p.height == 92 and p.width <= screenW,
    "橫排 12 個、螢幕寬 500（放得下 10 個）：排成 2 列 6 欄，整條在螢幕內")
screenW = 1920
handlers.OnResolutionChange()
page.dict.dockLayout.selected = 1
page:apply()

-- ---------- 零配置：半透明、有入口被藏起、設定視窗開著 ----------
opacity.selected = 3
page:apply()
h = handleOf(p)
h:onRightMouseDown(1, 1)
h:onRightMouseUp(1, 1)
pick(menus[#menus], 5)
win = S._windowForTests()
win._boxes[2]:forceClick()
tick()
local noop = function() end
local body, icons = win.body, win.icons
for _, el in ipairs({ p, body, icons }) do el.drawRect, el.drawRectBorder, el.drawText, el.drawTextCentre = noop, noop, noop, noop end
local recordDraw = ISPanel.drawTextureScaled
ISPanel.drawTextureScaled = noop
ctx.advance(1000)
p:prerender()
body:prerender()
icons:prerender()
local grew = ctx.allocGrowth(function()
    p:prerender()
    p:render()
    body:prerender()
    icons:prerender()
end)
for _, el in ipairs({ p, body, icons }) do el.drawRect, el.drawRectBorder, el.drawText, el.drawTextCentre = nil, nil, nil, nil end
check(grew == 0, "半透明、有入口被藏起、設定視窗開著：面板與視窗內容 50 幀不配置記憶體")

ISPanel.drawTextureScaled = recordDraw

-- ---------- 整條工具列的開關與把手圖案（issue #1，方案 A） ----------
disk[PREFS] = nil
opacity.selected = 1
D._resetForTests()
local warn, opened = false, 0
local s1, s2 = spec("e1", 1), spec("e2", 2)
s1.getState = function() return warn and "warn" or nil end
s2.onClick = function() opened = opened + 1 end
D.register(s1)
D.register(s2)
local waiter -- 等放開鍵的空元件（bar.release）：和面板一起進 UI 清單
local keepAdd = ISPanel.addToUIManager
function ISPanel:addToUIManager()
    if self.keys then waiter = self end
    return keepAdd(self)
end
handlers.OnGameStart()
ISPanel.addToUIManager = keepAdd
p = panel()
h = handleOf(p)
b1, b2 = button(p, "e1"), button(p, "e2")
local shownOpt, handleOpt = page.dict.dockShown, page.dict.dockHandle
check(shownOpt.type == "tickbox" and shownOpt.value == true and #handleOpt.values == 4 and handleOpt.selected == 1
    and p:getIsVisible(), "選項頁多一個「顯示家族工具列」（預設開）與「把手圖案」（預設跟伺服器），預設畫面照舊")
local combos, plain = 0, true
for _, o in pairs(page.dict) do
    if o.type == "combobox" then
        combos = combos + 1
        for i = 1, #o.values do plain = plain and type(o.values[i]) == "string" end
    end
end
check(combos == 3 and plain,
    "選項頁的下拉：選項值都是字串（Mod Manager 的設定頁逐項翻譯選項值，放 table 整頁打不開）")
-- 原版在進主選單、進遊戲時各重建一次選項頁，每次都是新的控制項
local function rebuildPage()
    for _, o in pairs(page.dict) do
        if o.type == "combobox" then o.element = { setToolTipMap = function(e, map) e.tooltip = map end } end
    end
end
local function tipOf(o) return o.element.tooltip and o.element.tooltip.defaultTooltip end
local function tipsHung()
    return tipOf(handleOpt) == "[IGUI_MinidoracatUI_Dock_HandleOption_tooltip]"
        and tipOf(page.dict.dockLayout) == "[IGUI_MinidoracatUI_Dock_Layout_tooltip]"
        and tipOf(opacity) == "[IGUI_MinidoracatUI_Dock_Opacity_tooltip]"
end
handlers.OnMainMenuEnter() -- 裝了 Mod Manager 時原版頁沒有控制項：不出錯
handleOpt.element = {} -- 別的選項頁放自己的控制項（沒有 setToolTipMap）：也不出錯
handlers.OnMainMenuEnter()
rebuildPage()
handlers.OnMainMenuEnter()
local atMenu = tipsHung()
rebuildPage()
handlers.OnGameStart()
check(atMenu and tipsHung(), "選項頁的下拉：說明掛在建好的控制項上，主選單與遊戲中都有（原版只替勾選框顯示整項的說明）")

getKeyName = function() return "." end
local keepToast, notes = UI.Toast.show, {}
UI.Toast.show = function(o) notes[#notes + 1] = o end
local function openMenu()
    h:onRightMouseDown(1, 1)
    h:onRightMouseUp(1, 1)
    return menus[#menus]
end
-- 引擎畫一幀：母面板、子元件、母面板的 render 都會叫到，即使母面板在 prerender 裡把自己藏起來（UIElement.java:1591-1636）
local function drawn()
    clearDraws(p)
    for _, c in ipairs(p.children) do clearDraws(c) end
    p:prerender()
    for _, c in ipairs(p.children) do
        if c:getIsVisible() then c:prerender() end
    end
    p:render()
    local count = #p.rects + #p.borders + #p.texts + #p.draws
    for _, c in ipairs(p.children) do count = count + #c.rects + #c.borders + #c.texts + #c.draws end
    return count
end
-- 引擎只把 press／release 給看得見的元件，第一個吃掉的就停（UIManager.java:1442-1473）。true＝有人吃掉
local function down(key)
    ctx.held[key] = true
    p:onKeyPress(key)
    return p:isKeyConsumed(key)
end
local function up(key)
    ctx.held[key] = nil
    for _, el in ipairs({ waiter, p }) do
        if el:getIsVisible() then
            el:onKeyRelease(key)
            if el:isKeyConsumed(key) then return true end
        end
    end
    return false
end
local function frame() -- 鍵盤、畫面、tick 的順序：GameWindow.java:305-362
    local seen = p:getIsVisible() and drawn() or 0
    handlers.OnTickEvenPaused()
    return seen
end
-- 按住兩幀再放開。回傳：有沒有漏給遊戲、按住的那幾幀畫了多少東西（面板還看得見就算畫了、也還點得到）
local function tap(key)
    local eaten = down(key)
    local seen = p:getIsVisible() and 1 or 0
    tick()
    seen = seen + frame()
    tick()
    seen = seen + frame()
    local consumed = up(key)
    tick()
    frame()
    return not (eaten and consumed), seen
end

m = openMenu()
check(m.options[#m.options].name == "[IGUI_MinidoracatUI_Dock_HideBar]", "把手右鍵選單的最後一項：藏起工具列")
local before, saveCount = drawn(), saves
pick(m, #m.options)
tick()
check(before > 0 and not p:getIsVisible() and ini.dockShown == false and saves == saveCount + 1 and D.isDocked("e1"),
    "選了就整條不見、立刻存檔；入口仍算已停靠")
check(#notes == 1 and notes[1].title == "[IGUI_MinidoracatUI_Dock_HiddenTitle]"
    and notes[1].message == "[IGUI_MinidoracatUI_Dock_HiddenKey]" and notes[1].holdMs == 9000,
    "從右鍵選單藏起來：跳一則 9 秒通知，說怎麼找回來")
warn = true
ctx.advance(1000)
tick()
D.refresh()
tick()
check(not p:getIsVisible(), "有警示也不會自己跳出來")
warn = false
p:setVisible(true) -- 原版把整個介面放回來時，清單上可能還有它
check(drawn() == 0 and not p:getIsVisible(), "被原版放回來的那一幀什麼都不畫，接著又藏好")

handlers.OnKeyPressed(52)
local peeked = p:getIsVisible() and F.focused() == b1 and drawn() > 0
local leaked, seen = tap(K.KEY_ESCAPE)
check(peeked and not leaked and seen == 0 and not p:getIsVisible() and F.root == nil and not waiter:getIsVisible()
    and waiter.width == 0 and waiter.height == 0,
    "快捷鍵暫時叫出來；按下 Esc 工具列立刻藏起（點不到），放開 Esc 仍有人吃掉（不會開暫停選單），之後那個空元件也收掉")
handlers.OnKeyPressed(52)
F.focusControl(b2, true)
leaked, seen = tap(K.KEY_RETURN)
check(opened == 1 and not leaked and seen == 0 and not p:getIsVisible(), "叫出來後 Enter 開入口：只開一次、工具列收回，Enter 不漏給遊戲")
handlers.OnKeyPressed(52)
handlers.OnKeyPressed(52)
tick()
check(not p:getIsVisible() and F.root == nil, "再按一次快捷鍵：收回")
handlers.OnKeyPressed(52)
b2:onMouseDown(1, 1)
b2:onMouseUp(1, 1)
check(opened == 2 and not p:getIsVisible(), "叫出來後用滑鼠點入口：開了就收回")
handlers.OnKeyPressed(52)
down(K.KEY_ESCAPE)
ctx.held[K.KEY_ESCAPE] = nil -- 放開被別的輸入框接走，沒送到我們這裡
frame()
check(not waiter:getIsVisible(), "放開沒送到：看到鍵已放開就收掉，不會一直等")
handlers.OnKeyPressed(52)
b2:onMouseDown(1, 1)
down(K.KEY_ESCAPE)
check(p._down == nil and b2.captured == false and not p:getIsVisible(), "按著入口時按 Esc：放開滑鼠的擷取，入口不會被啟動")
up(K.KEY_ESCAPE)
frame()

handlers.OnKeyPressed(52)
down(K.KEY_ESCAPE)
handlers.OnKeyPressed(52) -- Esc 還按著又按快捷鍵
tick()
local again = p:getIsVisible() and F.focused() == b1 and drawn() > 0
handlers.OnKeyPressed(52)
tick()
frame()
check(again and not p:getIsVisible() and up(K.KEY_ESCAPE), "Esc 還沒放開又叫出來再收回：放開 Esc 仍有人吃掉，不會開暫停選單")
frame()
check(not waiter:getIsVisible(), "放開之後空元件收掉")
handlers.OnKeyPressed(52)
down(K.KEY_ESCAPE)
waiter:setVisible(false) -- 原版這時把全部介面關掉
frame()
check(waiter:getIsVisible() and up(K.KEY_ESCAPE), "Esc 還按著時關掉全部介面：放開 Esc 照樣有人吃掉")
frame()
handlers.OnKeyPressed(52)
h:onRightMouseDown(1, 1)
down(K.KEY_ESCAPE)
up(K.KEY_ESCAPE)
handlers.OnKeyPressed(52)
local menuCount = #menus
h:onRightMouseUp(1, 1)
check(#menus == menuCount and p:getIsVisible(), "按著右鍵時收回、再叫出來才放開：不會打開上一次的選單")
handlers.OnKeyPressed(52)
frame()

local keepHandler = ISUIHandler
p.javaObject = p.javaObject or {}
local keepString = p.javaObject.toString
p.javaObject.toString = function() return "MinidoracatUIDock" end
ISUIHandler = { allUIVisible = true, visibleUI = { "ISEquippedItem" } } -- 暫停選單開著：原版清單上有別的元件
handlers.OnKeyPressed(52)
local whileMenu = p:getIsVisible()
ISUIHandler.visibleUI = {}
ctx.advance(1000)
tick()
check(not whileMenu and not p:getIsVisible(), "暫停選單或全部介面關著時快捷鍵叫不出來，之後也不會補跳")
handlers.OnKeyPressed(52)
ISUIHandler.allUIVisible, ISUIHandler.visibleUI = false, { "MinidoracatUIDock" }
p:setVisible(false)
ctx.advance(1000)
tick()
local ended = F.root ~= p
ISUIHandler.allUIVisible, ISUIHandler.visibleUI = true, {}
p:setVisible(true)
check(ended and drawn() == 0 and not p:getIsVisible(), "叫出來時關掉全部介面再打開：不閃、不卡在畫面上")
handlers.OnKeyPressed(52)
ISUIHandler.allUIVisible, ISUIHandler.visibleUI = false, { "MinidoracatUIDock" }
p:setVisible(false)
handlers.OnTickEvenPaused() -- 只過一個 tick，時間沒往前（兩次輪詢之間）
ISUIHandler.allUIVisible, ISUIHandler.visibleUI = true, {}
p:setVisible(true)
check(drawn() == 0 and not p:getIsVisible() and F.root ~= p, "一眨眼關掉又打開全部介面：不等輪詢，叫出來的工具列照樣收掉")

JoypadState = { players = { {} } }
ctx.joy[1] = { focus = nil }
local world = { options = {} }
function world:addOption(name, target, fn) self.options[#self.options + 1] = { name = name, target = target, fn = fn } end
handlers.OnFillWorldObjectContextMenu(0, world, {}, false)
world.options[1].fn(0)
local joyOpen = p:getIsVisible() and F.holdsJoypad(p)
p:onJoypadDown(Joypad.BButton, ctx.joy[1])
tick()
check(joyOpen and not p:getIsVisible() and ctx.joy[1].focus == nil, "手把：世界選單照樣叫得出來，B 收回並交還手把焦點")
local inventory = {}
ctx.joy[1].focus = inventory
world.options[1].fn(0)
JoypadState.saveFocus = { p } -- 開暫停選單：原版記下目前的焦點、交給選單，並藏起全部介面
ctx.joy[1].focus = "MainScreen"
ISUIHandler.visibleUI = { "MinidoracatUIDock" }
p:setVisible(false)
tick()
check(JoypadState.saveFocus[1] == inventory and ctx.joy[1].focus == "MainScreen",
    "手把叫出來後開暫停選單：回遊戲時焦點還給原本的介面，不是已經收回的工具列")
ISUIHandler.visibleUI, JoypadState.saveFocus = {}, nil
ctx.joy[1].focus = nil
ISUIHandler.visibleUI = { "x" }
world.options = {}
handlers.OnFillWorldObjectContextMenu(0, world, {}, false)
check(#world.options == 0, "手把：全部介面關著時世界選單不放這個入口")
ISUIHandler.visibleUI = {}
ctx.joy[1], JoypadState = nil, nil

-- 設定視窗：從叫出來的工具列打開，工具列收回、視窗留著、焦點在開關上
handlers.OnKeyPressed(52)
F.focusControl(h, true)
ctx.press(p, K.KEY_RETURN)
tick()
drawn()
win = S._windowForTests()
win:prerender(); win.body:prerender()
check(win:getIsVisible() and not p:getIsVisible() and F.focused() == win.cbBar and win.cbBar.checked == false
    and #win._backLines > 0 and win.ddHandle.y > win._backY + (#win._backLines - 1) * win._fontH,
    "把手 Enter 開設定視窗：工具列收回、視窗留著，焦點在開關上，開關下有一行怎麼找回來")
local plainText, plainKey = getText, core.getKey
getText = function(k, a) return a and k == "IGUI_MinidoracatUI_Dock_HiddenKey" and "key=" .. a or plainText(k, a) end
getKeyName = function(code) return "K" .. code end
core.getKey = function() return 0 end
core.getAltKey = function() return 53 end
page:apply()
win:prerender(); win.body:prerender()
local altOnly = win._backLines[1]
core.getKey = function() return 47 end
page:apply()
win:prerender(); win.body:prerender()
check(altOnly == "key=K53" and win._backLines[1] == "key=K47",
    "只綁了副鍵也寫得出按鍵；在選項頁換了快捷鍵，開著的設定視窗跟著換")
getText, core.getKey, core.getAltKey, getKeyName = plainText, plainKey, nil, function() return "." end
page:apply()
win:prerender(); win.body:prerender()
local offH = win.height
local quiet = { win, win.body, win.icons }
for _, el in ipairs(quiet) do el.drawRect, el.drawRectBorder, el.drawText, el.drawTextCentre, el.drawTextureScaled = noop, noop, noop, noop, noop end
local grown = ctx.allocGrowth(function()
    ctx.advance(300) -- 每輪都輪詢
    handlers.OnTickEvenPaused()
    win:prerender(); win.body:prerender()
    win.icons:prerender()
end)
for _, el in ipairs(quiet) do el.drawRect, el.drawRectBorder, el.drawText, el.drawTextCentre, el.drawTextureScaled = nil, nil, nil, nil, nil end
check(grown == 0, "工具列藏著、設定視窗開著：輪詢與視窗內容 50 幀不配置記憶體")
win.cbBar:forceClick()
tick()
win:prerender(); win.body:prerender()
check(p:getIsVisible() and ini.dockShown == true and #win._backLines == 0 and win.height < offH and #notes == 1,
    "在視窗打開開關：工具列回來、存檔，提示行收掉；視窗裡的操作不跳通知")
win.ddHandle:setSelected(3)
check(handleOpt.selected == 3 and ini.dockHandle == 3, "視窗的把手圖案下拉：選了就存")

local function handlePicture()
    clearDraws(h)
    h.uniform = nil
    h.drawTextureScaledUniform = function(self, tex) self.uniform = tex.path end
    h:prerender()
    return h.uniform or (h.draws[1] and h.draws[1].path)
end
local keepSandbox = SandboxVars
SandboxVars = { MinidoracatUI = { DockHandle = 2 } }
local pictures = {}
for i, v in ipairs({ 1, 2, 3, 9 }) do
    handleOpt.selected = v
    pictures[i] = handlePicture()
end
SandboxVars.MinidoracatUI.DockHandle = 1
handleOpt.selected = 4
local arrow = handlePicture()
check(pictures[1] == "Item_PlushSpiffo" and string.find(pictures[2] or "nil", "mui_mascot_awake", 1, true) and pictures[3] == "Item_PlushSpiffo"
    and pictures[4] == "Item_PlushSpiffo" and arrow ~= pictures[2] and arrow ~= "Item_PlushSpiffo",
    "把手圖案：1 與不認得的值跟伺服器；貓娘／Spiffo／箭頭照玩家選的，蓋過伺服器")
SandboxVars = keepSandbox
handleOpt.selected = 1

-- 選項頁：關掉不跳通知、拖到一半也放手；在暫停選單裡打開，等介面放回來才出現
win:close()
h:onMouseDown(1, 1)
shownOpt.value = false
page:apply()
tick()
check(not p:getIsVisible() and p._down == nil and h.captured == false and #notes == 1, "選項頁關掉：藏起、不跳通知；拖曳中也會放開滑鼠")
ISUIHandler.visibleUI = { "ISEquippedItem" }
shownOpt.value = true
page:apply()
ctx.advance(1000)
tick()
local overMenu = p:getIsVisible()
ISUIHandler.visibleUI = {}
ctx.advance(1000)
tick()
check(not overMenu and p:getIsVisible(), "暫停選單裡打開開關：不蓋在選單上，回到遊戲才出現")
ISUIHandler, p.javaObject.toString = keepHandler, keepString

-- 快捷鍵改成組合鍵（Core.isKey 連同 Shift／Ctrl／Alt 一起比）
local keepIsKey, shift = core.isKey, false
core.isKey = function(_, name, key) return name == "MinidoracatUI_Dock" and key == 52 and shift end
handlers.OnKeyPressed(52)
local alone = F.root == p
shift = true
handlers.OnKeyPressed(52)
check(not alone and F.root == p, "快捷鍵綁成 Shift＋.：單按 . 沒有反應，一起按才開")
ctx.press(p, K.KEY_ESCAPE)
-- OnKeyPressed 在放開時才來，那時 Shift 可能已經放開（GameKeyboard.java:36-52）
ctx.held[52] = true
handlers.OnKeyStartPressed(52)
tick()
shift, ctx.held[52] = false, nil
handlers.OnKeyPressed(52)
local early = F.root == p
ctx.press(p, K.KEY_ESCAPE)
handlers.OnKeyStartPressed(52)
handlers.OnKeyPressed(52)
check(early and F.root ~= p, "Shift 先放開也會開；之後單按 . 還是沒有反應")
shift, ctx.held[52] = true, true
handlers.OnKeyStartPressed(52)
shift, ctx.held[52] = false, nil -- 放開被輸入框接走：OnKeyPressed 沒來
tick()
handlers.OnKeyPressed(52)
check(F.root ~= p, "放開沒送到時，上一次的按下不留到下一次")
core.isKey = keepIsKey

-- 設定視窗不比畫面高：清單讓出位置，畫面變高再放回來
for i = 3, 14 do D.register(spec("e" .. i, i)) end
tick()
pick(openMenu(), 5)
win = S._windowForTests()
win:prerender(); win.body:prerender()
local tall, narrow, rows = win.height, win.width, win.scroll.height / win._rowH
screenH = tall - 60
win:prerender(); win.body:prerender()
check(rows == 10 and win.width > narrow and win.height <= screenH and win.scroll.height == 10 * win._rowH,
    "14 個入口：畫面比視窗矮就先加寬（標籤和下拉同一行），10 列都還在")
screenH = tall - 140
win:prerender(); win.body:prerender()
check(win.height <= screenH and win.scroll.height >= win._rowH and win.scroll.height < 10 * win._rowH and win.scroll.height % win._rowH == 0,
    "加寬還不夠：少列幾列，整個視窗放得進畫面")
screenH = 1080
win:prerender(); win.body:prerender()
check(win.height == tall and win.width == narrow, "畫面變高：回到 10 列與原本的寬度")
local scrolledTo
win.scroll.scrollTo = function(_, el) scrolledTo = el end
F.focusControl(win._boxes[10], true)
win:prerender(); win.body:prerender()
local idle = scrolledTo
screenH = tall - 140
win:prerender(); win.body:prerender()
check(idle == nil and scrolledTo == win._boxes[10], "焦點在最後一列時清單變短：捲到那一列，Enter 不會改到看不見的開關")
screenH = 1080
win:close()

-- 大字級：開關的字與下拉都放得進視窗；1280x720 放不下就加寬、再不行收掉最下面的說明
D._resetForTests()
D.register(spec("e1", 1))
D.register(spec("e2", 2))
local keepTM = getTextManager
getTextManager = function()
    local tm = keepTM()
    tm.MeasureStringX = function(_, _, text) return string.len(text) * 14 end
    tm.getFontHeight = function() return 38 end
    return tm
end
handlers.OnGameStart()
p, h = panel(), handleOf(panel())
screenW, screenH = 1280, 720
pick(openMenu(), 5)
win = S._windowForTests()
shownOpt.value = false
page:apply()
tick()
win:prerender(); win.body:prerender()
local inside = win.cbBar.label == win._barLabel and win.cbBar.tooltip == nil
for _, row in ipairs(win._rows) do inside = inside and row.dd.x >= 0 and row.dd.x + row.dd.width <= win.width end
check(inside and win.width <= screenW and win.height <= screenH, "字很大、畫面 1280x720、工具列關著：開關的字不截、下拉不超出視窗、視窗不超出畫面")
local wide, hints, full = win.width, #win._hintLines, win.scroll.height
screenH = win.height - 14 -- 寬度到頂了，少一列（44）就夠
win:prerender(); win.body:prerender()
check(full == 2 * win._rowH and win.scroll.height == win._rowH and win.width == wide and win.height <= screenH and #win._hintLines == hints,
    "1280x720 加寬後 2 個入口都列得出；再矮一點才少列一列，說明還在")
screenH = win.height - win.scroll.height + win._rowH - 20 -- 只留一列、寬度也到頂了還差 20
win:prerender(); win.body:prerender()
check(#win._hintLines == 0 and win.height <= screenH, "還是放不下：收掉最下面的說明")
shownOpt.value = true
page:apply()
tick()
win:close()
getTextManager, screenW, screenH = keepTM, 1920, 1080
UI.Toast.show, getKeyName = keepToast, nil

-- ---------- 還原 ----------
D._resetForTests()
UI.Toast._resetForTests()
UI.Skin._resetForTests()
F.clear()
UI.Dock, UI.CAPABILITIES.dock, UI.CAPABILITIES.dockPrefs = keep.Dock, keep.dockCap, keep.prefsCap
getCore, getText, getSpecificPlayer, Events = keep.getCore, keep.getText, keep.getSpecificPlayer, keep.Events
ISLayoutManager, ISToolTip, PZAPI, ISContextMenu = keep.ISLayoutManager, keep.ISToolTip, keep.PZAPI, keep.ISContextMenu
ISPanel.getAbsoluteX, ISPanel.getAbsoluteY = keep.absX, keep.absY
ISPanel.drawTextureScaled, getTexture = keep.drawTextureScaled, keep.getTexture
getFileReader, getFileWriter = keep.getFileReader, keep.getFileWriter
check(legacyCalls == 0, "不再呼叫舊 getFileReader／getFileWriter／cacheFileExists")
cacheFileExists, getModStorage = keepExists, keepStorage
package.preload[SETTINGS_MOD], package.loaded[SETTINGS_MOD] = keep.preload, keep.loaded
K.KEY_PERIOD = keep.KEY_PERIOD
ctx.setMouse(0, 0)
return n
