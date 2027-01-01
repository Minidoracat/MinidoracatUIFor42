-- 分割畫面：第二位用手把打開下拉、日期、篩選清單，清單要聽第二位的；關掉後還給第二位原本的視窗。
-- 第一位的手把（或鍵盤滑鼠）從頭到尾不受影響；單人照舊。
local ctx = ...
local UI, F, joy = ctx.UI, ctx.UI.Focus, ctx.joy
local n = 0
local function check(ok, label)
    n = n + 1
    ctx.check(ok, label)
end
print("分割畫面：第二位的手把打開清單")

local function panel()
    local p = ISPanel.new(ISPanel, 0, 0, 10, 10)
    p.onJoypadDown, p.onJoypadDirDown = function() end, function() end -- 原版 ISUIElement 都有，什麼都不做
    p:addToUIManager()
    return p
end

-- 三種清單：按哪顆鈕打開、共用清單在哪、目前的值
local kinds = {
    { name = "下拉", popup = UI.Dropdown._popupForTests, build = function(win)
        local d = UI.Dropdown.new{ x = 10, y = 80, options = { { id = "a" }, { id = "b" }, { id = "c" } }, selected = "a" }
        win:addChild(d)
        return d, function() return d:getSelected() end
    end },
    { name = "日期", popup = UI.DatePicker._popupForTests, build = function(win)
        local f = UI.DateField.new{ x = 10, y = 80, text = "2026-09-07" }
        win:addChild(f)
        return f._button, function() return f:getText() end
    end },
    { name = "篩選", popup = UI.FilterBar._menuForTests, build = function(win)
        local bar = UI.FilterBar.new{ parent = win, kindsDropdown = true, kinds = { field = "kind" } }
        bar:syncKinds({ { kind = "odd" }, { kind = "even" } })
        bar:layout(10, 80, 400, true)
        return bar._ddButton, function() return bar:getKind() end
    end },
}

