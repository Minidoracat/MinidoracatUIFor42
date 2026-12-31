-- MinidoracatUI Widgets/DockSettings -- the toolbar settings window (API rev 27, opened by Widgets/Dock.lua).
--
-- Internal module: Dock.lua requires it and hands it a model (a table of functions). It is not on the
-- facade and knows nothing about the dock's records; contract in docs/ARCHITECTURE.md section 3.16.
--   the whole toolbar on/off: a UI.Checkbox; while off, how to get the toolbar back is written under it
--   handle picture, layout, idle opacity: one UI.Dropdown each (the label sits beside it, or above it when a
--            translation is wide)
--   entries: one UI.Checkbox per available entry inside a UI.ScrollPanel, the entry's icon to its left;
--            a change takes effect at once and the window stays open
--   Show all, Reset position: the two actions that used to need the mouse
-- Every control is a UI.Focus target, so keyboard and joypad reach all of it (the dock's hotkey session
-- opens the window from the handle). The window opens beside the dock on the screen-centre side.
--
-- model: count() / name(i) / isShown(i) / setShown(i, bool) / showAll() / drawIcon(el, i, x, y, size) /
--        revision() (changes when the rows or a tick changed) / layout() / setLayout(id) / opacity() /
--        setOpacity(id) / resetPosition() / rect() -> x, y, w, h, growLeft (the dock on screen) /
--        barShown() / setBarShown(bool) / backText() (how to get a toolbar that is off back) / handle() / setHandle(id)
-- Per-frame paths allocate no tables or closures. String literals are ASCII only; visible text is from Translate.

if not (MinidoracatUI and MinidoracatUI.v1) then
    pcall(require, "MinidoracatUI/V1")
end

local UI = MinidoracatUI and MinidoracatUI.v1
if not (UI and UI.API_MAJOR == 1 and UI.Skin and UI.Theme) or not ISPanel then
    return nil
end
if not UI.Window then pcall(require, "MinidoracatUI/Widgets/Window") end
if not UI.Button then pcall(require, "MinidoracatUI/Widgets/Controls") end
if not UI.Dropdown then pcall(require, "MinidoracatUI/Widgets/Dropdown") end
if not UI.ScrollPanel then pcall(require, "MinidoracatUI/Widgets/ScrollPanel") end
if not (UI.Window and UI.Button and UI.Checkbox and UI.Dropdown and UI.ScrollPanel and UI.Text and UI.Text.wrap
    and UI.Text.fit) then
    return nil -- the dock keeps its menu; only the window is missing
end

local Text = UI.Text
local Focus = UI.Focus

local MIN_W = 300
local PAD = 10
local GAP = 8
local ICON = 22
local SWITCH_GAP = 14 -- under the toolbar switch: room for its focus ring before the next text
local MAX_ROWS = 10 -- fewer when the window would be taller than the screen
local SIDE_GAP = 8
local TOGGLE_RESERVE = 44 -- Checkbox: switch 36 + label gap 8 (Controls.lua)

local Settings = {}
local win = nil

local function measure(font, text)
    return getTextManager():MeasureStringX(font, text)
end

local function onToggle(w, checked, box) w._model.setShown(box._index, checked) end
local function onBar(w, checked) w._model.setBarShown(checked) end
local function onHandle(w, id) w._model.setHandle(id) end
local function onLayout(w, id) w._model.setLayout(id) end
local function onOpacity(w, id) w._model.setOpacity(id) end
local function onShowAll(w) w._model.showAll() end
local function onReset(w) w._model.resetPosition() end

-- label beside the dropdown; above it when both do not fit one line. Returns the y of the next row.
local function placeRow(w, row, y)
    local dd = row.dd
    row.x = PAD
    if PAD + measure(w.font, row.text) + GAP + dd.width <= w.width - PAD then
        dd:setX(w.width - PAD - dd.width)
        dd:setY(y)
        row.y = y + math.floor((dd.height - w._fontH) / 2)
        return y + dd.height + GAP
    end
    row.y = y
    dd:setX(PAD)
    dd:setY(y + w._fontH + 2)
    return y + w._fontH + 2 + dd.height + GAP
end

