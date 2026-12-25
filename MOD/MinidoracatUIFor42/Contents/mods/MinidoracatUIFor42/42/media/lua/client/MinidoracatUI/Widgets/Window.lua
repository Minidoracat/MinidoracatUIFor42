-- MinidoracatUI Widgets/Window — 現代視窗與模態對話框（API rev 7）：Window／Dialog。
--
-- Window 取代 ISCollapsableWindow 的外觀：surface 圓角本體＋roundTop 標題列、標題列拖曳
-- （setCapture 五件套，同 FloatButton）、可選右下角縮放把手、關閉鈕；每幀 clamp 回螢幕。
-- 相容原版 ISLayoutManager.RegisterWindow(name, Class, instance)：存讀回呼在第二參數，
-- 以 funcs.SaveLayout/RestoreLayout(target, name, layout) 呼叫（ISLayoutManager.lua:6-13,99-113），
-- 所以 Window 的同名方法即可直接當 funcs 傳入。
--
-- rev 10：Window 是 Focus 的 root（MinidoracatUI/Focus.lua）——鍵盤 Tab／方向鍵／Enter 與手把
-- 方向鍵／A／B／LB／RB 操作視窗內的框架控制項；預設目標依閱讀順序自動找（keyboardTargets 可覆寫）。
-- 顯示時若玩家正用手把就接手手把焦點，隱藏時還原原本的焦點。
--
-- Dialog 取代 ISModalDialog：全螢幕吃滑鼠的 guard＋置中 Window；結果回呼只呼叫一次。
-- Enter／Esc 走原生 key 事件（setWantKeyEvents＋isKeyConsumed/onKeyRelease，同原版
-- ISBuildWindow.lua:16-21,355；UIElement.java:2174-2217），不 monkeypatch。手把 A＝焦點下的按鈕
-- （預設「確認」，danger 框預設「取消」）、B＝取消。
--
-- 載入順序：Dialog 依賴 Controls 的 Button／TextField 與共用斷行 TextWrap——本檔開頭自行 pcall
-- require，不靠檔名排序。兩者任一缺席時 Window 照常提供，只有 CAPABILITIES.dialog 維持 false；
-- Focus 缺席時 Window／Dialog 照常，只是沒有鍵盤導覽與手把。
--
-- rev 18：opts.opaque＝true 時本體（含內容區與標題列底）用 theme 的 surface 色、alpha 改成 1，不乘
-- theme.alpha——視窗疊在別的視窗上時底下的字完全看不到（CAPABILITIES.opaqueWindow）。標題列的
-- surfaceTitle 疊層、邊框照舊。子元件畫在不透明本體上，不必各自改；Dialog.show 同樣收 opaque。
-- 視窗裡控制項開出的彈出清單（Dropdown 等）開啟時看所在頂層視窗的 opaque，跟著不透明（opaquePopup）。
--
-- rev 26：Dialog.show 的 opts.modal＝false 不鋪 guard（滑鼠照常給遊戲：攻擊、瞄準），Enter 只在焦點框
-- 亮著時收；opts.anchor＝"mouse" 框的中心對準游標、夾在畫面內，夾到下緣時放到游標上方
-- （CAPABILITIES.dialogModeless）。
--
-- rev 31：Dialog 框寬放得下按鈕列——沒給 width 時預設寬跟字高放大，consumer 的 width 只當下限，
-- 最多畫面寬；畫面寬也放不下就上下疊（取消在上）。框比畫面高時內文截到放得下的行數、最後一行接
-- "..."，按鈕留在畫面內。danger 框的手把預設焦點在「取消」（CAPABILITIES.dialogFit）。
--
-- rev 34：有取消鈕的 danger 模態框，鍵盤滑鼠玩家開窗時焦點框也亮在「取消」（有輸入框時文字焦點仍在
-- 輸入框），Enter／Space 只有焦點框亮在「確認」時才確認（CAPABILITIES.dialogDangerCancel）。
-- 非模態、單鈕、非 danger 的框不變。

if not (MinidoracatUI and MinidoracatUI.v1) then
    pcall(require, "MinidoracatUI/V1")
end

local UI = MinidoracatUI and MinidoracatUI.v1
if not (UI and UI.API_MAJOR == 1 and UI.Skin and UI.Theme and UI.Icons) or not ISPanel then
    return -- 核心缺席：不掛能力（consumer 以 CAPABILITIES.window／dialog 探測）
end

if not (UI.Button and UI.TextField) then
    pcall(require, "MinidoracatUI/Widgets/Controls")
end
if not UI.Focus then
    pcall(require, "MinidoracatUI/Focus")
end
local Focus = UI.Focus
local wrapOK, TextWrap = pcall(require, "MinidoracatUI/TextWrap")
TextWrap = wrapOK and type(TextWrap) == "table" and TextWrap or nil

local Skin = UI.Skin
local Icons = UI.Icons

