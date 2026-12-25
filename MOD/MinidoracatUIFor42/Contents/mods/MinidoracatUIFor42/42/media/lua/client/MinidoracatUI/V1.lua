-- MinidoracatUI V1 — 家族共用 UI 函式庫核心（Theme 雙色系 + Skin 圓角繪製 + Icons 單色圖示
-- + 版本化 facade）。
--
-- 【單檔設計】Theme／Skin／Icons／facade 刻意放同一檔：分檔就得靠「全域存在檢查」串接，正是 NeatUI
-- 隱藏載入順序依賴的坑（其 scrollview 用 NIScrollBar 卻只 require ISUIElement）。單檔
-- 讓「任何一段 error ＝ 整檔中止 ＝ facade 從未發布」自然成立（Kahlua 執行失敗的檔案
-- 仍會被標記 loaded、同 session 不重試，LuaManager.java:1383-1402——半初始化 table
-- 是真實風險，不是潔癖）。v0.2 起的 Widget 各自成檔、單向依賴本檔的全域。
--
-- 【API 契約】（docs/ARCHITECTURE.md §2）
--   唯一全域 `MinidoracatUI`；`MinidoracatUI.v1` 在檔尾全部成功後才賦值。
--   同 major 只做 additive 變更、API_REVISION 單調遞增；breaking ＝ 開新 MOD ID。
--   consumer 樣板：
--     require "MinidoracatUI/V1"
--     local UI = MinidoracatUI and MinidoracatUI.v1
--     if not (UI and UI.API_MAJOR == 1 and UI.API_REVISION >= 1) then
--         -- 當框架不存在處理：走 adapter 的直角退回，不得帶半套狀態運行
--     end
--
-- 【繪製紅線】任何貼圖缺失／NinePatchTexture 不可用（dedicated、測試 harness、
-- 壞檔），一律退回 drawRect／drawRectBorder 直角路徑——絕不讓視窗開不了或畫面空白。
--
-- 【引擎出處】（AGENTS.md API 表，快照 42.20.3-20260817）
--   NinePatchTexture.getSharedTexture 首呼叫必回 null（NinePatchTexture.java:56-63，
--   第二次才命中 :46-48）；壞路徑進 s_nullTextures 永久黑名單（:43-44,:53,:57-58）。
--   npt:render 吃絕對螢幕座標、不 floor（:149-222）；getAbsoluteX/Y 只含 parent 鏈
--   scroll、不含自身（UIElement.java:930-948）→ 手補 getXScroll/getYScroll 再 floor。
--   drawTextureScaled 的 r/g/b 直接進頂點色（UIElement.java DrawTextureScaledCol）
--   → 全部貼圖純白、運行時染色，一套資產服務所有主題。

-- ============================================================
-- Skin — 無狀態圓角繪製核心
-- ============================================================
-- shape 參數（fill／border／fits 共用）：
--   nil / false / "round"  → 四角圓 r=6（最小 12×12）
--   true / "roundTop"      → 上兩角圓、下方直角（最小 12×6）
--   "pill"                 → 膠囊 r=10（最小 20×20；rev 3 新增）
--   "rect"                 → 強制直角退回（不取貼圖）
-- boolean 形式與家族既有 topOnly 呼叫慣例逐位相容——adapter 零翻譯。
--
-- pill cap 固定 10px，因 renderPatch 永不縮放角落（NinePatchTexture.java:149-222）；
-- 高 20px 時是精確膠囊，更高則為 r=10 圓角矩形，更小走退回。

local Skin = {}

local TEXTURE_DIR = "media/ui/MinidoracatUI/"
local CORNER = 6 -- 貼圖角落＝圓角半徑（切線 6/4/6；規格 docs/UI_SKIN_TEXTURES.md）
local PILL_CORNER = 10 -- pill 專用 cap 半徑；來源切線 10/4/10

-- 檔名 -> NinePatchTexture／Texture；false = 載入失敗，session 內不再重試
-- （引擎那端同名已進永久黑名單，重試只是每幀白繳一次 pcall）
local textures = {}

-- 只給測試用：在「沒有 NinePatchTexture／有／壞掉」環境間切換時清掉載入狀態
function Skin._resetForTests()
    textures = {}
end

local function shapeName(shape)
    if shape == true or shape == "roundTop" then
        return "roundTop"
    end
    if shape == "pill" then
        return "pill"
    end
    if shape == "rect" then
        return "rect"
    end
    return "round"
end

-- rev 15：可選半徑的形狀 "round<r>"／"roundTop<r>"（r＝3／6／10／20）。放不下時往下一級半徑退
-- （20→10→6→3），連 3 都放不下才直角；legacy "round"／"roundTop"／"pill" 行為不變（放不下直接直角），
-- 所以沒指定半徑的 consumer 外觀與 rev 14 逐位相同。6 與 10 沿用既有資產（round／roundtop、pill）。
local LADDER = {
    round3 = { r = 3, fill = "mui_round3_fill.png", border = "mui_round3_border.png" },
    round6 = { r = 6, fill = "mui_round_fill.png", border = "mui_round_border.png", down = "round3" },
    round10 = { r = 10, fill = "mui_pill_fill.png", border = "mui_pill_border.png", down = "round6" },
    round20 = { r = 20, fill = "mui_round20_fill.png", border = "mui_round20_border.png", down = "round10" },
    roundTop3 = { r = 3, top = true, fill = "mui_roundtop3_fill.png", border = "mui_roundtop3_border.png" },
    roundTop6 = { r = 6, top = true, fill = "mui_roundtop_fill.png", border = "mui_roundtop_border.png",
        down = "roundTop3" },
    roundTop10 = { r = 10, top = true, fill = "mui_roundtop10_fill.png", border = "mui_roundtop10_border.png",
        down = "roundTop6" },
    roundTop20 = { r = 20, top = true, fill = "mui_roundtop20_fill.png", border = "mui_roundtop20_border.png",
        down = "roundTop10" },
}

-- 從 desc 往下找第一個放得下的半徑；都放不下回 nil（直角）
local function ladderFit(desc, width, height)
    while desc do
        local r = desc.r
        if width >= r * 2 and height >= (desc.top and r or r * 2) then
            return desc
        end
        desc = LADDER[desc.down]
    end
    return nil
end

-- 矩形夠不夠大到能走 9-slice。太小不縮角落也不讓角落重疊（重疊帶的半透明填色會
-- 疊成雙倍 alpha；NeatUI 式的等比縮角落則把 AA 弧線拉糊）——直角是最誠實的降級。
-- rev 15 半徑形狀：任一級放得下就是 true。
function Skin.fits(width, height, shape)
    local desc = type(shape) == "string" and LADDER[shape]
    if desc then
        return ladderFit(desc, width, height) ~= nil
    end
    local kind = shapeName(shape)
    if kind == "rect" then
        return false
    end
    if kind == "pill" then
        return width >= PILL_CORNER * 2 and height >= PILL_CORNER * 2
    end
    local minimumHeight = CORNER * 2
    if kind == "roundTop" then
        minimumHeight = CORNER
    end
    return width >= CORNER * 2 and height >= minimumHeight
