# -*- coding: utf-8 -*-
"""從 V1.lua 產生給 Google Stitch 用的 docs/DESIGN.md（格式：https://github.com/google-labs-code/design.md）。

    python scripts/gen_design_md.py           # 重寫 docs/DESIGN.md
    python scripts/gen_design_md.py --check   # 只比對；與重跑結果不同結束碼 1，V1.lua 讀不懂結束碼 2

色票（DARK 表，ARCHITECTURE §3.2 的唯一權威）、圓角級數（BODY_SHAPES）、圖示 key（ICON_FILES）從 V1.lua 讀；
字型、尺寸、元件說明是本檔常數：改了框架的元件行為或尺寸，要一起改這裡再重跑。
scripts/verify_local.py 第 14 項呼叫 stale() 擋「改了 V1.lua 沒重產」。
../pz-family-docs/scripts/stitch/check_html.py 匯入本檔的 V1、BACKGROUND、palette()、radii()、hex_on()：改它們之後跑它的 --selftest。

正文不手寫 hex 或 token 的透明度：一律寫 token 名，要 hex 時從算出來的值填，否則改色票後正文不會跟著變、閘門也抓不到。
"""
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V1 = os.path.join(REPO, "MOD", "MinidoracatUIFor42", "Contents", "mods", "MinidoracatUIFor42", "42",
                  "media", "lua", "client", "MinidoracatUI", "V1.lua")
OUT = os.path.join(REPO, "docs", "DESIGN.md")

_NUM = r"(\d+(?:\.\d+)?)"
_COLOR = re.compile(rf"^\s*(\w+)\s*=\s*\{{\s*r\s*=\s*{_NUM}\s*,\s*g\s*=\s*{_NUM}\s*,\s*b\s*=\s*{_NUM}\s*,"
                    rf"\s*a\s*=\s*{_NUM}\s*\}},?\s*(?:--.*)?$")
_ICON = re.compile(r'^\s*(\w+)\s*=\s*"(mui_(icon|art)_\w+)\.png",?\s*(?:--.*)?$')
_REF = re.compile(r"^\{(\w+)\.([\w-]+)\}$")

# 規格角色名 → 框架 token。兩種名字都寫字面 hex：Stitch 讀 primary 當 seed 色，colors 內互相參照解不解沒驗證。
# tertiary 給 accent：不給的話 Stitch 會從 seed 轉色相生出第二個強調色；框架只有一個強調色。
# 框架的 surface 與規格同名，不另列。
ROLES = [
    ("primary", "accent"), ("on-primary", "onAccent"), ("secondary", "textMuted"), ("tertiary", "accent"),
    ("neutral", "surface"), ("on-surface", "text"), ("error", "errorText"), ("error-container", "errorSurface"),
    ("outline", "border"),
]
BACKGROUND = "#2A2A2A"  # 代表視窗後面的遊戲畫面，不是框架 token（本檔唯一的假設色）

# token 的用途（英文，給 Stitch）。V1.lua 多了新 token 而這裡沒寫，render() 直接報錯，不會漏。
USAGE = {
    "surface": "Window body. Translucent over the game world by default; opaque windows draw it solid.",
    "surfaceTitle": "Title bar overlay on top of the window body.",
    "well": "Fill of inputs, normal buttons, dropdowns, tab strips, table headers and the toggle off-track.",
    "border": "1 px outline of windows, inputs, buttons and dividers.",
    "text": "Primary text and glyphs.",
    "textMuted": "Secondary text, group headers, idle tabs and chips.",
    "textFaint": "Placeholders, hints and scrollbar thumbs.",
    "textDisabled": "Disabled labels and glyphs.",
    "accent": "The single amber accent: primary button fill, focus ring, selected underline and marker, toggle on.",
    "hover": "Hover overlay.",
    "selected": "Selected row, tab or segment overlay; also the pressed state.",
    "errorSurface": "Danger button fill and error banners.",
    "errorText": "Error text, danger button label and border, invalid field border.",
    "onAccent": "Text and glyphs on the amber accent fill.",
    "titleText": "Window title; close button on hover.",
    "titleMuted": "Idle close button.",
    "warning": "Non-error warnings (expiring, almost full, limit reached).",
    "card": "Tile and card background in grids.",
}