local DEFAULT_MIN_WIDTH = 240
local DEFAULT_MIN_HEIGHT = 160
local CLOSE_ICON = 14
local GRIP_SIZE = 12
local TITLE_PAD = 8
local TITLE_ICON = 16

-- rev 11 theme.alpha：chrome（fill／border）乘它，文字與 icon 不乘（約定見 V1.lua Theme 段）。
-- Dialog 的全螢幕遮罩刻意不乘（模態遮罩不隨面板變淡）。
local function chromeAlpha(theme)
    local a = theme.alpha
    return type(a) == "number" and a or 1
end

-- rev 14：標題列圖示可傳 Texture（原色，例如物品圖示）；pcall 具名函式，不建 per-frame closure。
-- 照原圖比例縮進方框、置中（裁過透明邊的物品圖示不拉成正方形；同 Controls.lua drawTextureIcon）
local function drawTextureIcon(el, texture, x, y, size)
    el:drawTextureScaledAspect(texture, x, y, size, size, 1, 1, 1, 1)
end

-- 回 true＝已畫：字串走 Icons（以標題字色染色），其他非 nil 值當 Texture 原色畫
local function drawTitleIcon(win, icon, x, y, size, color)
    if type(icon) == "string" then
        return Icons.draw(win, icon, x, y, size, color)
    end
    return pcall(drawTextureIcon, win, icon, x, y, size)
end

-- ============================================================
-- Window
-- ============================================================

local Window = ISPanel:derive("MinidoracatUIWindow")

local function closeRect(win)
    local size = win._titleH
    return win.width - size, 0, size, size
end

local function inClose(win, x, y)
    if not win.closable then
        return false
    end
    local cx, cy, cw, ch = closeRect(win)
    return x >= cx and x < cx + cw and y >= cy and y < cy + ch
end

local function inGrip(win, x, y)
    return win.resizable and x >= win.width - GRIP_SIZE and y >= win.height - GRIP_SIZE
end

-- 回 true＝尺寸有變（已呼叫 onResize）
local function applySize(win, width, height)
    width = math.max(win.minWidth, math.floor(width))
    height = math.max(win.minHeight, math.floor(height))
    if width == win.width and height == win.height then
        return false
    end
    win:setWidth(width)
    win:setHeight(height)
    if win.onResize then
        win.onResize(win, width, height)
    end
    return true
end

-- 每幀夾回螢幕。可縮放的視窗比螢幕寬或高時先縮到螢幕大小（不小於 minWidth／minHeight，照常呼叫 onResize）：
-- 右下角把手留在畫面外就縮不回來。還是比螢幕大（不可縮放，或下限比螢幕大）時一律從右、下超出，標題列留在畫面內；
-- 不可縮放的視窗框架不改尺寸（內容版面是 consumer 的），寬高由 consumer 夾在螢幕內（ARCHITECTURE §3.7 Window）。
local function clampToScreen(win)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    if win.resizable and (win.width > sw or win.height > sh) then
        applySize(win, math.min(win.width, sw), math.min(win.height, sh))
    end
    local x = math.max(0, math.min(win:getX(), sw - win.width))
    local y = math.max(0, math.min(win:getY(), sh - win.height))
    if x ~= win:getX() then win:setX(x) end
    if y ~= win:getY() then win:setY(y) end
end

local function validMinimum(value)
    return value == nil or (type(value) == "number" and value > 0 and value % 1 == 0)
end

function Window:setMinSize(width, height)
    if not self.resizable or (width == nil and height == nil)
            or not validMinimum(width) or not validMinimum(height) then
        return false
    end
    self.minWidth = width or self.minWidth
    self.minHeight = height or self.minHeight
    if self.width < self.minWidth or self.height < self.minHeight then
        applySize(self, self.width, self.height)
        clampToScreen(self)
    end
    return true
end

function Window:titleBarHeight()
    return self._titleH
end

function Window:contentTop()
    return self._titleH
end

function Window:setTitle(title)
    self.title = title or ""
end

-- 標題截到關閉鈕（不可關閉時到右留白）之前、接 "..."。標題、寬度、起點、字型或 closable 變了才重算
-- （每幀只比五個值）：consumer 也可能直接改 win.title。
local function fitTitle(win, x)
    local title, width, font, closable = win.title, win.width, win.font, win.closable
    if title ~= win._fitSrc or width ~= win._fitWidth or x ~= win._fitX or font ~= win._fitFont
            or closable ~= win._fitClosable then
        win._fitSrc, win._fitWidth, win._fitX, win._fitFont, win._fitClosable = title, width, x, font, closable
        local right = closable and width - win._titleH or width - TITLE_PAD
        win._fitTitle = UI.Text.fit(title, right - x, font)
    end
    return win._fitTitle
end