end

-- theme 的圓角（rev 15）→ shape 字串。radius 依最近的支援值吸附（0＝直角、3、6、10、20；中點歸小）。
local BODY_SHAPES = { [0] = "rect", [3] = "round3", [6] = "round6", [10] = "round10", [20] = "round20" }
local TOP_SHAPES = { [0] = "rect", [3] = "roundTop3", [6] = "roundTop6", [10] = "roundTop10", [20] = "roundTop20" }

local function snapRadius(r)
    if type(r) ~= "number" or r ~= r then
        return nil
    end
    if r <= 1.5 then return 0 end
    if r <= 4.5 then return 3 end
    if r <= 8 then return 6 end
    if r <= 15 then return 10 end
    return 20
end

-- part："panel"（視窗本體、彈出清單）｜"title"（標題列，上圓下直）｜"control"（輸入框、下拉、頁籤、
-- 方框、滑桿軌道）｜"button"（Button 的 normal／primary／danger／ghost）。control／button 讀
-- theme.controlRadius，沒有就讀 theme.radius；button 在 theme.buttonShape == "pill" 時是整顆膠囊（round20 往下退）。
-- 半徑都沒設＝回 legacy（title＝"roundTop"，其他＝nil）：外觀與 rev 14 相同。每幀可呼叫，不配置。
function Skin.shapeOf(theme, part)
    if type(theme) ~= "table" then
        return part == "title" and "roundTop" or nil
    end
    if part == "button" and theme.buttonShape == "pill" then
        return "round20"
    end
    local r = nil
    if part == "control" or part == "button" then
        r = theme.controlRadius
    end
    if r == nil then
        r = theme.radius
    end
    r = snapRadius(r)
    if r == nil then
        return part == "title" and "roundTop" or nil
    end
    return part == "title" and TOP_SHAPES[r] or BODY_SHAPES[r]
end

local function ninePatch(name)
    local cached = textures[name]
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached
    end
    if not NinePatchTexture or not NinePatchTexture.getSharedTexture then
        textures[name] = false
        return nil
    end
    local ok, loaded = pcall(function()
        local path = TEXTURE_DIR .. name
        -- 首呼叫載入完直接回 null、第二次才命中快取；已在快取時 or 短路不多呼叫。
        -- 兩次都 nil＝檔案不存在或已進黑名單。
        return NinePatchTexture.getSharedTexture(path)
            or NinePatchTexture.getSharedTexture(path)
    end)
    if not ok or not loaded then
        textures[name] = false
        return nil
    end
    textures[name] = loaded
    return loaded
end

local function plainTexture(name)
    local cached = textures[name]
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached
    end
    if type(getTexture) ~= "function" then
        textures[name] = false
        return nil
    end
    local ok, loaded = pcall(getTexture, TEXTURE_DIR .. name)
    if not ok or not loaded then
        textures[name] = false
        return nil
    end
    textures[name] = loaded
    return loaded
end

-- pcall 用具名頂層函式＋傳參：inline closure 會在每次 fill/border 配置一個捕捉
-- 外層變數的匿名函式——皮膚視窗每幀 3+ 呼叫＝穩定 GC 壓力；pcall(fn, args...) 零配置。
--
-- 絕對座標＋自身捲動位移：getAbsoluteX/Y 只含 parent 鏈 scroll、不含自身，
-- 而 drawRect 系繪製上下文吃自身 scroll——9-slice 走絕對螢幕座標必須手補，
-- 否則捲動清單內的列高亮會錯位（非捲動視窗 getXScroll()=0 無害）。
-- floor 必做：render 不 floor，GL_NEAREST 遇半像素在邊上抖 1px（動畫座標是小數）。
local function absOrigin(element, x, y)
    return math.floor(element:getAbsoluteX() + element:getXScroll() + x),
        math.floor(element:getAbsoluteY() + element:getYScroll() + y)
end

local function renderNine(npt, ax, ay, w, h, r, g, b, a)
    npt:render(ax, ay, w, h, r, g, b, a)
end

-- 回 true＝已用 9-slice 畫完；false＝呼叫端走直角退回。
local function drawNinePatch(element, name, x, y, width, height, color, alpha)
    local npt = ninePatch(name)
    if not npt then
        return false
    end
    -- 座標計算也在 pcall 內（紅線：element 缺存取器不得讓錯誤穿透到 prerender）；
    -- 但 element 契約破損不是貼圖的錯——退回而**不**標壞貼圖。
    local okCoord, ax, ay = pcall(absOrigin, element, x, y)
    if not okCoord then
        return false
    end
    local ok = pcall(renderNine, npt, ax, ay, math.floor(width), math.floor(height),
        color.r, color.g, color.b, alpha)
    if not ok then
        -- PNG 檔在但解碼失敗時 load 仍回非 null 資產（內部 texture 為 null），
        -- render 才 NPE——只有這條路徑會拋。標壞，之後同名直接退回。
        textures[name] = false
        return false
    end
    return true
end

-- shape kind → 9-slice 貼圖。fits 已把 "rect" 擋在外面，故三個 kind 全有對應檔。
local FILL_TEXTURES = {
    round = "mui_round_fill.png",
    roundTop = "mui_roundtop_fill.png",
    pill = "mui_pill_fill.png",
}
local BORDER_TEXTURES = {
    round = "mui_round_border.png",
    roundTop = "mui_roundtop_border.png",
    pill = "mui_pill_border.png",
}

-- 這個尺寸該用哪張貼圖；nil＝走直角退回
local function textureFor(width, height, shape, border)
    local desc = type(shape) == "string" and LADDER[shape]
    if desc then
        desc = ladderFit(desc, width, height)
        if not desc then
            return nil
        end
        return border and desc.border or desc.fill
    end
    if not Skin.fits(width, height, shape) then
        return nil
    end
    local kind = shapeName(shape)
    return border and BORDER_TEXTURES[kind] or FILL_TEXTURES[kind]
end

-- 圓角填色。alphaScale 是動畫用的 alpha 乘數。
function Skin.fill(element, x, y, width, height, color, shape, alphaScale)
    local alpha = (color.a or 1) * (alphaScale or 1)
    local file = textureFor(width, height, shape, false)
    if file and drawNinePatch(element, file, x, y, width, height, color, alpha) then
        return
    end
    element:drawRect(x, y, width, height, alpha, color.r, color.g, color.b)
end

-- rev 18：不透明填色——color 的 rgb、alpha 固定 1（不看 color.a、不乘任何淡化）。不透明視窗本體與
-- 彈出清單用：每幀直接讀 theme 的色（consumer 換色下一幀跟上），不配置。
function Skin.solidFill(element, x, y, width, height, color, shape)
    local file = textureFor(width, height, shape, false)
    if file and drawNinePatch(element, file, x, y, width, height, color, 1) then
        return
    end
    element:drawRect(x, y, width, height, 1, color.r, color.g, color.b)
end