local function setWidth(w, width)
    local innerW = width - PAD * 2
    w:setWidth(width)
    w.body:setWidth(width)
    w.scroll:setWidth(innerW)
    w.cbBar:setWidth(innerW)
    local fitted = Text.fit(w._barLabel, innerW - TOGGLE_RESERVE, w.font)
    w.cbBar:setLabel(fitted)
    w.cbBar:setTooltip(fitted ~= w._barLabel and w._barLabel or nil) -- the full label when it was cut
    w._hintLines = Text.wrap(w._hint, innerW, w.font)
end

-- everything from top to bottom; returns the height
local function layout(w, n)
    local fontH = w._fontH
    local y = w:contentTop() + PAD
    w.cbBar:setY(y)
    y = y + w._rowH + SWITCH_GAP
    w._barOn = w._model.barShown()
    w._backLines = w._barOn and {} or Text.wrap(w._model.backText(), w.width - PAD * 2, w.font)
    w._backY = y
    if not w._barOn then y = y + fontH * #w._backLines + PAD end
    for i = 1, #w._rows do y = placeRow(w, w._rows[i], y) end
    w._rowEntries.x, w._rowEntries.y = PAD, y
    y = y + fontH + 4
    -- the list gets what the rest of the window leaves of the screen (large fonts, many entries)
    local stacked = PAD + w.btnAll.width + GAP + w.btnReset.width > w.width - PAD
    local below = GAP + w.btnAll.height + (stacked and w.btnAll.height + 4 or 0) + GAP + fontH * #w._hintLines + PAD
    local fit = math.max(1, math.floor((w._screenH - y - below) / w._rowH))
    local listH = math.min(n, MAX_ROWS, fit) * w._rowH
    w.scroll:setX(PAD)
    w.scroll:setY(y)
    w.scroll:setHeight(listH)
    y = y + listH + GAP
    w.btnAll:setX(PAD)
    w.btnAll:setY(y)
    local resetX = PAD + w.btnAll.width + GAP
    if stacked then
        y = y + w.btnAll.height + 4 -- long translations: the second button drops to its own line
        resetX = PAD
    end
    w.btnReset:setX(resetX)
    w.btnReset:setY(y)
    y = y + w.btnReset.height + GAP
    w._hintY = y
    y = y + fontH * #w._hintLines + PAD
    w:setHeight(y)
    w.body:setHeight(y - w.body:getY())
    return y
end

-- wide enough for the switch label and every dropdown. When the list would have to be cut: wide enough for each
-- dropdown to sit beside its label (a few pixels buy several rows), then a shorter list, then no hint at the bottom
local function fitWindow(w, n)
    local core = getCore()
    local screenW = core:getScreenWidth()
    w._screenH = core:getScreenHeight()
    local least = math.max(MIN_W, PAD * 2 + TOGGLE_RESERVE + measure(w.font, w._barLabel))
    local full = least
    for i = 1, #w._rows do
        local row = w._rows[i]
        least = math.max(least, PAD * 2 + row.dd.width)
        full = math.max(full, PAD * 2 + measure(w.font, row.text) + GAP + row.dd.width)
    end
    setWidth(w, math.min(least, screenW))
    if layout(w, n) <= w._screenH and w.scroll.height == math.min(n, MAX_ROWS) * w._rowH then return end
    setWidth(w, math.min(full, screenW))
    if layout(w, n) <= w._screenH then return end
    w._hintLines = {}
    layout(w, n)
end