function Window:prerender()
    if self.isCollapsed then
        return
    end
    clampToScreen(self)
    local colors = self.theme.colors
    local w, titleH = self.width, self._titleH
    local ca = chromeAlpha(self.theme)
    local shape = Skin.shapeOf(self.theme, "panel") -- rev 15：本體與標題列跟著 theme.radius（沒設＝rev 14 外觀）
    if self.opaque == true and colors.surface then
        Skin.solidFill(self, 0, 0, w, self.height, colors.surface, shape) -- rev 18：alpha 1，每幀讀 theme 色
    else
        Skin.fill(self, 0, 0, w, self.height, colors.surface, shape, ca)
    end
    Skin.fill(self, 0, 0, w, titleH, colors.surfaceTitle, Skin.shapeOf(self.theme, "title"), ca)

    local x = TITLE_PAD
    local textColor = colors.titleText or colors.text -- rev 14 token；theme 不是 create 建的退回 text
    if self.icon and drawTitleIcon(self, self.icon, x, math.floor((titleH - TITLE_ICON) / 2),
            TITLE_ICON, textColor) then
        x = x + TITLE_ICON + 6
    end
    self:drawText(fitTitle(self, x), x, math.floor((titleH - self._fontH) / 2),
        textColor.r, textColor.g, textColor.b, textColor.a or 1, self.font)
end

-- 邊框、關閉鈕、縮放把手畫在 children 之後（UIElement.render：prerender → children → render）
function Window:render()
    if self.isCollapsed then
        return
    end
    local colors = self.theme.colors
    local ca = chromeAlpha(self.theme)
    Skin.border(self, 0, 0, self.width, self.height, colors.border, Skin.shapeOf(self.theme, "panel"), ca)

    if self.closable then
        local cx, cy, cw, ch = closeRect(self)
        local hovered = self:isMouseOver() and inClose(self, self:getMouseX(), self:getMouseY())
        if hovered then
            Skin.fill(self, cx + 3, cy + 3, cw - 6, ch - 6, colors.hover, Skin.shapeOf(self.theme, "control"), ca)
        end
        local c = hovered and (colors.titleText or colors.text) or (colors.titleMuted or colors.textMuted)
        if not Icons.draw(self, "close", cx + math.floor((cw - CLOSE_ICON) / 2),
                cy + math.floor((ch - CLOSE_ICON) / 2), CLOSE_ICON, c) then
            self:drawTextCentre("x", cx + cw / 2, cy + math.floor((ch - self._fontH) / 2),
                c.r, c.g, c.b, c.a or 1, self.font)
        end
    end

    if self.resizable then
        -- 右下角三角點陣把手（2x2 點，零配置）
        local c = colors.textFaint
        for row = 0, 2 do
            for col = 0, row do
                self:drawRect(self.width - 5 - col * 4, self.height - 13 + row * 4, 2, 2,
                    c.a or 1, c.r, c.g, c.b)
            end
        end
    end
    if Focus then
        Focus.render(self, self.theme) -- 子元件之後畫：焦點框蓋在它標示的控制項上
    end
end

-- ===== 拖曳／縮放（setCapture 五件套：拖出視窗外仍收 Move/Up）=====

local function beginDrag(win, mode)
    win._drag = mode
    win._downX, win._downY = getMouseX(), getMouseY()
    win._origX, win._origY = win:getX(), win:getY()
    win._origW, win._origH = win.width, win.height
    win:setCapture(true)
end

function Window:onMouseDown(x, y)
    if not self:getIsVisible() then
        return false
    end
    self:bringToTop()
    if inClose(self, x, y) then
        self._closeDown = true
        return true
    end
    if inGrip(self, x, y) then
        beginDrag(self, "resize")
    elseif y < self._titleH then
        beginDrag(self, "move")
    end
    return true
end

-- rev 18：子元件蓋住右下角時，引擎先把按下派給子元件；子元件回 true 就不呼叫本視窗的 onMouseDown、
-- 只呼叫 onMouseDownOutside（UIElement.java:1069-1112）。把手在這裡也接得到。視窗外的點（例如右下方）
-- 也會讓 inGrip 成立，所以先確認座標在視窗內；其他情況回 false（引擎在這條路徑上照樣當作已處理）。
function Window:onMouseDownOutside(x, y)
    if self._drag or not self:getIsVisible() or self.isCollapsed then
        return false
    end
    if x < 0 or y < 0 or x >= self.width or y >= self.height or not inGrip(self, x, y) then
        return false
    end
    self:bringToTop()
    beginDrag(self, "resize")
    return true
end

local function dragWindow(win)
    local mode = win._drag
    if not mode then
        return false
    end
    local dx, dy = getMouseX() - win._downX, getMouseY() - win._downY
    if mode == "move" then
        win:setX(win._origX + dx)
        win:setY(win._origY + dy)
    else
        applySize(win, win._origW + dx, win._origH + dy)
    end
    return true
end

local function releaseWindow(win, x, y, inside)
    local closeDown = win._closeDown
    win._closeDown = nil
    if win._drag then
        win._drag = nil
        win:setCapture(false)
        clampToScreen(win)
        return true
    end
    if closeDown and inside and inClose(win, x, y) then
        win:close()
    end
    return true