-- 1px 圓角邊框。roundTop＝上圓、底邊開放的 3 邊框（頁籤形）。
function Skin.border(element, x, y, width, height, color, shape, alphaScale)
    local alpha = (color.a or 1) * (alphaScale or 1)
    local file = textureFor(width, height, shape, true)
    if file and drawNinePatch(element, file, x, y, width, height, color, alpha) then
        return
    end
    element:drawRectBorder(x, y, width, height, alpha, color.r, color.g, color.b)
end

-- 圓點（未讀徽章等）：外圈放大 1px 當光暈（描邊色），再疊主點。
-- 貼圖走 GL_LINEAR，16→8 是 2:1 縮小、每像素平均 2×2 texel，邊緣乾淨。
-- 貼圖缺時退回方點＋描邊。outline 可省略（只畫主點）。
function Skin.dot(element, x, y, size, color, outline, alphaScale)
    local scale = alphaScale or 1
    local texture = plainTexture("mui_dot.png")
    if texture then
        if outline then
            element:drawTextureScaled(texture, x - 1, y - 1, size + 2, size + 2,
                (outline.a or 1) * scale, outline.r, outline.g, outline.b)
        end
        element:drawTextureScaled(texture, x, y, size, size,
            (color.a or 1) * scale, color.r, color.g, color.b)
        return
    end
    element:drawRect(x, y, size, size, (color.a or 1) * scale, color.r, color.g, color.b)
    if outline then
        element:drawRectBorder(x, y, size, size,
            (outline.a or 1) * scale, outline.r, outline.g, outline.b)
    end
end

-- 排序方向箭頭（rev 11）：ARROW_W×ARROW_H 的階梯三角形，逐列 drawRect——Icons 沒有 chevronUp，
-- 這樣就不需要資產，也沒有缺圖退回的問題。up=true 為 ▲（升冪）。移植自 Economy drawArrow。
Skin.ARROW_W = 7
Skin.ARROW_H = 4

function Skin.arrow(element, x, y, up, color, alphaScale)
    local alpha = (color.a or 1) * (alphaScale or 1)
    local fullW, rows = Skin.ARROW_W, Skin.ARROW_H
    for i = 0, rows - 1 do
        local w = up and (i * 2 + 1) or (fullW - i * 2)
        element:drawRect(x + math.floor((fullW - w) / 2), y + i, w, 1, alpha, color.r, color.g, color.b)
    end
end

local TOGGLE_OFF = { r = 0.25, g = 0.25, b = 0.25, a = 1 }
local TOGGLE_ON = { r = 0.25, g = 0.65, b = 0.35, a = 1 }
local TOGGLE_KNOB = { r = 1, g = 1, b = 1, a = 1 }
local TOGGLE_BORDER = { r = 0.4, g = 0.4, b = 0.4, a = 1 }
local TOGGLE_TRACK_HEIGHT = 20
local TOGGLE_KNOB_SIZE = 16
local TOGGLE_INSET = 2

-- toggle 與 slider 共用的色票取用：缺表／缺鍵／壞色一律落預設，不讓 painter 拋錯。
local function resolveColor(colors, key, fallback)
    if type(colors) ~= "table" then
        return fallback
    end
    local color = colors[key]
    if type(color) ~= "table" or color.r == nil or color.g == nil or color.b == nil then
        return fallback
    end
    return color
end

local function drawToggle(element, x, y, width, height, on, colors, alphaScale)
    local trackY = y + math.floor((height - TOGGLE_TRACK_HEIGHT) / 2)
    local trackColor = resolveColor(colors, on and "on" or "off", on and TOGGLE_ON or TOGGLE_OFF)
    local knobColor = resolveColor(colors, "knob", TOGGLE_KNOB)
    local borderColor = resolveColor(colors, "border", TOGGLE_BORDER)
    local knobX = on and x + width - TOGGLE_KNOB_SIZE - TOGGLE_INSET or x + TOGGLE_INSET

    Skin.fill(element, x, trackY, width, TOGGLE_TRACK_HEIGHT, trackColor, "pill", alphaScale)
    Skin.border(element, x, trackY, width, TOGGLE_TRACK_HEIGHT, borderColor, "pill", alphaScale)
    Skin.dot(element, knobX, trackY + TOGGLE_INSET, TOGGLE_KNOB_SIZE,
        knobColor, borderColor, alphaScale)
end

-- rev 3 無狀態 painter：只在幾何／element 無效或繪製錯誤被攔下時回 false。
function Skin.toggle(element, x, y, width, height, on, colors, alphaScale)
    if not element or type(x) ~= "number" or type(y) ~= "number"
            or type(width) ~= "number" or type(height) ~= "number"
            or width < PILL_CORNER * 2 or height < TOGGLE_TRACK_HEIGHT then
        return false
    end
    return pcall(drawToggle, element, x, y, width, height, on == true, colors, alphaScale)
end

local SLIDER_TRACK = { r = 0.22, g = 0.22, b = 0.22, a = 1 }
local SLIDER_FILL = { r = 0.75, g = 0.55, b = 0.20, a = 1 }
local SLIDER_KNOB = { r = 1, g = 1, b = 1, a = 1 }
local SLIDER_BORDER = { r = 0.4, g = 0.4, b = 0.4, a = 1 }
local SLIDER_TRACK_HEIGHT = 4
local SLIDER_KNOB_SIZE = 12

local function drawSlider(element, x, y, width, height, ratio, colors, alphaScale, shape)
    local track = resolveColor(colors, "track", SLIDER_TRACK)
    local fill = resolveColor(colors, "fill", SLIDER_FILL)
    local knob = resolveColor(colors, "knob", SLIDER_KNOB)
    local border = resolveColor(colors, "border", SLIDER_BORDER)
    local scale = alphaScale or 1
    local trackY = y + math.floor((height - SLIDER_TRACK_HEIGHT) / 2)
    local fillW = math.floor(width * ratio + 0.5)
    if shape ~= nil then
        -- rev 15：有形狀時軌道連外框畫成 6px 高的圓角條（round3 剛好放得下，更大的半徑往下退）
        local ty, th = trackY - 1, SLIDER_TRACK_HEIGHT + 2
        Skin.fill(element, x, ty, width, th, track, shape, scale)
        if fillW > 0 then
            Skin.fill(element, x, ty, fillW, th, fill, shape, scale)
        end
        Skin.border(element, x, ty, width, th, border, shape, scale)
    else
        element:drawRect(x, trackY, width, SLIDER_TRACK_HEIGHT,
            (track.a or 1) * scale, track.r, track.g, track.b)
        element:drawRectBorder(x, trackY - 1, width, SLIDER_TRACK_HEIGHT + 2,
            (border.a or 1) * scale, border.r, border.g, border.b)
        if fillW > 0 then
            element:drawRect(x, trackY, fillW, SLIDER_TRACK_HEIGHT,
                (fill.a or 1) * scale, fill.r, fill.g, fill.b)
        end
    end
    local knobX = x + fillW - math.floor(SLIDER_KNOB_SIZE / 2)
    local knobY = y + math.floor((height - SLIDER_KNOB_SIZE) / 2)
    Skin.dot(element, knobX, knobY, SLIDER_KNOB_SIZE, knob, border, scale)
end

