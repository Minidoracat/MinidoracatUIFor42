-- MinidoracatUI Widgets/NavList — 分組側欄導覽（API rev 17，CAPABILITIES.navList）：UI.NavList。
-- 設定視窗左欄：群組標題（小字 textMuted）＋每列 16px 圖示＋名稱（放不下截字）＋選用的列尾控制項：
-- 開關（Skin.toggle）或 rev 30 的分段選擇（CAPABILITIES.navListChoice），一列只有一個。
--
--   UI.NavList.new{ x?, y?, width?=160, height?, theme?, font?, target?, groups, selected?, onSelect? }
--     -> 已 initialise() 的元素（consumer addChild；長清單放進 UI.ScrollPanel）。height 省略＝內容高，setGroups 時跟著變
--   groups = { { title = <已翻譯字串|nil>, items = { { id, label, icon = <Icons key|Texture|nil>,
--                switch = { get = fn() -> bool, set = fn(bool), enabled = fn() -> bool | nil } | nil,
--                choice = { options = { { id, label }, ... }, get = fn() -> id, set = fn(id),
--                           enabled = fn() -> bool | nil } | nil,       -- rev 30，2 個以上有效選項才算
--                lock = bool | nil,                                  -- rev 31，true＝列尾畫鎖頭
--                enabled = fn() -> bool | nil }, ... } }, ... }
--   同時給 switch 與 choice：choice 生效（rev 29 以下的框架只認 switch，consumer 兩個都給就能自動退回開關）。
--   rev 31（CAPABILITIES.navListLock）：lock = true 時列尾在開關的位置畫鎖頭圖示，不畫開關或分段、不切換（switch／
--   choice 都忽略，列尾沒有焦點停點）；選取、hover、點列照常。舊框架不認 lock：consumer 同時給停用的 switch 就退回停用開關。
--   方法：setGroups(groups)、setSelected(id, silent)、getSelected()、getContentHeight()、refresh()
--   回呼：onSelect(target, id, nav)——選取實際改變時（點列、Enter／Space／手把 A、非 silent 的 setSelected）
--
-- 狀態快取：switch.get／choice.get／*.enabled／enabled 只在 setGroups、refresh() 之後的下一幀、以及本元件自己
--   改值後讀（pcall；出錯或不是布林時 switch.get 當 false、enabled 當 true；choice.get 對不到選項＝沒有選中段）。
--   外部改了狀態就呼叫 refresh()。
-- 點開關：enabled 時 set(not get())；點分段：set(那一段的 id)（已選中不呼叫）；都不改選取。點列其他位置：選取
--   （停用列不動）。按下與放開在同一列同一格才算。
-- 分段版面：各段寬＝字寬＋16、靠右；名稱可用寬不到 4 個字高時改精簡模式（一個框畫 "<" 目前選項 ">"，
--   點左半＝上一個、右半＝下一個，循環）。
-- 焦點（Focus 選用，本檔不 require）：整個元件是一個 `_focusKind="button"` 目標，內部游標停在列或列尾控制項的
--   某一格（開關 1 格、分段每段 1 格、精簡模式 "<" ">" 2 格）。
--   上／下：換到上一個／下一個可用列（到邊回 false：手把移到上一個／下一個目標），新列有可用控制項就留在控制項上；
--   Home／End：第一／最後一個可用列；右：從列進到控制項第 1 格、在控制項上往右一格（最後一格回 false：手把移到
--   下一個目標）；左：往左一格，第 1 格再左回到列（在列上回 false）。左右只移游標、不改值。
--   Enter／小鍵盤 Enter／Space／手把 A：列＝選取、開關＝切換、段＝選那一段、"<" ">"＝上一個／下一個。
--   focusRect() 回目前停點（焦點框只框它，ScrollPanel:scrollTo 也只捲到它），focusLabel() 只在名稱被截字時回
--   全名（精簡模式停在控制項上、目前選項被截字時回選項全名）；說明位置 `_focusCaptionSide="right"`。
--   游標移動時請所有捲動容器祖先 scrollTo 自己（＝游標列）。
-- rev 28（CAPABILITIES.navListTip）：滑鼠停在名稱被截字的列上（不在開關上）時，在列下方用原版提示框顯示全名
--   （去掉頭尾空白）；標題列、沒被截的列、列尾控制項上不顯示（精簡模式的目前選項被截字時改顯示選項全名）。
-- prerender 零 table／closure 配置（截字只在寬度變時重算、回呼 pcall 傳參），只畫和可視區相交的列（visibleSpan；
--   長清單放在 ScrollPanel 裡時每幀成本跟看得到的列數走，不跟總列數走）。字串字面值只含 ASCII；本檔沒有自己的顯示文字。

