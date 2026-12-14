-- 視窗下限與被動開窗。沿用 UIManager 從最上層往下問鍵的次序。
local ctx = ...
local UI, K, check = ctx.UI, Keyboard, ctx.check
local F = UI.Focus
F.clear()
local caps = UI.CAPABILITIES
check(caps.windowMinSize and caps.windowPassive, "rev32：兩項 Window 能力可用")
local resized = 0
local size = UI.Window.new{ x = 1300, y = 680, width = 620, height = 400, resizable = true,
    onResize = function(w)
        resized = resized + 1
        w:setMinSize(w.minWidth, w.minHeight)
    end }
check(size:setMinSize(500, 460) and size.width == 620 and size.height == 460 and resized == 1
    and size:getX() == 1300 and size:getY() == 620, "只增高不足的軸，靠右下角時移回畫面，回呼可重送下限")
check(size:setMinSize(nil, 300) and size:setMinSize(500, nil) and resized == 1 and size.height == 460
    and size.minWidth == 500 and size.minHeight == 300, "下限下降及重送不縮窗、不重排")
local valid = not size:setMinSize(nil, nil)
for _, bad in ipairs({ 0, -4, 1.5, 0/0, math.huge, false, "400" }) do
    valid = valid and not size:setMinSize(bad, 610) and not size:setMinSize(800, bad)
end
check(valid and size.minWidth == 500 and size.minHeight == 300 and resized == 1, "任一參數無效都不改任何一軸")
-- 原版 ISUIElement:setX/Y 對根視窗立即套用 keepOnScreen。
function size:setX(x) ISPanel.setX(self, math.max(0, math.min(x, getCore():getScreenWidth() - self.width))) end
function size:setY(y) ISPanel.setY(self, math.max(0, math.min(y, getCore():getScreenHeight() - self.height))) end
UI.Window.RestoreLayout(size, "old", {x="1900",y="1080",width="140",height="80"})
check(size.width == 500 and size.height == 300 and size:getX() == 1420 and size:getY() == 780, "還原舊尺寸受新下限與螢幕限制")
ctx.setMouse(1919, 1079)
size:onMouseDown(499, 299)
ctx.setMouse(1700, 900)
size:onMouseMove(-219, -179)
size:onMouseUp(280, 120)
check(size.width == 500 and size.height == 300 and resized == 2, "拖曳也不能小於已設定的下限")
check(size:setMinSize(2100, 1200) and size.width == 2100 and size.height == 1200
    and size:getX() == 0 and size:getY() == 0, "螢幕比下限小仍保留標題列與指定下限")
local old = UI.Window.new{ width = 320, height = 180 }
check(not old:setMinSize(650, 500) and old.width == 320 and old.height == 180, "固定窗不變")
local a = UI.Button.new{ title = "A" }
local b = UI.Button.new{ title = "B" }
old:addChild(a)
old:addChild(b)
old:addToUIManager()
F.focusControl(a, true)
local calls = 0
local w = UI.Window.new{ passive = true, width = 420, height = 200 }
local btn = UI.Button.new{ title = "Claim", onClick = function() calls = calls + 1 end }
local field = UI.TextField.new{ width = 150, y = 90 }
w:addChild(btn)
w:addChild(field)
local pad = ISPanel.new(ISPanel, 0, 0, 10, 10)
ctx.joy[1] = { focus = pad }
w:addToUIManager()
check(F.focused() == a and getJoypadFocus(0) == pad, "被動窗加入不接管原視窗或手把")
local tab, enter, esc = K.KEY_TAB, K.KEY_RETURN, K.KEY_ESCAPE
local function key(front, back, k)
    front:onKeyPress(k)
    local first = front:isKeyConsumed(k)
    if not first then back:onKeyPress(k); back:isKeyConsumed(k) end
    front:onKeyRelease(k)
    if not front:isKeyConsumed(k) then back:onKeyRelease(k); back:isKeyConsumed(k) end
    return first
end
F.eat(tab) -- 文字欄交出 Tab，原生輸入可能略過這次放開。
check(not key(w, old, tab) and F.focused() == b and not F.consumed(tab), "Tab 按下與放開都給原視窗")
local direction = K.KEY_DOWN
local moves = 0
function b:onFocusKey(k)
    if k == direction then moves = moves + 1; return true end
