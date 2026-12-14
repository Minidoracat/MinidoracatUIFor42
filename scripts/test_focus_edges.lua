-- 失去焦點框的 root、沒有 setter 的 list，以及借出焦點後父窗先收合。
local ctx = ...
local UI, F, K, check = ctx.UI, ctx.UI.Focus, Keyboard, ctx.check
local key = K.KEY_ESCAPE
local w = UI.Window.new{ width = 300, height = 200, title = "History" }
local list = ISPanel.new(ISPanel, 0, 35, 100, 80)
list.items = { "One", "Two" }
w:addChild(list)
local nextBtn = UI.Button.new{ x = 0, y = 120, title = "Next" }
w:addChild(nextBtn)
local targets = { { kind = "list", control = list }, { kind = "button", control = nextBtn } }
function w:keyboardTargets() return targets end
w:addToUIManager()
local down, up = ctx.press(w, key)
check(not down and not up and w:getIsVisible(), "無焦點框、沒有 onEscape 的視窗照舊放行 Esc")
function w:onEscape() F.close(self); return true end
w:onKeyPress(key)
local held = w:isKeyConsumed(key) and w:getIsVisible()
if held then w:onKeyRelease(key) end
check(held and w:isKeyConsumed(key) and not w:getIsVisible() and not F.consumed(key),
    "無焦點框、無 Dock 時，最後一個視窗收到 Esc 放開才關，下一次不再吃鍵")

-- 原版 ISUIHandler.lua:5-26 只用 toString 找第一個相符的隱藏視窗，不比對物件。
local function windowKey(win)
    return win.Type .. (win.name ~= nil and "(" .. tostring(win.name) .. ")" or "")
end
local settings = UI.Window.new{ width = 300, height = 200, title = "Settings" }
settings:addToUIManager()
local savedKey = windowKey(settings)
settings:setVisible(false)
for _, win in ipairs({ w, settings }) do
    if not win:getIsVisible() and windowKey(win) == savedKey then
        win:setVisible(true)
        break
    end
end
check(settings:getIsVisible() and not w:getIsVisible(), "Toggle UI 恢復設定窗，不重開排在前面的已關閉紀錄窗")
settings:close()
w:setVisible(true)
F.focusControl(list, true)
check(ctx.press(w, K.KEY_DOWN) and F.focused() == list, "不完整 list：鍵盤不誤啟動或把方向鍵漏給遊戲")
F.onJoypadDir(w, "down")
check(F.focused() == nextBtn, "不完整 list：手把不必停在不能選列的清單上")
w:close()

local player, other = ISPanel.new(ISPanel, 0, 0, 10, 10), ISPanel.new(ISPanel, 0, 0, 10, 10)
local owner, popup = ISPanel.new(ISPanel, 0, 0, 10, 10), ISPanel.new(ISPanel, 0, 0, 10, 10)
ctx.joy[1], ctx.joy[2] = { focus = other, player = 0 }, { focus = player, player = 1 }
owner.isCollapsed = true
check(not F.takeJoypad(owner, 1) and getJoypadFocus(1) == player, "收合視窗不搶手把")
owner.isCollapsed = false
F.takeJoypad(owner, 1)
F.takeJoypad(popup, 1)
owner.isCollapsed = true
F.releaseJoypad(owner)
check(getJoypadFocus(1) == popup, "父窗先收合時不搶回浮層持有的手把")
F.releaseJoypad(popup)
check(getJoypadFocus(1) == player and getJoypadFocus(0) == other and not ctx.joy[2].prevfocus,
    "浮層關掉還給借出前的玩家，不回到已退場的父窗，也不改第一位玩家的焦點")
ctx.joy[1], ctx.joy[2] = nil, nil
return 8
