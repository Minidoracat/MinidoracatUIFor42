-- 切片 rev 34：危險的模態確認框開窗就停在「取消」，Enter 不再直接確認（dialogDangerCancel）。契約見 smoke_harness.lua 的切片載入器註解。
-- 使用者 2026-12-25 選「改成預設停在『取消』」：手滑多按一次 Enter 不會出事，要自己移到「確定」才會做。
-- 不變的：不是 danger、單鈕提示框（Enter＝確認）、手把、滑鼠、非模態框（焦點框沒亮時 Enter 留給遊戲開聊天）。
local ctx = ...
local ok, UI = ctx.check, ctx.UI
print("情境 rev34：danger 模態框預設停在取消（Enter／Tab／Space／Esc／滑鼠、開窗那次 Enter、焦點框收掉後、輸入框、不變的框）")

local n = 0
local function check(cond, label)
    n = n + 1
    ok(cond, label)
end

local K, F, press, held = Keyboard, UI.Focus, ctx.press, ctx.held
local keepJoy = ctx.joy[1]
ctx.joy[1] = nil -- 鍵盤滑鼠玩家

local results, texts = {}, {}
local function record(okv, text)
    results[#results + 1], texts[#texts + 1] = okv, text or false
end
local function show(o)
    for i = #results, 1, -1 do results[i], texts[i] = nil, nil end
    o = o or {}
    o.title, o.text = "T", "Delete it?"
    o.confirmText = "Delete"
    if o.cancelText == nil then o.cancelText = "Keep" end
    if o.danger == nil then o.danger = true end
    o.onResult = record
    return UI.Dialog.show(o)
end
local function lit(c) return F.focused() == c and F.isKeyboardFocused(c) end
local function only(v) return #results == 1 and results[1] == v end

-- ---------- 旗標 ----------
check(UI.API_REVISION >= 34 and UI.CAPABILITIES.dialogDangerCancel == true,
    "API_REVISION 至少 34，Window.lua 載入後 dialogDangerCancel 翻 true")
local saved = MinidoracatUI
MinidoracatUI = nil
dofile(ctx.MOD_LUA .. "V1.lua")
local fresh = MinidoracatUI.v1
local before = fresh.CAPABILITIES.dialogDangerCancel == false
dofile(ctx.MOD_LUA .. "Widgets/Window.lua") -- Controls 沒載入（require 在 harness 找不到）
check(before and fresh.CAPABILITIES.dialog == false and fresh.CAPABILITIES.dialogDangerCancel == false,
    "V1 預設 dialogDangerCancel = false；Controls 缺席時跟 dialog 一起維持 false")
-- Focus 缺席：沒有焦點框可停，Enter 不做事（不確認），Esc 與按鈕照常
fresh.Button, fresh.TextField = UI.Button, UI.TextField
dofile(ctx.MOD_LUA .. "Widgets/Window.lua")
local bare = {}
local d = fresh.Dialog.show{ title = "T", text = "x", confirmText = "Delete", cancelText = "Keep", danger = true,
    onResult = function(v) bare[#bare + 1] = v end }
local clean = fresh.Focus == nil and pcall(press, d, K.KEY_RETURN)
check(clean and #bare == 0 and d.inUIManager, "Focus 缺席：Enter 不確認也不出錯，框留著")
press(d, K.KEY_ESCAPE)
check(#bare == 1 and bare[1] == false, "Focus 缺席：Esc 照常取消")
MinidoracatUI = saved

-- ---------- 開窗就停在取消 ----------
d = show()
check(lit(d._cancel), "鍵盤滑鼠玩家開窗：焦點框亮在「取消」")
local pc, rc = press(d, K.KEY_RETURN)
check(only(false) and pc and rc and not d.inUIManager, "直接按 Enter＝取消，按下與放開都消耗")
press(d, K.KEY_RETURN)
check(only(false), "連按兩次 Enter：只取消一次，不會確認")
d = show()
press(d, K.KEY_NUMPADENTER)
check(only(false), "數字鍵盤的 Enter 一樣是取消")
d = show()
press(d, K.KEY_TAB)
local onConfirm = lit(d._confirm)
press(d, K.KEY_RETURN)
check(onConfirm and only(true), "Tab 移到「確定」後按 Enter＝確認")
d = show()
press(d, K.KEY_SPACE)
check(only(false), "直接按 Space＝取消")
d = show()
press(d, K.KEY_TAB)
press(d, K.KEY_SPACE)
check(only(true), "Tab 移到「確定」後按 Space＝確認")
d = show()
d:onKeyPress(K.KEY_RETURN)
press(d, K.KEY_TAB)
d:onKeyRelease(K.KEY_RETURN)
check(#results == 0 and lit(d._cancel), "在「取消」按住 Enter、按 Tab 移到「確定」才放開：不確認，焦點框回到「取消」")
UI.Dialog.close(d)
d = show()
pc, rc = press(d, K.KEY_ESCAPE)
check(only(false) and pc and rc, "Esc 照舊取消並消耗")
d = show()
d._confirm:onMouseDown(1, 1)
d._confirm:onMouseUp(1, 1)
check(only(true), "滑鼠點「確定」照舊一下就確認")
d = show()
check(F.focusControl(d._cancel, true) and lit(d._cancel), "consumer 開窗後自己再停到取消一次（聊天 MOD）：不出錯、焦點不變")
press(d, K.KEY_RETURN)
check(only(false), "consumer 多停一次之後 Enter 仍是取消、只回呼一次")

-- ---------- 開窗那一下的 Enter 還按著 ----------
local win = UI.Window.new{ x = 0, y = 0, width = 300, height = 200, title = "Opener" }
local opened
win:addChild(UI.Button.new{ x = 10, y = 10, title = "First" }) -- 排在前面：關框後 Tab 從頭走會先到它
local input
local opener = UI.Button.new{ x = 10, y = 40, title = "Delete", onClick = function() opened = show({ input = input }) end }
win:addChild(opener)
win:addToUIManager()
F.focusControl(opener, true)
win:onKeyPress(K.KEY_RETURN) -- 按下時開框，之後的按住與放開都派到框
opened:onKeyRepeat(K.KEY_RETURN)
opened:onKeyRelease(K.KEY_RETURN)
check(#results == 0 and opened.inUIManager and lit(opened._cancel) and opened:isKeyConsumed(K.KEY_RETURN),
    "用 Enter 開框、放開時不順便按到「取消」：框留著、焦點框在取消、放開被消耗")
press(opened, K.KEY_RETURN)
check(only(false), "再按一次 Enter 才取消（連按兩次 Enter 不會確認）")
press(win, K.KEY_TAB)
check(F.focused() == opener, "關掉後第一次 Tab 回到開框的按鈕")
F.focusControl(opener, true)
win:onKeyPress(K.KEY_RETURN)
opened:onKeyPress(K.KEY_NUMPADENTER)
opened:onKeyRelease(K.KEY_RETURN)
check(#results == 0 and opened.inUIManager and lit(opened._cancel),
    "用 Enter 開框還沒放手又按下數字鍵盤的 Enter：先放開開窗那顆，不會按到「取消」")
UI.Dialog.close(opened)
F.focusControl(opener, true)
win:onKeyPress(K.KEY_SPACE)
opened:onKeyRepeat(K.KEY_SPACE)
opened:onKeyRelease(K.KEY_SPACE)
check(opened:isKeyConsumed(K.KEY_SPACE) and #results == 0 and opened.inUIManager,
    "用 Space 開框、按住與放開都不會按到「取消」")
UI.Dialog.close(opened)
input = { text = "Alice" }
F.focusControl(opener, true)
held[K.KEY_RETURN] = true
win:onKeyPress(K.KEY_RETURN)
opened._input._entry:onCommandEntered() -- 按住不放：系統自動重複的 Enter 進到剛開的輸入框
check(#results == 0 and opened.inUIManager and opened._input:isFocused(),
    "用 Enter 開有輸入框的框、還沒放手：自動重複的 Enter 不理會，游標留在輸入框")
held[K.KEY_RETURN] = nil
UI.Dialog.close(opened)
win:setVisible(false)

-- ---------- 焦點框被收掉之後（點了框的空白處）：Enter 只把它放回取消 ----------
d = show()
d:onFocus() -- 滑鼠按進視窗：不畫焦點框
pc, rc = press(d, K.KEY_RETURN)
check(#results == 0 and pc and rc and lit(d._cancel), "點過框之後按 Enter：不確認，焦點框回到「取消」")
press(d, K.KEY_RETURN)
check(only(false), "再按一次 Enter 才取消")
d = show()
press(d, K.KEY_TAB)
d:onFocus()
press(d, K.KEY_RETURN)
check(#results == 0 and lit(d._cancel), "移到「確定」後又點了框：看不到焦點框時 Enter 也不確認，回到「取消」")
UI.Dialog.close(d)
d = show()
press(d, K.KEY_TAB)
d:onFocus()
pc, rc = press(d, K.KEY_SPACE)
check(#results == 0 and pc and rc and lit(d._cancel), "移到「確定」後又點了框：Space 也不確認，回到「取消」、按下與放開都消耗")
press(d, K.KEY_SPACE)
check(only(false), "再按一次 Space 才取消")

-- ---------- 有輸入框的危險框 ----------
local function enterInInput(dialog, unrendered) -- 引擎：文字事件走 onCommandEntered，同一次按住下一幀才派給視窗
    if not unrendered then F.render(dialog) end -- 每幀 render 替畫面上的輸入框掛勾（observe）
    held[K.KEY_RETURN] = true
    dialog._input._entry:onCommandEntered()
    local swallowed = ctx.eatKey[K.KEY_RETURN] == true -- 引擎吞掉整次按住（不是框收下）
    ctx.nextFrame(dialog, K.KEY_RETURN)
    held[K.KEY_RETURN] = nil
    return swallowed
end
d = show({ input = { text = "Alice" } })
check(d._input:isFocused() and not lit(d._cancel), "有輸入框：開窗照舊直接打字，焦點框還沒亮")
local swallowed = enterInInput(d)
check(#results == 0 and d.inUIManager and lit(d._cancel) and not d._input:isFocused() and swallowed,
    "輸入框裡按 Enter：不送出，焦點框移到「取消」；同一次按住由引擎吞掉，不再按到「取消」、不漏給遊戲")
press(d, K.KEY_RETURN)
check(only(false), "接著再按 Enter＝取消")
d = show({ input = { text = "Alice" } })
swallowed = enterInInput(d, true)
check(#results == 0 and d.inUIManager and lit(d._cancel) and swallowed,
    "開窗後還沒畫過就在輸入框按 Enter：一樣只移到「取消」，不會連著關框")
UI.Dialog.close(d)
d = show({ input = { text = "Alice" } })
enterInInput(d)
press(d, K.KEY_TAB)
press(d, K.KEY_RETURN)
check(only(true) and texts[1] == "Alice", "輸入框按 Enter、Tab 到「確定」再按 Enter＝確認，輸入的字有帶出來")
d = show({ input = { text = "Alice" } })
F.render(d)
local entry = d._input._entry
entry.onOtherKey(entry, K.KEY_ESCAPE)
press(d, K.KEY_RETURN)
check(#results == 0 and lit(d._cancel), "輸入框按 Esc 離開後按 Enter：不確認，焦點框亮在「取消」")
UI.Dialog.close(d)

-- ---------- 不變的框 ----------
d = show({ danger = false })
local quiet = F.focused() == nil
press(d, K.KEY_RETURN)
check(quiet and only(true), "不是 danger：開窗不亮焦點框，Enter 照舊確認")
d = show({ cancelText = false })
quiet = F.focused() == nil
press(d, K.KEY_RETURN)
check(quiet and only(true), "danger 但只有一顆鈕：Enter 照舊確認")
d = show({ danger = false, input = { text = "Bob" } })
enterInInput(d)
check(only(true) and texts[1] == "Bob", "不是 danger 的輸入框：Enter 照舊直接送出")
d = show({ modal = false })
quiet = F.focused() == nil
pc, rc = press(d, K.KEY_RETURN)
check(quiet and not pc and not rc and #results == 0 and d.inUIManager,
    "非模態的 danger 框：開窗不亮焦點框，Enter 不收（留給遊戲開聊天）")
UI.Dialog.close(d)
d = show({ modal = false, input = { text = "Bob" } })
enterInInput(d)
check(only(true), "非模態的 danger 輸入框：Enter 照舊送出")

-- 手把
ctx.joy[1] = { focus = nil }
d = show()
local padCancel = lit(d._cancel)
d:onJoypadDown(Joypad.AButton, ctx.joy[1])
check(padCancel and only(false), "手把：danger 框照舊停在取消，A＝取消")
d = show()
d:onJoypadDirRight(ctx.joy[1])
d:onJoypadDown(Joypad.AButton, ctx.joy[1])
check(only(true), "手把：移到「確定」再按 A＝確認")
d = show({ danger = false })
local padConfirm = lit(d._confirm)
d:onJoypadDown(Joypad.AButton, ctx.joy[1])
check(padConfirm and only(true), "手把：不是 danger 照舊停在確認")

ctx.joy[1] = keepJoy
return n