# ---- 字級 ----
# UIFont.Small 的行高，遊戲字型大小 1..5（media/fonts/.Font size reference.txt；EN/1x/zomboidSmall.fnt＝19）。
# 設計基準＝字型大小 2：選項預設「自動」（Core.java:219），螢幕高 1080..1211 時是 2（Core.getOptionFontSizeReal）。
FONT_LINE = (16, 19, 26, 33, 38)
AUTO_HEIGHT = ("below 1080", "1080-1211", "1212-1475", "1476-1871", "1872 and up")
DESIGN_SIZE = 2
MEDIUM_LINE, LARGE_LINE = 29, 33  # UIFont.Medium／Large 在字型大小 2 的行高（同一份 reference）
EM = 1.362  # Noto Sans 的 (ascent + descent) / em：.fnt 的 size 是格高，CSS 字級＝行高 / EM


def css_px(line):
    return round(line / EM)


def derived(h):
    """字高 h 時的 (控制項與標題列高, 清單列高, 開關列高, Toast 寬)。
    Controls.lua fontH+10、Window.lua max(24, fontH+10)、NavList.lua max(24, fontH+8)、
    Controls.lua max(20, fontH+4)、Toast.lua currentWidth()。"""
    toast = 300 if h <= 16 else int(284 * h / 16 * 1.06) + 16
    return max(24, h + 10), max(24, h + 8), max(20, h + 4), toast


H = FONT_LINE[DESIGN_SIZE - 1]
CONTROL_H, ROW_H, TOGGLE_ROW_H, TOAST_W = derived(H)

# shortcut: sizes here and the widget numbers in the prose are copied from widget constants and the gate does not catch drift; parse them if they start changing often.
# 出處：DockSettings.lua PAD／GAP、Controls.lua PAD_X／FIELD_PAD／ICON_SIZE／ICON_GAP／TOGGLE_WIDTH、V1.lua TOGGLE_TRACK_HEIGHT。
SPACING = [
    ("control-height", CONTROL_H), ("title-bar-height", CONTROL_H), ("row-height", ROW_H),
    ("toggle-row-height", TOGGLE_ROW_H), ("window-padding", 10), ("gap", 8), ("button-padding-x", 10),
    ("field-padding-x", 6), ("icon", 16), ("icon-gap", 6), ("toggle-width", 36), ("toggle-height", 20),
]

# 控制項不寫 padding：規格只收一個值，會被當成四邊，按鈕就比 control-height 高；左右內距寫在正文。
COMPONENTS = [
    ("window", [("backgroundColor", "{colors.surface}"), ("textColor", "{colors.text}"),
                ("typography", "{typography.body-md}"), ("rounded", "{rounded.md}"), ("padding", "10px")]),
    ("window-title-bar", [("backgroundColor", "{colors.surfaceTitle}"), ("textColor", "{colors.titleText}"),
                          ("height", f"{CONTROL_H}px")]),
    ("button", [("backgroundColor", "{colors.well}"), ("textColor", "{colors.text}"),
                ("rounded", "{rounded.md}"), ("height", f"{CONTROL_H}px")]),
    ("button-hover", [("backgroundColor", "{colors.hover}")]),
    ("button-primary", [("backgroundColor", "{colors.accent}"), ("textColor", "{colors.onAccent}"),
                        ("rounded", "{rounded.md}"), ("height", f"{CONTROL_H}px")]),
    ("button-danger", [("backgroundColor", "{colors.errorSurface}"), ("textColor", "{colors.errorText}"),
                       ("rounded", "{rounded.md}"), ("height", f"{CONTROL_H}px")]),
    ("button-ghost", [("textColor", "{colors.text}")]),
    ("button-disabled", [("textColor", "{colors.textDisabled}")]),
    ("chip", [("textColor", "{colors.textMuted}"), ("rounded", "{rounded.lg}"), ("height", f"{CONTROL_H}px")]),
    ("chip-active", [("backgroundColor", "{colors.selected}"), ("textColor", "{colors.accent}")]),
    ("text-field", [("backgroundColor", "{colors.well}"), ("textColor", "{colors.text}"),
                    ("rounded", "{rounded.md}"), ("height", f"{CONTROL_H}px")]),
    ("dropdown", [("backgroundColor", "{colors.well}"), ("textColor", "{colors.text}"),
                  ("rounded", "{rounded.md}"), ("height", f"{CONTROL_H}px")]),
    ("tabs", [("backgroundColor", "{colors.well}"), ("textColor", "{colors.textMuted}"),
              ("rounded", "{rounded.md}"), ("height", f"{H + 12}px")]),  # Controls.lua Tabs.new：fontH + 12
    ("tab-selected", [("backgroundColor", "{colors.selected}"), ("textColor", "{colors.text}")]),
    ("toggle-on", [("backgroundColor", "{colors.accent}"), ("rounded", "{rounded.lg}"),
                   ("width", "36px"), ("height", "20px")]),
    ("toggle-off", [("backgroundColor", "{colors.well}"), ("rounded", "{rounded.lg}"),
                    ("width", "36px"), ("height", "20px")]),
    ("list-row", [("textColor", "{colors.text}"), ("height", f"{ROW_H}px")]),
    ("list-row-hover", [("backgroundColor", "{colors.hover}")]),
    ("list-row-selected", [("backgroundColor", "{colors.selected}"), ("textColor", "{colors.accent}")]),
    ("group-header", [("textColor", "{colors.textMuted}"), ("typography", "{typography.label-md}")]),
    ("table-header", [("backgroundColor", "{colors.well}"), ("textColor", "{colors.textMuted}"),
                      ("height", f"{CONTROL_H}px")]),
    ("tile-card", [("backgroundColor", "{colors.card}"), ("rounded", "{rounded.md}")]),
    ("toast", [("backgroundColor", "{colors.surface}"), ("textColor", "{colors.text}"),
               ("rounded", "{rounded.md}"), ("width", f"{TOAST_W}px"), ("padding", "8px")]),
]