-- rows follow the model: one tick box per entry (boxes are reused, spare ones hidden)
local function rebuild(w)
    local m = w._model
    local n = m.count()
    local boxes = w._boxes
    local listH = w.scroll.height
    fitWindow(w, n)
    local boxW = w.scroll:contentWidth() - (ICON + GAP)
    local shownN = 0
    for i = 1, n do
        local box = boxes[i]
        if box == nil then
            box = UI.Checkbox.new({ x = ICON + GAP, y = 0, width = boxW, height = w._rowH, label = "",
                theme = w.theme, target = w, onChange = onToggle })
            box._index = i
            w.scroll:addChild(box)
            boxes[i] = box
        end
        local name = m.name(i)
        local fitted = Text.fit(name, boxW - TOGGLE_RESERVE, w.font)
        box:setWidth(boxW)
        box:setLabel(fitted)
        box:setTooltip(fitted ~= name and name or nil) -- the full name when it was cut
        local on = m.isShown(i)
        if on then shownN = shownN + 1 end
        box:setChecked(on, true)
        box:setY((i - 1) * w._rowH)
        box:setVisible(true)
    end
    for i = n + 1, #boxes do boxes[i]:setVisible(false) end
    w.icons._n = n
    w.icons:setHeight(n * w._rowH)
    w._rowEntries.text = getText("IGUI_MinidoracatUI_Dock_Entries", tostring(shownN), tostring(n))
    w.btnAll:setEnabled(shownN < n)
    w._rev = m.revision()
    if w.scroll.height < listH then -- the tick box with the focus may be outside the shorter list now
        local c = Focus and Focus.focused()
        if c and c._index and boxes[c._index] == c then w.scroll:scrollTo(c) end
    end
end

-- a change is laid out before the window draws its background: one frame, one size
local function prerenderWindow(w)
    local m = w._model
    if m.revision() ~= w._rev or m.barShown() ~= w._barOn or getCore():getScreenHeight() ~= w._screenH then
        rebuild(w)
    end
    UI.Window.prerender(w)
end

-- static text, and the values from the model (setters are no-ops for the same value)
local Body = ISPanel:derive("MinidoracatUIDockSettingsBody")

-- rows keep window coordinates; the body starts under the title bar
local function drawRow(self, row, c)
    self:drawText(row.text, row.x, row.y - self:getY(), c.r, c.g, c.b, c.a, self.win.font)
end

local function drawLines(self, lines, y, c)
    local w = self.win
    y = y - self:getY()
    for i = 1, #lines do
        self:drawText(lines[i], PAD, y + (i - 1) * w._fontH, c.r, c.g, c.b, c.a, w.font)
    end
end

function Body:prerender()
    local w = self.win
    local m = w._model
    w.cbBar:setChecked(w._barOn, true)
    w.ddHandle:setSelected(m.handle(), true)
    w.ddLayout:setSelected(m.layout(), true)
    w.ddOpacity:setSelected(m.opacity(), true)
    local c = w.theme.colors
    drawLines(self, w._backLines, w._backY, c.textMuted)
    for i = 1, #w._rows do drawRow(self, w._rows[i], c.text) end
    drawRow(self, w._rowEntries, c.textMuted)
    drawLines(self, w._hintLines, w._hintY, c.textMuted)
end

local IconColumn = ISPanel:derive("MinidoracatUIDockSettingsIcons")

function IconColumn:prerender()
    local w = self.win
    local off = math.floor((w._rowH - ICON) / 2)
    for i = 1, self._n do
        w._model.drawIcon(self, i, 0, (i - 1) * w._rowH + off, ICON)
    end
end

-- Esc while the focus ring is on the window: close when Esc is released, so the release never reaches
-- the game (pause menu); same pattern as the notification history window
local function onEscapeWindow(w)
    if Focus then Focus.close(w) else w:close() end
    return true
end

local function option(id, key)
    return { id = id, label = getText(key) }
end