end
w:close()
old:onKeyPress(direction)
w:setVisible(true)
ctx.advance(500)
w:onKeyRepeat(direction)
if not w:isKeyConsumed(direction) then old:onKeyRepeat(direction) end
w:onKeyRelease(direction)
if not w:isKeyConsumed(direction) then old:onKeyRelease(direction); old:isKeyConsumed(direction) end
check(moves == 2 and not F.consumed(direction), "按住方向鍵後才出現被動窗，原控制項繼續連發並收到放開")
function old:onEscape() F.close(self); return true end
check(not key(w, old, esc) and not old:getIsVisible() and w:getIsVisible() and not F.consumed(esc),
    "被動窗不能搶先清掉後窗等待關閉的 Esc")
function w:onEscape() F.close(self); return true end
check(not ctx.press(w, esc) and not ctx.press(w, enter) and not ctx.press(w, K.KEY_DOWN)
    and w:getIsVisible() and calls == 0, "沒有原視窗也不搶 Esc、Enter 或方向鍵")
local core, manager = getCore, UIManager
getCore = function() return { isDoingTextEntry = function() return true end } end
local typing = not ctx.press(w, tab)
getCore = core
UIManager = { getModal = function() return { isVisible = function() return true end } end }
local modal = not ctx.press(w, tab)
UIManager = manager
check(typing and modal and not F.focused(), "原生文字輸入與可見模態框優先於被動窗")
local blank = UI.Window.new{ passive = true }
blank:addToUIManager()
check(not key(blank, w, tab) and F.focused() == btn and F.isKeyboardFocused(btn)
    and calls == 0 and getJoypadFocus(0) == pad, "空窗放行，第一下 Tab 只亮可操作目標，手把仍給玩家")
blank:close()
check(ctx.press(w, enter) and calls == 1, "接手後 Enter 只執行一次")
w:close()
w:setVisible(true)
check(not ctx.press(w, esc) and w:getIsVisible(), "再次顯示回到被動狀態")
btn:setEnabled(false)
check(ctx.press(w, tab) and F.isKeyboardFocused(field._entry) and not field:isFocused(),
    "跳過停用按鈕，第一下 Tab 不進入編輯")
check(ctx.press(w, enter) and field:isFocused(), "第二下 Enter 才開始編輯")
blank:setVisible(true)
blank:onFocus(blank.width - 2, 2)
blank:onMouseDown(blank.width - 2, 2)
blank:onMouseUp(blank.width - 2, 2)
check(not blank:getIsVisible() and F.activeRoot == w and F.isKeyboardFocused(field._entry),
    "關閉被動窗保留原視窗的焦點框；原生文字編輯狀態由遊戲決定")
w:close()
old:setVisible(true)
F.focusControl(b, true)
w:setVisible(true)
w:bringToTop()
w:setVisible(true)
check(F.focused() == b and not ctx.press(w, tab), "程式置前或重送顯示不接管")
w:onFocus(24, 102)
check(F.activeRoot == w and getJoypadFocus(0) == old, "點入接手鍵盤，原視窗保有手把")
w:close()
old:close()
ctx.joy[1] = nil
old:setVisible(true)
F.focusControl(b, true)
local dialog = UI.Dialog.show{ title = "Confirm", text = "Proceed?", confirmText = "OK" }
w:setVisible(true)
w:bringToTop()
check(not key(w, dialog, tab) and F.root == dialog, "被動窗不能接走確認框的 Tab")
UI.Dialog.close(dialog, false)
check(not key(w, old, tab) and F.isKeyboardFocused(b), "關閉確認框後 Tab 先回原按鈕，不跳到上方的被動窗")
old:close()
check(ctx.press(w, tab) and F.isKeyboardFocused(field._entry), "原視窗關閉後被動窗可接手")
w:close()
ctx.joy[1] = { focus = pad }
w:setVisible(true)
F.onFocus(w)
check(F.activeRoot == w and F.takeJoypad(w, 0) and getJoypadFocus(0) == w, "主動從入口顯示後可交接鍵盤和手把")
w:close()
check(getJoypadFocus(0) == pad, "主動開啟的被動窗關閉時歸還手把")
ctx.joy[1] = nil
F.clear()
w:setVisible(true)
F.onFocus(w)
F.focusControl(field._entry, true)
ISPanel.setVisible(w, false) -- 原版直接隱藏原生控制項，略過 Window:setVisible
w:setVisible(true)
check(F.root ~= w and not ctx.press(w, esc) and w:getIsVisible(), "原生隱藏後由使用端重新顯示不留舊焦點框")
w:close()
old:setVisible(true)
F.focusControl(b, true)
local prompt = UI.Dialog.show{ title = "Reset", text = "Reset?", confirmText = "OK" }
UI.Dialog.close(prompt, false)
F.clear()
w:setVisible(true)
check(ctx.press(w, tab) and F.isKeyboardFocused(field._entry), "全域清除取消舊的返回位置，不誤擋被動窗")
w:close()
old:close()
F.clear()
return 29