def _block(src, name):
    m = re.search(rf"^local {name} = \{{\n(.*?)^\}}", src, re.M | re.S)
    if not m:
        raise ValueError(f"V1.lua 找不到 local {name} = {{ ... }}")
    return m.group(1)


def _entries(src, name, pattern, shape):
    """表裡空行與註解行以外，每行都要符合 pattern；讀不懂或 key 重複就報錯（不靜默略過）。"""
    seen = {}
    for line in _block(src, name).splitlines():
        if not line.strip() or line.strip().startswith("--"):
            continue
        m = pattern.match(line)
        if not m:
            raise ValueError(f"V1.lua {name} 有一行讀不懂（要 {shape}）：{line.strip()}")
        if m.group(1) in seen:
            raise ValueError(f"V1.lua {name} 的 key 重複：{m.group(1)}")
        seen[m.group(1)] = m
    return seen


def palette(src):
    rows = _entries(src, "DARK", _COLOR, "token = { r = .., g = .., b = .., a = .. }")
    colors = {k: tuple(float(v) for v in m.group(2, 3, 4, 5)) for k, m in rows.items()}
    over = sorted(k for k, c in colors.items() if max(c) > 1)
    if over:
        raise ValueError(f"V1.lua DARK 有分量大於 1 的 token（要 0..1）：{', '.join(over)}")
    return colors


def radii(src):
    m = re.search(r"^local BODY_SHAPES = \{(.*?)\}$", src, re.M)
    if not m:
        raise ValueError("V1.lua 找不到 local BODY_SHAPES = { [0] = ..., ... }")
    return sorted(int(r) for r in re.findall(r"\[(\d+)\]\s*=", m.group(1)))


def icon_keys(src):
    geo, art = [], []
    for key, m in _entries(src, "ICON_FILES", _ICON, 'key = "mui_icon_*.png" 或 "mui_art_*.png"').items():
        (art if m.group(3) == "art" else geo).append(key)
    return geo, art


def _byte(v):
    return int(v * 255 + 0.5)


def hex_on(color, base):
    """color 疊在不透明 base（0..1 的 r, g, b）上的 #RRGGBB。"""
    r, g, b, a = color
    return "#" + "".join(f"{_byte(a * c + (1 - a) * k):02X}" for c, k in zip((r, g, b), base))


def rgba(color):
    r, g, b, a = color
    return f"rgba({_byte(r)}, {_byte(g)}, {_byte(b)}, {a:g})"


