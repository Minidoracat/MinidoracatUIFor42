-- MinidoracatUI Widgets/Dock -- shared collapsible family toolbar (API rev 13, CAPABILITIES.dock).
--
-- Contract (binding for the framework and every consumer): docs/ARCHITECTURE.md section 3.16.
-- Consumers register entries with UI.Dock.register(spec); one dock panel for player 0 shows every
-- available entry in (order, id) order. 0 entries: hidden. 1 entry: that button alone, no handle.
-- 2+ entries: a handle (click = collapse/expand) and 40x40 buttons laid out as a column, a row or a
-- near-square grid (rev 21; the player picks it in Options -> MODS or from the handle's right-click menu).
-- The handle picture (the mascot, Spiffo or an arrow) is the server's pick (sandbox MinidoracatUI.DockHandle)
-- until the player picks their own (ModOptions "dockHandle").
-- Entries grow toward the screen centre: the handle stays at the end nearest the screen edge, and changing
-- layout, collapsing or entries coming and going never moves it (see "layout" below).
-- rev 27: the player can make the idle dock translucent (ModOptions "dockOpacity"; full again under the
-- cursor, while dragging, with the menu open or in a focus session; badges, dots and the warn frame never
-- fade) and hide entries (UI private storage MinidoracatUI/Dock.ini). While the player hides an entry the handle
-- stays, even over 0 or 1 visible entries, so the settings stay reachable. Widgets/DockSettings.lua is the
-- window for both (optional: without it the handle menu still has layout and opacity).
-- The player can also turn the whole dock off (ModOptions "dockShown"; also in the settings window and the
-- handle menu). Entries stay docked. The hotkey or the joypad menu then opens it for one focus session, which
-- Esc / B, the hotkey again or activating an entry ends; badges and warnings never bring it up on their own.
--
-- Proven pieces reused from Widgets/FloatButton.lua (same constants and semantics):
--   * setCapture drag with an absolute-mouse 4px threshold; pressing the handle or any entry
--     moves the whole dock, release under the threshold = click, release after a drag = save
--   * right-click down/up pairing with an 800ms expiry; no right-click while left-dragging
--   * one ISToolTip, rebuilt at most every 500ms, hidden while pressing
--   * per-frame clamp to the screen; hides itself without player 0 (main menu)
--   * alwaysOnTop = false through the native setter after addToUIManager (ARCHITECTURE 3.4)
-- Position and collapsed state persist through ISLayoutManager key "MinidoracatUIDock": the funcs
-- table is RegisterWindow's 2nd argument, called as funcs.RestoreLayout(target, name, layout)
-- (ISLayoutManager.lua:6-13,99-113); OnPostSave writes layout.ini (:191-229). The layout is a ModOptions
-- combobox (one value for every save and resolution), written right away when picked from the menu.
-- Default position: left of the vanilla moodle column (MoodlesUI.getTextureSizeForOption,
-- MoodlesUI.java:72-86; column x = screenW - (10 + size), UIManager.java:417).
--
-- Visibility: poll (OnTick, every POLL_MS) shows the dock again after a hide of its own (no entries,
-- no player 0). A hide by vanilla -- Toggle UI, the Esc menu or any ISUIHandler.setVisibleAllUI(false),
-- which lists what it hid and shows it again -- stays until vanilla restores it; meanwhile poll only ends a
-- focus session. Any other hide (a mod calling setVisible(false)) is undone by the next poll. A dock the player
-- turned off is hidden by the dock itself: vanilla may still have it on its list and show it again, so panel and
-- buttons draw nothing in that state (the engine draws the children of a panel that hides in its own prerender,
-- UIElement.java:1609-1622).
--
-- Keyboard: keyBinding MinidoracatUI_Dock. Pressing it expands (remembering a collapsed state)
-- and makes the dock a UI.Focus root: arrows move between entries as laid out on screen, Enter
-- activates, Esc gives focus back and re-collapses. The handle is the stop next to the first entry (rev 27):
-- Enter on it opens the settings window. Pressing it again gives focus back. Without UI.Focus
-- the key only toggles collapse. Joypad: "open family toolbar" in the world context menu (joypad players
-- only) hands joypad focus to the dock; B gives it back; activating an entry gives it back first.
--
-- Hot paths (prerender/render, keyboardTargets, toast avoid fn) allocate no tables or closures;
-- consumer callbacks are called through pcall with arguments. String literals are ASCII only
-- (Kahlua truncates non-ASCII); every visible text comes from Translate.

if not (MinidoracatUI and MinidoracatUI.v1) then
    pcall(require, "MinidoracatUI/V1")
end

local UI = MinidoracatUI and MinidoracatUI.v1
if not (UI and UI.API_MAJOR == 1 and UI.Skin and UI.Theme and UI.Icons) or not ISPanel or not ISButton then
    return -- core or native bases missing: no capability (consumers probe CAPABILITIES.dock)
end
if not UI.Focus then
    pcall(require, "MinidoracatUI/Focus")
end
local Focus = UI.Focus -- optional: without it the hotkey only toggles collapse
local wrapOK, TextWrap = pcall(require, "MinidoracatUI/TextWrap") -- optional: without it CJK tips stay one long line
TextWrap = wrapOK and type(TextWrap) == "table" and TextWrap.tooltip and TextWrap or nil
local Skin, Icons = UI.Skin, UI.Icons
local settingsOK, Settings = pcall(require, "MinidoracatUI/Widgets/DockSettings") -- optional: the settings window
Settings = settingsOK and type(Settings) == "table" and Settings.open and Settings or nil

local Dock = {}
local DockPanel = ISPanel:derive("MinidoracatUIDock")
local DockButton = ISButton:derive("MinidoracatUIDockButton")

local CELL = 40
local GAP = 4
local PAD = 4
local ICON = 28
local MASCOT = 32
local CHEVRON = 20
local ACTIVE_BAR = 3
local CHIP = 14
local DOT = 8
local DRAG_THRESHOLD = 4
local RIGHT_CLICK_EXPIRE_MS = 800
local TOOLTIP_THROTTLE_MS = 500
local POLL_MS = 250
local DEFAULT_Y = 120
local TIP_GAP = 8
local MOODLE_EDGE = 10 -- UIManager.java:417 setX(sw - (10 + width))
local MOODLE_GAP = 12
local MOODLE_SIZES = { 32, 48, 64, 80, 96, 128 } -- MoodlesUI.textureSizes, option 1-6
local LAYOUT_KEY = "MinidoracatUIDock"
local BIND = "MinidoracatUI_Dock"
local MASCOT_SLEEP = "media/ui/MinidoracatUI/mui_mascot_sleep.png"
local MASCOT_AWAKE = "media/ui/MinidoracatUI/mui_mascot_awake.png"
local SPIFFO = "Item_PlushSpiffo" -- vanilla Spiffo plush item icon (UI.pack): read from the game, not shipped here
local HANDLE_MASCOT, HANDLE_SPIFFO, HANDLE_ARROW = 1, 2, 3 -- sandbox MinidoracatUI.DockHandle (enum index)
local LAYOUT_COLUMN, LAYOUT_ROW, LAYOUT_GRID = 1, 2, 3 -- also the ModOptions combobox indexes
local OPTIONS_ID = "MinidoracatUIFor42" -- the framework's Options -> MODS page (shared with ToastHistory.lua)
local OPTION_LAYOUT = "dockLayout"
local OPTION_OPACITY = "dockOpacity"
local OPACITY = { 1, 0.75, 0.5, 0.25 } -- ModOptions combobox index -> idle opacity
local OPACITY_KEYS = { "IGUI_MinidoracatUI_Dock_Opacity100", "IGUI_MinidoracatUI_Dock_Opacity75",
    "IGUI_MinidoracatUI_Dock_Opacity50", "IGUI_MinidoracatUI_Dock_Opacity25" }
local filesOK, Files = pcall(require, "MinidoracatUI/IniFiles")
local PREFS_FILE = "MinidoracatUI/Dock.ini" -- UI private storage: one "hidden=<id>" per hidden entry
local PREFS_HEADER = "# MinidoracatUI toolbar: entries the player hid. Written by the UI library."

local records = {} -- id -> { spec, button, tex, badgeN, badgeText, badgeW }
local sorted = {}  -- every record, (order, id)
local shown = {}   -- available records the player did not hide, same order; rebuilt in place
local listed = {}  -- available records, hidden ones included (the settings window's rows)
local hidden, hiddenOrder, hiddenLoaded = {}, {}, false -- id -> true/false; ids in file order; read once
local hiddenCount = 0 -- available entries the player hid
local listRev = 0 -- changes whenever `listed` or a hidden flag changes
local idleAlpha = 1 -- the player's idle opacity
local alpha = 1 -- what this frame draws with: idleAlpha, or 1 while the dock is in use
local prefsSnapshot -- nil on read failure: changes stay in memory for this session
local panel = nil
-- the whole dock on/off; its functions live here too (this file is close to the 200 locals the debug-mode
-- compiler allows). hidden = the player turned the dock off; peek = open for one focus session while off
local bar = { hidden = false, peek = false, shownOption = nil, handleOption = nil, tips = {} }
local dirty = true
local nextPoll = 0
local mascotProbed, mascotSleep, mascotAwake = false, nil, nil
local spiffoProbed, spiffoTex, spiffoScale = false, nil, 1
local fontH = nil
local endFocus -- forward: entry activation ends a joypad session before calling onClick
local openSettings -- forward: the handle menu and the handle's keyboard activation open the settings window
local hide -- forward: ending a session of a dock that is off hides it

-- ---------- consumer callbacks (pcall; an error counts as nil/false) ----------

local function truthy(fn, default)
    if fn == nil then return default end
    local ok, v = pcall(fn)
    return ok and v ~= nil and v ~= false
end

local function stateOf(spec)
    if spec.getState == nil then return nil end
    local ok, v = pcall(spec.getState)
    if ok and (v == "on" or v == "warn") then return v end
    return nil
end

local function badgeOf(spec)
    if spec.getBadge == nil then return 0 end
    local ok, v = pcall(spec.getBadge)
    if ok and type(v) == "number" then return v end
    return 0
end

local function pending(badge)
    return badge >= 1 or badge == -1
end

local function textOf(fn)
    if fn == nil then return nil end
    local ok, v = pcall(fn)
    if ok and type(v) == "string" and v ~= "" then return v end
    return nil
end

local function nameOf(spec)
    return textOf(spec.label) or spec.id
end

-- ---------- registry ----------

-- nil = fine; otherwise what is wrong with an optional field
local function optional(spec, key, kind)
    local v = spec[key]
    if v == nil or type(v) == kind then return nil end
    return key .. " must be a " .. kind
end

-- nil = a valid spec; otherwise the reason register returns next to false (rev 27; English, for mod authors)
local function invalidReason(spec)
    if type(spec) ~= "table" then return "spec must be a table" end
    if type(spec.id) ~= "string" or spec.id == "" then return "id must be a non-empty string" end
    if type(spec.order) ~= "number" then return "order must be a number" end
    if type(spec.label) ~= "function" then return "label must be a function" end
    if type(spec.onClick) ~= "function" then return "onClick must be a function" end
    if spec.icon == nil and spec.iconKey == nil and spec.drawIcon == nil then
        return "icon, iconKey or drawIcon is required"
    end
    return optional(spec, "icon", "string") or optional(spec, "iconKey", "string")
        or optional(spec, "drawIcon", "function") or optional(spec, "bind", "string")
        or optional(spec, "getStatus", "function") or optional(spec, "onRightClick", "function")
        or optional(spec, "isActive", "function") or optional(spec, "getState", "function")
        or optional(spec, "getBadge", "function") or optional(spec, "isAvailable", "function")
end

local function before(a, b)
    if a.spec.order ~= b.spec.order then return a.spec.order < b.spec.order end
    return a.spec.id < b.spec.id
end

-- insertion sort (family rule: no table.sort); a handful of entries, only on register/unregister
local function resort()
    for i = #sorted, 1, -1 do sorted[i] = nil end
    for _, rec in pairs(records) do
        local j = #sorted
        while j >= 1 and before(rec, sorted[j]) do
            sorted[j + 1] = sorted[j]
            j = j - 1
        end
        sorted[j + 1] = rec
    end
end

-- ---------- entries the player hid (Dock.ini; the framework is the only writer, whole file each time) ----------
-- Ids of mods that are not loaded right now stay in the file. An id with a line break cannot be stored.

local function loadHidden()
    hiddenLoaded = true
    prefsSnapshot = filesOK and type(Files) == "table" and Files.read(PREFS_FILE) or nil
    if not prefsSnapshot then return end
    for i = 1, #prefsSnapshot do
        local id = string.match(prefsSnapshot[i], "^hidden=(.-)\r?$")
        if id and id ~= "" and hidden[id] == nil then
            hidden[id] = true
            hiddenOrder[#hiddenOrder + 1] = id
        end
    end
end

local function writePrefs()
    if not prefsSnapshot then return end
    local lines = { PREFS_HEADER }
    for i = 1, #hiddenOrder do
        local id = hiddenOrder[i]
        if hidden[id] and not string.find(id, "[\r\n]") then lines[#lines + 1] = "hidden=" .. id end
    end
    local written, prefix = Files.replace(PREFS_FILE, lines, prefsSnapshot)
    if written then prefsSnapshot = lines elseif prefix then prefsSnapshot = prefix end
end

-- false keeps the id's place in hiddenOrder; the next poll re-evaluates and lays out
local function setHidden(id, value)
    value = value == true
    if (hidden[id] == true) == value then return end
    if hidden[id] == nil then hiddenOrder[#hiddenOrder + 1] = id end
    hidden[id] = value
    listRev = listRev + 1
    dirty = true
    writePrefs()
end

local function showAll()
    local changed = false
    for i = 1, #listed do
        local id = listed[i].spec.id
        if hidden[id] then
            hidden[id] = false
            changed = true
        end
    end
    if not changed then return end
    listRev = listRev + 1
    dirty = true
    writePrefs()
end

-- rebuild `listed` (available) and `shown` (available, not hidden by the player) in place;
-- true = the visible set, its order or the number of hidden entries changed
local function evaluate()
    if not hiddenLoaded then loadHidden() end
    local n, m, h, changed = 0, 0, 0, false
    for i = 1, #sorted do
        local rec = sorted[i]
        if truthy(rec.spec.isAvailable, true) then
            m = m + 1
            if listed[m] ~= rec then
                listed[m] = rec
                listRev = listRev + 1
            end
            if hidden[rec.spec.id] then
                h = h + 1
            else
                n = n + 1
                if shown[n] ~= rec then
                    shown[n] = rec
                    changed = true
                end
            end
        end
    end
    for i = #shown, n + 1, -1 do
        shown[i] = nil
        changed = true
    end
    for i = #listed, m + 1, -1 do
        listed[i] = nil
        listRev = listRev + 1
    end
    if h ~= hiddenCount then
        hiddenCount = h
        changed = true
    end
    return changed
end

-- the handle shows over 2+ entries, and whenever the player hid one (its menu is the way back)
local function hasHandle()
    return #shown >= 2 or hiddenCount > 0
end

local function hasAny()
    return #shown > 0 or hiddenCount > 0
end

-- ---------- helpers ----------

local function fontHeight()
    if fontH == nil then fontH = getTextManager():getFontHeight(UIFont.Small) end
    return fontH
end

local function loadTexture(path)
    if type(getTexture) ~= "function" then return false end
    local ok, tex = pcall(getTexture, path)
    if ok and tex then return tex end
    return false
end

local function drawTex(el, tex, x, y, size, a, r, g, b)
    el:drawTextureScaled(tex, x, y, size, size, a, r, g, b)
end

-- vertical flip; drawTextureAllPoint takes absolute screen points (UIElement.DrawTexture 9-point form)
local function drawFlipped(el, tex, x, y, size, r, g, b, a)
    local ax = math.floor(el:getAbsoluteX() + x)
    local ay = math.floor(el:getAbsoluteY() + y)
    el:drawTextureAllPoint(tex, ax, ay + size, ax + size, ay + size, ax + size, ay, ax, ay, r, g, b, a)
end

local function clamp(p)
    local core = getCore()
    local x = math.max(0, math.min(p:getX(), core:getScreenWidth() - p.width))
    local y = math.max(0, math.min(p:getY(), core:getScreenHeight() - p.height))
    if x ~= p:getX() then p:setX(x) end
    if y ~= p:getY() then p:setY(y) end
end

local function readMoodleOption() return getCore():getOptionMoodleSize() end
local function readFontOption() return getCore():getOptionFontSizeReal() end

-- MoodlesUI.getTextureSizeForOption (MoodlesUI.java:72-86): option 1-6 -> size table,
-- 7 -> font size option into the same table, anything else 32
local function moodleSize()
    local ok, option = pcall(readMoodleOption)
    if ok and type(option) == "number" then
        if MOODLE_SIZES[option] then return MOODLE_SIZES[option] end
        if option == 7 then
            local okFont, font = pcall(readFontOption)
            if okFont and type(font) == "number" and MOODLE_SIZES[font] then return MOODLE_SIZES[font] end
        end
    end
    return 32
end

local function layoutRegistered()
    local LM = ISLayoutManager
    return LM ~= nil and type(LM.windows) == "table" and LM.windows[LAYOUT_KEY] ~= nil
end

-- write layout.ini now (the same path the game runs on every save)
local function persist()
    if layoutRegistered() and ISLayoutManager.OnPostSave then pcall(ISLayoutManager.OnPostSave) end
end

-- ---------- player option: layout (Options -> MODS, the framework page shared with ToastHistory.lua) ----------
-- The MODS tab is built only from pages that exist by then, so the page is registered at file load (get or
-- create: whichever framework file loads first creates it). MainOptions already loads all pages at game
-- start (MainOptions.lua:2766); reloading here would discard other mods' unsaved changes.
-- A pick from the handle menu saves immediately. Combobox index = LAYOUT_*.

local layoutOption = nil
local opacityOption = nil
local applyLayout -- forward: picking a layout re-lays the dock out

local function layoutValue()
    local v = layoutOption and layoutOption:getValue()
    if v == LAYOUT_ROW or v == LAYOUT_GRID then return v end
    return LAYOUT_COLUMN
end

-- 1..#OPACITY; anything else counts as 1 (100%)
local function opacityIndex()
    local v = opacityOption and opacityOption:getValue()
    return OPACITY[v] and v or 1
end

local function syncOpacity()
    idleAlpha = OPACITY[opacityIndex()]
end

local function saveOption(option, value)
    if option == nil then return end
    option:setValue(value)
    pcall(PZAPI.ModOptions.save, PZAPI.ModOptions)
end

function bar.sync()
    if bar.shownOption then bar.hidden = bar.shownOption:getValue() == false end
    if not bar.hidden then bar.peek = false end
    dirty = true
end

-- 1 = same as the server, 2.. = the player's own pick (HANDLE_* + 1)
function bar.handleIndex()
    local v = bar.handleOption and bar.handleOption:getValue()
    if v == 2 or v == 3 or v == 4 then return v end
    return 1
end

-- The values stay plain strings, as addItem stores them: other options screens translate them one by one, and a table
-- there stops the whole screen from opening (Mod Manager, ModOptionsScreen.lua:470).
local function addChoices(page, id, name, tooltip, keys)
    local combo = page:addComboBox(id, name, tooltip)
    local tip = getText(tooltip)
    if TextWrap then
        local ok, wrapped = pcall(TextWrap.tooltip, {}, tip, 300)
        if ok then tip = wrapped end
    end
    for i = 1, #keys do combo:addItem(keys[i], i == 1) end
    bar.tips[combo] = { defaultTooltip = tip }
    return combo
end

-- The options screen shows an option's tooltip for tick boxes but not for comboboxes (MainOptions.lua:2885-2909), so
-- hang it on the finished control. The page is built by the vanilla OnMainMenuEnter and OnGameStart handlers
-- (MainScreen.lua:2165-2167), which were added before ours.
function bar.hangTips()
    for option, map in pairs(bar.tips) do
        local e = option.element
        if e and e.setToolTipMap then e:setToolTipMap(map) end -- another options screen may use its own control
    end
end

local function createOptions()
    local M = PZAPI.ModOptions
    local page = M:getOptions(OPTIONS_ID)
    if page == nil then page = M:create(OPTIONS_ID, "UI_optionscreen_binding_MinidoracatUI") end
    bar.shownOption = page:addTickBox("dockShown", "IGUI_MinidoracatUI_Dock_ShowOption", true,
        "IGUI_MinidoracatUI_Dock_ShowOption_tooltip")
    bar.handleOption = addChoices(page, "dockHandle", "IGUI_MinidoracatUI_Dock_HandleOption",
        "IGUI_MinidoracatUI_Dock_HandleOption_tooltip", { "IGUI_MinidoracatUI_Dock_HandleServer",
            "Sandbox_MinidoracatUI_DockHandle_option1", "Sandbox_MinidoracatUI_DockHandle_option2",
            "Sandbox_MinidoracatUI_DockHandle_option3" })
    local combo = addChoices(page, OPTION_LAYOUT, "IGUI_MinidoracatUI_Dock_Layout",
        "IGUI_MinidoracatUI_Dock_Layout_tooltip", { "IGUI_MinidoracatUI_Dock_LayoutColumn",
            "IGUI_MinidoracatUI_Dock_LayoutRow", "IGUI_MinidoracatUI_Dock_LayoutGrid" })
    local opacity = addChoices(page, OPTION_OPACITY, "IGUI_MinidoracatUI_Dock_OpacityOption",
        "IGUI_MinidoracatUI_Dock_Opacity_tooltip", OPACITY_KEYS)
    -- Apply writes the picked index into the option before calling apply (MainOptions.lua:3760-3762):
    -- read it, do not reload the ini. Other options on the page chain their apply after this one.
    local previousApply = page.apply
    function page:apply()
        if previousApply then previousApply(self) end
        syncOpacity()
        bar.sync()
        listRev = listRev + 1 -- an open settings window shows the hotkey, saved just before this (MainOptions.lua:3706-3724)
        if panel then applyLayout(panel, layoutValue()) end
    end
    return combo, opacity
end

if type(PZAPI) == "table" and type(PZAPI.ModOptions) == "table" and type(PZAPI.ModOptions.create) == "function" then
    local ok, combo, opacity = pcall(createOptions)
    if ok then layoutOption, opacityOption = combo, opacity end
end

-- ---------- layout ----------

local function activateEntry(rec, btn)
    local p = btn and btn.parent
    -- launcher: the opened UI gets the joypad, not the dock; a dock opened for one session is done
    if p and (p._joy or bar.peek) then endFocus(p) end
    pcall(rec.spec.onClick, rec.spec)
end

local function newButton(p, rec, onclick)
    local b = ISButton.new(DockButton, 0, 0, CELL, CELL, "", rec or p, onclick)
    b._rec = rec
    b:initialise()
    p:addChild(b)
    return b
end

-- Every layout is first laid out growing right and down, then mirrored toward the screen centre
-- (_growLeft/_growUp: which half the handle's cell is in; decided on default, restore and drag release,
-- never mid-drag). The anchor is the handle (2+ entries) or the lone button (1 entry, which sits where the
-- handle would). "home" is the top-left of the anchor's 48x48 cell (anchor + PAD all round). Relayout keeps
-- home where it is, so the handle stays put and a lone button turns into the handle in place; only clamping
-- to the screen moves it. In the default column on the right half home equals the panel's top-left, so
-- layout.ini written before rev 21 by a dock with 2+ entries reads back unchanged.

local function homeOf(p)
    local a = p._anchor
    if a == nil then return p:getX(), p:getY() end
    return p:getX() + a:getX() - PAD, p:getY() + a:getY() - PAD
end

local function setHome(p, hx, hy)
    local a = p._anchor
    if a == nil then
        p:setX(hx)
        p:setY(hy)
        return
    end
    p:setX(hx + PAD - a:getX())
    p:setY(hy + PAD - a:getY())
end

local function place(p, el, x, y)
    el:setX(p._growLeft and (p.width - x - CELL) or x)
    el:setY(p._growUp and (p.height - y - CELL) or y)
end

local function relayout(p)
    local hx, hy = homeOf(p)
    local n = #shown
    for i = 1, #sorted do
        local b = sorted[i].button
        if b then b:setVisible(false) end
    end
    local handle = hasHandle()
    p.handle:setVisible(handle)
    if n == 0 and not handle then return end -- hidden by the caller
    if n == 1 and not handle then
        local rec = shown[1]
        if rec.button == nil then rec.button = newButton(p, rec, activateEntry) end
        local b = rec.button
        p:setWidth(CELL)
        p:setHeight(CELL)
        b:setX(0)
        b:setY(0)
        b:setVisible(true)
        b._col, b._row = 0, 0
        p._cols, p._rows = 1, 1
        p._anchor = b
        setHome(p, hx, hy)
        return
    end
    -- (ox, oy): first entry's cell before mirroring; entry i sits at column c, row r from there
    -- A column or row longer than the screen wraps into more lines (rev 27): other mods may add entries.
    local cols, rows, ox, oy = 1, n, PAD, PAD + CELL + GAP -- column: entries below the handle
    if p.collapsed or n == 0 then
        rows = 0
    elseif p.layout == LAYOUT_ROW then
        cols, rows, ox, oy = n, 1, PAD + CELL + GAP, PAD -- row: entries beside the handle
        local fit = math.max(1, math.floor((getCore():getScreenWidth() - ox - PAD + GAP) / (CELL + GAP)))
        if n > fit then
            rows = math.ceil(n / fit)
            cols = math.ceil(n / rows)
        end
    elseif p.layout == LAYOUT_GRID then
        cols = math.ceil(math.sqrt(n)) -- near square: 4 -> 2 columns, 9 -> 3, 10 -> 4 (user decision 2026-10-20)
        rows = math.ceil(n / cols) -- the handle keeps a row of its own above them
    else
        local fit = math.max(1, math.floor((getCore():getScreenHeight() - oy - PAD + GAP) / (CELL + GAP)))
        if n > fit then
            cols = math.ceil(n / fit)
            rows = math.ceil(n / cols)
        end
    end
    p:setWidth(ox + cols * (CELL + GAP) - GAP + PAD)
    p:setHeight(oy + rows * (CELL + GAP) - GAP + PAD)
    p._cols, p._rows = cols, rows
    place(p, p.handle, PAD, PAD)
    for i = 1, (p.collapsed and 0 or n) do
        local rec = shown[i]
        if rec.button == nil then rec.button = newButton(p, rec, activateEntry) end
        local b = rec.button
        local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
        place(p, b, ox + c * (CELL + GAP), oy + r * (CELL + GAP))
        b._col = p._growLeft and (cols - 1 - c) or c -- where it is on screen, for the arrow keys
        b._row = p._growUp and (rows - 1 - r) or r
        b:setVisible(true)
    end
    p._anchor = p.handle
    setHome(p, hx, hy)
end

local function updateGrowth(p)
    local core = getCore()
    local hx, hy = homeOf(p)
    p._growLeft = hx + PAD + CELL / 2 > core:getScreenWidth() / 2
    p._growUp = hy + PAD + CELL / 2 > core:getScreenHeight() / 2
end

-- after home moved (default, restore, drag release): pick the growth direction and lay out again
local function regrow(p)
    updateGrowth(p)
    relayout(p)
end

-- default home: just inside the vanilla moodle column at y 120 (same spot as before rev 21)
local function applyDefault(p)
    local right = getCore():getScreenWidth() - (MOODLE_EDGE + moodleSize()) - MOODLE_GAP
    setHome(p, right - (PAD * 2 + CELL), DEFAULT_Y)
    regrow(p)
end

applyLayout = function(p, layout)
    if p.layout == layout then return end
    p.layout = layout
    relayout(p)
    clamp(p)
    persist() -- the clamp may have moved home
end

local function setCollapsed(p, value, temporary)
    p.collapsed = value
    relayout(p)
    clamp(p)
    if not temporary then persist() end
end

local function toggleCollapsed(p)
    p._wasCollapsed = nil -- an explicit choice replaces any focus-session memory
    setCollapsed(p, not p.collapsed, false)
end

-- ---------- handle right-click menu: layout, idle opacity, settings, reset position (vanilla ISContextMenu) ----------

local function pickLayout(p, layout)
    saveOption(layoutOption, layout)
    applyLayout(p, layout)
end

local function resetPosition(p)
    applyDefault(p)
    clamp(p)
    persist()
end

local function pickOpacity(p, index)
    saveOption(opacityOption, index)
    idleAlpha = OPACITY[index] or 1
end

-- idle opacity as a sub-menu, the way the vanilla chat menu lists its own (ISChat.lua:274-287)
local function addOpacityMenu(p, menu)
    if type(menu.getNew) ~= "function" or type(menu.addSubMenu) ~= "function" then return end
    local parent = menu:addOption(getText("IGUI_MinidoracatUI_Dock_Opacity"), p)
    local sub = menu:getNew(menu)
    menu:addSubMenu(parent, sub)
    local current = opacityIndex()
    for i = 1, #OPACITY_KEYS do
        local o = sub:addOption(getText(OPACITY_KEYS[i]), p, pickOpacity, i)
        if i == current then sub:setOptionChecked(o, true) end
    end
end

local function openLayoutMenu(p)
    if ISContextMenu == nil or type(ISContextMenu.get) ~= "function" then return end
    local hx, hy = p.handle:getAbsoluteX(), p.handle:getAbsoluteY()
    local menu = ISContextMenu.get(0, hx, hy)
    local column = menu:addOption(getText("IGUI_MinidoracatUI_Dock_LayoutColumn"), p, pickLayout, LAYOUT_COLUMN)
    local row = menu:addOption(getText("IGUI_MinidoracatUI_Dock_LayoutRow"), p, pickLayout, LAYOUT_ROW)
    local grid = menu:addOption(getText("IGUI_MinidoracatUI_Dock_LayoutGrid"), p, pickLayout, LAYOUT_GRID)
    local current = column
    if p.layout == LAYOUT_ROW then current = row elseif p.layout == LAYOUT_GRID then current = grid end
    menu:setOptionChecked(current, true)
    addOpacityMenu(p, menu)
    if Settings then menu:addOption(getText("IGUI_MinidoracatUI_Dock_SettingsMenu"), p, openSettings) end
    menu:addOption(getText("IGUI_MinidoracatUI_Dock_ResetPosition"), p, resetPosition)
    menu:addOption(getText(bar.hidden and "IGUI_MinidoracatUI_Dock_ShowOption" or "IGUI_MinidoracatUI_Dock_HideBar"),
        p, bar.toggleFromMenu)
    -- beside the handle on the screen-centre side; vanilla keeps the menu on screen (keepOnScreen)
    local x = p._growLeft and (hx - menu.width - GAP) or (hx + CELL + GAP)
    menu:setX(x)
    menu.requestX = x
    p._menu = menu -- the handle tooltip opens on the same side: keep it hidden while the menu shows
end

-- ---------- focus sessions (keyboard hotkey / joypad menu) ----------

local function beginFocus(p)
    if hasHandle() and p.collapsed then
        p._wasCollapsed = true
        setCollapsed(p, false, true)
    end
end

endFocus = function(p)
    if not (p._kb or p._joy) then return end
    local was = p._wasCollapsed
    p._kb, p._joy, p._wasCollapsed = nil, nil, nil
    if Focus then
        Focus.releaseJoypad(p)
        if Focus.root == p then Focus.clear(p) end
        -- otherwise the dock stays the active root and the next window would not own Tab
        if Focus.activeRoot == p then Focus.activeRoot = nil end
    end
    if was and not p.collapsed then setCollapsed(p, true, true) end
    if bar.peek then
        bar.peek, dirty = false, true
        p._selfHidden = true
        Focus.close(p) -- names the key whose press is ending the session, if one is
        local key = p._focusCloseKey
        p._focusCloseKey = nil
        if key ~= nil then
            bar.release.keys[#bar.release.keys + 1] = key
            bar.awaitRelease()
        end
        hide(p, false)
    end
end

-- The engine offers a key release to visible elements only (UIManager.java:1464-1470). The dock is gone as soon as
-- Esc or Enter ends its session, so this empty element (0 x 0: no drawing, no mouse) stays for that release; else
-- the game would open the pause menu or the chat with it.
bar.Release = ISPanel:derive("MinidoracatUIDockRelease")

-- every tick (the keyboard is read before it, GameWindow.java:305-362): up while a key is, also when vanilla has just
-- hidden all UI
function bar.awaitRelease()
    local r = bar.release
    if r == nil then return end
    for i = #r.keys, 1, -1 do
        if not GameKeyboard.isKeyDownRaw(r.keys[i]) then table.remove(r.keys, i) end
    end
    local waiting = #r.keys > 0
    if r:getIsVisible() ~= waiting then r:setVisible(waiting) end
end

function bar.Release:onKeyRelease(key) Focus.release(key) end
function bar.Release:isKeyConsumed(key) return Focus.consumed(key) end

-- ---------- tooltip ----------

local function bindKeyTextRaw(bind)
    local opts = MainOptions
    if opts and type(opts.keyText) == "table" then
        for _, v in ipairs(opts.keyText) do
            if not v.value and v.txt and v.txt:getName() == bind then
                local code = v.keyCode
                if not code or code == 0 then code = v.altCode end -- only the second key is bound
                if not code or code == 0 then return nil end
                local prefix = opts.getKeyPrefix and opts.getKeyPrefix(v) or ""
                return prefix .. getKeyName(code)
            end
        end
    end
    local code = getCore():getKey(bind)
    if not code or code == 0 then code = getCore():getAltKey(bind) end
    if not code or code == 0 then return nil end
    return getKeyName(code)
end

-- current key text for a binding (options screen first, it knows modifier prefixes); nil = unbound
local function bindKeyText(bind)
    local ok, text = pcall(bindKeyTextRaw, bind)
    if ok and type(text) == "string" and text ~= "" then return text end
    return nil
end

-- ---------- the whole dock on/off ----------

-- how a player who turned the dock off gets it back: the hotkey (when bound) and the options page
function bar.backText()
    local key = Focus and bindKeyText(BIND)
    local screen, tab = getText("UI_mainscreen_option"), getText("UI_mainscreen_mods") -- vanilla's own labels
    local page = getText("UI_optionscreen_binding_MinidoracatUI")
    if key then return getText("IGUI_MinidoracatUI_Dock_HiddenKey", key, screen, tab, page) end
    return getText("IGUI_MinidoracatUI_Dock_HiddenNoKey", screen, tab, page)
end

function bar.setShown(value)
    bar.hidden = not value
    saveOption(bar.shownOption, value)
    bar.sync()
end

function bar.toggleFromMenu()
    bar.setShown(bar.hidden)
    if bar.hidden and UI.Toast then
        UI.Toast.show({ title = getText("IGUI_MinidoracatUI_Dock_HiddenTitle"), message = bar.backText(),
            maxLines = 4, holdMs = 9000 })
    end
end

-- Vanilla has the whole UI off: Toggle UI, the Esc menu or a split-screen player being made (ISUIHandler.lua:5-33,
-- CoopCharacterCreation.lua:229-252). Its list of what it hid is empty again once everything is back, and leaving
-- a save resets Lua (IngameState.java:999), so no list outlives the menu it was made for.
function bar.allUIHidden()
    local a, b = ISUIHandler and ISUIHandler.visibleUI, CoopCharacterCreation and CoopCharacterCreation.visibleUI
    return (type(a) == "table" and #a > 0) or (type(b) == "table" and #b > 0)
end

local function entryTip(rec)
    local spec = rec.spec
    local name = nameOf(spec)
    local key = spec.bind and bindKeyText(spec.bind)
    local text = name
    if key then text = getText("IGUI_MinidoracatUI_Dock_EntryHotkey", name, key) end
    local status = textOf(spec.getStatus)
    if status then text = text .. "\n" .. status end
    return text
end

-- focused = the keyboard or joypad ring is on the handle: say what activating it does (the settings window)
local function handleTip(p, focused)
    local count = tostring(#shown)
    local text
    if focused then
        text = getText("IGUI_MinidoracatUI_Dock_Settings")
    elseif not p.collapsed then
        text = getText("IGUI_MinidoracatUI_Dock_Collapse", count)
    else
        text = getText("IGUI_MinidoracatUI_Dock_Expand", count)
        for i = 1, #shown do
            local spec = shown[i].spec
            if pending(badgeOf(spec)) or stateOf(spec) == "warn" then
                local status = textOf(spec.getStatus)
                local line = nameOf(spec)
                if status then line = getText("IGUI_MinidoracatUI_Dock_StatusLine", line, status) end
                text = text .. "\n" .. line
            end
        end
    end
    if hiddenCount > 0 then
        text = text .. "\n" .. getText("IGUI_MinidoracatUI_Dock_Hidden", tostring(hiddenCount))
    end
    if focused then return text end
    return text .. "\n" .. getText("IGUI_MinidoracatUI_Dock_HandleHint") -- the right-click menu is otherwise invisible
end

local function hideTip(p)
    local tip = p._tip
    if tip and tip:getIsVisible() then
        tip:setVisible(false)
        tip:removeFromUIManager()
    end
    p._tipFor = nil
end

local function tipTarget(p)
    if p._down or (p._menu and p._menu:getIsVisible()) then return nil end
    local h = p.handle
    if h:getIsVisible() and h:isMouseOver() then return h end
    for i = 1, #shown do
        local b = shown[i].button
        if b and b:getIsVisible() and b:isMouseOver() then return b end
    end
    if Focus and (p._kb or p._joy) and Focus.root == p then
        local f = Focus.focused()
        if f and f.parent == p and f:getIsVisible() then return f end
    end
    return nil
end

-- beside the dock, on the screen-centre side, never off screen. Row: under it on the upper half, over it
-- on the lower half. Column and grid: left or right of it, level with the target. The owner is the panel
-- (not isButton), so vanilla does not move the tooltip afterwards (ISToolTip.lua:90-95).
local function placeTip(p, target, tip)
    local core = getCore()
    local tw, th = tip.width or 0, tip.height or 0
    local px, py = p:getAbsoluteX(), p:getAbsoluteY()
    local x, y
    if p.layout == LAYOUT_ROW then
        x = target:getAbsoluteX()
        y = p._growUp and (py - th - TIP_GAP) or (py + p.height + TIP_GAP)
    else
        x = p._growLeft and (px - tw - TIP_GAP) or (px + p.width + TIP_GAP)
        y = target:getAbsoluteY()
    end
    tip:setDesiredPosition(math.max(0, math.min(x, core:getScreenWidth() - tw)),
        math.max(0, math.min(y, core:getScreenHeight() - th)))
end

local function updateTip(p)
    if ISToolTip == nil then return end
    local target = tipTarget(p)
    if target == nil then
        hideTip(p)
        return
    end
    local tip = p._tip
    if tip == nil then
        tip = ISToolTip:new()
        tip:setOwner(p)
        tip:setVisible(false)
        tip:setAlwaysOnTop(true)
        p._tip = tip
    end
    local firstShow = not tip:getIsVisible()
    if firstShow then
        tip:addToUIManager()
        tip:setVisible(true)
    end
    local now = getTimestampMs()
    if firstShow or target ~= p._tipFor or now >= (p._tipNextMs or 0) then
        p._tipFor, p._tipNextMs = target, now + TOOLTIP_THROTTLE_MS
        local text = target._rec and entryTip(target._rec) or handleTip(p, not target:isMouseOver())
        tip.description = TextWrap and TextWrap.tooltip(p, text, 300) or text -- CJK pre-wrapped; "\n" text unchanged
        tip.maxLineWidth = string.find(text, "\n", 1, true) and 1000 or 300 -- ISButton.lua:326-330
        if tip.doLayout then pcall(tip.doLayout, tip) end -- size for the new text now, not one frame late
    end
    placeTip(p, target, tip)
end

-- ---------- drawing ----------

local function drawWarnChip(el, h, c)
    local y = h - CHIP - 1
    Skin.fill(el, 1, y, CHIP, CHIP, c.errorText)
    local s = c.surface
    el:drawTextCentre("!", 1 + CHIP / 2, y + (CHIP - fontHeight()) / 2, s.r, s.g, s.b, 1)
end

local function drawBadge(btn, rec, c)
    local n = badgeOf(rec.spec)
    if n == -1 then
        Skin.dot(btn, btn.width - DOT - 2, 2, DOT, c.errorText, c.surface)
        return
    end
    if n < 1 then return end
    n = math.floor(n)
    if rec.badgeN ~= n then
        rec.badgeN = n
        rec.badgeText = n > 99 and "99+" or tostring(n)
        rec.badgeW = math.max(CHIP + 2, getTextManager():MeasureStringX(UIFont.Small, rec.badgeText) + 8)
    end
    local h = math.max(CHIP + 2, fontHeight())
    local x = btn.width - rec.badgeW
    Skin.fill(btn, x, 0, rec.badgeW, h, c.errorText)
    local s = c.surface
    btn:drawTextCentre(rec.badgeText, x + rec.badgeW / 2, (h - fontHeight()) / 2, s.r, s.g, s.b, 1)
end

-- icon 讀不到（缺檔、getTexture 回 nil）時改畫 iconKey，再沒有才畫 drawIcon：彩色圖壞掉也不留空格（rev 21）
-- a = this frame's opacity (rev 27); the consumer's drawIcon gets it as a 5th argument and may ignore it
local function drawIconAt(el, rec, c, x, y, size, a)
    local spec = rec.spec
    if spec.icon then
        if rec.tex == nil then rec.tex = loadTexture(spec.icon) end
        if rec.tex then
            pcall(drawTex, el, rec.tex, x, y, size, a, 1, 1, 1)
            return
        end
    end
    if spec.iconKey then
        Icons.draw(el, spec.iconKey, x, y, size, c.text, a)
    elseif spec.drawIcon then
        pcall(spec.drawIcon, el, x, y, size, a)
    end
end

local function probeMascot()
    if mascotProbed then return end
    mascotProbed = true
    local sleep, awake = loadTexture(MASCOT_SLEEP), loadTexture(MASCOT_AWAKE)
    if sleep and awake then mascotSleep, mascotAwake = sleep, awake end
end

local function widthOrig(tex) return tex:getWidthOrig() end

local function probeSpiffo()
    if spiffoProbed then return end
    spiffoProbed = true
    local tex = loadTexture(SPIFFO)
    if not tex then return end
    local ok, w = pcall(widthOrig, tex)
    if ok and type(w) == "number" and w > 0 then spiffoTex, spiffoScale = tex, MASCOT / w end
end

-- vanilla item icons are trimmed pack sub-textures: DrawTextureScaledUniform adds their offsets
-- (UIElement.java:390-410); drawTextureScaled would stretch the trimmed part over the whole frame
local function drawUniform(el, tex, x, y, scale, a)
    el:drawTextureScaledUniform(tex, x, y, scale, a, 1, 1, 1)
end

-- the player's own pick, else the server's (SandboxVars is the live value on clients too); missing or unknown
-- values draw the mascot
local function handleStyle()
    local mine = bar.handleIndex()
    if mine > 1 then return mine - 1 end
    local sv = SandboxVars and SandboxVars.MinidoracatUI
    local v = sv and sv.DockHandle
    if v == HANDLE_SPIFFO or v == HANDLE_ARROW then return v end
    return HANDLE_MASCOT
end

local function drawHandle(btn, p, c)
    local w, h = btn.width, btn.height
    if btn:isMouseOver() or p._down == btn then Skin.fill(btn, 0, 0, w, h, c.hover) end
    local style = handleStyle()
    if style == HANDLE_MASCOT then
        probeMascot()
        if mascotSleep then
            local off = (w - MASCOT) / 2
            local tex = p.collapsed and mascotSleep or mascotAwake
            if pcall(drawTex, btn, tex, off, off, MASCOT, alpha, 1, 1, 1) then return end
        end
    elseif style == HANDLE_SPIFFO then
        probeSpiffo()
        local off = (w - MASCOT) / 2
        if spiffoTex and pcall(drawUniform, btn, spiffoTex, off, off, spiffoScale, alpha) then return end
    end
    -- the arrow: picked by the server, or the picture above did not load
    local t = c.text
    local chevron = Icons.get("chevronDown")
    if chevron then
        local off = (w - CHEVRON) / 2
        local ok
        if p.collapsed then
            ok = pcall(drawTex, btn, chevron, off, off, CHEVRON, (t.a or 1) * alpha, t.r, t.g, t.b)
        else
            ok = pcall(drawFlipped, btn, chevron, off, off, CHEVRON, t.r, t.g, t.b, (t.a or 1) * alpha)
        end
        if ok then return end
    end
    Skin.arrow(btn, math.floor((w - Skin.ARROW_W) / 2), math.floor((h - Skin.ARROW_H) / 2), not p.collapsed, t, alpha)
end

-- ---------- settings window (Widgets/DockSettings.lua, optional): the model it reads and calls ----------

local function modelName(i)
    local rec = listed[i]
    return rec and nameOf(rec.spec) or ""
end

local function modelIsShown(i)
    local rec = listed[i]
    return rec ~= nil and not hidden[rec.spec.id]
end

local function modelSetShown(i, value)
    local rec = listed[i]
    if rec then setHidden(rec.spec.id, not value) end
end

local function modelDrawIcon(el, i, x, y, size)
    local rec = listed[i]
    if rec and panel then drawIconAt(el, rec, panel.theme.colors, x, y, size, 1) end
end

local function modelRect()
    local p = panel
    if p == nil then return nil end
    return p:getAbsoluteX(), p:getAbsoluteY(), p.width, p.height, p._growLeft == true
end

local settingsModel = {
    count = function() return #listed end,
    name = modelName,
    isShown = modelIsShown,
    setShown = modelSetShown,
    showAll = showAll,
    drawIcon = modelDrawIcon,
    revision = function() return listRev end,
    layout = function() return panel and panel.layout or LAYOUT_COLUMN end,
    setLayout = function(layout) if panel then pickLayout(panel, layout) end end,
    opacity = opacityIndex,
    setOpacity = function(index) pickOpacity(panel, index) end,
    resetPosition = function() if panel then resetPosition(panel) end end,
    barShown = function() return not bar.hidden end,
    setBarShown = bar.setShown,
    backText = bar.backText,
    handle = bar.handleIndex,
    setHandle = function(index) saveOption(bar.handleOption, index) end,
    rect = modelRect,
}

-- the session ends first (as for an entry): the window takes the joypad or the keyboard ring itself
openSettings = function(p)
    if Settings == nil then return end
    local ring = p._kb == true
    endFocus(p)
    Settings.open(settingsModel, ring)
end

function DockButton:prerender()
    local p = self.parent
    if p == nil or p.theme == nil or (bar.hidden and not bar.peek) then return end
    local c = p.theme.colors
    if self._rec == nil then
        drawHandle(self, p, c)
        return
    end
    local w, h = self.width, self.height
    local spec = self._rec.spec
    -- rev 27: everything but the warn frame, its chip and the badge fades with the idle opacity
    if truthy(spec.isActive, false) then
        Skin.fill(self, 0, 0, w, h, c.selected, nil, alpha)
        local a = c.accent
        self:drawRect(0, 4, ACTIVE_BAR, h - 8, (a.a or 1) * alpha, a.r, a.g, a.b)
    end
    if self:isMouseOver() or p._down == self then Skin.fill(self, 0, 0, w, h, c.hover) end
    local off = (w - ICON) / 2
    drawIconAt(self, self._rec, c, off, off, ICON, alpha)
    local state = stateOf(spec)
    if state == "on" then
        Skin.border(self, 0, 0, w, h, c.accent, nil, alpha)
    elseif state == "warn" then
        Skin.border(self, 0, 0, w, h, c.errorText)
        drawWarnChip(self, h, c)
    end
    drawBadge(self, self._rec, c)
end

function DockButton:render() end -- replaces ISButton:render (title / joypad glyph drawing)

-- the entry button on screen at (col, row); nil = an empty cell (last grid row not full)
local function cellAt(col, row)
    for i = 1, #shown do
        local b = shown[i].button
        if b and b._col == col and b._row == row then return b end
    end
    return nil
end

-- the handle as a focus stop (rev 27): toward the entries = the first one, away = the last one (the ring
-- goes round through the handle). It sits beside the entries in a row layout, above or below them otherwise.
local function handleFocusKey(p, dc, dr)
    local n = #shown
    if n == 0 then return true end
    local cols, rows = p._cols or 1, p._rows or 1
    local delta, toward
    if p.layout == LAYOUT_ROW then
        delta = dc ~= 0 and dc or (rows == 1 and dr or 0)
        toward = p._growLeft and -1 or 1
    else
        delta = dr ~= 0 and dr or (cols == 1 and dc or 0)
        toward = p._growUp and -1 or 1
    end
    if delta == 0 then return true end
    local target = shown[delta == toward and 1 or n].button
    if target then Focus.focusControl(target, true) end
    return true
end

-- arrows follow the screen: left/right along a row, up/down along a column, wrapping round at the ends
-- and skipping empty cells; a single line (column or row) takes all four arrows. Where a step leaves the
-- entries on the handle's side or wraps round a single line, it lands on the handle when the handle is a
-- stop (rev 27). Keyboard handle() and joypad dirs ask this first.
function DockButton:onFocusKey(key)
    if Focus == nil then return false end
    local dc, dr = 0, 0
    if key == Keyboard.KEY_LEFT then
        dc = -1
    elseif key == Keyboard.KEY_RIGHT then
        dc = 1
    elseif key == Keyboard.KEY_UP then
        dr = -1
    elseif key == Keyboard.KEY_DOWN then
        dr = 1
    else
        return false
    end
    local p = self.parent
    if self._rec == nil then return p ~= nil and handleFocusKey(p, dc, dr) end
    local cols, rows = p and p._cols or 0, p and p._rows or 0
    if cols < 1 or rows < 1 or self._col == nil then return true end
    local single = cols == 1 or rows == 1
    if cols == 1 then
        dr, dc = dr + dc, 0
    elseif rows == 1 then
        dc, dr = dc + dr, 0
    end
    local viaHandle = p._handleStop and (single or (p.layout == LAYOUT_ROW and dc ~= 0)
        or (p.layout ~= LAYOUT_ROW and dr ~= 0))
    local col, row = self._col, self._row
    for _ = 1, cols + rows do
        if viaHandle and (col + dc < 0 or col + dc >= cols or row + dr < 0 or row + dr >= rows) then
            Focus.focusControl(p.handle, true)
            return true
        end
        col, row = (col + dc) % cols, (row + dr) % rows -- Lua % of a negative is still 0..n-1
        local target = cellAt(col, row)
        if target then
            Focus.focusControl(target, true)
            return true
        end
    end
    return true
end

-- ---------- mouse: drag the whole dock from any button ----------

function DockButton:onMouseDown(x, y)
    local p = self.parent
    if p == nil or not self:getIsVisible() then return false end
    p._down, p._dragged = self, nil
    p._downX, p._downY = getMouseX(), getMouseY()
    p._origX, p._origY = p:getX(), p:getY()
    self:setCapture(true)
    p:bringToTop()
    return true
end

local function moveDock(btn)
    local p = btn.parent
    if p == nil or p._down ~= btn then return false end
    local mx, my = getMouseX(), getMouseY()
    if not p._dragged then
        if math.abs(mx - p._downX) <= DRAG_THRESHOLD and math.abs(my - p._downY) <= DRAG_THRESHOLD then
            return true
        end
        p._dragged = true
    end
    p:setX(p._origX + (mx - p._downX))
    p:setY(p._origY + (my - p._downY))
    return true
end

local function releaseDock(btn)
    local p = btn.parent
    if p == nil or p._down ~= btn then return false end
    p._down = nil
    btn:setCapture(false)
    if p._dragged then
        p._dragged = nil
        regrow(p) -- dropped in another half: the entries now grow toward the centre from there
        clamp(p)
        persist()
    else
        p._mouseClick = true -- the handle: a mouse click toggles collapse even during a focus session
        btn:forceClick()
        p._mouseClick = nil
    end
    return true
end

function DockButton:onMouseMove(dx, dy) return moveDock(self) end
function DockButton:onMouseMoveOutside(dx, dy) return moveDock(self) end
function DockButton:onMouseUp(x, y) return releaseDock(self) end
function DockButton:onMouseUpOutside(x, y) return releaseDock(self) end

-- right-click: down/up pairing with an expiry, none while left-dragging. The handle opens the layout
-- menu; an entry calls its onRightClick.
function DockButton:onRightMouseDown(x, y)
    local p = self.parent
    if p and not p._down and (self._rec == nil or self._rec.spec.onRightClick) then
        p._rDown, p._rDownAt = self, getTimestampMs()
    end
    return true
end

function DockButton:onRightMouseUp(x, y)
    local p = self.parent
    if p == nil then return true end
    local paired = p._rDown == self and getTimestampMs() - p._rDownAt < RIGHT_CLICK_EXPIRE_MS
    p._rDown = nil
    if not paired then return true end
    local rec = self._rec
    if rec == nil then
        openLayoutMenu(p)
    elseif rec.spec.onRightClick then
        pcall(rec.spec.onRightClick, rec.spec)
    end
    return true
end

function DockButton:onRightMouseUpOutside(x, y)
    local p = self.parent
    if p and p._rDown == self then p._rDown = nil end
end

-- ---------- panel ----------

-- the handle's onclick: Enter or A on it during a focus session opens the settings, anything else toggles
local function handleClick(p)
    if Settings and (p._kb or p._joy) and not p._mouseClick then
        openSettings(p)
    else
        toggleCollapsed(p)
    end
end

hide = function(p, closeSettings)
    hideTip(p)
    endFocus(p)
    if Settings and closeSettings then Settings.close() end
    if p._down then -- hidden in the middle of a drag
        p._down:setCapture(false)
        p._down, p._dragged = nil, nil
    end
    p._rDown = nil
    if p:getIsVisible() then
        p:setVisible(false)
        p._selfHidden = true -- poll undoes only a hide of our own
    end
end

local function avoidRect()
    local p = panel
    if p == nil or not p:getIsVisible() then return nil end
    return p:getAbsoluteX(), p:getAbsoluteY(), p.width, p.height
end

local function createPanel()
    local p = ISPanel.new(DockPanel, 0, DEFAULT_Y, CELL, CELL)
    p.background = false
    p.moveWithMouse = false
    p.alwaysOnTop = false
    p.theme = UI.Theme.create()
    p.collapsed = false -- first run: expanded
    syncOpacity()
    bar.sync()
    p.layout = layoutValue()
    p._focusControls = {}
    p._focusList = { { kind = "group", controls = p._focusControls, captionSide = "none" } }
    if Focus then p:setWantKeyEvents(true) end -- key hooks only act during a hotkey session
    p:initialise()
    p:addToUIManager()
    p:setAlwaysOnTop(false) -- the Lua field alone does not reach the engine (ARCHITECTURE 3.4)
    p.handle = newButton(p, nil, handleClick)
    panel = p
    if Focus then
        local r = ISPanel.new(bar.Release, 0, 0, 0, 0)
        r.keys = {}
        r:setWantKeyEvents(true)
        r:initialise()
        r:addToUIManager()
        r:setVisible(false)
        bar.release = r
    end
    if UI.CAPABILITIES.toastAvoid and UI.Toast and UI.Toast.setAvoid then
        UI.Toast.setAvoid(LAYOUT_KEY, avoidRect)
    end
    return p
end

local function inList(list, key)
    if type(list) ~= "table" then return false end
    for i = 1, #list do
        if list[i] == key then return true end
    end
    return false
end

local function javaKey(p) return p.javaObject:toString() end

-- Vanilla hides every visible UI element, lists each one's toString() and later shows the listed ones again
-- (ISUIHandler.lua:5-33 for Toggle UI, the Esc menu and other mods; CoopCharacterCreation.lua:229-252).
-- ISLayoutManager.lua:66-70 reads the list the same way. While Toggle UI is off or a list has the dock,
-- vanilla will show it again; any other hide may never be undone.
local function heldByVanilla(p)
    if ISUIHandler and ISUIHandler.allUIVisible == false then return true end
    local ok, key = pcall(javaKey, p)
    if not ok then return false end
    return inList(ISUIHandler and ISUIHandler.visibleUI, key)
        or inList(CoopCharacterCreation and CoopCharacterCreation.visibleUI, key)
end

local function poll(force)
    local now = getTimestampMs()
    if not (force or dirty or now >= nextPoll) then return end
    nextPoll = now + POLL_MS
    dirty = false
    if getSpecificPlayer(0) == nil then
        if panel then hide(panel, true) end
        return
    end
    local created = panel == nil
    if created then createPanel() end
    if evaluate() or force or created then relayout(panel) end
    if created then
        applyDefault(panel)
        if ISLayoutManager and ISLayoutManager.RegisterWindow then
            pcall(ISLayoutManager.RegisterWindow, LAYOUT_KEY, DockPanel, panel)
        end
        clamp(panel)
    end
    if not hasAny() then
        hide(panel, true)
    elseif bar.hidden and not bar.peek then
        hide(panel, false) -- the settings window stays open: its switch is the way back
    elseif panel._selfHidden then
        if not bar.allUIHidden() then -- turned on in the Esc menu: comes back with the rest of the UI
            panel._selfHidden = nil
            panel:setVisible(true)
        end
    elseif not panel:getIsVisible() then
        endFocus(panel)
        -- hidden by someone else: wait while vanilla holds it, otherwise show it again (Workshop report 2026-11-05)
        if not bar.hidden and not heldByVanilla(panel) then panel:setVisible(true) end
    end
end

function DockPanel:prerender()
    if getSpecificPlayer(0) == nil then
        hide(self, true) -- back at the main menu the UIManager element survives
        return
    end
    poll(false)
    if self._kb and (Focus == nil or Focus.root ~= self) then endFocus(self) end
    if self._joy and not Focus.holdsJoypad(self) then endFocus(self) end
    if bar.hidden and not bar.peek then -- vanilla showed it again, or the session just ended
        hide(self, false)
        return
    end
    if not self:getIsVisible() then return end
    clamp(self)
    updateTip(self)
    -- rev 27: idle opacity, full while the dock is in use (children draw after this, with the same value)
    alpha = idleAlpha
    if alpha < 1 then
        local mx, my = getMouseX() - self:getAbsoluteX(), getMouseY() - self:getAbsoluteY()
        if self._down or self._kb or self._joy or (self._menu and self._menu:getIsVisible())
            or (mx >= 0 and my >= 0 and mx < self.width and my < self.height) then
            alpha = 1
        end
    end
    local c = self.theme.colors
    Skin.fill(self, 0, 0, self.width, self.height, c.surface, nil, alpha)
    Skin.border(self, 0, 0, self.width, self.height, c.border, nil, alpha)
end

-- collapsed shell: one dot if anything is pending (counts are never summed), warn frame + chip
function DockPanel:render()
    if bar.hidden and not bar.peek then return end -- the engine finishes the frame in which prerender hid it
    if self.collapsed and hasHandle() then
        local anyPending, anyWarn = false, false
        for i = 1, #shown do
            local spec = shown[i].spec
            if not anyPending and pending(badgeOf(spec)) then anyPending = true end
            if not anyWarn and stateOf(spec) == "warn" then anyWarn = true end
        end
        local c = self.theme.colors
        if anyWarn then
            Skin.border(self, 0, 0, self.width, self.height, c.errorText)
            drawWarnChip(self, self.height, c)
        end
        if anyPending then Skin.dot(self, self.width - DOT - 2, 2, DOT, c.errorText, c.surface) end
    end
    if Focus and Focus.root == self then Focus.render(self, self.theme) end
end

-- x, y = home (see "layout"): the panel's top-left for the default column, so older records still fit
function DockPanel:SaveLayout(name, layout)
    local hx, hy = homeOf(self)
    layout.x = hx
    layout.y = hy
    -- a focus session expands temporarily; save the state the player chose
    layout.collapsed = tostring((self._wasCollapsed or self.collapsed) == true)
end

function DockPanel:RestoreLayout(name, layout)
    if layout.collapsed == "true" or layout.collapsed == "false" then
        self.collapsed = layout.collapsed == "true"
        relayout(self)
    end
    local x, y = tonumber(layout.x), tonumber(layout.y)
    if x and y then setHome(self, x, y) end
    regrow(self)
    clamp(self)
end

-- UI.Focus root: one group of the visible entry buttons, then the handle when the settings window exists
-- (rev 27: activating it opens the window; without the window the handle is not a target, as before)
function DockPanel:keyboardTargets()
    local controls, n = self._focusControls, 0
    for i = 1, #shown do
        local b = shown[i].button
        if b and b:getIsVisible() then
            n = n + 1
            controls[n] = b
        end
    end
    self._handleStop = Settings ~= nil and self.handle:getIsVisible()
    if self._handleStop then
        n = n + 1
        controls[n] = self.handle
    end
    for i = #controls, n + 1, -1 do controls[i] = nil end
    if n == 0 then return nil end
    return self._focusList
end

-- presses only during a hotkey session (else Tab would start a ring on the dock); releases and
-- isKeyConsumed always answer the shared ledger so the Esc that ended a session never leaks
function DockPanel:onKeyPress(key) if Focus and self._kb then Focus.onKeyPress(self, key) end end
function DockPanel:onKeyRepeat(key) if Focus and self._kb then Focus.onKeyRepeat(self, key) end end
function DockPanel:onKeyRelease(key) if Focus then Focus.onKeyRelease(self, key) end end
function DockPanel:isKeyConsumed(key) return Focus ~= nil and Focus.isKeyConsumed(self, key) end

-- Esc (keyboard) and B (joypad) both end the session; always true so Focus never closes the dock
function DockPanel:onEscape()
    endFocus(self)
    return true
end

function DockPanel:onJoypadDown(button, joypadData) if Focus then Focus.onJoypadDown(self, button, joypadData) end end
function DockPanel:onJoypadDirUp(joypadData) if Focus then Focus.onJoypadDir(self, "up", joypadData) end end
function DockPanel:onJoypadDirDown(joypadData) if Focus then Focus.onJoypadDir(self, "down", joypadData) end end
function DockPanel:onJoypadDirLeft(joypadData) if Focus then Focus.onJoypadDir(self, "left", joypadData) end end
function DockPanel:onJoypadDirRight(joypadData) if Focus then Focus.onJoypadDir(self, "right", joypadData) end end
function DockPanel:onJoypadBeforeDeactivate(joypadData) endFocus(self) end

-- ---------- public API ----------

-- false comes with a second value, the reason (rev 27); older revisions return false alone
function Dock.register(spec)
    local reason = invalidReason(spec)
    if reason then return false, reason end
    local rec = records[spec.id]
    if rec == nil then
        rec = {}
        records[spec.id] = rec
    end
    rec.spec = spec
    rec.tex, rec.badgeN = nil, nil -- icon or badge source may have changed
    resort()
    dirty = true
    return true
end

function Dock.unregister(id)
    local rec = records[id]
    if rec == nil then return end
    records[id] = nil
    resort()
    if rec.button then
        rec.button:setVisible(false)
        if panel then panel:removeChild(rec.button) end
        rec.button = nil
    end
    if panel then
        evaluate() -- before the first panel, isAvailable could cache defaults before vanilla loads options
        relayout(panel)
        if not hasAny() then hide(panel, true) end
    end
    dirty = true
end

function Dock.refresh()
    dirty = true
end

function Dock.isDocked(id)
    local rec = records[id]
    return rec ~= nil and panel ~= nil and getSpecificPlayer(0) ~= nil and truthy(rec.spec.isAvailable, true)
end

function Dock._resetForTests()
    if panel then
        hideTip(panel)
        panel:removeFromUIManager()
        if bar.release then bar.release:removeFromUIManager() end
    end
    if Settings then Settings._resetForTests() end
    records, sorted, shown, listed, panel = {}, {}, {}, {}, nil
    hidden, hiddenOrder, hiddenLoaded, hiddenCount, listRev = {}, {}, false, 0, 0
    prefsSnapshot = nil
    idleAlpha, alpha = 1, 1
    bar.hidden, bar.peek, bar.armed = false, false, nil
    dirty, nextPoll = true, 0
    mascotProbed, mascotSleep, mascotAwake, fontH = false, nil, nil, nil
    spiffoProbed, spiffoTex, spiffoScale = false, nil, 1
end

-- ---------- events ----------

-- Default key: . (PERIOD). Four checks, all clear: unbound in vanilla keyBinding.lua (also not
-- ISSearchManager's END bind); no raw-key test in vanilla Lua or the decompiled Java; no family mod
-- uses it (MiniMap / ' ;, Economy [, DevProfiler \); the only local Workshop hit is an inert dev tool.
-- HOME/END/PRIOR/NEXT stay free: they are in-panel Focus navigation keys.
local function initBinds()
    if type(keyBinding) ~= "table" then return end
    table.insert(keyBinding, { value = "[MinidoracatUI]" })
    table.insert(keyBinding, { value = BIND, key = Keyboard.KEY_PERIOD })
end

-- modifiers included: with Shift+. bound, . alone does nothing
local function isBound(key)
    return getCore():isKey(BIND, key)
end

-- OnKeyPressed fires on release (GameKeyboard.java:36-52), when Shift, Ctrl or Alt may be up already: remember that
-- the press matched
local function onKeyStartPressed(key)
    if key == nil or key == 0 then return end
    local ok, bound = pcall(isBound, key)
    if ok and bound then bar.armed = key end
end

-- the player turned the dock off: open it for the session the caller starts next. false = it stays closed
function bar.openForSession(p)
    if not bar.hidden or bar.allUIHidden() then return false end
    bar.peek = true
    p._selfHidden = true
    poll(true)
    bar.peek = p:getIsVisible() -- the last entry may have gone away just now
    return bar.peek
end

local function onKeyPressed(key)
    if key == nil or key == 0 then return end
    local armed = key == bar.armed
    if armed then bar.armed = nil end
    local ok, bound = pcall(isBound, key)
    if not armed and (not ok or not bound) then return end
    local p = panel
    if p == nil or not hasAny() then return end
    if Focus == nil then
        if p:getIsVisible() and hasHandle() then toggleCollapsed(p) end
        return
    end
    if p._kb then
        endFocus(p)
        return
    end
    endFocus(p) -- a joypad session, if any
    if (bar.hidden or not p:getIsVisible()) and not bar.openForSession(p) then return end
    beginFocus(p)
    p._kb = true
    Focus.onFocus(p)
    local first = shown[1] and shown[1].button or p.handle -- no visible entry: only the handle (settings)
    if first then Focus.focusControl(first, true) end
end

local function openForJoypad(playerNum)
    local p = panel
    if Focus == nil or p == nil or not hasAny() then return end
    endFocus(p) -- a keyboard session, if any
    if (bar.hidden or not p:getIsVisible()) and not bar.openForSession(p) then return end
    beginFocus(p)
    p._joy = true
    Focus.takeJoypad(p, playerNum)
end

-- Joypad entry: joypad players open the world context menu with X (ISButtonPrompt.lua:166-191,
-- which probes with test=true first, :1115); the event fires at ISWorldObjectContextMenu.lua:213.
-- Only joypad players see the option (JoypadState pattern of ISVehicleMenu.lua:23-24).
local function onFillWorldMenu(playerNum, context, worldobjects, test)
    if playerNum ~= 0 or Focus == nil then return end
    if not (JoypadState and JoypadState.players and JoypadState.players[playerNum + 1]) then return end
    if panel == nil or not hasAny() then return end
    if not panel:getIsVisible() and (not bar.hidden or bar.allUIHidden()) then return end
    if test then return ISWorldObjectContextMenu.setTest() end -- ISBBQMenu.lua:9
    context:addOption(getText("IGUI_MinidoracatUI_Dock_Open"), playerNum, openForJoypad)
end

-- also while the game is paused (GameWindow.java:351-363, IngameState.java:1338)
local function onTick()
    -- not throttled: all UI off and on again between two polls must not bring back a dock that was only open for a moment
    if bar.peek and panel and not panel:getIsVisible() then endFocus(panel) end
    -- the release went to a text box or a window: OnKeyPressed never came
    if bar.armed and not GameKeyboard.isKeyDownRaw(bar.armed) then bar.armed = nil end
    bar.awaitRelease()
    poll(false)
end

local function onGameStart()
    poll(true)
    bar.hangTips()
end

-- default first, then the layout saved for the new resolution (if any)
local function onResolutionChange()
    local p = panel
    if p == nil then return end
    applyDefault(p)
    if layoutRegistered() and ISLayoutManager.TryRestore then pcall(ISLayoutManager.TryRestore, LAYOUT_KEY) end
    clamp(p)
end

local function on(name, fn)
    local event = Events and Events[name]
    if event and event.Add then event.Add(fn) end
end

on("OnGameBoot", initBinds)
on("OnKeyStartPressed", onKeyStartPressed)
on("OnKeyPressed", onKeyPressed)
on("OnFillWorldObjectContextMenu", onFillWorldMenu)
on("OnTickEvenPaused", onTick)
on("OnGameStart", onGameStart)
on("OnMainMenuEnter", bar.hangTips)
on("OnResolutionChange", onResolutionChange)

UI.Dock = Dock
UI.CAPABILITIES.dock = true
UI.CAPABILITIES.dockPrefs = true -- rev 27: players hide entries and set the idle opacity in the dock itself

return Dock