-- rev 3 無狀態 slider painter：只換皮、不接管原生滑條的拖曳／步進／上下限。
-- rev 15：選用 shape（Skin 形狀字串）＝軌道畫成圓角條；省略＝原本的直線軌道。
function Skin.slider(element, x, y, width, height, ratio, colors, alphaScale, shape)
    if not element or type(x) ~= "number" or type(y) ~= "number"
            or type(width) ~= "number" or type(height) ~= "number"
            or type(ratio) ~= "number" or ratio ~= ratio
            or width < SLIDER_KNOB_SIZE or height < SLIDER_KNOB_SIZE then
        return false
    end
    if ratio < 0 then ratio = 0 elseif ratio > 1 then ratio = 1 end
    return pcall(drawSlider, element, x, y, width, height, ratio, colors, alphaScale, shape)
end

-- ============================================================
-- Icons：共用單色資產（rev 2 首發；rev 3 additive 加 key）
-- ============================================================
-- 全部 32×32 純白 RGBA、運行時頂點染色（同皮膚一套資產服務所有主題），
-- 設計供 14–20px 顯示；16px 是乾淨的 2:1 縮小，rev 3 標題列狀態圖示可放大到 20px。
-- 資產由 scripts/gen_ui_textures.py 程序化生成，verify_mod.py 第 12 項逐張把關。
--
-- 【紅線】缺資產不得讓 UI 少一塊功能：get／draw 一律回 nil／false，
-- consumer 依回傳值退回既有的 ASCII 或純文字表示，絕不拋錯、絕不空白。
local Icons = {}

-- key 是 consumer 的穩定契約，檔名是實作細節；同 major 只增不改不刪。
local ICON_FILES = {
    sidebar      = "mui_icon_sidebar.png",
    folder       = "mui_icon_folder.png",
    document     = "mui_icon_document.png",
    chevronRight = "mui_icon_chevron_right.png",
    chevronDown  = "mui_icon_chevron_down.png",
    language     = "mui_icon_language.png",
    reload       = "mui_icon_reload.png",
    resetSize    = "mui_icon_reset_size.png",
    search       = "mui_icon_search.png",
    chevronLeft  = "mui_icon_chevron_left.png",
    layers       = "mui_icon_layers.png",
    pin          = "mui_icon_pin.png",
    globe        = "mui_icon_globe.png",
    sliders      = "mui_icon_sliders.png",
    gauge        = "mui_icon_gauge.png",
    lock         = "mui_icon_lock.png",
    unlock       = "mui_icon_unlock.png",
    close        = "mui_icon_close.png",
    locate       = "mui_icon_locate.png",
    copy         = "mui_icon_copy.png",
    -- rev 14：程序化幾何圖示（地圖錶的按鈕、狀態與橫幅；同一套描邊語彙）
    battery      = "mui_icon_battery.png",
    lightbulb    = "mui_icon_lightbulb.png",
    card         = "mui_icon_card.png",
    screwdriver  = "mui_icon_screwdriver.png",
    insert       = "mui_icon_insert.png",
    eject        = "mui_icon_eject.png",
    plus         = "mui_icon_plus.png",
    check        = "mui_icon_check.png",
    clock        = "mui_icon_clock.png",
    pause        = "mui_icon_pause.png",
    warning      = "mui_icon_warning.png",
    infinity     = "mui_icon_infinity.png",
    -- rev 17：設定視窗的分類圖示（同一套程序化描邊）
    watch        = "mui_icon_watch.png",
    zone         = "mui_icon_zone.png",
    -- rev 21：通知紀錄的 Dock 入口（同一套程序化描邊）
    bell         = "mui_icon_bell.png",
    -- rev 28：復原（左上箭頭往左、尾巴繞右半圈回到下方；同一套程序化描邊）
    undo         = "mui_icon_undo.png",
    -- rev 4：art 圖示（AI 生成剪影、scripts/import_icon_sheet.py 轉 32×32 白 glyph；
    -- 非幾何確定性生成，verify 只驗尺寸／純白／透明邊／著墨比例）。地圖符號類
    -- 供 consumer 畫在地圖上與設定視窗同用，同一 key 同一張
    house         = "mui_art_house.png",
    skull         = "mui_art_skull.png",
    pawprint      = "mui_art_pawprint.png",
    steeringwheel = "mui_art_steeringwheel.png",
    chicken       = "mui_art_chicken.png",
    cow           = "mui_art_cow.png",
    pig           = "mui_art_pig.png",
    sheep         = "mui_art_sheep.png",
    deer          = "mui_art_deer.png",
    rabbit        = "mui_art_rabbit.png",
    raccoon       = "mui_art_raccoon.png",
    rodent        = "mui_art_rodent.png",
    turkey        = "mui_art_turkey.png",
    -- rev 6：玩家／管理導覽 art 圖示，同一套黑底白剪影匯入管線
    wallet         = "mui_art_wallet.png",
    gift           = "mui_art_gift.png",
    shop           = "mui_art_shop.png",
    market         = "mui_art_market.png",
    auction        = "mui_art_auction.png",
    mail           = "mui_art_mail.png",
    users          = "mui_art_users.png",
    chart          = "mui_art_chart.png",
    coins          = "mui_art_coins.png",
    plug           = "mui_art_plug.png",
    shieldCheck    = "mui_art_shieldCheck.png",
    tag            = "mui_art_tag.png",
    transactions   = "mui_art_transactions.png",
    clipboardCheck = "mui_art_clipboardCheck.png",
    server         = "mui_art_server.png",
    settings       = "mui_art_settings.png",
    -- rev 8：車輛側視剪影與地圖標記 art 圖示（同一套黑底白剪影匯入管線）
    carSedan       = "mui_art_carSedan.png",
    carHatchback   = "mui_art_carHatchback.png",
    carSports      = "mui_art_carSports.png",
    carSuv         = "mui_art_carSuv.png",
    carPickup      = "mui_art_carPickup.png",
    carVan         = "mui_art_carVan.png",
    carStepVan     = "mui_art_carStepVan.png",
    carTruck       = "mui_art_carTruck.png",
    carAmbulance   = "mui_art_carAmbulance.png",
    carPolice      = "mui_art_carPolice.png",
    carFiretruck   = "mui_art_carFiretruck.png",
    carTrailer     = "mui_art_carTrailer.png",
    markerStar     = "mui_art_markerStar.png",
    markerHeart    = "mui_art_markerHeart.png",
    markerFlag     = "mui_art_markerFlag.png",
    markerCrown    = "mui_art_markerCrown.png",
}

local ICON_WHITE = { r = 1, g = 1, b = 1, a = 1 }

-- 取貼圖（未知 key／載入失敗回 nil）。共用 Skin 的 plainTexture 快取：
-- 同一張只探測一次，失敗記 false 不重試，Skin._resetForTests 一併清掉。
function Icons.get(name)
    if type(name) ~= "string" then
        return nil
    end
    local file = ICON_FILES[name]
    if not file then
        return nil
    end
    return plainTexture(file)
end