if not (MinidoracatUI and MinidoracatUI.v1) then
    pcall(require, "MinidoracatUI/V1")
end

local UI = MinidoracatUI and MinidoracatUI.v1
if not (UI and UI.API_MAJOR == 1 and UI.Skin and UI.Theme and UI.Icons and UI.Text) or not ISPanel then
    return -- 核心或原生基底缺席：不掛能力（consumer 以 CAPABILITIES.navList 探測）
end

local Skin = UI.Skin
local Icons = UI.Icons

local PAD = 8             -- 左右內距
local ICON = 16
local ICON_GAP = 6
local SWITCH_W = 32       -- Skin.toggle 的寬（高固定 20）
local SWITCH_GAP = 6      -- 名稱與開關之間
local SWITCH_SLOP = 4     -- 開關左側多算幾 px 的點擊範圍
local CHOICE_PAD = 8      -- 分段每段左右內距（段寬＝字寬＋2×）
local CHOICE_INSET = 2    -- 分段框離列上下緣、選中底離框
local LABEL_MIN_EMS = 4   -- 名稱可用寬不到這麼多個字高就改精簡模式
local MARK_W = 2          -- 選中列左側的 accent 記號（選中不只靠顏色）
local GROUP_GAP = 6       -- 沒有標題的群組之間
local HEADER_TOP = 12     -- 群組標題上方留白（第一個群組只留 HEADER_FIRST）
local HEADER_FIRST = 6
local DISABLED_ALPHA = 0.45

local NavList = ISPanel:derive("MinidoracatUINavList")

local function chromeAlpha(theme)
    local a = theme.alpha
    return type(a) == "number" and a or 1
end

local function disabledColor(colors)
    return colors.textDisabled or colors.textFaint
end

-- rev 28：被截字的列的全名提示。同 Controls.lua 的 itemTip（Tabs 逐項提示）：借原版 ISButton:updateTooltip，
-- nav.tooltip 只在呼叫期間設——留著的話 Focus 的 captionOf 會把滑鼠下那列的全名當成游標列的說明（Focus.lua）。
-- 提示框放在列下方，放不下改放上方，左右夾在螢幕內（ISToolTip 自己不夾，ISToolTip.lua:67-79）。text＝nil 時收掉。
local wrapOK, TextWrap = pcall(require, "MinidoracatUI/TextWrap")
TextWrap = wrapOK and type(TextWrap) == "table" and TextWrap.fixTooltip and TextWrap or nil
local TIP_GAP = 8 -- 同原版 ISButton:updateTooltip 的 +8

local function rowTip(nav, text, y0, y1)
    if not (text or nav.tooltipUI) or not (ISButton and ISButton.updateTooltip) then
        return
    end
    nav.tooltip = text
    ISButton.updateTooltip(nav)
    if TextWrap then TextWrap.fixTooltip(nav) end
    nav.tooltip = nil
    local tip = nav.tooltipUI
    if text and tip and tip.height == 0 and tip.doLayout then
        tip:doLayout() -- 剛建的 ISToolTip 寬高是 0，要到它自己的 prerender 才排版；先排好，第一幀就夾得對
    end
    if text and tip and tip:getIsVisible() then
        local ay = nav:getAbsoluteY()
        local y = ay + y1 + TIP_GAP
        if y + tip.height > getCore():getScreenHeight() then
            y = math.max(0, ay + y0 - TIP_GAP - tip.height)
        end
        tip:setDesiredPosition(math.max(0, math.min(getMouseX(), getCore():getScreenWidth() - tip.width)), y)
    end
end

-- consumer 回呼：pcall 傳參（不建 closure）；出錯或不是布林回 fallback
local function ask(fn, fallback)
    if type(fn) ~= "function" then
        return fallback
    end
    local ok, v = pcall(fn)
    if not ok or type(v) ~= "boolean" then
        return fallback
    end
    return v