end

function Window:onMouseMove(dx, dy) dragWindow(self) return true end
function Window:onMouseMoveOutside(dx, dy) return dragWindow(self) end
function Window:onMouseUp(x, y) return releaseWindow(self, x, y, true) end
function Window:onMouseUpOutside(x, y) return releaseWindow(self, x, y, false) end

function Window:close()
    if self._drag then
        self._drag = nil
        self:setCapture(false)
    end
    self:setVisible(false)
    if self.onClose then
        self.onClose(self)
    end
end

-- ===== 焦點（rev 10）：Window 是 Focus 的 root =====

-- 預設目標：視窗內可見的框架控制項，依閱讀順序（consumer 可在實例上覆寫 keyboardTargets）
function Window:keyboardTargets()
    return Focus and Focus.collectTargets(self) or nil
end

function Window:onKeyPress(key) if Focus then Focus.onKeyPress(self, key) end end
function Window:onKeyRepeat(key) if Focus and not self._awaitingInput then Focus.onKeyRepeat(self, key) end end
function Window:onKeyRelease(key) if Focus and not self._awaitingInput then Focus.onKeyRelease(self, key) end end
-- 被動時連共用帳本都不讀，否則上層會截斷原視窗的連發與放開。
function Window:isKeyConsumed(key)
    return not self._awaitingInput and Focus ~= nil and Focus.isKeyConsumed(self, key)
end
function Window:onFocus(x, y)
    -- 引擎先派這裡，再派子元件；使用端也可能不帶座標直接呼叫。
    if self._awaitingInput and x ~= nil and y ~= nil and inClose(self, x, y) then return end
    if Focus then Focus.onFocus(self) end
end

function Window:onJoypadDown(button, joypadData) if Focus then Focus.onJoypadDown(self, button, joypadData) end end
function Window:onJoypadDirUp(joypadData) if Focus then Focus.onJoypadDir(self, "up", joypadData) end end
function Window:onJoypadDirDown(joypadData) if Focus then Focus.onJoypadDir(self, "down", joypadData) end end
function Window:onJoypadDirLeft(joypadData) if Focus then Focus.onJoypadDir(self, "left", joypadData) end end
function Window:onJoypadDirRight(joypadData) if Focus then Focus.onJoypadDir(self, "right", joypadData) end end

-- 手把斷線（JoyPadSetup.lua onJoypadBeforeDeactivate 轉給目前焦點）：還原焦點、收掉焦點框
function Window:onJoypadBeforeDeactivate(joypadData)
    if Focus then
        Focus.releaseJoypad(self)
        Focus.clear(self)
    end
end

-- 手把 LB／RB：切換視窗內第一個分頁列
function Window:onFocusShoulder(delta)
    local list = self:keyboardTargets()
    if type(list) ~= "table" then return end
    for i = 1, #list do
        local c = list[i].control
        if type(c) == "table" and c.selectRelative then
            c:selectRelative(delta)
            return
        end
    end
end

-- 顯示／加入 UIManager 時成為作用中的 root（下一次 Tab 屬於它），玩家用手把就接手手把焦點；
-- 隱藏時還原原本的手把焦點並收掉焦點框與輸入框的文字焦點
local function onShown(win)
    if win._passive then
        -- 原版隱藏全介面不經 Lua setVisible，顯示時也要清掉自己的舊焦點。
        if Focus.root == win then Focus.clear(win) end
        if win._focusJoyPlayer ~= nil then Focus.releaseJoypad(win) end
        win._awaitingInput = true
        if Focus.activeRoot == win then Focus.activeRoot = nil end
        return
    end
    if Focus then
        Focus.onFocus(win)
        Focus.takeJoypad(win, 0)
    end
end

function Window:setVisible(visible)
    local was = self.javaObject ~= nil and self:getIsVisible()
    ISPanel.setVisible(self, visible)
    if was == (visible == true) then
        return
    end
    if visible then
        onShown(self)
    elseif Focus and not self._awaitingInput then
        Focus.releaseJoypad(self)
        Focus.clear(self)
    end
end

function Window:addToUIManager()
    ISPanel.addToUIManager(self)
    if self:getIsVisible() then
        onShown(self)
    end
end

-- ===== ISLayoutManager 相容（RegisterWindow(name, UI.Window, win)）=====

function Window:SaveLayout(name, layout)
    layout.x = self:getX()
    layout.y = self:getY()
    if self.resizable then
        layout.width = self.width
        layout.height = self.height
    end
end

function Window:RestoreLayout(name, layout)
    -- 原版 setX/Y 會用當下的寬高夾住位置，還原較小的視窗時先套尺寸。
    local width, height = tonumber(layout.width), tonumber(layout.height)
    if self.resizable and width and height then
        applySize(self, width, height)
    end
    local x, y = tonumber(layout.x), tonumber(layout.y)
    if x and y then
        self:setX(x)
        self:setY(y)
    end
    clampToScreen(self)