-- pcall 具名函式＋傳參（不建立 per-frame closure；理由同 drawNinePatch 上方註解）
local function drawIconTexture(element, texture, x, y, size, a, r, g, b)
    element:drawTextureScaled(texture, x, y, size, size, a, r, g, b)
end

-- 畫圖示（正方形 size×size）。color 預設純白、alpha 預設 color.a（再退 1）。
-- 回 true＝已畫；false＝未知 key／缺貼圖／繪製拋錯，呼叫端自行退回。
-- 刻意**不**因繪製拋錯就把貼圖標壞：drawTextureScaled 失敗也可能是 element 契約
-- 破損（缺存取器），element 壞不是貼圖的錯——與 drawNinePatch 的 E3 準則一致。
function Icons.draw(element, name, x, y, size, color, alpha)
    local texture = Icons.get(name)
    if not texture then
        return false
    end
    local tint = color or ICON_WHITE
    -- 只回 pcall 的第一個值：契約是單一 boolean，錯誤字串不外流給呼叫端
    local ok = pcall(drawIconTexture, element, texture, x, y, size,
        alpha or tint.a or 1, tint.r, tint.g, tint.b)
    return ok
end

-- ============================================================
-- Theme — token 化色票（深／淺雙色系），每 MOD 一個實例
-- ============================================================
-- 跨 MOD token（framework default 只認這些；名單見 docs/ARCHITECTURE.md §3.2）：
--   surface / surfaceTitle / well / border / text / textMuted / textFaint / textDisabled /
--   accent / hover / selected / errorSurface / errorText / onAccent / titleText / titleMuted / warning
-- textDisabled（rev 12）：停用控制項的標籤與圖樣，字不乘停用淡化（chrome 才乘 0.45）——深色 #666666
-- 在黑底 3.66:1、與閒置 textMuted 差 2.15:1（textFaint 只差 1.25:1，分不出停用）。
-- onAccent／titleText／titleMuted（rev 14）：accent 底上的字（primary 按鈕）、標題列上的標題與關閉鈕。
-- 預設值等於 rev 13 的實際繪製色（元件內常數／text／textMuted），外觀不變；給標題列或 accent 換成
-- 淺色／深色的 consumer 皮膚用。框架元件讀 `colors.onAccent or <舊來源>`（theme 不是 create 建的也不炸）。
-- warning（rev 18）：警示字與圖示（「快到期」「容量將滿」這類非錯誤提醒）。橘色，色相離 accent ≥ 15 度、
-- 在 surface 上 ≥ 4.5:1（數值見 ARCHITECTURE §3.2）。框架元件不讀它（既有外觀不變），給 consumer 用。
-- MOD 自有 token（unread、rowHover…）由 create 的 colors 自帶，框架原樣收下。
-- create() 逐 token 深拷貝——共享 default 永不被 mutate（NBSkin↔MiniMap 色票
-- 複製分岔的根源就是「共用色票、各自持有可變引用」）。
--
-- theme.alpha（rev 11，選用數值，缺省視為 1）：consumer 的面板不透明度。只是約定欄位——
-- ThemeProto:fill/border 不自動乘它（consumer 有刻意不吃不透明度的呼叫，例如模態遮罩、
-- 不透明背板）。規則：框架元件畫 chrome（fill／border）時乘 `theme.alpha or 1`，文字與 icon 不乘。

local Theme = {}

-- 深色（預設）：數值提煉自家族現況（NBSkin.COLORS／MiniMap Skin.COLORS 的共通部分），
-- 遷移後視覺逐位不變。
local DARK = {
    surface      = { r = 0,    g = 0,    b = 0,    a = 0.8 },
    surfaceTitle = { r = 1,    g = 1,    b = 1,    a = 0.10 },
    well         = { r = 0,    g = 0,    b = 0,    a = 0.5 },
    border       = { r = 0.4,  g = 0.4,  b = 0.4,  a = 1.0 },
    text         = { r = 1,    g = 1,    b = 1,    a = 1.0 },
    textMuted    = { r = 0.62, g = 0.62, b = 0.62, a = 1.0 },
    textFaint    = { r = 0.55, g = 0.55, b = 0.55, a = 1.0 },
    textDisabled = { r = 0.40, g = 0.40, b = 0.40, a = 1.0 },
    accent       = { r = 1,    g = 0.85, b = 0.4,  a = 1.0 },
    hover        = { r = 1,    g = 1,    b = 1,    a = 0.06 },
    selected     = { r = 1,    g = 1,    b = 1,    a = 0.12 },
    errorSurface = { r = 0.3,  g = 0.05, b = 0.05, a = 0.5 },
    errorText    = { r = 0.9,  g = 0.35, b = 0.3,  a = 1.0 },
    onAccent     = { r = 0.1,  g = 0.08, b = 0.02, a = 1.0 },
    titleText    = { r = 1,    g = 1,    b = 1,    a = 1.0 },
    titleMuted   = { r = 0.62, g = 0.62, b = 0.62, a = 1.0 },
    warning      = { r = 1,    g = 0.55, b = 0.2,  a = 1.0 },
    card         = { r = 1,    g = 1,    b = 1,    a = 0.04 }, -- rev 22：方格卡片底（同 Economy 的 card）
}

-- 淺色（experimental，v0.1 首發後依實測調值）：白色疊層族改黑色疊層、
-- 琥珀在亮底上加深以保持對比。
local LIGHT = {
    surface      = { r = 0.92, g = 0.92, b = 0.90, a = 0.92 },
    surfaceTitle = { r = 0,    g = 0,    b = 0,    a = 0.08 },
    well         = { r = 0,    g = 0,    b = 0,    a = 0.08 },
    border       = { r = 0.35, g = 0.35, b = 0.35, a = 1.0 },
    text         = { r = 0.08, g = 0.08, b = 0.08, a = 1.0 },
    textMuted    = { r = 0.35, g = 0.35, b = 0.35, a = 1.0 },
    textFaint    = { r = 0.45, g = 0.45, b = 0.45, a = 1.0 },
    textDisabled = { r = 0.52, g = 0.52, b = 0.52, a = 1.0 },
    accent       = { r = 0.75, g = 0.55, b = 0.1,  a = 1.0 },
    hover        = { r = 0,    g = 0,    b = 0,    a = 0.05 },
    selected     = { r = 0,    g = 0,    b = 0,    a = 0.10 },
    errorSurface = { r = 0.9,  g = 0.75, b = 0.75, a = 0.7 },
    errorText    = { r = 0.6,  g = 0.1,  b = 0.08, a = 1.0 },
    onAccent     = { r = 0.1,  g = 0.08, b = 0.02, a = 1.0 },
    titleText    = { r = 0.08, g = 0.08, b = 0.08, a = 1.0 },
    titleMuted   = { r = 0.35, g = 0.35, b = 0.35, a = 1.0 },
    warning      = { r = 0.70, g = 0.27, b = 0,    a = 1.0 },
    card         = { r = 0,    g = 0,    b = 0,    a = 0.04 }, -- rev 22
}

local PALETTES = { dark = DARK, light = LIGHT }

local function copyColor(color)
    return { r = color.r, g = color.g, b = color.b, a = color.a }
end