end

-- choice.get 的回值用 == 對到第幾個選項；出錯或對不到回 nil
local function pick(c)
    local ok, v = pcall(c.get)
    if ok then
        for k = 1, c.n do
            if c[k].id == v then
                return k
            end
        end
    end
    return nil
end

-- swEn＝列尾控制項（開關或分段）可用；stepCursor 與「右進入控制項」都看它
local function readRow(row)
    row.en = ask(row.enabledFn, true)
    local c = row.choice
    if c then
        row.sel = pick(c)
        row.swEn = row.en and ask(c.enabled, true)
    elseif row.switch then
        row.on = ask(row.switch.get, false)
        row.swEn = row.en and ask(row.switch.enabled, true)
    end
end

local function readAll(nav)
    nav._dirty = false
    local rows = nav._rows
    for i = 1, #rows do
        if not rows[i].header then
            readRow(rows[i])
        end
    end
end

local function indexOf(nav, id)
    local rows = nav._rows
    for i = 1, #rows do
        if not rows[i].header and rows[i].id == id then
            return i
        end
    end
    return nil
end

-- 第一個下緣超過 y 的列（列的 y 遞增、列與列不重疊，下緣也遞增）；沒有回 #rows + 1
local function firstEndingBelow(rows, y)
    local lo, hi = 1, #rows + 1
    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        local row = rows[mid]
        if row.y + row.h > y then
            hi = mid
        else
            lo = mid + 1
        end
    end
    return lo
end

-- 元素座標 y 落在哪一列（只回項目列；群組之間的空隙與標題列回 nil）
local function rowAt(nav, y)
    local i = firstEndingBelow(nav._rows, y)
    local row = nav._rows[i]
    if row and not row.header and y >= row.y then
        return i
    end
    return nil
end

-- 這一幀畫得到的範圍（元素座標 top～bottom）：自己的高，再和每個 UI.ScrollPanel 祖先的可視區取交集。
-- ScrollPanel 用 stencil 裁成自己的框（不含自身捲動），巢狀 stencil 是交集（UIElement.setStencilRect 只在
-- stencil 等於目前層的像素上加一層）；其他祖先不裁，照畫。子元件的 getAbsoluteY 已含父層捲動（UIElement.java:940-948）
local function visibleSpan(nav)
    local top, bottom = 0, nav.height
    local p = nav.parent
    local ay = nil
    for _ = 1, 32 do
        if type(p) ~= "table" then
            break
        end
        if p._scrollPanel then
            ay = ay or nav:getAbsoluteY()
            local py = p:getAbsoluteY() - ay
            if py > top then
                top = py
            end
            if py + p.height < bottom then
                bottom = py + p.height
            end
        end
        p = p.parent
    end
    return top, bottom
end

local function switchX(nav)
    return nav.width - PAD - SWITCH_W
end

-- 名稱可用寬：圖示欄之後到列尾控制項（或右內距）之前
local function labelX()
    return PAD + ICON + ICON_GAP
end

-- 截字與分段版面只在寬度變時重算（可配置字串）；分段的 x／w／compact 也在這裡定
local function refit(nav, row)
    local w = nav.width
    if row.fitW == w then
        return
    end
    row.fitW = w
    if row.header then
        row.fit = UI.Text.fit(row.title, w - PAD * 2, UIFont.Small)
        return
    end
    local ctl = (row.switch or row.lock) and SWITCH_W + SWITCH_GAP or 0
    local c = row.choice
    if c then
        local room = w - labelX() - PAD - SWITCH_GAP
        local fh = nav._fontH
        local minLabel = LABEL_MIN_EMS * fh
        c.compact = room - c.fullW < minLabel -- 只看選項寬：同一組選項的列外觀一致
        if c.compact then
            c.w = math.max(0, math.min(c.maxW + 2 * fh, math.max(room - minLabel, math.floor(room / 2))))
            local inner = c.w - 2 * fh
            for k = 1, c.n do
                local o = c[k]
                o.fit = UI.Text.fit(o.label, inner, nav.font)
                o.fitW = getTextManager():MeasureStringX(nav.font, o.fit)
                o.cut = o.fit ~= o.label
            end
        else
            c.w = c.fullW
        end
        c.x = w - PAD - c.w
        ctl = c.w + SWITCH_GAP
    end
    row.fit = UI.Text.fit(row.label, w - labelX() - PAD - ctl, nav.font)
    row.cut = row.fit ~= row.label