end

local function newWindow(class, opts)
    opts = opts or {}
    local font = opts.font or (opts.theme and opts.theme.font) or UIFont.Small
    local fontH = getTextManager():getFontHeight(font)
    local minWidth = opts.minWidth or DEFAULT_MIN_WIDTH
    local minHeight = opts.minHeight or DEFAULT_MIN_HEIGHT
    local resizable = opts.resizable == true
    local width, height = opts.width or minWidth, opts.height or minHeight
    if resizable then
        width, height = math.max(minWidth, width), math.max(minHeight, height)
    end
    local o = ISPanel.new(class, opts.x or 0, opts.y or 0, width, height)
    o.background = false
    o.moveWithMouse = false
    o.theme = opts.theme or UI.Theme.create()
    o.font = font
    o.title = opts.title or ""
    o.icon = opts.icon
    o.resizable = resizable
    o.minWidth = minWidth
    o.minHeight = minHeight
    o.closable = opts.closable ~= false
    o.onClose = opts.onClose
    o.onResize = opts.onResize
    o.opaque = opts.opaque == true
    o._fontH = fontH
    o._titleH = math.max(24, fontH + 10)
    if Focus then
        if opts.passive == true then o._passive, o._awaitingInput = true, true end
        o:setWantKeyEvents(true) -- 只有 top-level 會收到 key 事件（UIManager.java:1435-1466）
    end
    o:initialise()
    -- Toggle UI 用型別與 name 比對；同型視窗沒名字會把已關閉的另一扇窗顯示出來。
    o.name = o.ID
    return o
end

-- opts: x, y, width, height, title, icon?（Icons key 或 Texture，rev 14）, theme?, font?, resizable?, minWidth?, minHeight?,
--       closable?（預設 true）, onClose(win)?, onResize(win, w, h)?, opaque?（rev 18：本體不透明，預設 false）
-- 回傳已 initialise 的實例；consumer 自行 addToUIManager。
function Window.new(opts)
    return newWindow(Window, opts)
end

UI.Window = Window
UI.CAPABILITIES.window = true
UI.CAPABILITIES.windowMinSize = true
UI.CAPABILITIES.windowPassive = Focus ~= nil
UI.CAPABILITIES.opaqueWindow = true -- rev 18：Window.new／Dialog.show 的 opts.opaque

-- ============================================================
-- Dialog
-- ============================================================

local Button, TextField = UI.Button, UI.TextField
if not (Button and TextField and TextWrap) then
    return Window -- Controls 或 TextWrap 缺席：只提供 Window，dialog 能力維持 false
end

local DIALOG_WIDTH = 360 -- 字高 <= BASE_FONT_H 時的預設寬；更大時內寬照字高等比放大（rev 31，同 Toast 寬度）
local BASE_FONT_H = 16 -- 原版字型大小 1 的字高
local DIALOG_PAD = 12
local BUTTON_MIN_WIDTH = 80
local BUTTON_GAP = 8
local MAX_WRAP_UNITS = 4096
local GUARD_COLOR = { r = 0, g = 0, b = 0, a = 0.5 }
local ANCHOR_GAP = 10 -- anchor = "mouse" 改放到游標上方時，框的下緣與游標的距離

local KEY_ESCAPE = Keyboard and Keyboard.KEY_ESCAPE or 1
local KEY_ENTER = Keyboard and Keyboard.KEY_RETURN or 28
local KEY_NUMPAD_ENTER = Keyboard and Keyboard.KEY_NUMPADENTER or 156
local KEY_SPACE = Keyboard and Keyboard.KEY_SPACE or 57

local Dialog = {}
local current = nil

-- 全螢幕 guard：吃掉所有滑鼠事件、半透明黑底（只有模態框有；rev 26 的 opts.modal = false 不建）
local Guard = ISPanel:derive("MinidoracatUIDialogGuard")

function Guard:prerender()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    if self.width ~= sw or self.height ~= sh then
        self:setWidth(sw)
        self:setHeight(sh)
    end
    self:drawRect(0, 0, sw, sh, GUARD_COLOR.a, GUARD_COLOR.r, GUARD_COLOR.g, GUARD_COLOR.b)
end

function Guard:render() end
function Guard:onMouseDown() return true end
function Guard:onMouseUp() return true end
function Guard:onRightMouseDown() return true end
function Guard:onRightMouseUp() return true end
function Guard:onMouseMove() return true end
function Guard:onMouseWheel() return true end

-- 內文：多行文字（建構時換行，prerender 只畫）
local Body = ISPanel:derive("MinidoracatUIDialogBody")

function Body:prerender()
    if self.isCollapsed then
        return
    end
    local c = self.color
    local lines = self.lines
    for i = 1, #lines do
        self:drawText(lines[i], 0, (i - 1) * self.lineHeight, c.r, c.g, c.b, c.a or 1, self.font)
    end