-- 取 default palette 的拷貝（供檢視／測試；回傳值可任意改，不影響框架）
function Theme.defaultPalette(variant)
    local base = PALETTES[variant or "dark"]
    if not base then
        return nil
    end
    local copy = {}
    for token, color in pairs(base) do
        copy[token] = copyColor(color)
    end
    return copy
end

-- theme 實例方法（共享 prototype，零 per-instance 配置）。
-- fill/border/dot 的 color 參數接受 token 字串（查 self.colors）或 color table
-- （直接用）；未知 token 靜默不畫（fail-soft：不畫也不炸）。
local ThemeProto = {}
ThemeProto.__index = ThemeProto

local function resolveColor(self, color)
    if type(color) == "string" then
        return self.colors[color]
    end
    return color
end

function ThemeProto:fill(element, x, y, width, height, color, shape, alphaScale)
    local resolved = resolveColor(self, color)
    if not resolved then
        return
    end
    Skin.fill(element, x, y, width, height, resolved, shape, alphaScale)
end

function ThemeProto:border(element, x, y, width, height, color, shape, alphaScale)
    local resolved = resolveColor(self, color)
    if not resolved then
        return
    end
    Skin.border(element, x, y, width, height, resolved, shape, alphaScale)
end

function ThemeProto:dot(element, x, y, size, color, outline)
    local resolved = resolveColor(self, color)
    if not resolved then
        return
    end
    Skin.dot(element, x, y, size, resolved, resolveColor(self, outline))
end

-- 建立 theme：opts = { variant = "dark"|"light"（預設 dark）, colors = { token = {r,g,b,a}, ... },
--   radius?, controlRadius?, buttonShape?, font? }（後四個 rev 15，見 Skin.shapeOf；font＝框架元件的預設字型，
--   opts.font 優先、都沒有＝UIFont.Small）。四個欄位原樣放在 theme 上，consumer 也可事後直接改（同 theme.alpha）。
-- colors 的每顆 color table 都被拷貝（consumer 事後改自己的 table 不影響 theme）；
-- 覆蓋是整顆 token 替換，不做 r/g/b/a 欄位級合併。
function Theme.create(opts)
    opts = opts or {}
    local variant = opts.variant or "dark"
    local base = PALETTES[variant]
    if not base then
        variant = "dark"
        base = DARK
    end
    local colors = {}
    for token, color in pairs(base) do
        colors[token] = copyColor(color)
    end
    if opts.colors then
        for token, color in pairs(opts.colors) do
            colors[token] = copyColor(color)
        end
    end
    return setmetatable({ variant = variant, colors = colors, radius = opts.radius,
        controlRadius = opts.controlRadius, buttonShape = opts.buttonShape, font = opts.font }, ThemeProto)
end

-- ============================================================
-- Text — 文字量測輔助（rev 11）
-- ============================================================

local Text = {}

-- 字元模型：Kahlua 的 string.char 是 (char)num（StringLib.java:760-768），字串以 UTF-16
-- code unit 為單位，char(256) 成功且 byte 回 256；標準 Lua（harness）是 UTF-8 位元組，char(256) 拋錯。
local charOK, char256 = pcall(string.char, 256)
local UTF16 = charOK and string.byte(char256) == 256
local ELLIPSIS = "..."

local function textWidth(font, str)
    return getTextManager():MeasureStringX(font, str)
end

-- 放得下回原字串；否則回「最長前綴＋...」；maxW <= 0 或連 "..." 都放不下回 ""。
-- 二分搜尋前綴長度（長字串只量 log2(n) 次），切點不切開 surrogate pair（UTF-16）／
-- continuation byte（UTF-8）。font 預設 UIFont.Small。移植自 Economy U.fitText。
function Text.fit(str, maxW, font)
    str = str or ""
    font = font or UIFont.Small
    if maxW <= 0 then
        return ""
    end
    if textWidth(font, str) <= maxW then
        return str
    end
    if textWidth(font, ELLIPSIS) > maxW then
        return ""
    end
    local low, high, best = 0, #str, ELLIPSIS
    while low <= high do
        local mid = math.floor((low + high) / 2)
        local n = mid
        if UTF16 then
            local unit = n > 0 and string.byte(str, n) or 0
            if unit >= 55296 and unit <= 56319 then -- 前綴結尾是 high surrogate：退一格
                n = n - 1
            end
        else
            while n > 0 do
                local unit = string.byte(str, n + 1)
                if not unit or unit < 128 or unit >= 192 then
                    break
                end
                n = n - 1 -- 下一個位元組是 continuation：退到字元開頭
            end
        end
        local cut = string.sub(str, 1, n) .. ELLIPSIS
        if textWidth(font, cut) <= maxW then
            best = cut
            low = mid + 1
        else
            high = mid - 1
        end
    end
    return best
end

-- ============================================================
-- facade — 全部成功後才發布（本檔任何一處 error 都會讓 v1 從未存在）
-- ============================================================