def render(src):
    dark = palette(src)
    missing = sorted(set(dark) - set(USAGE))
    if missing:
        raise ValueError(f"gen_design_md.py 的 USAGE 少了 token 說明：{', '.join(missing)}")
    unknown = sorted({t for _, t in ROLES} - set(dark))
    if unknown:
        raise ValueError(f"gen_design_md.py 的 ROLES 指到 V1.lua DARK 沒有的 token：{', '.join(unknown)}")
    levels = radii(src)
    if levels != [0, 3, 6, 10, 20]:
        raise ValueError(f"BODY_SHAPES 的圓角級數變了：{levels}；改 gen_design_md.py 的 rounded 命名與 Shapes 那句"
                         "「do not use 4, 8, 12, 16 or 24」")
    geo, art = icon_keys(src)
    base = dark["surface"][:3]  # 合成底＝視窗本體：不透明視窗（rev 18 opaque）就是這樣畫，預設 80% 視窗在暗場景上差不到 1/255
    hexes = {k: hex_on(c, base) for k, c in dark.items()}
    # 正文有兩處照現在的色票下的結論；色票改到不成立時要人來改那幾句，不靜默產出說錯的規格。
    if hexes["well"] != hexes["surface"]:
        raise ValueError("well 疊在視窗本體上不再和 surface 同色：改 gen_design_md.py Elevation 的"
                         "「`well`, which matches the window body」")
    if not dark["accent"][0] >= dark["accent"][1] > dark["accent"][2]:
        raise ValueError("accent 不再是琥珀色（r >= g > b）：改 gen_design_md.py 正文與 USAGE 裡的 amber")
    rounded = dict(zip(("none", "sm", "md", "lg", "xl"), levels))
    typography = [("body-md", H), ("label-md", H), ("headline-md", MEDIUM_LINE), ("headline-lg", LARGE_LINE)]

    known = {"colors": {r for r, _ in ROLES} | set(dark) | {"background"},
             "typography": {n for n, _ in typography} | {"numeric-mono"}, "rounded": set(rounded)}
    for comp, props in COMPONENTS:
        for _, value in props:
            ref = _REF.match(value)
            if ref and ref.group(2) not in known.get(ref.group(1), ()):
                raise ValueError(f"gen_design_md.py 的 COMPONENTS {comp} 參照不存在的 {value}")

    out = []
    w = out.append
    w("---")
    w("# Generated by scripts/gen_design_md.py from V1.lua - do not edit.")
    w("version: alpha")
    w("name: Minidoracat UI for Project Zomboid")
    w("description: In-game floating windows for Project Zomboid Build 42 mods. Dark, flat, one amber accent.")
    w("# Translucent tokens are composited on the window body; Lua code uses token names, not these hex values.")
    w("colors:")
    for role, token in ROLES:
        w(f'  {role}: "{hexes[token]}"')
    w(f'  background: "{BACKGROUND}"')
    for token in dark:
        w(f'  {token}: "{hexes[token]}"')
    w("typography:")
    for name, line in typography:
        w(f"  {name}:")
        w("    fontFamily: Noto Sans")
        w(f"    fontSize: {css_px(line)}px")
        w("    fontWeight: 600")
        w(f"    lineHeight: {line}px")
    w("  numeric-mono:")  # UIFont.Code＝zomboidCode.fnt（Courier New size=-14、lineHeight 16），各字型大小都用這一張
    w("    fontFamily: Courier New")
    w("    fontSize: 14px")
    w("    fontWeight: 400")
    w("    lineHeight: 16px")
    w("rounded:")
    for name, r in rounded.items():
        w(f"  {name}: {r}px")
    w("spacing:")
    for name, v in SPACING:
        w(f"  {name}: {v}px")
    w("components:")
    for comp, props in COMPONENTS:
        w(f"  {comp}:")
        for k, v in props:
            w(f'    {k}: "{v}"' if v.startswith("{") else f"    {k}: {v}")
    w("---")
    w("")
    w(OVERVIEW)
    w("## Colors")
    w("")
    w("Front-matter hex values show each token on the window body: translucent tokens are composited over")
    w("`surface` at full opacity. That is how opaque windows render and, within 1/255, how a default translucent")
    w("window looks over a dark scene. In game most windows are translucent (see Raw RGBA). When rebuilding a")
    w("design in Lua, use the token names (`theme.colors.<token>`) and never copy these hex values.")
    w("`background` is not a framework token: it only stands in for the game world behind the windows.")
    w("")
    w("There is one accent (`accent`, amber). Everything else is black, white and gray at different opacities;")
    w("`warning` and the error pair are for status only, never for decoration.")
    w("")
    w("| Token | Hex (on window body) | Raw RGBA | Use |")
    w("|---|---|---|---|")
    for token, c in dark.items():
        w(f"| `{token}` | `{hexes[token]}` | `{rgba(c)}` | {USAGE[token]} |")
    w("")
    w("Standard role names are aliases of framework tokens: "
      + ", ".join(f"`{role}` = `{token}`" for role, token in ROLES) + ".")
    w("")
    w(TYPOGRAPHY)
    w("| Game font size (auto at screen height) | Line height H | CSS font size | Control and title bar, H + 10 "
      "| List row, max(24, H + 8) | Toggle row, max(20, H + 4) | Toast width |")
    w("|---|---|---|---|---|---|---|")
    for size, (line, height) in enumerate(zip(FONT_LINE, AUTO_HEIGHT), 1):
        control, row, toggle, toast = derived(line)
        mark = " (design size)" if size == DESIGN_SIZE else ""
        w(f"| {size}{mark} ({height}) | {line} px | {css_px(line)} px | {control} px | {row} px | {toggle} px "
          f"| {toast} px |")
    w("")
    w(LAYOUT)
    scale = ", ".join(str(r) for r in levels[:-1]) + f" and {levels[-1]} px"
    w("## Shapes")
    w("")
    w(f"Corner radius comes only from the scale {scale}; do not use 4, 8, 12, 16 or 24. Windows and controls use")
    w(f"{rounded['md']} px (`md`) by default; the title bar follows the window's top corners. Chips and toggle")
    w(f"switches are capsules (`lg`, {rounded['lg']} px). Table rows, dropdown-list rows and calendar cells are")
    w("square; nav-list row highlights and the toggle-row hover use the control radius. An element too small")
    w("for its radius falls back to square corners. Borders are always 1 px.")
    w("")
    w(COMPONENT_NOTES)
    w("## Iconography")
    w("")
    w("UI glyphs are flat single-color white shapes (32 px source), shown at 16 px in controls and tinted with the")
    w("control's text color. Use glyphs only for the concepts listed below (in a mockup the closest Material")
    w("Symbols glyph is fine: outlined for line glyphs, filled for silhouettes); no multi-color glyphs and no")
    w("emoji. If no concept fits, use a text label.")
    w("Item pictures and mod logos (colored textures) are allowed as button, window, nav-row, dock and tile icons.")
    w("")
    w("- Line glyphs (outline style): " + ", ".join(f"`{k}`" for k in geo))
    w("- Silhouette glyphs (solid shapes): " + ", ".join(f"`{k}`" for k in art))
    w("")
    w(MAPPING)
    return "\n".join(out).rstrip("\n") + "\n"