local function create(model)
    local theme = UI.Theme.create()
    local w = UI.Window.new({ x = 0, y = 0, width = MIN_W, height = 200, theme = theme,
        title = getText("IGUI_MinidoracatUI_Dock_Settings") })
    w._model = model
    w._boxes = {}
    w._rowH = math.max(24, w._fontH + 6)
    w._rowEntries = { text = "", x = 0, y = 0 }
    w._barLabel = getText("IGUI_MinidoracatUI_Dock_ShowOption")
    w._hint = getText("IGUI_MinidoracatUI_Dock_SettingsHint")
    w._hintY = 0
    w.onEscape = onEscapeWindow
    w.prerender = prerenderWindow
    local body = ISPanel.new(Body, 0, w:contentTop(), MIN_W, 200) -- under the title bar: dragging stays the window's
    body.background = false
    body.win = w
    body:initialise()
    w:addChild(body) -- first child: everything else sits above it
    w.body = body
    w.cbBar = UI.Checkbox.new({ x = PAD, y = 0, width = MIN_W, height = w._rowH, checked = model.barShown(),
        theme = theme, target = w, onChange = onBar })
    w:addChild(w.cbBar)
    w.ddHandle = UI.Dropdown.new({ theme = theme, target = w, onChange = onHandle, selected = model.handle(),
        options = { option(1, "IGUI_MinidoracatUI_Dock_HandleServer"), option(2, "Sandbox_MinidoracatUI_DockHandle_option1"),
            option(3, "Sandbox_MinidoracatUI_DockHandle_option2"), option(4, "Sandbox_MinidoracatUI_DockHandle_option3") } })
    w:addChild(w.ddHandle)
    w.ddLayout = UI.Dropdown.new({ theme = theme, target = w, onChange = onLayout, selected = model.layout(),
        options = { option(1, "IGUI_MinidoracatUI_Dock_LayoutColumn"), option(2, "IGUI_MinidoracatUI_Dock_LayoutRow"),
            option(3, "IGUI_MinidoracatUI_Dock_LayoutGrid") } })
    w.ddOpacity = UI.Dropdown.new({ theme = theme, target = w, onChange = onOpacity, selected = model.opacity(),
        options = { option(1, "IGUI_MinidoracatUI_Dock_Opacity100"), option(2, "IGUI_MinidoracatUI_Dock_Opacity75"),
            option(3, "IGUI_MinidoracatUI_Dock_Opacity50"), option(4, "IGUI_MinidoracatUI_Dock_Opacity25") } })
    w:addChild(w.ddLayout)
    w:addChild(w.ddOpacity)
    w._rows = { { text = getText("IGUI_MinidoracatUI_Dock_SettingsHandle"), dd = w.ddHandle, x = 0, y = 0 },
        { text = getText("IGUI_MinidoracatUI_Dock_SettingsLayout"), dd = w.ddLayout, x = 0, y = 0 },
        { text = getText("IGUI_MinidoracatUI_Dock_Opacity"), dd = w.ddOpacity, x = 0, y = 0 } }
    w.scroll = UI.ScrollPanel.new({ width = MIN_W, height = w._rowH, theme = theme })
    w:addChild(w.scroll)
    local icons = ISPanel.new(IconColumn, 0, 0, ICON, w._rowH)
    icons.background = false
    icons.win, icons._n = w, 0
    icons:initialise()
    w.scroll:addChild(icons)
    w.icons = icons
    w.btnAll = UI.Button.new({ x = PAD, y = 0, title = getText("IGUI_MinidoracatUI_Dock_ShowAll"),
        theme = theme, target = w, onClick = onShowAll })
    w.btnReset = UI.Button.new({ x = PAD, y = 0, title = getText("IGUI_MinidoracatUI_Dock_ResetPosition"),
        theme = theme, target = w, onClick = onReset })
    w:addChild(w.btnAll)
    w:addChild(w.btnReset)
    rebuild(w)
    w:addToUIManager()
    return w
end

-- beside the dock on the screen-centre side, inside the screen
local function place(w)
    local core = getCore()
    local x, y, dw, _, growLeft = w._model.rect()
    if x == nil then return end
    local wx = growLeft and (x - w.width - SIDE_GAP) or (x + dw + SIDE_GAP)
    w:setX(math.max(0, math.min(wx, core:getScreenWidth() - w.width)))
    w:setY(math.max(0, math.min(y, core:getScreenHeight() - w.height)))
end

-- ring = true: the keyboard opened it, so the focus ring starts on the layout, or on the switch while it is off
function Settings.open(model, ring)
    if win == nil then
        win = create(model)
    else
        win._model = model
        rebuild(win)
        win:setVisible(true)
        win:bringToTop()
    end
    place(win)
    if ring and Focus then Focus.focusControl(model.barShown() and win.ddLayout or win.cbBar, true) end
end

function Settings.close()
    if win and win:getIsVisible() then win:close() end
end

function Settings.isOpen()
    return win ~= nil and win:getIsVisible()
end

-- tests only
function Settings._resetForTests()
    if win then win:removeFromUIManager() end
    win = nil
end
function Settings._windowForTests() return win end

return Settings