MinidoracatUI = MinidoracatUI or {}
MinidoracatUI.v1 = {
    VERSION = "0.26.0",
    API_MAJOR = 1,
    -- rev 1：首發（Theme／Skin／FloatButton／Toast／VirtualList）
    -- rev 2：Icons（8 個共用單色圖示）——純 additive，rev 1 的呼叫面一字未動
    -- rev 3：pill／toggle／slider painters＋12 個新增 icon key
    -- rev 4：13 個 art icon key（house／skull／pawprint／steeringwheel＋9 物種）
    -- rev 5：Toast.show 的 maxLines（多行換行、隨行數長高）
    -- rev 6：16 個玩家／管理導覽 art icon key
    -- rev 7：現代控制元件 Button／TextField／Checkbox／Tabs（Widgets/Controls.lua）＋
    --        Window／Dialog（Widgets/Window.lua）
    -- rev 8：16 個車輛／地圖標記 art icon key＋ColorPicker（Widgets/Controls.lua）
    -- rev 9：Slider（Widgets/Controls.lua）；ColorPicker 的 R/G/B 改為滑桿（公開面不變）
    -- rev 10：Focus 鍵盤＋手把焦點引擎（Focus.lua，收編自 Economy ECKeyboard）；Window／Dialog 內建接線，
    --         控制元件 `_focusKind`、Checkbox:forceClick、Tabs:selectRelative／onFocusKey、
    --         Slider:onFocusKey、VirtualList 的 onHighlight／onKey
    -- rev 11：UI.Text.fit、Skin.arrow、Button 的 chip 樣式／setActive／自動截字與 tooltip、
    --         TextField 可改尺寸與 clearButton、theme.alpha 乘在元件 chrome；新增 DatePicker／Table／
    --         FilterBar／ItemPicker／Autocomplete 五個能力（收編自 Economy）
    -- rev 12：theme token textDisabled（停用標籤／圖樣，Button 各樣式、Tabs、TextField、Checkbox、
    --         FilterBar、DatePicker 改用）；Tabs:setEnabled／setItemEnabled（tabsEnabled）；Focus 描述
    --         captionSide（focusCaption）；FilterBar 的 dateToggle／kindsDropdown／sortInHeader（filterBarModes）；
    --         TableHeader 鍵盤焦點：左右換欄、Enter 排序（tableHeaderFocus）；Toast.setAvoid 避開區（toastAvoid）
    -- rev 13：家族工具列 Dock（Widgets/Dock.lua，UI.Dock.register／unregister／refresh／isDocked）＋
    --         keyBinding MinidoracatUI_Dock＋彩色吉祥物把手貼圖（dock）
    -- rev 14：12 個幾何圖示 key（battery／lightbulb／card／screwdriver／insert／eject／plus／check／
    --         clock／pause／warning／infinity）；theme token onAccent／titleText／titleMuted；Button／Window
    --         的 icon 可傳 Texture（原色）、Button:setIcon；UI.Dropdown 下拉選單（dropdown）
    -- rev 15：可選圓角——Skin 形狀 round3／6／10／20 與 roundTop 同組（放不下往小一級退）、Skin.shapeOf、
    --         Theme.create 的 radius／controlRadius／buttonShape／font；Button／TextField／Checkbox／Tabs／
    --         Slider／Window／Dialog／Dropdown 跟著 theme 的圓角與字型（沒設＝rev 14 外觀）
    -- rev 16：UI.ScrollPanel 捲動容器（Widgets/ScrollPanel.lua，scrollPanel；Focus 自動捲到焦點、PgUp／PgDn／
    --         右搖桿捲動）、UI.Text.wrap 公開斷行（TextWrap.lua，textWrap）、TextField:setInvalid／isInvalid
    --         （textFieldInvalid）、控制項 focusLabel() 每幀焦點說明（Focus.lua，focusLabel）
    -- rev 17：UI.NavList 分組側欄導覽（Widgets/NavList.lua，navList）、UI.SliderRow 標籤＋滑桿＋數值列
    --         （Widgets/Controls.lua，sliderRow）、UI.Preview 效果預覽框（Widgets/Preview.lua，preview）、
    --         Checkbox／Slider 的 tooltip 與 setTooltip（controlTooltips）、Text.wrap 行首禁則補全形 ％、～、
    --         日文小寫假名與長音；Icons 新增 watch／zone；ScrollPanel:scrollTo 與焦點框可見判定改看 focusRect；
    --         Button 的 opts.iconColor／setIconColor：Texture 圖示染色（buttonIconColor）
    -- rev 18：theme token warning（警示字與圖示；框架元件不讀，外觀不變）；Text.wrap 不在法文標點
    --         （: ; ! ? 右書名號）前、左書名號後的空白斷行；Window.new／Dialog.show 的 opts.opaque
    --         本體不透明（opaqueWindow，2026-10-11 併入未發版的 rev 18）；Text.wrap 不在數字與後面的中日韓單位
    --         之間的空白斷行（「1 件」「1,000 倖存幣」，2026-10-11 併入）；Skin.solidFill 不透明填色；
    --         Dropdown／DateField／FilterBar／Autocomplete 的彈出清單在不透明視窗裡（或帶 opts.opaque）
    --         也不透明（opaquePopup，2026-10-11 併入）
    -- rev 19：Toast 的 title 放不下時換成最多兩行、最後一行帶省略號（toastTitleWrap；以前只畫一行、會畫到框外）
    -- rev 20：ItemPicker 宇宙的 name 改用 getItemName，車輛零件照原版背包接上車型（itemPickerVehicleClass；
    --         以前三種車型同名）
    -- rev 21：Toast 通知紀錄視窗與 Dock 入口、移動模式（Widgets/ToastHistory.lua，toastHistory）；Toast 的位置改成
    --         右上固定一欄（避開區只往下推、不再往左跳）、玩家放的位置（Toast.setAnchor，存 layout.ini）、
    --         預設停留 5 秒且游標停在上面時暫停；Icons 新增 bell
    -- rev 22：UI.TileGrid 方格清單（Widgets/TileGrid.lua，tileGrid；收編自 Economy ECPanelGrid 的通用部分）；
    --         theme token card（方格卡片底，深色白 0.04、淺色黑 0.04；以前沒有 card 的卡片用 well）
    -- rev 23：UI.ModOptionsBackup.protect(options)：consumer 自己的 PZAPI.ModOptions 設定的備份與逐筆補回
    --         （ModOptionsBackup.lua，modOptionsBackup；設定檔被原版清空或黏行時補回，不改原版函式）
    -- rev 24：UI.WhatsNew.register(spec)：MOD 更新後第一次進遊戲跳一則更新概要（WhatsNew.lua，whatsNew；
    --         紀錄在 UI 私檔 MinidoracatUI/WhatsNew.ini，同時只放一則、不進 Toast 佇列）
    -- rev 25：ItemPicker 多選模式（opts.multi／maxPicks／onPickMany／doneTitle、open(picked)、done()；
    --         Widgets/ItemPicker.lua，itemPickerMulti；沒帶 multi 時與 rev 24 相同）
    -- rev 26：Dialog.show 的 opts.modal = false（不鋪全螢幕遮罩、不吃滑鼠，Enter 只在焦點框亮著時收）與
    --         opts.anchor = "mouse"（框的中心對準游標；夾到下緣時放到游標上方）（Widgets/Window.lua，dialogModeless）
    -- rev 27：家族工具列的玩家設定（Widgets/Dock.lua＋DockSettings.lua，dockPrefs）：閒置時不透明度、逐個入口顯示／隱藏
    --         （框架存 Dock.ini，入口不必自己做顯示選項）、設定視窗（鍵盤與手把從把手進去）；Dock.register 失敗時
    --         多回第二個值（原因字串）；spec.drawIcon 多收第 5 個參數 alpha；直排／橫排超出螢幕時換行
    -- rev 28：TextField 的 opts.onTextChange（原生變更當下同步呼叫，可在裡面 setText 擋掉貼上；textFieldSync）、
    --         NavList 被截字的列滑鼠停留時顯示全名（navListTip）、Tabs 逐項提示 items[i].tooltip／setItemTooltip
    --         （停用的項也顯示；tabsItemTooltip）；Icons 新增 undo
    -- rev 29：Toast 寬度跟 NewSmall 字高放大、夾在螢幕寬內，Toast.currentWidth() 回目前的寬（Widgets/Toast.lua，
    --         toastFontWidth；Toast.WIDTH 仍是 300＝字高 <= 16 時的寬）
    -- rev 30：NavList 的列尾分段選擇 items[i].choice（2–3 個選項選一個，放不下改精簡模式；Widgets/NavList.lua，
    --         navListChoice；同時給 switch 與 choice 時 choice 生效）
    -- rev 31：Dialog 的框寬放得下按鈕列（opts.width 變成最小寬、夾在畫面寬內，畫面寬放不下就上下疊）、沒給 width 時
    --         預設寬跟字高放大；danger 框的手把預設焦點在「取消」（Widgets/Window.lua，dialogFit；不帶新欄位也生效）；
    --         NavList 列尾鎖頭 items[i].lock（Widgets/NavList.lua，navListLock）
    -- rev 32：可縮放視窗動態調整下限、選用被動開窗（Widgets/Window.lua，windowMinSize、windowPassive）
    -- rev 33：TextField 選用數字置中（Widgets/Controls.lua，textFieldCenterNumbers）
    -- rev 34：danger 模態確認框開窗就停在「取消」，Enter 不再直接確認（Widgets/Window.lua，dialogDangerCancel）
    API_REVISION = 34,
    CAPABILITIES = {
        theme = true,
        skin = true,
        icons = true, -- 資產缺失時 Icons.get/draw 自行回 nil/false，不影響本旗標
        -- 以下由各 widget 檔載入成功後翻 true（Widgets/FloatButton.lua、Widgets/Toast.lua、
        -- VirtualList.lua、Widgets/Controls.lua、Widgets/Window.lua、Focus.lua 檔尾）——widget 檔壞掉
        -- 只影響對應能力，Theme/Skin 不受牽連；consumer 一律以 capability 探測
        floatButton = false,
        toast = false,
        virtualList = false,
        controls = false, -- rev 7：Button／TextField／Checkbox／Tabs
        window = false,   -- rev 7：Window
        dialog = false,   -- rev 7：Dialog（另需 controls 載入成功）
        colorPicker = false, -- rev 8：ColorPicker（Widgets/Controls.lua）
        slider = false,   -- rev 9：Slider（Widgets/Controls.lua）
        focus = false,    -- rev 10：Focus（Focus.lua；Window／Dialog 缺它時照常，只是沒有鍵盤導覽與手把）
        datePicker = false,   -- rev 11：UI.Date／DateField／DatePicker（Widgets/DatePicker.lua）
        table = false,        -- rev 11：UI.Table／TableHeader（Widgets/Table.lua）
        filterBar = false,    -- rev 11：UI.FilterBar（Widgets/FilterBar.lua）
        itemPicker = false,   -- rev 11：UI.ItemPicker（Widgets/ItemPicker.lua）
        autocomplete = false, -- rev 11：UI.Autocomplete（Widgets/Autocomplete.lua）
        tabsEnabled = false,    -- rev 12：Tabs:setEnabled／setItemEnabled（Widgets/Controls.lua）
        focusCaption = false,   -- rev 12：描述的 captionSide、drawCaption 的 side（Focus.lua）
        filterBarModes = false, -- rev 12：FilterBar 的 dateToggle／kindsDropdown／sortInHeader（Widgets/FilterBar.lua）
        tableHeaderFocus = false, -- rev 12：TableHeader 焦點（onFocusKey／focusRect／focusDescriptor，Widgets/Table.lua）
        toastAvoid = false,       -- rev 12：Toast.setAvoid(owner, fn) 避開區（Widgets/Toast.lua）
        dock = false,             -- rev 13：UI.Dock 家族工具列（Widgets/Dock.lua）
        dropdown = false,         -- rev 14：UI.Dropdown 下拉選單（Widgets/Dropdown.lua）
        scrollPanel = false,      -- rev 16：UI.ScrollPanel 捲動容器（Widgets/ScrollPanel.lua）
        textWrap = false,         -- rev 16：UI.Text.wrap 斷行（TextWrap.lua 載入成功後掛上）
        textFieldInvalid = false, -- rev 16：TextField:setInvalid／isInvalid（Widgets/Controls.lua）
        focusLabel = false,       -- rev 16：控制項 focusLabel() 每幀焦點說明＋捲動容器接線（Focus.lua）
        navList = false,          -- rev 17：UI.NavList 分組側欄導覽（Widgets/NavList.lua）
        sliderRow = false,        -- rev 17：UI.SliderRow 標籤＋滑桿＋數值列（Widgets/Controls.lua）
        preview = false,          -- rev 17：UI.Preview 效果預覽框（Widgets/Preview.lua）
        controlTooltips = false,  -- rev 17：Checkbox／Slider 的 opts.tooltip 與 setTooltip（Widgets/Controls.lua）
        buttonIconColor = false,  -- rev 17：Button 的 opts.iconColor 與 setIconColor（Widgets/Controls.lua）
        opaqueWindow = false,     -- rev 18：Window.new／Dialog.show 的 opts.opaque（Widgets/Window.lua）
        opaquePopup = false,      -- rev 18：彈出清單跟著不透明視窗或 opts.opaque（Dropdown／DatePicker／FilterBar／Autocomplete）
        toastTitleWrap = false,   -- rev 19：Toast 的 title 換行（最多兩行，Widgets/Toast.lua）
        itemPickerVehicleClass = false, -- rev 20：ItemPicker 宇宙的 name 含車輛零件的車型（Widgets/ItemPicker.lua）
        toastHistory = false,     -- rev 21：通知紀錄視窗、Dock 入口與移動模式（Widgets/ToastHistory.lua）
        tileGrid = false,         -- rev 22：UI.TileGrid 方格清單（Widgets/TileGrid.lua）
        modOptionsBackup = false, -- rev 23：UI.ModOptionsBackup 設定備份與逐筆補回（ModOptionsBackup.lua）
        whatsNew = false,         -- rev 24：UI.WhatsNew 更新概要通知（WhatsNew.lua）
        itemPickerMulti = false,  -- rev 25：ItemPicker 多選模式（Widgets/ItemPicker.lua，與 itemPicker 同檔）
        dialogModeless = false,   -- rev 26：Dialog.show 的 opts.modal／anchor（Widgets/Window.lua，與 dialog 同檔）
        dockPrefs = false,        -- rev 27：工具列的玩家設定：不透明度、入口顯示／隱藏（Widgets/Dock.lua，與 dock 同檔）
        textFieldSync = false,    -- rev 28：TextField 的 opts.onTextChange 同步回呼（Widgets/Controls.lua）
        navListTip = false,       -- rev 28：NavList 被截字的列顯示全名提示（Widgets/NavList.lua，與 navList 同檔）
        tabsItemTooltip = false,  -- rev 28：Tabs 的 items[i].tooltip／setItemTooltip（Widgets/Controls.lua）
        toastFontWidth = false,   -- rev 29：Toast 寬度跟字高放大、Toast.currentWidth()（Widgets/Toast.lua，與 toast 同檔）
        navListChoice = false,    -- rev 30：NavList 的列尾分段選擇（Widgets/NavList.lua，與 navList 同檔）
        dialogFit = false,        -- rev 31：Dialog 框寬放得下按鈕、danger 框手把預設在取消（Widgets/Window.lua，與 dialog 同檔）
        navListLock = false,      -- rev 31：NavList 列尾鎖頭 items[i].lock（Widgets/NavList.lua，與 navList 同檔）
        windowMinSize = false,    -- rev 32：Window:setMinSize
        windowPassive = false,    -- rev 32：Window.new 的 opts.passive（需要 Focus）
        textFieldCenterNumbers = false, -- rev 33：TextField.new 的 opts.centerNumbers
        dialogDangerCancel = false, -- rev 34：danger 模態框預設停在取消（Widgets/Window.lua，與 dialog 同檔）
    },
    Theme = Theme,
    Skin = Skin,
    Icons = Icons,
    Text = Text,
}

return MinidoracatUI.v1