end

-- 列尾控制項有幾格：開關 1、分段 n、精簡模式 2（"<" ">"）、沒有 0
local function cellCount(nav, row)
    local c = row.choice
    if c then
        refit(nav, row)
        return c.compact and 2 or c.n
    end
    return row.switch and 1 or 0
end

-- 元素座標 x 落在第幾格（0＝名稱區）。控制項左側多算 SWITCH_SLOP，右內距歸最後一格
local function hit(nav, row, x)
    local c = row.choice
    if c then
        refit(nav, row)
        if x < c.x - SWITCH_SLOP then
            return 0
        end
        if c.compact then
            return x < c.x + c.w / 2 and 1 or 2
        end
        for k = 1, c.n - 1 do
            if x < c.x + c[k].x + c[k].w then
                return k
            end
        end
        return c.n
    end
    return (row.switch ~= nil and x >= switchX(nav) - SWITCH_SLOP) and 1 or 0
end

-- 游標停在控制項的第幾格：_seg 夾進目前格數、不寫回（經過格數少的列再回來，游標回原格）
local function curCell(nav, row)
    local n = cellCount(nav, row)
    local s = nav._seg or 1
    if s > n then
        s = n
    end
    return s < 1 and 1 or s
end

-- 捲動容器祖先都捲到游標列（ScrollPanel:scrollTo 依 focusRect 只捲那一列）
local function reveal(nav)
    local p = nav.parent
    for _ = 1, 32 do
        if type(p) ~= "table" then
            return
        end
        if p._scrollPanel and p.scrollTo then
            p:scrollTo(nav)
        end
        p = p.parent
    end
end