for _, kind in ipairs(kinds) do
    local function window(passive)
        local win = UI.Window.new{ width = 500, height = 300, title = "W", passive = passive }
        local clicks = 0
        -- 放在 0,0：harness 的絕對座標不含父層，日期欄裡的輸入框（y 很小）才不會排在它前面
        win:addChild(UI.Button.new{ x = 0, y = 0, title = "B", onClick = function() clicks = clicks + 1 end })
        local button, value = kind.build(win)
        return win, button, value, function() return clicks end
    end
    local function press(player, ...)
        for _, what in ipairs({ ... }) do
            local focus = joy[player + 1].focus
            if focus == nil then return end -- 手把回到角色身上，這一下不歸介面管
            if what == "down" then focus:onJoypadDirDown(joy[player + 1])
            else focus:onJoypadDown(Joypad[what], joy[player + 1]) end
        end
    end
    -- 照玩家的路徑：焦點框在那顆鈕上，這位玩家的手把按 A（交給他此刻拿著的視窗）
    local function open(button, player)
        F.focusControl(button, true)
        press(player, "AButton")
        return kind.popup()
    end
    local function pads(first, second)
        return getJoypadFocus(0) == first and getJoypadFocus(1) == second
    end

    -- ---------- 兩支手把 ----------
    local hud1, hud2 = panel(), panel()
    joy[1], joy[2] = { player = 0, focus = hud1 }, { player = 1, focus = hud2 }
    local one, oneButton, oneValue, oneClicks = window(true)
    local two, button, value = window(true)
    one:addToUIManager()
    two:addToUIManager()
    F.takeJoypad(one, 0)
    F.takeJoypad(two, 1)
    local before, oneBefore = value(), oneValue()

    local list = open(button, 1)
    check(list:getIsVisible() and pads(one, list), kind.name .. "：第二位打開，清單在第二位手上，第一位還拿著自己的視窗")
    press(0, "down", "AButton")
    check(oneClicks() == 1 and list:getIsVisible() and value() == before and pads(one, list),
        kind.name .. "：第一位按下和 A 只操作自己的視窗，第二位的清單沒關、值沒變")
    press(1, "down", "AButton")
    check(not list:getIsVisible() and value() ~= before and pads(one, two) and F.focused() == button,
        kind.name .. "：第二位選得到，關掉後回到自己的視窗和那顆鈕")
    before = value()
    open(button, 1)
    press(1, "BButton")
    check(not list:getIsVisible() and value() == before and two:getIsVisible() and pads(one, two),
        kind.name .. "：第二位按 B 只關清單、不改值，回到自己的視窗")
    open(button, 1)
    open(oneButton, 0)
    check(list:getIsVisible() and pads(list, two), kind.name .. "：第一位也打開，第二位的先關掉並回到自己的視窗")
    press(0, "BButton")
    check(not list:getIsVisible() and oneValue() == oneBefore and pads(one, two), kind.name .. "：第一位關掉，也回到自己的視窗")

    -- 第一位開暫停選單：原版藏起所有介面，但第二位的手把照樣送到清單（JoyPadSetup.lua:299-312、440-446）
    open(button, 1)
    list.visible, two.visible = false, false
    press(1, "down", "RBumper", "AButton", "BButton")
    list.visible, two.visible = true, true
    local untouched = value() == before and pads(one, list)
    press(1, "AButton") -- 游標沒被移走：選到的還是原本那一項
    check(untouched and not list:getIsVisible() and value() == before and pads(one, two),
        kind.name .. "：暫停時清單看不見，第二位按什麼都不算；回到遊戲後接著用")

    -- 原版對話框（交易邀請）蓋上來時記住清單，關掉就還給它（ISTradingUI.lua:877-881、ISModalDialog.lua:40-56）
    open(button, 1)
    local modal = panel()
    modal.prevFocus = getJoypadFocus(1)
    setJoypadFocus(1, modal)
    open(oneButton, 0)
    local asked = pads(list, modal)
    setJoypadFocus(1, modal.prevFocus)
    check(asked and pads(list, two), kind.name .. "：第二位被對話框打斷、第一位接著打開，答完對話框回到第二位自己的視窗")

    -- 隔了好幾層的原版介面（交易視窗）改不到它記的對象，照樣把清單還給第二位：清單只收目前的主人
    local function given(player) -- 原版下一輪才通知新的焦點；測試用的 ISPanel 沒有這個函式，真的遊戲裡預設不動焦點
        joy[player + 1].focus = list
        if list.onGainJoypadFocus then list:onGainJoypadFocus(joy[player + 1]) end
    end
    joy[2].focus = list
    press(1, "down", "AButton", "BButton") -- 原版先送這一輪按鍵才通知（關世界地圖，ISWorldMap.lua:1180）
    local ignored = list:getIsVisible() and oneValue() == oneBefore
    given(1)
    given(0)
    asked = ignored and pads(list, nil)
    press(0, "AButton") -- 游標沒被第二位移走：選到的還是原本那一項
    asked = asked and oneValue() == oneBefore
    given(1)
    check(asked and pads(one, nil), kind.name .. "：原版把別人正在用的、或已關掉的清單還給第二位，手把回到角色，第一位不受影響")
    joy[2].focus = two

    -- 清單上面又疊了兩個第二位的視窗，這時第一位接手清單，兩個視窗再依序關掉
    open(button, 1)
    local upper, top = window(true), window(true)
    for _, win in ipairs({ upper, top }) do
        win:addToUIManager()
        F.takeJoypad(win, 1)
    end
    open(oneButton, 0)
    upper:close()
    top:close()
    check(pads(list, nil), kind.name .. "：隔兩層的視窗關掉，也不會把第一位正在用的清單還給第二位")
    press(0, "BButton")
    joy[2].focus = two

    open(button, 1)
    two:close()
    list:prerender()
    check(not list:getIsVisible() and pads(one, hud2), kind.name .. "：清單開著時視窗被關掉，還給第二位開窗前的畫面")

    -- 原版死亡畫面直接寫 focus，不走 setJoypadFocus（ISPostDeathUI.lua:236-243）
    two:setVisible(true)
    F.takeJoypad(two, 1)
    open(button, 1)
    local death = panel()
    joy[2].focus = death
    list:prerender()
    local kept = pads(one, death)
    two:close()
    list:prerender()
    check(kept and not list:getIsVisible() and pads(one, death), kind.name .. "：第二位死掉，手把留在死亡畫面，不被清單或視窗搶回")

    -- ---------- 第一位用鍵盤滑鼠、第二位用手把 ----------
    F.releaseJoypad(one)
    joy[1], joy[2].focus = nil, hud2
    two:setVisible(true)
    F.takeJoypad(two, 1)
    before = value()
    open(button, 1)
    local held = pads(nil, list)
    if held then press(1, "down", "AButton") end
    check(held and value() ~= before and pads(nil, two), kind.name .. "：第一位沒接手把時，第二位照樣打得開、選得到、回到視窗")
    F.releaseJoypad(two)
    joy[4] = { player = 3, focus = panel() }
    F.takeJoypad(two, 3)
    open(button, 3)
    held = getJoypadFocus(3) == list and pads(nil, hud2)
    press(3, "BButton")
    check(held and getJoypadFocus(3) == two and pads(nil, hud2), kind.name .. "：第四位打開，也是第四位自己的")
    F.releaseJoypad(two)
    joy[4] = nil
    one:close()
    two:close()
    if list:getIsVisible() then list:prerender() end

    -- ---------- 單人 ----------
    joy[1], joy[2] = { player = 0, focus = hud1 }, nil
    local solo, soloButton, soloValue = window(false)
    solo:addToUIManager()
    before = soloValue()
    open(soloButton, 0)
    held = getJoypadFocus(0) == list
    press(0, "down", "AButton")
    check(held and soloValue() ~= before and getJoypadFocus(0) == solo and F.focused() == soloButton,
        kind.name .. "：單人照舊打得開、選得到、回到視窗")
    before = soloValue()
    open(soloButton, 0)
    press(0, "BButton")
    local back = soloValue() == before and getJoypadFocus(0) == solo
    open(soloButton, 0)
    solo:close()
    list:prerender()
    check(back and not list:getIsVisible() and getJoypadFocus(0) == hud1, kind.name .. "：單人按 B 回到視窗；視窗被關掉就還給開窗前的畫面")
end

joy[1], joy[2] = nil, nil
return n
