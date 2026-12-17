-- 每字 10 px。量文字起點及輸入區右緣，避免文字置中卻裁掉游標。
local ctx = ...
local UI, check = ctx.UI, ctx.check
check(UI.CAPABILITIES.textFieldCenterNumbers, "rev33：數字置中可用")
local changes = 0
local f = UI.TextField.new{ width = 60, onlyNumbers = true, centerNumbers = true, text = "1",
    onChange = function() changes = changes + 1 end }
local e = f._entry
check(e.x + 2 == 25 and e.x + e.width == 54, "一位數置中，原生框右緣不縮")
f:focus()
e:setText("12")
f:prerender()
check(e.x + 2 == 20 and f:isFocused() and changes == 1 and f:getText() == "12", "輸入第二位後仍有焦點，只回報一次且不補空白")
f:setText("123")
f:prerender()
check(e.x + 2 == 15 and changes == 1, "按鈕回填後重排，不重複回報")
f:setWidth(100)
check(e.x + 2 == 35 and e.x + e.width == 94, "加寬後跟著置中")
f:setInvalid(true)
check(e.x + 2 == 35 and e.x + e.width == 74, "錯誤記號放得下時不移動數字")
f:setWidth(80)
check(e.x + 2 == 22 and e.x + e.width == 54, "窄欄不蓋住錯誤記號")
f:setInvalid(false)
check(e.x + 2 == 25, "錯誤解除後用整個欄位")
f:setText("1234567")
check(e.x == 6 and e.width == 68, "放不下時留整個輸入區給原生框捲動")
f:setText("")
check(e.x + 2 == 40 and f:getText() == "", "清空後游標仍在中央")
f:setText("12")
e:unfocus()
f:onMouseDown(10, 10)
check(f:isFocused() and e._cursor == 0 and e.javaObject.selecting, "可從左側留白開始選取")
f:setEnabled(false)
f:onMouseDown(10, 10)
check(not f:isFocused(), "停用時不搶焦點")
local number = UI.TextField.new{ width = 60, onlyNumbers = true, text = "1" }
local search = UI.TextField.new{ width = 60, centerNumbers = true, text = "a" }
local clear = UI.TextField.new{ width = 60, onlyNumbers = true, centerNumbers = true, clearButton = true, text = "1" }
check(number._entry.x == 6 and search._entry.x == 6 and clear._entry.x == 6, "一般數字、文字與帶清除鈕的欄位維持靠左")
return 13