-- 游標往 delta 方向找下一個可用列；找不到回 false（游標不動）
local function stepCursor(nav, delta)
    local rows = nav._rows
    local i = nav._cursor or (delta > 0 and 0 or #rows + 1)
    while true do
        i = i + delta
        local row = rows[i]
        if row == nil then
            return false
        end
        if not row.header and row.en then
            nav._cursor = i
            if nav._onSwitch and not row.swEn then
                nav._onSwitch = false -- 新列沒有可用開關：停在列上；有就留在開關（連續切多個圖層）
            end
            reveal(nav)
            return true
        end
    end
end

local function jump(nav, delta)
    local keep = nav._cursor
    nav._cursor = nil
    if not stepCursor(nav, delta) then
        nav._cursor = keep
    end
    return true
end

-- 按列尾控制項的第 k 格：開關切換、分段選第 k 段（已選中不呼叫）、精簡模式 1／2＝上一個／下一個（循環）。
-- 之後讀回實際狀態（set 可能被 consumer 拒絕）。回 true＝這列有可用控制項
local function pressCell(nav, i, k)
    local row = nav._rows[i]
    if not (row and row.swEn) then
        return false
    end
    local c = row.choice
    if c then
        refit(nav, row)
        local to = k
        if c.compact then
            local cur = row.sel
            if k == 1 then
                to = cur and cur - 1 or c.n
            else
                to = cur and cur + 1 or 1
            end
            if to < 1 then -- 不用 %：Kahlua 的 % 對負數回負值（pz-family-docs pitfalls）
                to = c.n
            elseif to > c.n then
                to = 1
            end
        end
        if c[to] and to ~= row.sel then
            pcall(c.set, c[to].id)
            readRow(row)
        end
        return true
    end
    if not row.switch then
        return false
    end
    pcall(row.switch.set, not row.on)
    readRow(row)
    return true
end

-- 照原圖比例縮進方框、置中（裁過透明邊的物品圖示不拉成正方形；同 Controls.lua drawTextureIcon）
local function drawTextureIcon(el, texture, x, y, size, a)
    el:drawTextureScaledAspect(texture, x, y, size, size, a, 1, 1, 1)
end

local function drawCentered(el, text, textW, x, w, y, color, font)
    el:drawText(text, x + math.floor((w - textW) / 2), y, color.r, color.g, color.b, color.a or 1, font)
end

-- 分段選擇：well 底＋border；選中段＝selected 底＋2px accent 底線＋text 色（同 Tabs，不只靠顏色），其餘 textMuted；
-- 滑鼠停在可用的非選中段＝hover 底＋text。精簡模式只畫 "<" 目前選項 ">"。停用：chrome 淡化、文字 textDisabled
local function drawChoice(nav, row, c, over, colors, ca, shape)
    if c.w <= 0 then
        return
    end
    local en = row.swEn
    local a = (en and 1 or DISABLED_ALPHA) * ca
    local x, y, w, h = c.x, row.y + CHOICE_INSET, c.w, row.h - CHOICE_INSET * 2
    Skin.fill(nav, x, y, w, h, colors.well, shape, a)
    Skin.border(nav, x, y, w, h, colors.border, shape, a)
    local font, fh = nav.font, nav._fontH
    local ty = row.y + math.floor((row.h - fh) / 2)
    local off = not en and disabledColor(colors) or nil
    if c.compact then
        local aw = math.min(fh, w)
        drawCentered(nav, "<", nav._ltW, x, aw, ty, off or (over == 1 and colors.text or colors.textMuted), font)
        drawCentered(nav, ">", nav._gtW, x + w - aw, aw, ty, off or (over == 2 and colors.text or colors.textMuted), font)
        local o = c[row.sel or 0]
        if o then
            drawCentered(nav, o.fit, o.fitW, x + aw, w - 2 * aw, ty, off or colors.text, font)
        end
        return
    end
    local inner = CHOICE_INSET * 2
    for k = 1, c.n do
        local o = c[k]
        local sx = x + o.x
        local tc = colors.textMuted
        if k == row.sel then
            Skin.fill(nav, sx + CHOICE_INSET, y + CHOICE_INSET, o.w - inner, h - inner, colors.selected, shape, a)
            local accent = colors.accent
            nav:drawRect(sx + 6, y + h - CHOICE_INSET - 2, o.w - 12, 2, (accent.a or 1) * a, accent.r, accent.g, accent.b)
            tc = colors.text
        elseif en and k == over then
            Skin.fill(nav, sx + CHOICE_INSET, y + CHOICE_INSET, o.w - inner, h - inner, colors.hover, shape, a)
            tc = colors.text
        end
        drawCentered(nav, o.label, o.tw, sx, o.w, ty, off or tc, font)
    end
end

function NavList:prerender()
    if self.isCollapsed then
        return
    end
    if self._dirty then
        readAll(self)
    end
    local w = self.width
    local colors = self.theme.colors
    local ca = chromeAlpha(self.theme)
    local shape = Skin.shapeOf(self.theme, "control")
    local hovered = self:isMouseOver() and rowAt(self, self:getMouseY()) or nil
    local overCell = hovered and hit(self, self._rows[hovered], self:getMouseX()) or 0
    local font, fontH, smallH = self.font, self._fontH, self._smallH
    local tx = labelX()
    local sx = switchX(self)
    local rows = self._rows
    local top, bottom = visibleSpan(self)
    -- 只處理和可視區相交的列：看不見的列不截字（refit 在捲進來那一幀才做，focusLabel／hit 等讀截字的地方自己先
    -- refit）。滑鼠下的列一定在範圍內（isMouseOver 要點落在每一層祖先的框裡，UIElement.java isPointOver），下面的提示可以直接讀 cut
    for i = firstEndingBelow(rows, top), #rows do
        local row = rows[i]
        if row.y >= bottom then
            break
        end
        refit(self, row)
        local y, h = row.y, row.h
        if row.header then
            local c = colors.textMuted
            self:drawText(row.fit, PAD, y + h - smallH - 2, c.r, c.g, c.b, c.a or 1, UIFont.Small)
        else
            local en = row.en
            local color = colors.text
            if row.id == self.selected then
                Skin.fill(self, 0, y, w, h, colors.selected, shape, ca)
                local accent = colors.accent
                self:drawRect(0, y + 3, MARK_W, h - 6, (accent.a or 1) * ca, accent.r, accent.g, accent.b)
                color = accent
            elseif i == hovered and en then
                Skin.fill(self, 0, y, w, h, colors.hover, shape, ca)
            end
            if not en then
                color = disabledColor(colors)
            end
            local icon = row.icon
            local iy = y + math.floor((h - ICON) / 2)
            if type(icon) == "string" then
                Icons.draw(self, icon, PAD, iy, ICON, color, color.a or 1) -- 缺圖回 false：只少圖示
            elseif icon ~= nil then
                pcall(drawTextureIcon, self, icon, PAD, iy, ICON, en and 1 or DISABLED_ALPHA)
            end
            self:drawText(row.fit, tx, y + math.floor((h - fontH) / 2), color.r, color.g, color.b, color.a or 1, font)
            if row.lock then
                local lc = en and colors.textMuted or disabledColor(colors)
                Icons.draw(self, "lock", sx + math.floor((SWITCH_W - ICON) / 2), iy, ICON, lc, lc.a or 1) -- 缺圖：只少鎖頭
            elseif row.choice then
                drawChoice(self, row, row.choice, i == hovered and overCell or 0, colors, ca, shape)
            elseif row.switch then
                local a = (row.swEn and 1 or DISABLED_ALPHA) * ca
                if not Skin.toggle(self, sx, y, SWITCH_W, h, row.on, self._toggleColors, a) then
                    -- 開關畫不出來（列太矮或繪製出錯）：方框＋勾選時實心
                    local by = y + math.floor((h - 10) / 2)
                    local b = colors.border
                    self:drawRectBorder(sx + SWITCH_W - 10, by, 10, 10, (b.a or 1) * a, b.r, b.g, b.b)
                    if row.on then
                        local on = colors.accent
                        self:drawRect(sx + SWITCH_W - 8, by + 2, 6, 6, (on.a or 1) * a, on.r, on.g, on.b)
                    end
                end
            end
        end
    end
    -- 名稱區：列被截字時顯示全名；精簡模式控制項上：目前選項被截字時顯示選項全名；其餘不顯示
    local tipRow = hovered and rows[hovered]
    local text = nil
    if tipRow then
        if overCell == 0 then
            text = tipRow.cut and tipRow.tip or nil
        else
            local c = tipRow.choice
            local o = c and c.compact and c[tipRow.sel or 0]
            text = o and o.cut and o.label or nil
        end
    end
    if text then
        rowTip(self, text, tipRow.y, tipRow.y + tipRow.h)
    else
        rowTip(self, nil)
    end
end

function NavList:onMouseDown(x, y)
    local i = rowAt(self, y)
    self._down = i
    self._downCell = i ~= nil and hit(self, self._rows[i], x) or 0
    return true
end

function NavList:onMouseUp(x, y)
    local i = self._down
    self._down = nil
    if i ~= nil and rowAt(self, y) == i and hit(self, self._rows[i], x) == self._downCell then
        local row = self._rows[i]
        local k = self._downCell
        if k > 0 then
            -- set 裡 setGroups 換掉了列：保留 setGroups 定的游標，不用舊索引蓋掉
            if pressCell(self, i, k) and self._rows[i] == row then
                self._cursor, self._onSwitch, self._seg = i, true, k
            end
        elseif row.en then
            self:setSelected(row.id)
            self._cursor, self._onSwitch = i, false
        end
    end
    return true
end

function NavList:onMouseUpOutside(x, y)
    self._down = nil
end

-- rev 30：正規化 consumer 的 choice（cold path）。table、get 是函式、有效選項（table 且 id 非 nil、id 不重複）
-- 至少 2 個才算，否則回 nil。複製成內部陣列 { get, set, enabled, n, fullW, maxW, [k] = { id, label, tw, w, x } }，
-- 不留 consumer 的表；x／w／compact 與精簡模式的截字在 refit 依寬度算
local function parseChoice(src, font)
    if type(src) ~= "table" or type(src.get) ~= "function" or type(src.options) ~= "table" then
        return nil
    end
    local tm = getTextManager()
    local c = { get = src.get, set = src.set, enabled = src.enabled, n = 0, fullW = 0, maxW = 0, x = 0, w = 0, compact = false }
    local options = src.options
    for k = 1, #options do
        local o = options[k]
        local fresh = type(o) == "table" and o.id ~= nil
        for j = 1, fresh and c.n or 0 do
            if c[j].id == o.id then
                fresh = false
            end
        end
        if fresh then
            local label = type(o.label) == "string" and o.label or tostring(o.id)
            local tw = tm:MeasureStringX(font, label)
            local w = tw + CHOICE_PAD * 2
            c.n = c.n + 1
            c[c.n] = { id = o.id, label = label, tw = tw, w = w, x = c.fullW, fit = label, fitW = tw, cut = false }
            c.fullW = c.fullW + w
            if tw > c.maxW then
                c.maxW = tw
            end
        end
    end
    return c.n >= 2 and c or nil
end

-- 重建列（cold path，可配置）。目前選取仍在就保留，否則靜默清成 nil；游標回到選取列或第一個可用列。
function NavList:setGroups(groups)
    local rows, y, first = {}, 0, true
    local rowH, smallH = self._rowH, self._smallH
    if type(groups) == "table" then
        for g = 1, #groups do
            local group = groups[g]
            if type(group) == "table" then
                local title = group.title
                if type(title) == "string" and title ~= "" then
                    local h = smallH + (first and HEADER_FIRST or HEADER_TOP)
                    rows[#rows + 1] = { header = true, title = title, y = y, h = h }
                    y = y + h
                elseif not first then
                    y = y + GROUP_GAP
                end
                first = false
                local items = group.items
                if type(items) == "table" then
                    for k = 1, #items do
                        local it = items[k]
                        if type(it) == "table" and it.id ~= nil then
                            local sw = it.switch
                            if type(sw) ~= "table" or type(sw.get) ~= "function" then
                                sw = nil
                            end
                            local lock = it.lock == true
                            local ch = not lock and parseChoice(it.choice, self.font) or nil
                            if ch or lock then
                                sw = nil
                            end
                            local label = type(it.label) == "string" and it.label or tostring(it.id)
                            rows[#rows + 1] = { id = it.id, label = label, tip = string.match(label, "^%s*(.-)%s*$"),
                                icon = it.icon, switch = sw, choice = ch, lock = lock, enabledFn = it.enabled, y = y, h = rowH }
                            y = y + rowH
                        end
                    end
                end
            end
        end
    end
    self._rows = rows
    self._contentH = y
    self._down = nil
    readAll(self)
    if self.selected ~= nil and not indexOf(self, self.selected) then
        self.selected = nil
    end
    self._onSwitch, self._seg = false, nil
    -- 游標回到選取列或第一個可用列（不捲動：重建內容時不搶容器的捲動位置）
    local cursor = self.selected ~= nil and indexOf(self, self.selected) or nil
    for i = 1, #rows do
        if cursor ~= nil then
            break
        end
        if not rows[i].header and rows[i].en then
            cursor = i
        end
    end
    self._cursor = cursor
    if self._autoHeight then
        self:setHeight(y)
    end
end

-- 未知 id 忽略；nil＝清空選取（靜默）；相同值 no-op；silent 不回呼；不受停用限制。游標跟到選取列
function NavList:setSelected(id, silent)
    if id == self.selected then
        return
    end
    local i = nil
    if id ~= nil then
        i = indexOf(self, id)
        if i == nil then
            return
        end
    end
    self.selected = id
    if i ~= nil then
        self._cursor, self._onSwitch = i, false
    end
    if id ~= nil and not silent and self.onSelect then
        self.onSelect(self.target, id, self)
    end
end

function NavList:getSelected()
    return self.selected
end

function NavList:getContentHeight()
    return self._contentH
end

-- 下一幀重讀所有 switch.get／choice.get／*.enabled／enabled
function NavList:refresh()
    self._dirty = true
end

-- ---------- 焦點（Focus 引擎呼叫） ----------

function NavList:onFocusKey(key)
    local K = Keyboard
    if key == K.KEY_UP then
        return stepCursor(self, -1)
    elseif key == K.KEY_DOWN then
        return stepCursor(self, 1)
    elseif key == K.KEY_HOME then
        return jump(self, 1)
    elseif key == K.KEY_END then
        return jump(self, -1)
    elseif key == K.KEY_RIGHT then
        local row = self._rows[self._cursor or 0]
        if not (row and row.swEn) then
            return false
        end
        if not self._onSwitch then
            self._onSwitch, self._seg = true, 1
            return true
        end
        local s = curCell(self, row)
        if s < cellCount(self, row) then
            self._seg = s + 1
            return true
        end
        return false -- 最後一格（開關只有 1 格）：手把移到下一個目標
    elseif key == K.KEY_LEFT then
        if self._onSwitch then
            local row = self._rows[self._cursor or 0]
            local s = row and curCell(self, row) or 1
            if s > 1 then
                self._seg = s - 1
            else
                self._onSwitch = false
            end
            return true
        end
        return false
    elseif key == K.KEY_RETURN or key == K.KEY_NUMPADENTER or key == K.KEY_SPACE then
        local i = self._cursor
        local row = self._rows[i or 0]
        if row ~= nil then
            if self._onSwitch then
                if cellCount(self, row) > 0 then
                    pressCell(self, i, curCell(self, row))
                end
            elseif row.en then
                self:setSelected(row.id)
            end
        end
        return true
    end
    return false
end

-- 焦點框只框目前停點：列（整列寬）、開關、分段的一段或精簡模式的 "<" ">"；沒有可用列時回 nil（框住整個元件）
function NavList:focusRect()
    local row = self._rows[self._cursor or 0]
    if row == nil then
        return nil
    end
    if self._onSwitch then
        local c = row.choice
        if c then
            local s = curCell(self, row)
            local y, h = row.y + CHOICE_INSET, row.h - CHOICE_INSET * 2
            if c.compact then
                local aw = math.min(self._fontH, c.w)
                return s == 1 and c.x or c.x + c.w - aw, y, aw, h
            end
            return c.x + c[s].x, y, c[s].w, h
        elseif row.switch then
            return switchX(self), row.y + math.floor((row.h - 20) / 2), SWITCH_W, 20
        end
    end
    return 0, row.y, self.width, row.h
end

-- 名稱被截字時，焦點說明給全名；其餘不畫說明（名稱已在列上）。截字以寬度快取，還沒畫過也算得出來。
-- 精簡模式停在控制項上、目前選項被截字時改給選項全名
function NavList:focusLabel()
    local row = self._rows[self._cursor or 0]
    if row == nil then
        return nil
    end
    refit(self, row)
    local c = row.choice
    if self._onSwitch and c and c.compact then
        local o = c[row.sel or 0]
        if o and o.cut then
            return o.label
        end
    end
    return row.cut and row.tip or nil -- rev 28：去頭尾空白（consumer 用前置空白當縮排），同滑鼠提示的全名
end

function NavList.new(opts)
    opts = opts or {}
    local font = opts.font or (opts.theme and opts.theme.font) or UIFont.Small
    local tm = getTextManager()
    local fontH = tm:getFontHeight(font)
    local o = ISPanel.new(NavList, opts.x or 0, opts.y or 0, opts.width or 160, opts.height or 0)
    o.background = false
    o.theme = opts.theme or UI.Theme.create()
    o.font = font
    o.target = opts.target
    o.onSelect = opts.onSelect
    o.selected = opts.selected
    o._fontH = fontH
    o._smallH = tm:getFontHeight(UIFont.Small)
    o._ltW = tm:MeasureStringX(font, "<") -- 精簡模式的箭頭字寬（prerender 不量測）
    o._gtW = tm:MeasureStringX(font, ">")
    o._rowH = math.max(24, fontH + 8) -- 放得下 16px 圖示與 20px 高的開關
    o._autoHeight = opts.height == nil
    o._focusKind = "button"
    o._focusCaptionSide = "right"
    local colors = o.theme.colors
    -- 建構時一次組好（prerender 不配置）；knob 省略＝Skin 預設白
    o._toggleColors = { off = colors.well, on = colors.accent, border = colors.border }
    o:setGroups(opts.groups)
    o:initialise()
    return o
end

UI.NavList = NavList
UI.CAPABILITIES.navList = true
UI.CAPABILITIES.navListTip = ISButton ~= nil and ISButton.updateTooltip ~= nil
UI.CAPABILITIES.navListChoice = true -- rev 30：列尾分段選擇（與 navList 同檔）
UI.CAPABILITIES.navListLock = true -- rev 31：列尾鎖頭（items[i].lock）

return NavList