OVERVIEW = """## Overview

In-game floating windows for Project Zomboid (Build 42) mods. A screen is one or more small fixed-size
windows (about 300-700 px wide) floating over the isometric game world at 1920x1080. It is never a website,
a mobile app or a SaaS dashboard: no navigation bar, hero, footer, landing sections, KPI cards, page scroll
or responsive breakpoints. Draw the windows on a plain `background` fill that stands in for the game world
and leave the rest of the canvas empty.

The UI itself is plain and neutral: dense, flat and utilitarian. Near-black panels, white and gray text,
1 px gray borders and one amber accent. The game engine only draws filled or translucent rectangles,
9-slice rounded panels in five fixed radii, bitmap text and small single-color glyphs, so a design must be
buildable from those.
"""

TYPOGRAPHY = f"""## Typography

One typeface: Noto Sans SemiBold (weight 600), the game's bitmap UI font. Traditional Chinese uses
Noto Sans TC SemiBold on the same line height (glyphs about {round(H / 1.448)} px wide at the design size);
labels may mix Chinese and English. Almost all text is `body-md`: window titles, labels, buttons, list rows
and inputs. `headline-md` is rare (picker titles) and the framework does not use `headline-lg`. There is no
other weight, no italic, no letter-spacing and no uppercase styling; hierarchy comes from text color, not
from size.

`numeric-mono` (Courier New) is only for ASCII numbers and codes. It has no Chinese glyphs and does not
scale with the player's font size.

Front-matter sizes are for the default 1920x1080 setup (game font size {DESIGN_SIZE}). Players can scale text
up to twice that, and every size derived from the line height H grows with it. Leave room: text that does
not fit is cut with "..." (full text in a tooltip) and never wraps inside a control.
"""

