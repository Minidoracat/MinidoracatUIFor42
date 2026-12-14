-- Slider 拖曳中丟了放開（open-issues「NoticeBoard 改版 A」第 3 項）：所在視窗在拖曳中被 Toggle UI 藏起來、
-- 放開後再顯示，之後在視窗內外移動滑鼠、或不動就點別處都不得改值；正常拖曳（含每幀 prerender）不受影響。
-- 契約見 smoke_harness.lua 的切片載入器註解。
local ctx = ...
local ok, UI = ctx.check, ctx.UI
print("情境 slider_drag：Slider 拖曳中視窗被藏起來")

local n = 0
local function check(cond, label)
    n = n + 1
    ok(cond, label)
end

-- 左鍵實況：LuaManager.java:7966 isMouseButtonDown → Mouse.isButtonDown
local down = false
local keepDown = isMouseButtonDown
isMouseButtonDown = function(b) return b == 0 and down end

-- 視窗在 (0,0)、滑桿在視窗內 (10,40)，無 format：track 寬 112-12=100、從滑桿 x=6 起，值＝滑桿 x - 6
local win = UI.Window.new{ x = 0, y = 0, width = 300, height = 200, title = "T" }
local changes = 0
local s = UI.Slider.new{ x = 10, y = 40, width = 112, min = 0, max = 100, step = 1, value = 0,
    onChange = function() changes = changes + 1 end }
win:addChild(s)
win:addToUIManager()
local noop = function() end
s.drawRect, s.drawRectBorder, s.drawText = noop, noop, noop

-- 引擎派送（只模擬本情境用到的部分）：頂層隱藏時 UIManager.isOverElement 回 -1，down／up／move 都不派
-- （UIManager.java:471-473）；顯示時滑鼠在視窗內 → 視窗把事件派給滑鼠下或 capture 中的子元件，其他子元件收
-- ...Outside（UIElement.java:1037-1075、1215-1250、1288-1310）；滑鼠在視窗外 → 子元件一律收 Outside（:1001-1015、1262-1280）
local function over(x, y, w, h)
    local mx, my = getMouseX(), getMouseY()
    return mx >= x and my >= y and mx < x + w and my < y + h
end
local function toSlider()
    return over(win.x, win.y, win.width, win.height) and (over(win.x + s.x, win.y + s.y, s.width, s.height) or s.captured)
end
local function at(x, y) ctx.setMouse(x, y) end
local function move(x, y)
    at(x, y)
    if not win:getIsVisible() then return end
    if toSlider() then s:onMouseMove(0, 0) else s:onMouseMoveOutside(0, 0) end
end
local function press(x, y)
    at(x, y)
    down = true
    if not win:getIsVisible() then return end
    if toSlider() then s:onMouseDown(x - win.x - s.x, y - win.y - s.y) end
end
local function release()
    down = false
    if not win:getIsVisible() then return end
    local x, y = getMouseX() - win.x - s.x, getMouseY() - win.y - s.y
    if toSlider() then s:onMouseUp(x, y) else s:onMouseUpOutside(x, y) end
end
local function frame()
    if win:getIsVisible() then s:prerender() end
end

-- ---------- 正常拖曳 ----------
press(16, 50) -- 滑桿 x=6：值 0
move(66, 50)
local mid = s:getValue()
frame() -- 按住時每幀 prerender 不放掉
move(500, 50) -- 拖出視窗外仍跟隨
check(mid == 50 and s:getValue() == 100 and s.captured == true and s._drag, "正常拖曳：視窗內外都跟隨、按住時 prerender 不放掉 capture")
release()
local afterUp = changes
move(40, 50)
check(s.captured == false and not s._drag and s:getValue() == 100 and changes == afterUp, "正常放開：capture 解除、之後移動不改值")

-- ---------- 拖曳中被藏起來，放開沒送到，再顯示後在視窗內移動 ----------
s:setValue(0, true)
changes = 0
press(16, 50)
win:setVisible(false) -- ISUIHandler.setVisibleAllUI(false)
release()             -- 隱藏中：放開沒派到
win:setVisible(true)
local stale = s.captured
move(116, 50) -- 視窗內、滑桿上的值 100 處
check(stale == true and s:getValue() == 0 and changes == 0 and s.captured == false and not s._drag,
    "丟了放開後在視窗內移動：不改值，第一次移動就收掉 capture")

-- ---------- 同上，移到視窗外 ----------
press(16, 50)
win:setVisible(false)
release()
win:setVisible(true)
move(800, 50)
check(s:getValue() == 0 and changes == 0 and s.captured == false and not s._drag, "丟了放開後移到視窗外：不改值、收掉 capture")

-- ---------- 再顯示後不動滑鼠，先畫一幀再點滑桿左側 ----------
press(76, 50) -- 值 60
win:setVisible(false)
release()
win:setVisible(true)
frame()
local framed = s.captured
changes = 0
press(4, 50) -- 視窗內、滑桿左側（滑桿 x=-6）：殘留 capture 會把這下派給滑桿、跳到 min
check(framed == false and s:getValue() == 60 and changes == 0 and not s._drag,
    "丟了放開後第一幀 prerender 就收掉 capture：之後點滑桿外不派給它、不跳值")
release()

-- ---------- 按住中藏起來又顯示：拖曳照常 ----------
s:setValue(0, true)
press(16, 50)
win:setVisible(false)
win:setVisible(true)
frame()
move(46, 50)
check(s:getValue() == 30 and s.captured == true, "仍按著：再顯示後拖曳照常跟隨")
release()

win:close()
isMouseButtonDown = keepDown

return n