end

-- 依 "\n" 分段，每段走共用斷行（中日文逐字斷、拉丁文不切單字、句讀禁則）；空段落是空行
local function wrapText(text, maxWidth, font)
    return TextWrap.lines(string.sub(text or "", 1, MAX_WRAP_UNITS), maxWidth, font)
end

-- 唯一收尾路徑：按鈕、關閉鈕、Enter/Esc、Dialog.close 全走這裡；_done 保證只回呼一次。
-- current 先清成 nil、視窗先收掉再回呼：consumer 會在 onResult 裡開下一個框，新框要記成 current
local function finish(dialog, ok)
    if dialog._done then
        return
    end
    dialog._done = true
    if current == dialog then
        current = nil
    end
    local text = nil
    if dialog._input then
        text = dialog._input:getText()
        dialog._input._entry:unfocus()
    end
    dialog:setVisible(false)
    local guard = dialog._guard
    if guard then
        guard:setVisible(false)
        guard:removeFromUIManager()
    end
    dialog:removeFromUIManager()
    if dialog._onResult then
        dialog._onResult(ok, text)
    end
end

-- 焦點框亮在這個框的控制項上時回那個控制項（滑鼠點出來、不畫框的焦點不算）
local function litControl(dialog)
    if not (Focus and Focus.root == dialog) then
        return nil
    end
    local c = Focus.focused()
    if c ~= nil and Focus.isKeyboardFocused(c) then
        return c
    end
    return nil
end

-- rev 34：只把焦點框移到「取消」，不按它。文字焦點要自己放：Focus 只代放它認領過的輸入框
local function lightCancel(dialog)
    if dialog._input then
        dialog._input._entry:unfocus()
    end
    if Focus then
        Focus.focusControl(dialog._cancel, true)
    end
end

local DialogWindow = Window:derive("MinidoracatUIDialog")

-- 按下與放開配對才算：避免「consumer 在 Enter 按下時開窗、放開瞬間就被確認」。
-- 其他鍵交給 Focus（Tab 在按鈕與輸入框之間走）。
-- 非模態（rev 26）：Enter 只在按下時焦點框亮著才收，否則整次按鍵（按下、按住、放開）都交給遊戲——
-- Enter 是原版開聊天的鍵（keyBinding.lua:320-321），框不擋操作時玩家可能正要打字。每次按下都重新判定，
-- 沒收到的放開（例如被上層元件消耗）不會讓之後的 Enter 被吃掉。
function DialogWindow:onKeyPress(key)
    if key == KEY_ESCAPE then
        self._escDown = true
    elseif key == KEY_ENTER or key == KEY_NUMPAD_ENTER then
        self._enterOn, self._enterKey = litControl(self), key
        self._enterDown = self._modal or self._enterOn ~= nil
    elseif Focus then
        if self._safeEnter and key == KEY_SPACE and litControl(self) == nil then
            -- 滑鼠點過框只收掉焦點框，Focus 還記著原來那顆：不讓 Space 按到看不見的「確認」
            lightCancel(self)
            Focus.eat(key)
        else
            Focus.onKeyPress(self, key)
        end
    end
end

function DialogWindow:onKeyRelease(key)
    if key == KEY_ESCAPE and self._escDown then
        finish(self, false)
    elseif (key == KEY_ENTER or key == KEY_NUMPAD_ENTER) and self._enterDown then
        -- 焦點框在某顆按鈕上（例如 Tab 到「取消」）時 Enter 按那一顆；沒有焦點框時模態框＝確認，
        -- 非模態框不做事（按下時亮著、放開前框不見了）。_safeEnter 的框要按下與放開是同一顆 Enter、
        -- 焦點框都亮在同一顆按鈕上才按它；不然（點過框的空白處、輸入框按過 Esc、按住時移了焦點框、
        -- 放開的是開窗那顆 Enter）這次只把焦點框放回「取消」
        local c, on = litControl(self), self._enterOn
        self._enterOn = nil
        if self._safeEnter and (c == nil or c ~= on or key ~= self._enterKey or not c.forceClick) then
            lightCancel(self)
        elseif c ~= nil and c ~= self._confirm and c.forceClick then
            c:forceClick()
        elseif self._modal or c ~= nil then
            finish(self, true)
        end
    elseif Focus then
        Focus.onKeyRelease(self, key)
    end
end

-- 關閉後仍須消耗同一個 key（UIElement.java:2211-2213 先 onKeyRelease 再 isKeyConsumed），
-- 否則同一個 Esc 會再關掉後面的視窗——不看 visible。非模態的 Enter 照按下時的判定，按下與放開一致
function DialogWindow:isKeyConsumed(key)
    if key == KEY_ESCAPE then
        return true
    end
    if key == KEY_ENTER or key == KEY_NUMPAD_ENTER then
        return self._modal or self._enterDown == true
    end
    return Focus ~= nil and Focus.isKeyConsumed(self, key)