LAYOUT = f"""## Layout

Controls sit at absolute positions inside a window; there is no page grid. At the design size controls and
the title bar are {CONTROL_H} px tall, list rows {ROW_H} px, window padding is 10 px and gaps are 8 px.
Rows of one list touch each other: no gap between list rows, toggle rows or table rows; the row height is
the spacing. Buttons have 10 px side padding, text fields 6 px. A settings row puts the label on the left
and the control right-aligned on the same row; when both do not fit, the label moves above the control. Long
content scrolls in its own area inside the window: a scroll panel has an 8 px scrollbar in a 12 px gutter,
drawn only when content overflows; tables and long lists use a 10 px scrollbar and dropdown lists a 3 px one.

## Elevation & Depth

Completely flat: no drop shadows, blur, glass, gradients, glow or inner shadows. Depth comes only from the
overlay tokens (`surfaceTitle`, `hover`, `selected`, `card`), 1 px `border` lines and the amber `accent`.
Inputs and normal buttons are filled with `well`, which matches the window body, so the 1 px `border` is what
separates them. Popups (dropdown lists, date picker, tooltips, dialogs) are the same flat bordered panel
drawn on top.
"""

COMPONENT_NOTES = f"""## Components

- **Window**: `surface` body with a 1 px `border`. Title bar ({CONTROL_H} px, `surfaceTitle` overlay) with an
  optional 16 px icon, the title in `titleText` and a 14 px close "x" on the right (`titleMuted`, `titleText`
  on hover). No divider line under the title bar: the overlay alone separates it from the body. Optional
  12 px resize grip in the bottom-right corner.
- **Dialog**: 360 px wide, 12 px padding, wrapped body text, buttons right-aligned, at least 80 px wide and
  8 px apart. Confirm is a primary button (danger for destructive actions), cancel a normal one.
  A modal destructive dialog with a cancel button opens with the focus ring on cancel
  (with a text field: the caret starts in the field).
- **Button**: {CONTROL_H} px tall, 10 px side padding, optional 16 px icon left of the label. Normal: `well`
  fill and `border`. Primary: `accent` fill, `onAccent` label. Danger: `errorSurface` fill, `errorText` label
  and border. Ghost: no fill and no border. Hover adds the `hover` overlay, pressed the `selected` overlay.
  Disabled: label in `textDisabled` at full opacity, fill and border at 45% opacity (never one opacity on
  the whole control); a disabled primary button looks like a disabled normal button.
- **Chip**: capsule with a `border` outline and `textMuted` label. Active: `selected` fill, `accent` border
  and label, 2 px `accent` underline.
- **Text field**: `well` fill, 1 px `border` (`accent` when focused; `errorText` when invalid, with a warning
  glyph on the right), `textFaint` placeholder, optional clear button.
- **Toggle**: 36x20 capsule switch with a white 16 px knob; on is `accent`, off is `well` with a `border`.
  The label sits right of it. There are no square checkboxes and no radio buttons.
- **Tabs**: one `well` strip with a `border`, {H + 12} px tall. Idle tabs are `textMuted`; the selected tab
  has the `selected` fill, `text` label and a 2 px `accent` underline.
- **Dropdown**: a normal button with a 7x4 solid triangle on the right (`textMuted`, pointing down; while
  open it points up and it and the border turn `accent`). The list is a flat bordered panel below it; the
  selected row has the `selected` fill, a 2 px `accent` bar on the left and an `accent` label.
- **Slider**: 4 px track filled with `accent` up to a 12 px round knob; value text to the right.
- **Nav list (sidebar)**: `textMuted` group headers and {ROW_H} px rows with a 16 px icon and a label. The
  selected row has the `selected` fill, a 2 px `accent` bar on the left and an `accent` label. A row may end
  with a 32x20 toggle or with a segmented choice of 2-3 short options; segmented choice exists only there.
- **Table**: header row on `well`, {CONTROL_H} px, `textMuted` labels; only the sorted column is `accent`,
  with a 7x4 arrow. Rows are square; even rows get a faint stripe (two thirds of `hover`), hovered and
  selected rows the `hover` and `selected` overlays.
- **Tile grid**: cards on the `card` overlay with an icon or item picture and a short label.
- **Toast**: {TOAST_W} px notification near the top-right corner: `surface` fill and a 1 px border whose
  color the sender picks (gray by default). No colored side stripe.
- **Family toolbar (dock)** and notifications come from the framework. Do not design launcher bars or
  floating action buttons.

## Do's and Don'ts

- Do build hierarchy from 1 px borders, the overlay tokens and text colors.
- Do keep every window flat, dark and compact, with the amber accent on a few key elements only.
- Do use only the listed glyph concepts and the five corner radii.
- Do keep labels short so Chinese and English both fit, and keep given strings exactly as written.
- Don't add drop shadows, blur, glass, gradients, glow, background images or illustrations.
- Don't add themed decoration: grunge textures, stencil or military fonts, rust, tape, blood.
- Don't use web or mobile patterns: hero sections, image cards, KPI cards, floating action buttons, bottom
  navigation, avatars, hamburger menus.
- Don't use a second text font, other weights, italic or decorative fonts, and don't set Chinese in the
  monospace font.
- Don't use square checkboxes or radio buttons: use the toggle switch, tabs or a dropdown. Segmented choice
  is only for the end of a nav-list row.
- Don't use colors outside the palette (no blue links, no purple, no colored panels other than danger).
"""

MAPPING = """## Framework Mapping

Designs are rebuilt by hand with the Lua framework `MinidoracatUI` (`UI = MinidoracatUI.v1`); Stitch HTML is
not shipped.

- Map every color back by token name; colors outside this palette are out of scope.
- Map every glyph to one of the icon keys above (`UI.Icons`).
- The family toolbar (`UI.Dock`) and notifications (`UI.Toast`) are provided by the framework; a screen does
  not draw its own launcher bar or floating button.
- Name each element with the matching widget:

| Design element | Framework widget |
|---|---|
| Window, modal dialog | `UI.Window`, `UI.Dialog` |
| Button, chip | `UI.Button` (`style` = normal, primary, danger, ghost, chip) |
| Text field | `UI.TextField` |
| Toggle with label | `UI.Checkbox` |
| Tabs | `UI.Tabs` |
| Dropdown | `UI.Dropdown` |
| Slider, labeled slider row | `UI.Slider`, `UI.SliderRow` |
| Sidebar navigation; rows ending in a toggle or segmented choice | `UI.NavList` |
| Scrolling area | `UI.ScrollPanel` |
| Long list | `UI.VirtualList` |
| Table with sortable header | `UI.Table`, `UI.TableHeader` |
| Grid of cards | `UI.TileGrid` |
| Date field and calendar | `UI.DateField`, `UI.DatePicker` |
| Search with suggestions | `UI.Autocomplete` |
| Filter bar | `UI.FilterBar` |
| Item picker overlay | `UI.ItemPicker` |
| Color picker | `UI.ColorPicker` |
| Notification | `UI.Toast` |
| Small preview box | `UI.Preview` |
"""


def stale():
    """docs/DESIGN.md 等於重產結果回 None；不同或缺檔回一句說明。V1.lua 或本檔常數讀不懂丟 ValueError。"""
    with open(V1, encoding="utf-8") as fh:
        text = render(fh.read())
    try:
        with open(OUT, encoding="utf-8", newline="") as fh:
            if fh.read() == text:
                return None
    except FileNotFoundError:
        pass
    return "docs/DESIGN.md 與 V1.lua 重產結果不同：跑 python scripts/gen_design_md.py"


def main():
    try:
        if "--check" in sys.argv[1:]:
            why = stale()
            print(why or "docs/DESIGN.md 與重產結果相同")
            return 1 if why else 0
        with open(V1, encoding="utf-8") as fh:
            text = render(fh.read())
    except ValueError as e:
        print(e, file=sys.stderr)
        return 2
    with open(OUT, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    print(f"寫出 {os.path.relpath(OUT, REPO)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