end

function Dialog.close(dialog, ok)
    if dialog then
        finish(dialog, ok == true)
    end
end

-- opts: title, text, confirmText, cancelText?, danger?, input={text?,placeholder?,onlyNumbers?}?,
--       width?, theme?, font?, onResult(ok, inputText)?, opaque?（rev 18，同 Window.new）,
--       modal?（rev 26：預設 true；false＝不鋪 guard、Enter 只在焦點框亮著時收）,
--       anchor?（rev 26：nil＝畫面置中；"mouse"＝框的中心對準游標）
-- width 是最小寬（rev 31，dialogFit）：放不下按鈕列就放寬，最多畫面寬；畫面寬也放不下就上下疊、每顆滿寬。
-- 回傳 dialog（Window 實例，已 addToUIManager）。同時只允許一個：新開先以 cancel 關掉舊的。
function Dialog.show(opts)
    opts = opts or {}
    if current then
        finish(current, false)
    end
    local theme = opts.theme or UI.Theme.create()
    local font = opts.font or theme.font or UIFont.Small
    local fontH = getTextManager():getFontHeight(font)
    local buttonH = fontH + 10
    local titleH = math.max(24, fontH + 10)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()

    -- 按鈕先建、量好寬，框寬才定得下來（rev 31：以前固定 360，大字級時取消鈕蓋到確認鈕上）
    local dialog
    local confirm = Button.new{
        x = 0, y = 0, height = buttonH, title = opts.confirmText or "OK",
        style = opts.danger and "danger" or "primary", theme = theme, font = font,
        onClick = function() finish(dialog, true) end,
    }
    local rowW = math.max(BUTTON_MIN_WIDTH, confirm.width)
    local cancel = nil
    if opts.cancelText then
        cancel = Button.new{
            x = 0, y = 0, height = buttonH, title = opts.cancelText,
            style = "normal", theme = theme, font = font,
            onClick = function() finish(dialog, false) end,
        }
        rowW = rowW + BUTTON_GAP + math.max(BUTTON_MIN_WIDTH, cancel.width)
    end

    local width = opts.width
    if width == nil then
        width = DIALOG_WIDTH
        if fontH > BASE_FONT_H then
            width = math.floor((DIALOG_WIDTH - DIALOG_PAD * 2) * fontH / BASE_FONT_H) + DIALOG_PAD * 2
        end
    end
    width = math.floor(math.min(math.max(width, rowW + DIALOG_PAD * 2), sw))
    local innerW = width - DIALOG_PAD * 2
    local stacked = rowW > innerW
    local buttonsH = buttonH
    if stacked and cancel then
        buttonsH = buttonH * 2 + BUTTON_GAP
    end
    local lines = wrapText(opts.text, innerW, font)

    local inputH = fontH + 10
    local fixedH = titleH + DIALOG_PAD * 3 + buttonsH + (opts.input and inputH + DIALOG_PAD or 0)
    local maxLines = math.max(1, math.floor((sh - fixedH) / fontH))
    if #lines > maxLines then
        -- 框比畫面高：內文截到放得下的行數、最後一行接 "..."，按鈕才留在畫面內（不截的話按鈕掉到畫面外）
        local last = UI.Text.fit(lines[maxLines], innerW - getTextManager():MeasureStringX(font, "..."), font)
        if last == lines[maxLines] then
            last = string.gsub(last, "%.+$", "") .. "..." -- 句點後再接 ... 會變成 "...."（RU 實機）
        end
        for i = #lines, maxLines + 1, -1 do
            lines[i] = nil
        end
        lines[maxLines] = last
    end
    local height = fixedH + #lines * fontH
    local x, y = math.floor((sw - width) / 2), math.max(0, math.floor((sh - height) / 2))
    if opts.anchor == "mouse" then
        -- 讀全域 getMouseX／Y（不快取成 local）。夾回畫面在這裡先算：每幀的 clampToScreen 只保證在畫面內，
        -- 夾到下緣時游標會落在按鈕列，consumer 連著開的第二個框被同一次雙擊按掉；這時放到游標上方
        local mx, my = math.floor(getMouseX()), math.floor(getMouseY())
        x = math.max(0, math.min(mx - math.floor(width / 2), sw - width))
        y = math.max(0, math.min(my - math.floor(height / 2), sh - height))
        -- 上方放不下整個框就不移：夾到 y = 0 時游標可能換到另一顆鈕上（上下疊時確認鈕滿寬）
        if my >= y + height - DIALOG_PAD - buttonsH and my - height - ANCHOR_GAP >= 0 then
            y = math.max(0, math.min(my - height - ANCHOR_GAP, sh - height))
        end
    end

    dialog = newWindow(DialogWindow, {
        x = x, y = y,
        width = width, height = height,
        title = opts.title, theme = theme, font = font, closable = true, opaque = opts.opaque,
        onClose = function() finish(dialog, false) end,
    })
    dialog._onResult = opts.onResult
    dialog._modal = opts.modal ~= false
    dialog._safeEnter = dialog._modal and opts.danger and cancel ~= nil
    dialog:setWantKeyEvents(true)

    local body = ISPanel.new(Body, DIALOG_PAD, titleH + DIALOG_PAD, innerW, #lines * fontH)
    body.background = false
    body.lines = lines
    body.lineHeight = fontH
    body.font = font
    body.color = theme.colors.text
    body:initialise()
    dialog:addChild(body)

    local y = titleH + DIALOG_PAD + #lines * fontH + DIALOG_PAD
    if opts.input then
        local input = TextField.new{
            x = DIALOG_PAD, y = y, width = innerW, height = inputH,
            text = opts.input.text, placeholder = opts.input.placeholder,
            onlyNumbers = opts.input.onlyNumbers, theme = theme, font = font,
        }
        -- 焦點在輸入框時 key 事件不進 UIManager（GameKeyboard.java:32-43），Enter 改由原生
        -- onCommandEntered 送出（UITextBox2.java:841-845）
        input._entry.onCommandEntered = function()
            if dialog._safeEnter then
                lightCancel(dialog)
            else
                finish(dialog, true)
            end
        end
        dialog:addChild(input)
        dialog._input = input
        y = y + inputH + DIALOG_PAD
    end

    -- 先 addChild 再定位：沒有 parent 的元件，原版 setX／setY 會把座標當螢幕座標夾回畫面
    -- （ISUIElement.lua:188-193,209-220 getKeepOnScreen）
    dialog:addChild(confirm)
    dialog._confirm = confirm
    if cancel then
        dialog:addChild(cancel)
        dialog._cancel = cancel
    end
    if stacked then
        -- 上下疊：取消在上、確認在下（閱讀順序同橫排：Tab 先到取消），每顆滿內寬，放不下的標題自動截字
        if cancel then
            cancel:setWidth(innerW)
            cancel:setX(DIALOG_PAD)
            cancel:setY(y)
            y = y + buttonH + BUTTON_GAP
        end
        confirm:setWidth(innerW)
        confirm:setX(DIALOG_PAD)
    else
        -- 橫排靠右：[取消][確認]
        local right = width - DIALOG_PAD
        confirm:setWidth(math.max(BUTTON_MIN_WIDTH, confirm.width))
        confirm:setX(right - confirm.width)
        if cancel then
            cancel:setWidth(math.max(BUTTON_MIN_WIDTH, cancel.width))
            cancel:setX(right - confirm.width - BUTTON_GAP - cancel.width)
            cancel:setY(y)
        end
    end
    confirm:setY(y)

    -- 置頂層級：guard 與視窗都是 alwaysOnTop，UIManager 依加入順序穩定排序（UIManager.java:544-556），
    -- 視窗後加所以在 guard 之上；setter 必須在實例化（addToUIManager）後呼叫
    if dialog._modal then
        local guard = ISPanel.new(Guard, 0, 0, sw, sh)
        guard.background = false
        guard:initialise()
        dialog._guard = guard
        guard:addToUIManager()
        guard:setAlwaysOnTop(true)
    end
    dialog:addToUIManager()
    dialog:setAlwaysOnTop(true)
    current = dialog
    if dialog._input then
        -- _safeEnter 經 Focus 聚焦：當場掛上輸入框的勾子（平常等第一次 render），開窗後立刻按的 Enter 也由
        -- settle 吞掉同一次按住，用 Enter 開窗還沒放手的那次則不理會。手把照舊（焦點框要留在按鈕上）
        if dialog._safeEnter and Focus and not Focus.holdsJoypad(dialog) then
            Focus.focusControl(dialog._input._entry, false)
        end
        if not dialog._input:isFocused() then
            dialog._input:focus()
        end
    end
    -- 手把玩家（addToUIManager 已接手焦點）：焦點預設在「確認」，A＝確認、B＝取消；
    -- danger 框預設在「取消」（rev 31），連按兩下 A 不會直接做掉不可回復的事。
    -- rev 34：鍵盤滑鼠玩家的 danger 模態框也是；有輸入框時文字焦點留在輸入框
    if Focus and (Focus.holdsJoypad(dialog) or (dialog._safeEnter and not dialog._input)) then
        Focus.focusControl(opts.danger and cancel or confirm, true)
    end
    return dialog
end

UI.Dialog = Dialog
UI.CAPABILITIES.dialog = true
UI.CAPABILITIES.dialogModeless = true -- rev 26：Dialog.show 的 opts.modal／anchor
UI.CAPABILITIES.dialogFit = true -- rev 31：框寬放得下按鈕（畫面寬放不下就上下疊）、danger 框手把預設焦點在取消
UI.CAPABILITIES.dialogDangerCancel = true -- rev 34：danger 模態框鍵盤滑鼠也預設停在取消，Enter 不直接確認

return Window
