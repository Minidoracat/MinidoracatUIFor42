# Changelog

<!-- 撰寫規則摘要（完整版見 ../pz-family-docs/conventions.md「CHANGELOG（雙受眾）」）：
  - bullet 寫給玩家，會整段照貼 Workshop 更新說明：症狀先行、遊戲內名詞、
    禁檔名/函式名/行號/引擎術語；影響版本誠實寫清楚
  - 「> 技術要點：」（選用）只放管理員/modder 需要的行為事實；單次變更的完整
    技術原因寫在 commit message 本文（綁 diff、可 git log 搜尋、永不公開）
  - 紅線：不寫攻擊配方（安全修正只寫「強化了驗證」）、不寫玩家名/座標/Steam ID、
    不寫主機名/路徑/IP -->

所有重要的變更都會記錄在此檔案中。

格式基於 [Keep a Changelog](https://keepachangelog.com/zh-TW/1.1.0/)，版本號遵循 `{PZ版本}-{主版本}.{次版本}.{修訂}` 格式。

## [Unreleased]

### 修正

- **分割畫面時，第二位之後的玩家在自己用手把操作的視窗裡打開選單，現在由自己的手把操作**。以前下拉選單、日期選單和類型篩選選單打開後會跑到第一位玩家手上：開的人選不到東西，第一位一按就把別人的選項改掉；第一位用鍵盤滑鼠時，選單開得出來，手把卻選不了。單人遊玩不受影響。

## [42.23.0-0.27.1] - 2027-01-02

### 修正

- **裝了 Mod Manager 時，模組設定頁又打得開了**。0.27.0 更新後，同時裝著 Mod Manager（或再加 Mod Manager Extension）的人一開模組設定頁就跳錯誤，頁面不出現，選單也回不來。這是我們的問題，不是 Mod Manager 的。
  - 單人更新後就好；多人遊戲在伺服器更新並重新啟動後，玩家下次連線生效。

> 技術要點：Fixes issue #2。`PZAPI.ModOptions` 下拉的 `values` 改回純字串；API rev 不變。

## [42.23.0-0.27.0] - 2027-01-01

### 新增

- **家族工具列可以整條藏起來**。在把手按右鍵選「藏起工具列」，或到「選項 → 模組 → Minidoracat 家族介面」關掉「顯示家族工具列」。藏起來後按工具列快捷鍵（預設是 .）可以暫時叫出來，按 Esc 或開了視窗就收回；手把從世界選單一樣叫得出來。預設照舊顯示。
- **把手的圖可以自己選**：貓娘、Spiffo、箭頭，或跟伺服器一樣（預設）。只影響你自己的畫面。

### 修正

- **工具列快捷鍵改成 Shift、Ctrl 或 Alt 的組合鍵後，單按主鍵不再打開工具列**。
- **選項頁的「排版」和「閒置時不透明度」現在看得到說明**：滑鼠停在選單上就會出現。中文與日文的說明也改成分行，不再是一整條。
- **最大字級配 1280×720 這類小畫面時，工具列設定視窗不再超出畫面**：視窗會加寬，入口清單少列幾列、其餘捲動看。
- **這個函式庫自己的設定也納入備份**：設定檔被清空時，工具列和通知的設定會補回來。

> 技術要點：API rev 不變。玩家把整條工具列藏起來時，`UI.Dock.isDocked(id)` 照樣回 `true`，已接工具列的 MOD 不用改。

## [42.23.0-0.26.0] - 2026-12-25

### 變更

- **刪除、轉讓這類不能反悔的確認視窗，打開時改停在「取消」**。以前直接按 Enter 就會做下去，手滑多按一次就回不來；現在按 Enter 或空白鍵是取消。要確認就按 Tab 移到確認鈕再按 Enter，或照舊用滑鼠點一下。
- **要打字的危險確認視窗，按 Enter 不再直接送出**：會先停在「取消」，按 Tab 再按 Enter 才送出。一般的確認視窗照舊按 Enter 就確認。

> 技術要點：API rev 34 新增 `CAPABILITIES.dialogDangerCancel`。`Dialog.show` 帶 `danger = true`、有取消鈕、模態時生效，呼叫方式不變；非 `danger`、單鈕、非模態的框與手把操作不變。

## [42.23.0-0.25.0] - 2026-12-17

### 新增

- **數量欄可以把數字放在正中央**。使用這個選項時，直接打字、選取數字或用加減鈕調整，游標都會跟著數字移動。其他輸入框維持靠左。

> 技術要點：API rev 33 新增 `CAPABILITIES.textFieldCenterNumbers`。在沒有清除鈕的 `TextField` 同時指定 `onlyNumbers = true` 和 `centerNumbers = true` 即可使用；原用法不變。

## [42.23.0-0.24.0] - 2026-12-14

### 新增

- **支援自動開窗時繼續打字或移動**。採用這項功能的視窗，點入就能操作；沒有其他視窗接收輸入時，也可以按 Tab 先選取第一個項目。
- **視窗可以配合新增的內容調整最小尺寸**。採用這項功能後，只有空間不足時才會自動放大；內容減少時保留你調好的大小。

### 變更

- **改為支援 Build 42.23.0**：需要 42.23.0 以上的遊戲版本，單機與多人皆可。

### 修正

- **在 42.23 進遊戲後，部分 MOD 的設定不再變回預設值**：使用這個函式庫備份設定的 MOD，現在會把缺少的選項補回遊戲實際讀取的設定檔。工具列隱藏的入口與看過的更新概要第一次會沿用舊紀錄；讀取失敗時也不覆蓋原有資料。
- **靠右下角的小視窗重新開啟時，不再往左上方偏移**。
- **剛進遊戲時，其他 MOD 尚未存檔的選項不再變回舊值**：從 0.14.0 起，家族工具列建立和判斷是否顯示通知鈴鐺時，可能會把其他 MOD 剛改的選項改回去。從 0.16.0 起，檢查更新概要時也可能發生。現在這三處都會保留變更。
- **拖曳滑桿時隱藏介面，放開後不會再跟著滑鼠改值**。恢復顯示時也不會把原本的視窗換成已關掉的另一個視窗。畫面邊緣的方格說明會移到看得見的位置。
- **大字級下，手把能逐行捲動多行文字**。十字鍵捲到頂端或底端再按一次才移到別處，右搖桿也能捲動。收合的視窗不再搶走手把，先收合主視窗再關子視窗也會還原操作。
- **切頁後不會被舊焦點捲回去**。替補按鈕還在畫面外時，第一次按確認只會移到它，不會直接執行。用 Esc 關閉通知紀錄也不會同時暫停遊戲。
- **通知裡的換行不再讓兩行字疊在一起**，通知紀錄可讀到長標題末尾的版本號。自動避開視窗時會按字級預留三則單行通知的高度；下方放不下時仍留在原位。

> 技術要點：`versionMin` 改為 42.23.0；依賴本函式庫的 MOD 的 `versionMin` 不可低於它，否則在舊版遊戲會整包無法載入。`API_REVISION` 升至 32，原用法不變。探測 `CAPABILITIES.windowMinSize` 後，可用 `win:setMinSize(width, height)` 調整可縮放視窗的下限；`CAPABILITIES.windowPassive` 表示支援 `passive = true`，需要主動接手輸入時請先顯示視窗再呼叫 `UI.Focus.onFocus(win)`。設定備份補回的對象是原版共用的 `ModOptions.ini`，不是各 MOD 私有目錄裡的同名檔。

## [42.22.2-0.23.1] - 2026-12-13

### 修正

- **可以拉大小的視窗不再比畫面大**：使用這個函式庫的 MOD 視窗，在小螢幕或字型大小調大時，可以拉大小的視窗以前會超出畫面下緣，右下角的拉把也跟著跑到畫面外、縮不回來；現在會自動縮到畫面放得下。
- **視窗標題太長時不再壓到右上角的關閉鈕**：使用這個函式庫的 MOD 視窗與確認框，標題比視窗寬時（例如德文加上車名）以前會畫到關閉鈕底下；現在超出的部分改成「...」，拉窄視窗時也跟著截。

### 變更

- **挑選物品時的勾選改成開關**：一次勾選多種物品的畫面（例如經濟系統的求購單），每列前面的方形勾選框改成列尾的開關，和其他設定畫面的開關一樣；點一下打開、再點一下關掉，用法不變。

> 技術要點：`API_REVISION` 不變（31），consumer 不必改。`UI.Window`：`resizable` 的視窗比畫面寬或高時每幀縮到畫面大小（不小於 `minWidth`／`minHeight`，照常呼叫 `onResize`）；不可縮放的視窗照舊不改尺寸，寬高要 consumer 自己夾在畫面內。`UI.Window`／`UI.Dialog` 的標題以 `UI.Text.fit` 截到關閉鈕左緣（`closable=false` 時到右留白前），`win.title` 保留全文，標題或寬度變了才重新量字；已經自己截字的 consumer 可以拿掉。`UI.ItemPicker` 多選模式的勾選改畫 `Skin.toggle`，名稱與類別行讓出列尾 40px。

## [42.22.2-0.23.0] - 2026-12-12

### 修正

- **確認框的按鈕不再擠出框外**：使用這個函式庫的 MOD 跳出確認框（例如自由建造的「捨棄」確認）時，在俄文、德文這類字比較長的語言，或字型大小調大時，按鈕以前會互相重疊或超出框外；現在框會自動放寬到按鈕放得下，畫面不夠寬時兩顆按鈕改成上下排。
- 確認框的內容長到超出畫面時，多出來的文字改成「...」，按鈕一定看得到、按得到。

### 變更

- **用手把操作時，危險動作的確認框預設停在「取消」**：例如捨棄、刪除這類確認，手把按 A 不會直接確認，要先移到確認鈕再按。鍵盤與滑鼠不變。

### 新增

- 側欄清單的一列可以顯示鎖頭，表示這項由伺服器設定鎖住、玩家不能改（小地圖設定視窗會用到）。

> 技術要點：`API_REVISION` 31。`CAPABILITIES.dialogFit`：`UI.Dialog.show` 的 `width` 改為最小寬，框架放寬到按鈕列放得下（夾在畫面寬內，再放不下就上下疊、取消在上），沒給 `width` 時預設寬跟字高放大；danger 框有取消鈕時手把預設焦點在取消。consumer 不必改。`CAPABILITIES.navListLock`：`UI.NavList` 的 item 加 `lock = true`，列尾畫鎖頭、忽略 `switch`／`choice`；同一列給停用的 `switch` 就能在舊框架退回停用開關。

## [42.22.2-0.22.2] - 2026-12-05

### 修正

- **很長的側欄清單不再拖慢遊戲**：使用這個函式庫的 MOD 裡，側欄清單有幾百項時（例如自由建造的分類清單選「全部來源」），開著視窗時每一幀都在畫捲到看不見的項目；現在只畫看得到的那幾項，項目再多也不會變慢。

> 技術要點：`API_REVISION` 不變（30），consumer 不必改。`UI.NavList` 的 prerender 只處理和可視範圍（自身高度 ∩ `UI.ScrollPanel` 祖先的可視區）相交的列，滑鼠找列改二分搜尋；外觀與行為不變。

## [42.22.2-0.22.1] - 2026-11-30

### 修正

- **挑選物品的視窗不再透出後面的字**：使用這個函式庫的 MOD 打開挑選物品的視窗時，以前視窗底下會隱約看到後面頁面的文字，現在是完整不透明的底。
- 挑選物品的視窗裡，搜尋框下方那一行提示（共幾項符合、沒有符合的物品）不再被搜尋框的說明蓋住。

> 技術要點：`API_REVISION` 不變（30），consumer 不必改。`UI.ItemPicker` 的背板改用 `Skin.solidFill`（深色主題的 `surface` 帶 0.8 透明度）；搜尋框的焦點目標帶 `captionSide = "none"`，不畫焦點說明。

## [42.22.2-0.22.0] - 2026-11-30

### 新增

- **側欄清單的一列可以有 2～3 個選項選一個**：使用這個函式庫的 MOD 可以在清單列尾放一排選項，例如「全部／管理員／關」，用滑鼠點想要的那一個就好。
  - 鍵盤或手把：按右移到第一個選項，左右移動，按 Enter 或 A 選定；在最後一個選項再按右，會移到下一個欄位。
  - 清單太窄放不下時，改成「< 目前選項 >」，點左半或右半換上一個、下一個。

### 修正

- 點側欄清單的開關後，若 MOD 當下重新排了清單，鍵盤與手把的選取不再跳到別的列。

> 技術要點：`API_REVISION` 30，新旗標 `navListChoice`。`UI.NavList` 的 `items[i].choice = { options = { {id, label}, ... }, get, set, enabled }`，有效選項 ≥ 2 才畫；同一列同時給 `switch` 與 `choice` 時新框架用 `choice`，rev 29 以下照舊畫開關，可以當舊框架的退路。既有 consumer 不必改。規格見 `docs/ARCHITECTURE.md` §3.19「分段選擇」。

## [42.22.2-0.21.1] - 2026-11-28

### 修正

- **用手把時，捲到底的說明框不再把焦點卡住**：說明、明細這類可以捲動的文字，捲到底再按「下」會移到下面的按鈕或欄位，捲回頂端再按「上」會移到上面的，和清單一樣。所有使用這個函式庫的 MOD 都適用。
  - 鍵盤不變：方向鍵捲到底時焦點留在原處，照舊用 Tab 離開。
  > 原因：以前只要內容能捲，十字鍵每按一次都算「捲過了」，捲到底之後焦點一直停在那個框，只能按左右鍵離開。

> 技術要點：`API_REVISION` 不變（29），consumer 不必改。`kind = "scroll"` 目標的上下鍵在捲動位置沒變時算沒處理，手把改走 `Focus.step`；自己實作 `setScrollOffset` 的元件要把位置寫回 `scrollOffset`（判斷讀它）。原版多行輸入框（`UITextBox2`）每幀把位置吸到整行，判斷照吸附後的位置。PgUp／PgDn／Home／End 在 scroll 目標到邊時改捲外層的捲動容器（有的話）。

## [42.22.2-0.21.0] - 2026-11-17

### 修正

- **字型放大時，通知不再被截掉**：遊戲選項的字型大小調大時（2K、4K 螢幕選「自動」也會這樣），通知框還是原本的寬度，字變大後一行放不了幾個字，較長的通知（例如 MOD 更新概要）最後會被截成「...」。現在通知框會跟著字型一起變寬，右緣位置不變、往左長；畫面太窄時不會超出螢幕。用遊戲原本字型、字型大小 1 時外觀不變（有些翻譯包的字型本來就比較大，字型大小 1 也會變寬一點）。
- **通知紀錄裡，來源名稱不再和時間疊在一起**：字型變大時，「N 分鐘前」比較長，會壓到左邊的來源名稱；現在來源名稱會在時間左邊先截斷。
- 你自己移過的通知位置，在換了字型大小後仍貼著原本的右緣（放在畫面右半邊時）。

> 技術要點：`API_REVISION` 29，新旗標 `toastFontWidth`。`UI.Toast.currentWidth()` 回目前的通知寬：NewSmall 字高 ≤ 16 時 300，否則 `floor(284 × 字高 / 16 × 1.06) + 16`，夾在螢幕寬 − 32、至少 300；`Toast.WIDTH` 仍是 300。不加旗標也生效，consumer 不必改；要在通知框外對齊或預估行數的請讀 `currentWidth()`。玩家位置的存檔多 `w`、`r` 兩個欄位。

## [42.22.2-0.20.0] - 2026-11-17

### 新增

- **側欄名稱太長被截掉時，滑鼠停上去看得到全名**：用這個函式庫做的分類側欄（例如設定視窗左邊那一欄），名稱放不下會截成「...」；現在滑鼠停在那一列上，會跳出完整名稱。名稱沒被截的列不會跳。用鍵盤或手把移到那一列時顯示的全名，也不再帶著名稱前面的空白。
- **分頁也能有說明，按不了的分頁也看得到**：使用這個函式庫的 MOD 可以替每個分頁加一段說明，例如「要先蓋好工作台」。滑鼠停在分頁上就會顯示，暫時按不了的分頁也一樣。
- **輸入框可以在貼上的當下就擋掉內容**：例如太長的貼上會被立刻清掉，不會留在框裡被再次複製出去。
- 新增「復原」圖示，供使用這個函式庫的 MOD 使用。

> 技術要點：`API_REVISION` 28，新旗標 `textFieldSync`、`navListTip`、`tabsItemTooltip`。`UI.TextField.new` 的 `opts.onTextChange(field, text)`（建構時給）：原生框內容一變就同步呼叫（打字、Backspace／Delete、貼上、清除鈕、手把螢幕鍵盤確認；剪下、IME 組字送出、`setText`、`maxLength` 截字不觸發，照舊由 `onChange` 涵蓋，所以 `text` 可能比 `maxLength` 長），在回呼裡 `setText` 不再觸發、也不會讓下一幀的 `onChange` 補報；回呼出錯由框架接住、不再往上丟。Tabs 的 `items[i].tooltip` 與 `setItemTooltip(id, text)`（nil 或空字串＝拿掉）。NavList 截字列的全名提示不必改程式；`focusLabel()` 改回去頭尾空白的名稱。Icons 新增 `undo`。既有 consumer 不必改。

## [42.22.2-0.19.0] - 2026-11-13

### 新增

- **家族工具列可以調不透明度**：沒在用工具列時，可以讓它變淡，不擋住後面的畫面：100%（預設）、75%、50%、25%。滑鼠移到工具列上、拖曳它、或用快捷鍵與手把操作時，會回到完全不透明。紅點、數字與警示框不會變淡，待處理的事照樣看得清楚。在工具列的把手上按右鍵選「閒置時不透明度」，或到「選項 → 模組 → Minidoracat 家族介面」調整。
- **可以選工具列要顯示哪些入口**：在把手上按右鍵選「工具列設定...」，會開一個設定視窗，勾掉不想看到的入口，它就從工具列消失；隨時可以再勾回來，或按「全部顯示」。入口全部藏起時把手還在，設定找得回來。排版、不透明度與「恢復預設位置」也在這個視窗裡。
- **鍵盤與手把也能開工具列設定**：按工具列快捷鍵（預設「.」）後，用方向鍵移到把手再按 Enter（手把按 A），就會開設定視窗。以前「恢復預設位置」只有滑鼠右鍵選單做得到。
- **其他作者的 MOD 可以把按鈕加進工具列**：寫法公開在 GitHub 的工具列指南（英文）。加進來的入口一樣可以在工具列設定裡藏起。

### 修正

- **工具列的入口太多時，超出螢幕的按不到**：直排或橫排的入口多到超出螢幕時，現在會自動多排一欄（或一列）。

> 技術要點：`API_REVISION` 27、`CAPABILITIES.dockPrefs`。`ModOptions` 新增下拉 `dockOpacity`（1–4＝100／75／50／25%）；玩家藏起的入口記在 `Zomboid/Lua/MinidoracatUI/Dock.ini`（一行一個 `hidden=<id>`，所有存檔與伺服器共用），`UI.Dock.isDocked` 對藏起的入口照樣回 true。`UI.Dock.register` 失敗時多回第二個值（英文原因）；`spec.drawIcon` 多收第 5 個參數 `alpha`。既有 consumer 不必改；新入口在 `dockPrefs` 為 true 時不必再做自己的「顯示按鈕」選項。給其他作者的指南：`docs/DOCK_API.md`。

## [42.21.0-0.18.2] - 2026-11-08

### 修正

- **滑鼠停在輸入欄上時，畫面左上角多出一塊黑色方塊**：在不透明的視窗裡（例如安全屋的管理員面板），滑鼠停在有說明的輸入欄上，說明框跳出來的同時，畫面左上角會多一塊和說明框一樣寬的黑色方塊，蓋住旁邊的圖示、視窗的分頁或標題；說明框本身也還透出底下的字。0.15.1 起有這個問題，和頁面捲不捲動無關。現在黑色方塊不再出現，說明框照設計不透明。

> 技術要點：原版輸入框每幀把說明框放在「相對輸入框的游標座標＋23」，說明框到 render 才搬到游標右下，不透明底色卻在搬之前就畫了。現在跟著游標的說明框（`followMouse`、沒有 `desiredX`）在底色畫之前就搬到 render 的位置；用 `setDesiredPosition` 的說明框（按鈕、勾選框等）不變。`API_REVISION` 仍是 26，consumer 不必改。

## [42.21.0-0.18.1] - 2026-11-08

### 修正

- **家族工具列被別的 MOD 藏起來後，要重新進遊戲才回來**：有些 MOD 會自己把畫面上的介面藏起來，事後卻沒有讓它們顯示回來。0.17.5 起，家族工具列遇到這種情況會一直藏著，要重新進入遊戲或重新連線伺服器才回來。現在工具列會在不到一秒內自己回來。用遊戲的「切換顯示介面」按鍵或開 Esc 選單時，工具列照舊跟其他介面一起藏起、一起回來。

> 技術要點：Dock 輪詢遇到面板被別人藏起時，只有原版還記著要還原它（`ISUIHandler.allUIVisible == false`，或 `ISUIHandler.visibleUI`／`CoopCharacterCreation.visibleUI` 有面板的 `toString()`）才等；其他情況（別的 MOD 直接 `setVisible(false)`）下一次輪詢（250 ms）就打開。`API_REVISION` 仍是 26，consumer 不必改。

## [42.21.0-0.18.0] - 2026-11-03

### 新增

- **確認框可以不擋住遊戲**：用到本函式庫的 MOD 可以把確認框改成「不擋操作」：畫面不再變暗，框開著時照樣可以用滑鼠攻擊、瞄準，框開在滑鼠游標旁邊、不蓋住畫面中央的角色。框靠近畫面下緣時會開在游標上方，連著跳出第二個框時不會被同一次點擊按掉。這種框開著時，Enter 鍵照常給遊戲（例如開聊天）；要用鍵盤回答時按 Tab 選按鈕再按 Enter，或按 Esc 取消。用到這個功能的 MOD 也要更新到接上它的版本才會改變，其他確認框的外觀與操作不變。

> 技術要點：`UI.Dialog.show` 新增選用欄位 `modal`（預設 true；`false`＝不建全螢幕遮罩、`dialog._guard` 是 nil）與 `anchor`（`"mouse"`＝框的中心對準 `getMouseX()`／`getMouseY()`，夾在畫面內；夾到下緣時游標會落在按鈕列，改放到游標上方）（`API_REVISION` 26、`CAPABILITIES.dialogModeless`）。非模態時 Enter／NumpadEnter 只在按下時焦點框亮著才收並消耗，否則按下與放開都不消耗；Esc 照舊取消並消耗；方向鍵在焦點框沒亮時不消耗，Tab 照一般視窗把焦點框帶進框。手把（A／B）與模態框的行為不變。探測寫法：`ui.CAPABILITIES.dialog and ui.CAPABILITIES.dialogModeless`。

## [42.21.0-0.17.5] - 2026-11-02

### 修正

- **隱藏介面後，家族工具列的把手還留在畫面上**：用遊戲的「切換顯示介面」按鍵把介面藏起來截圖或錄影時，其他介面都消失了，家族工具列收合後的把手（貓娘、Spiffo 或箭頭）卻馬上又出現。現在工具列會跟著一起藏起來，再按一次同一個鍵就和其他介面一起回來。這個鍵遊戲預設沒有指定，要先在遊戲的按鍵設定裡指定。

> 技術要點：Dock 的輪詢只恢復自己藏起的面板（沒有可見入口、沒有玩家 0）。被原版 `ISUIHandler.setVisibleAllUI(false)` 藏起時（切換顯示介面、Esc 選單，或其他 MOD 直接呼叫）維持隱藏，等對方 `setVisibleAllUI(true)` 照記錄還原，期間只結束快捷鍵／手把工作階段。`API_REVISION` 仍是 25，consumer 不必改。

## [42.21.0-0.17.4] - 2026-10-31

### 修正

- **韓文的說明、通知與對話框會從一個詞的中間換行**：用韓文玩時，家族 MOD 的長句會在一個詞的中間斷到下一行（例如「초기화」被拆成「초기」和「화」）。現在韓文只在詞與詞之間的空白換行，跟一般韓文介面一樣；只有一個詞本身比整行還長時才會從詞中間切開。中文、日文與其他語言的換行方式不變。

> 技術要點：`UI.Text.wrap`、Dialog 內文與 Toast 的斷行把諺文音節（U+AC00–D7AF）改成和拉丁字一樣只在空白斷（CSS `word-break: keep-all`）；「數字＋空白＋諺文單位」照舊不拆開。純韓文的控制項說明改成原樣交給原版說明框（原版本來就在空白換行），不再預先斷行。同一段韓文可能多一行。`API_REVISION` 仍是 25，consumer 不必改。

## [42.21.0-0.17.3] - 2026-10-29

### 修正

- **遊戲字型大小調大後，通知的最後一行被框切掉**：在遊戲選項把字型大小調到 3 以上時，家族 MOD 在右上角跳出的通知（有標題的那種），最後一行會壓在框的下緣、只看得到上半截。現在通知框會跟著字的大小長高，每一行都完整。預設字型大小的通知外觀不變。

> 技術要點：Toast 有標題時高度＝字高 ×（標題行＋訊息行）＋ max(56 − 2 × 字高, 16)，字高 ≤ 20（字型大小 1、2 與 CatLang 的拉丁字型）時與舊版相同。`API_REVISION` 仍是 25，consumer 不必改；`maxLines` 與內寬 284px 不變，大字級時同一段字會換成更多行、更早截字。

## [42.21.0-0.17.2] - 2026-10-27

### 修正

- **遊戲內 MOD 清單看不到本 MOD 的封面圖**：從 0.5.0 起，MOD 清單裡本 MOD 的封面一直是空白。現在 MOD 清單會正常顯示封面。MOD 功能沒有受影響，更新後不用做任何設定。

## [42.21.0-0.17.1] - 2026-10-25

### 效能

- **遊戲中每隔幾秒卡一下**：0.15.1 起，有裝會備份設定的家族 MOD 時，遊戲中每隔幾秒（遊戲一天 1 小時的伺服器是每 2.5 秒）會卡一下，每次約 20～30 毫秒（裝的家族 MOD 越多、電腦越慢，卡得越久）。現在約每分鐘才看一次設定有沒有改，沒改時不到 1 毫秒；只有改過設定之後那一次會更新備份。

> 技術要點：`UI.ModOptionsBackup` 遊戲中跟上備份改成兩次讀檔至少隔 60 秒真實時間（首版的 2 秒節流擋不住只有 2.5～3.75 秒的遊戲分鐘）；`ModOptions.ini` 內容沒變就到此為止，有變時整份只切一次再分給各 MOD。`protect` 的呼叫方式、回傳值與補回規則不變，`API_REVISION` 仍是 25，consumer 不必改。這一場改的設定最晚約 1 分鐘後進備份。

## [42.21.0-0.17.0] - 2026-10-24

### 新增

- **挑選物品時可以一次勾選多種**：用到本函式庫的 MOD 可以讓挑選物品的畫面改成勾選模式：每列前面有勾選框，點一下勾選、再點一下取消，底下顯示已選幾項，按「完成」一次加入；有數量上限時，選滿後再勾不會加進去，計數字會變色提醒。用到這個功能的 MOD 也要更新到接上它的版本才會出現，原本點一下就選定的挑選畫面不變。

> 技術要點：`UI.ItemPicker.new` 新增選用欄位 `multi = true`、`maxPicks`、`onPickMany(target, recs, picker)`、`doneTitle`，以及 `picker:open(picked)`（預先勾好的 fullType 陣列）與 `picker:done()`（`API_REVISION` 25、`CAPABILITIES.itemPickerMulti`）。`recs` 依勾選先後，取自 consumer 的 `items()`，找不到退回 `universe().byType`。沒帶 `multi` 的呼叫面與行為與 rev 24 相同。

## [42.21.0-0.16.0] - 2026-10-24

### 新增

- **家族 MOD 更新後，遊戲裡會告訴你改了什麼**：MOD 更新後第一次進遊戲，右上角會跳一則用你的語言寫的更新重點。一次只跳一則，每則停 10 秒，不會擠掉其他通知；同一次更新只跳一次，剛訂閱的 MOD 不跳。不想看的話，到「選項 → 模組 → Minidoracat 家族介面」取消勾選「顯示 MOD 更新概要」。各家族 MOD 從之後有寫更新重點的版本開始跳。

> 技術要點：新 API `UI.WhatsNew.register({ modId, since, text, name })`（`API_REVISION` 24、`CAPABILITIES.whatsNew`，需要 Toast），consumer 在檔案載入時登記；`since` 是這段概要所屬的版本，`text`／`name` 是翻譯鍵。框架在 `Zomboid/Lua/MinidoracatUI/WhatsNew.ini` 記每個 MOD 最後看過的概要版本：沒有紀錄的只記不跳，比紀錄新的才跳。進遊戲 5 秒後開始，上一則消失、通知欄沒有排隊時才放下一則，真的放出去才寫紀錄。不印 log。

## [42.21.0-0.15.1] - 2026-10-23

### 新增

- **家族 MOD 的設定被遊戲清空時會自動補回**：主選單沒有啟用任何有設定的 MOD 時，在主選單的選項按套用，遊戲會把所有 MOD 的設定清空，進遊戲後全部回到預設；存檔時沒載入的 MOD 的設定也可能黏在一起、讀不回來。現在本函式庫替家族 MOD 各自備份設定，下次進遊戲自動補回。用到這個功能的 MOD 也要更新到接上它的版本才會生效。

> 技術要點：新 API `UI.ModOptionsBackup.protect(options)`（`API_REVISION` 23、`CAPABILITIES.modOptionsBackup`），consumer 建好 `PZAPI.ModOptions` 選項、在原版 load 之前呼叫。某個選項在 `ModOptions.ini` 裡沒有自己的一行（黏在別行裡的不算）、而備份裡有同型別的一行，就接到檔尾；檔案裡有的以檔案為準，改了型別的舊設定不補。備份在 `Zomboid/Lua/MinidoracatUI/ModOptions_<MOD ID>.ini`，遊戲中每分鐘跟上一次。不改原版函式、不印 log。想把設定全部重設，要連這些備份一起刪。

### 修正

- **中文、日文的滑鼠說明會換行了**：勾選框、滑桿、按鈕、下拉選單等控制項的滑鼠停留說明，中文和日文以前整段排成一長行，會拉出視窗、蓋到旁邊的畫面；現在跟英文一樣在約 300 像素寬處換行。英文、俄文等有空格的語言不受影響。所有使用本函式庫的 MOD 自動受益
- **不透明視窗裡的說明框也不透明了**：設成不透明的視窗裡，控制項的說明框底下不會再透出視窗裡的字

> 技術要點：原版 ISToolTip 只在空白斷行。框架控制項（Button、Checkbox、Slider、SliderRow、Dropdown、TileGrid、TextField、FloatButton、Dock）交給原版說明框的文字，含中日韓字且寬過原版行寬（`maxLineWidth` × 字高／15）時先以 `UI.Text.wrap` 同一套規則斷好、用 ` <LINE> ` 接起；已含 `\n` 或 `<LINE>` 的不動。元件的 `tooltip` 欄位保留原文。所在頂層視窗 `opaque = true` 時說明框底改不透明。API 不變、`API_REVISION` 不變，consumer 不必改。

## [42.21.0-0.15.0] - 2026-10-21

### 新增

- **伺服器可以換掉家族工具列把手的圖**：家族工具列最上面那顆收合、展開的把手，伺服器管理員現在可以在「沙盒選項 → Minidoracat 家族介面 → 家族工具列把手」選貓娘（預設）、Spiffo（遊戲內建的 Spiffo 布偶圖示）或箭頭，伺服器上每個玩家看到的都一樣。遊戲中改了這個設定，玩家不用重新連線就會換圖。沒改設定的伺服器照舊是貓娘。

> 技術要點：新沙盒選項 `MinidoracatUI.DockHandle`（enum：1 吉祥物、2 Spiffo、3 箭頭，預設 1；頁 `MinidoracatUI`）。Dock 每幀讀 `SandboxVars.MinidoracatUI.DockHandle`，沒有值或不認得的值當 1；Spiffo 是原版物品圖示 `Item_PlushSpiffo`，由遊戲讀取、本函式庫不附這張圖，讀不到時把手畫箭頭。`UI.Dock` 的 API、`API_REVISION` 與 `CAPABILITIES` 都不變，依賴本函式庫的 MOD 不用改程式。之後加新圖只會往值的後面加，已設定的值意思不變。

### 修正

- **遊戲物品圖示不再被壓扁或拉寬**：按鈕、視窗標題、側邊清單和挑選物品清單裡的遊戲物品圖示，改照圖原本的比例畫在方框中間；之前酒瓶會被撐成方塊、香菸會變成一條粗塊。經濟中心管理員挑選物品的清單最看得出差別。各 MOD 自己的物品圖示本來就是完整的方圖，看起來不變。

> 技術要點：Button／Window 的 Texture 圖示、NavList 的 Texture 圖示與 ItemPicker 結果列的物品圖示，改用 `drawTextureScaledAspect`（以未裁的原圖尺寸算比例、置中，`UIElement.java:412-429`）。原版物品圖示是材質包裡裁掉透明邊的子貼圖（例：`Item_Wine` 11×31、原圖 32×32），`drawTextureScaled` 會把裁過的那塊拉滿正方形。MOD 自己的 PNG 沒有裁邊，畫出來和以前一樣。API 不變。

## [42.21.0-0.14.0] - 2026-10-21

### 新增

- **通知紀錄**：家族工具列（畫面右側狀態圖示旁的按鈕列；沒裝其他有工具列按鈕的 MOD 時，只會出現這一顆）多了一個鈴鐺按鈕，點開就是「通知紀錄」，列出這次遊戲收到的每一則通知（最新的在最上面），完整訊息都看得到，包括通知框放不下而被截掉的部分，以及同時太多則來不及顯示的通知。不顯示未讀數字，也沒有紅點；只保留這次遊戲最近 100 則，回主選單或關遊戲就清空。不想在工具列看到這個按鈕，可以在「選項 → MODS → Minidoracat 家族介面」關掉。
- **可以自己移動通知的位置**：在通知紀錄按「移動通知位置」，把範例框拖到想要的地方（也可以用方向鍵微調、Enter 完成、Esc 取消，手把用十字鍵、A、B），位置會記住，下次開遊戲還在。放在畫面下半部時，通知改成往上疊。按「恢復預設位置」回到右上角。
- **家族工具列可以排成橫排或方格**：工具列的按鈕越來越多時，可以在「選項 → MODS → Minidoracat 家族介面」的「家族工具列排版」選直排、橫排或方格，也可以在工具列的貓娘把手上按右鍵直接切換。按鈕往畫面中間排，把手留在原地：工具列在右半部時往左排、在下半部時往上排。右鍵選單另有「恢復預設位置」。預設照舊是直排。
- **給清單用的新零件：方格檢視**：依賴本函式庫的 MOD 現在可以把清單改成一格一格的方格顯示（例如物品搜尋結果），滑鼠、鍵盤方向鍵與手把都能在格子之間移動，選到的格子有金色外框，滑鼠停在格子上可以顯示說明（例如被截短的完整名稱）。這一版本身不改變任何現有畫面，第一個用到的會是安全屋的物品搜尋。

### 變更

- **通知不再跳到畫面中間**：開著小地圖等視窗時，第二則通知一出現，整疊通知以前可能會從右上角跳到畫面中間、角色旁邊，等通知變少又跳回去。現在通知固定在右上同一欄，遇到視窗只會往下讓開，下面放不下就留在原位，不再左右跳動。
- **通知不再蓋住右邊的狀態圖示**：同時有兩、三則通知時，以前會蓋住畫面右緣的飢餓、口渴、疲勞等狀態圖示；現在通知欄移到狀態圖示與家族工具列的左邊。
- **通知停留得更久，滑鼠停在上面時不會消失**：沒有自己指定時間的通知，停留時間從 3 秒改成 5 秒；滑鼠游標停在通知上時暫停計時，移開才繼續。通知照樣不擋點擊，底下的按鈕照常按得到。
- **工具列的說明改到旁邊顯示**：滑鼠停在家族工具列的按鈕上時，說明以前出現在按鈕正下方，會蓋住下一顆按鈕；現在出現在工具列旁邊、靠畫面中間的那一側。用鍵盤快捷鍵或手把移動時，方向鍵照畫面上的位置走。

> 技術要點：API rev 21 新增旗標 `toastHistory` 與 `UI.ToastHistory`（`toggle()`／`isOpen()`／`move()`）；`Toast.show` 的參數不變，每則都寫進 `Toast.history`（最多 100 則，只在記憶體）。`Toast.setAvoid` 的呼叫方式不變，閃避結果改成只往下：判斷用三則單行的預留高度，放不下就留在原位，不再移到登記矩形的左側。自動位置的右緣在原版 moodle 欄與 Dock 預設格的左邊。`holdMs` 省略時改為 5000。玩家放的位置存在 layout.ini（每種解析度一份）。Dock 多一個框架自己的入口（`toasthistory`，order 100，彩色鈴鐺圖 `mui_dock_bell.png`，讀不到時畫圖示 `bell`），沒有徽章。所有 MOD 的通知都受這次的位置與停留時間變更影響，不需要改程式。Dock 的排版是框架選項頁的下拉（`ModOptions` 頁 `MinidoracatUIFor42`、選項 `dockLayout`：1 直排、2 橫排、3 方格，所有存檔共用）；`UI.Dock.register` 的 spec 與其他 API 不變，也沒有新旗標。Dock 在 layout.ini 的 x、y 改成存把手那格的位置：預設直排時與以前的面板左上角相同，舊記錄讀回不變。Dock 入口的 `icon` 貼圖讀不到時，改畫 spec 的 `iconKey`，再沒有才呼叫 `drawIcon`（以前不畫）：MOD 把入口換成彩色圖時，保留原本的 `iconKey` 當退路。
>
> API rev 22 新增旗標 `tileGrid` 與 `UI.TileGrid`（ARCHITECTURE §3.22）：固定格高的方格清單，每列格數＝max(1, floor((寬 − 12) / tileW))，捲軸 12px 一律預留；`drawTile` 畫格子內容（框架先畫卡片底、選取的 `selected`＋1px `accent` 框、hover），`onPick` 在點格子、Enter、Space、手把 A 時呼叫，選用 `tooltip` 只在滑鼠換格時問一次，`focusRect` 不會把焦點框畫到元件外。兩套內建色票新增 `card`（方格卡片底；深色白 a＝0.04，與經濟系統自己的卡片色相同，淺色黑 a＝0.04），MOD 自己的同名色票照舊優先；本函式庫只有方格讀它，既有元件外觀不變。

## [42.21.0-0.13.0] - 2026-10-18

### 修正

- **物品挑選清單裡，車輛零件的三種車型不再同名**：輪胎、油箱、車門等車輛零件分成標準型、商用型、運動型三種，在本函式庫的物品挑選清單裡以前都顯示同一個名字，分不出是哪一種。現在名稱會像遊戲背包一樣接上車型，搜尋車型也找得到。使用本函式庫預設物品清單的 MOD 自動受益；自己提供物品清單的 MOD（例如經濟系統）不受影響。

> 技術要點：API rev 20 新增旗標 `itemPickerVehicleClass`：`UI.ItemPicker.universe()` 的 `name` 改用 `getItemName`（物品腳本的 `VehicleType` 大於 0 時接上車型，與原版背包相同），`search` 跟著含車型；其他物品的名稱不變。舊版框架上要分開三種車型的 MOD，可以自己用 `getItemName` 建 `items` 交給 `UI.ItemPicker.new`。

## [42.21.0-0.12.0] - 2026-10-14

### 修正

- **通知的標題太長時跑出框外**：畫面右上角通知的標題以前只畫一行，太長時字會畫到通知框外面；英文以外的語言、標題又帶著物品或欄位名稱時特別常見。現在放不下的標題會換成兩行，兩行還放不下就在第二行結尾加「...」，通知跟著變高。所有使用本函式庫的 MOD 自動受益。

> 技術要點：API rev 19 新增旗標 `toastTitleWrap`：`Toast.show` 的 `title` 放不下時換行，最多兩行，實例多一個 `titleLines`，`titleText` 仍是原始標題。自己處理過長標題的 MOD（例如把標題併進訊息），可以在這個旗標存在時改交給本函式庫。

## [42.21.0-0.11.0] - 2026-10-11

### 新增

- **給依賴本函式庫的 MOD 用的不透明視窗與提醒色**：MOD 現在可以讓自己的視窗與對話框完全不透明，疊在其他視窗上時不會再透出底下的字；這種視窗裡開出的下拉選單、日期月曆、篩選選單與輸入候選清單也會跟著不透明。另外新增一種橘色的提醒色，給「快到期」「容量將滿」這類不是錯誤的提醒使用。這一版本身不改變任何現有畫面，沒有用到的 MOD 外觀不變。

### 修正

- **法文介面的冒號、問號等標點不再被換到下一行開頭**：法文在冒號、分號、驚嘆號、問號與書名號旁會空一格，以前自動換行時可能在這個空格斷開，讓「: 0」這類標點跑到下一行最前面；現在標點會留在前一個字旁邊。所有使用本函式庫的 MOD 自動受益。
- **中文、日文介面的數量不再和單位拆開**：像「已領取 1 件」「1,000 倖存幣」這種數字與單位之間有空格的文字，以前自動換行時可能讓數字留在行尾、單位跑到下一行開頭；現在數字會和單位一起換到下一行。英文等其他語言的換行不變。所有使用本函式庫的 MOD 自動受益。
- **可調整大小的視窗，右下角的拖曳把手被內容蓋住時也拉得動**：有些 MOD 的視窗內容一路排到右下角，以前按在把手上會被內容接走，視窗拉不大；現在按住右下角就能調整大小。所有使用本函式庫的 MOD 自動受益。

> 技術要點：API rev 18 新增 `warning` 色票，給非錯誤的提醒文字與圖示使用（深色與淺色兩套，在背景上的對比都在 4.5:1 以上）；本函式庫自己的元件不使用它，既有外觀不變。視窗與對話框新增選用的不透明背景（`opaque`，旗標 `opaqueWindow`）：開啟後背景完全不透明、疊在其他視窗上時不會透出底下的字；沒開啟的 MOD 外觀不變。不透明視窗裡的下拉選單、日期月曆、篩選選單與輸入候選清單也一起不透明（旗標 `opaquePopup`；不在視窗裡的控制項可單獨帶 `opaque`）。

## [42.21.0-0.10.1] - 2026-10-09

### 修正

- **鍵盤焦點的說明文字太長時會換行**：用鍵盤或手把移動焦點時，控制項旁的說明如果比視窗還寬（例如德文等較長的翻譯），現在會在視窗內換成多行，不再超出視窗或螢幕邊緣。所有使用本函式庫的 MOD 自動受益。

## [42.21.0-0.10.0] - 2026-10-09

### 新增

- **介面新增 8 種語言**：韓文、俄文、西班牙文、葡萄牙文、土耳其文、法文、波蘭文、德文。遊戲語言選這些語言時，本 MOD 的介面、選項與提示會跟著顯示該語言（西班牙文同時用於阿根廷、智利、墨西哥，葡萄牙文同時用於葡萄牙）。翻譯有問題請回報。更新後重開遊戲生效。

## [42.21.0-0.9.0] - 2026-10-08

### 新增

- **給設定視窗用的新零件：分組側欄、滑桿列、效果預覽框與開關說明**：依賴本函式庫的 MOD 現在可以做出左側分類清單（每個分類有圖示、名稱與快速開關，滑鼠、鍵盤與手把都能操作，清單太長時會自動捲到選到的那一項）、「名稱＋滑桿＋數值」一整列的滑桿（數值為 0 時可以顯示「不限」，伺服器設了上限時會寫成「值／上限」並擋在上限內），以及一個預先畫出「調了之後地圖上長什麼樣」的預覽框。開關與滑桿也能像按鈕一樣在滑鼠停留或用鍵盤選到時顯示說明，按鈕上的物品／地圖圖標也能改畫成指定顏色（例如照資源點類別上色）。另外新增手錶與自訂區域兩個圖示。這一版本身不改變任何現有畫面，第一個用到的會是小地圖改版後的設定視窗。更新後需完整重開客戶端
- **日文與全形符號換行更自然**：依賴本函式庫的 MOD 自動換行時，全形百分比「％」、波浪號「～」以及日文的小寫假名（っ、ゃ、ュ…）與長音「ー」不會再被擠到下一行的開頭，「10～20」這種範圍也不會從中間斷開。更新後需完整重開客戶端

> 技術要點：`API_REVISION` 17（additive），新 `CAPABILITIES`：`navList`（`UI.NavList`，ARCHITECTURE §3.19）、`sliderRow`（`UI.SliderRow`，§3.20）、`preview`（`UI.Preview`，§3.21）、`controlTooltips`（`UI.Checkbox`／`UI.Slider` 的 `opts.tooltip` 與 `setTooltip`，§3.7）、`buttonIconColor`（`UI.Button` 的 `opts.iconColor` 與 `setIconColor`：Texture 圖示染色，nil＝原色，§3.7）。`UI.Text.wrap` 的行首禁則補全形 ％ ～ 與日文小寫假名、長音，行尾禁則補波浪號（§3.4）；Icons 新增 `watch`／`zone`（§3.6）；`ScrollPanel:scrollTo` 與焦點框「捲出可視區不畫」改看控制項的 `focusRect()`（§3.10、§3.18）。既有元件的外觀與行為不變；小地圖的新設定視窗需要本版。

## [42.21.0-0.8.0] - 2026-10-06

### 新增

- **給依賴本函式庫的 MOD 用的新零件：下拉選單、十二個新圖示、彩色圖示按鈕與可換配色的標題列**：這一版本身不改變任何現有畫面，是讓之後的地圖錶面板、付款與管理員設定能全部用本函式庫的現代外觀，不再出現原版的灰色按鈕與下拉框。新零件包括可用滑鼠、鍵盤與手把操作的下拉選單（選項多時可以捲動），電池、燈泡、解鎖卡、螺絲起子、放入、取出、加號、勾、時鐘、暫停、警告、無限等圖示，按鈕與視窗標題可以直接放物品原本的彩色圖示，以及讓各 MOD 換上淺色標題列或白字主按鈕的配色選項。更新後需完整重開客戶端
- **介面圓角可以每款不同**：依賴本函式庫的 MOD 現在可以替自己的介面選擇圓角大小——幾乎方正的 3 像素、目前的 6 像素、較圓的 10 或 20 像素，或把按鈕做成整顆膠囊；視窗、按鈕、輸入框、頁籤、下拉選單與滑條會一起跟著變。沒有選的 MOD 外觀完全不變。更新後需完整重開客戶端
- **長清單可以捲動、輸入錯了看得出來**：依賴本函式庫的 MOD 現在可以把放不下的內容放進可捲動的區塊——滑鼠滾輪、拖曳右側捲軸、鍵盤 PgUp／PgDn 或手把右搖桿都能捲，用 Tab 或手把十字鍵移到畫面外的項目時會自動捲過去。輸入框填了不合規則的值時會變成紅框並在右側出現警告圖示，滑鼠停在框上或用鍵盤選到它時會說明哪裡不對。一個按鈕區裡有多格可選時（例如地圖錶的槽位），鍵盤游標每移一格，旁邊的說明就跟著換成那一格。這一版本身不改變任何現有畫面，第一個用到的會是之後推出的地圖錶 MOD 的管理員視窗。更新後需完整重開客戶端

> 技術要點：`API_REVISION` 14（additive）。新增 `UI.Dropdown`（`CAPABILITIES.dropdown`，ARCHITECTURE §3.17）；Icons 新增 12 個幾何 key（`battery`／`lightbulb`／`card`／`screwdriver`／`insert`／`eject`／`plus`／`check`／`clock`／`pause`／`warning`／`infinity`）；theme token `onAccent`／`titleText`／`titleMuted`（預設值等於原本的繪製色，既有外觀不變）；`UI.Button`／`UI.Window` 的 `icon` 可傳 Texture（原色繪製），新增 `Button:setIcon(icon)`。

> 技術要點：`API_REVISION` 15（additive）。`Theme.create` 新增 `radius`／`controlRadius`／`buttonShape`（`"pill"`）／`font`；Skin 新增半徑形狀 `round3`／`round6`／`round10`／`round20` 與 `roundTop` 同組（放不下往小一級退）、`Skin.shapeOf(theme, part)`、`Skin.slider` 選用 `shape`；新增 10 張圓角 9-slice（ARCHITECTURE §3.2、§3.3、§3.7、§6）。沒設時外觀與 rev 14 逐位相同。

> 技術要點：`API_REVISION` 16（additive），新 `CAPABILITIES`：`scrollPanel`（`UI.ScrollPanel.new{ x, y, width, height, theme?, font? }`、`contentWidth()`、`scrollTo(el)`，捲動位置用原生 `getYScroll`／`setYScroll`，ARCHITECTURE §3.18）、`textWrap`（`UI.Text.wrap(text, maxWidth, font?)` 回行陣列，以 (font, 寬, 字串) 快取、命中回同一張唯讀表，§3.4）、`textFieldInvalid`（`TextField:setInvalid(invalid, message?)`／`isInvalid()`，§3.7）、`focusLabel`（控制項選用 `focusLabel()` 每幀說明；Focus 的自動目標把捲動容器裡的目標排成一塊、焦點換到容器裡時自動捲過去、翻頁鍵與右搖桿捲容器，§3.10）。既有元件外觀與行為不變；文件補註 TextField 的 `onChange` 只在畫出來的幀比對，隱藏分頁上的欄位不會即時觸發。

### 修正

- **通知不再蓋住手錶的時鐘**：戴著手錶（或手上拿著鬧鐘）時，畫面右上角會出現時間、日期與氣溫；依賴本函式庫的 MOD 跳出的通知原本會疊在時鐘下半部，在多人伺服器上幾乎每次都會遇到。現在時鐘出現時，通知會自動排在它的下方；拿掉手錶後通知回到原本的位置。更新後需完整重開客戶端
- **通知不再疊進要避開的面板**：依賴本函式庫的 MOD 可以請通知避開自己的視窗或面板（例如家族工具列）。畫面上同時有兩個以上要避開的面板、而且上下相鄰時，通知被上面那個推下來後，有時會直接疊進下面那個（例如小地圖面板）；結果還會因 MOD 載入順序而不同。現在只要畫面放得下，通知會排到所有要避開的面板之外，與載入順序無關。更新後需完整重開客戶端

> 技術要點：堆疊欄在原版時鐘可見、在 UI 清單內且與它水平、垂直都重疊時，套用與 rev 12 避開區相同的規則（下方放得下就從時鐘下緣＋8px 起疊，否則移到左側），時鐘排在 consumer 以 `UI.Toast.setAvoid` 登記的矩形之前。預設大時鐘下堆疊上緣約為 y=80（單人時速度鈕已在時鐘下方，位置不變）；小時鐘與分割畫面置中的時鐘不重疊、位置不變。公開 API 不變，`API_REVISION` 仍為 16、不加能力旗標。

> 技術要點：避開區（含時鐘）不再依登記順序單趟比對，改成整趟反覆比對到位置不再改變，最多「區域數＋1」趟；仍不穩定就用最後一趟的位置。`setAvoid` 的 `fn` 因此每幀可能被呼叫多次，仍不得在裡面配置 table。公開 API 不變。

## [42.21.0-0.7.1] - 2026-10-06

### 變更

- **選中的選項多一條金色底線，不必靠顏色分辨**：依賴本函式庫的 MOD 裡，一排可以點選的小按鈕（例如車輛管理的防破壞模式與幣別、經濟系統篩選列的類型與排序）原本只靠框與字變成金色表示「目前選這個」，色弱或灰階畫面不容易看出是哪一顆。現在選中的那顆底部多一條和頁籤相同的金色底線。更新後需完整重開客戶端

> 技術要點：Button `style="chip"` 的 active 狀態多畫一條 2px `accent` 底線（距底 4px，左右內縮 `min(高/2, 寬/4)`），乘 chrome alpha（停用淡化與 `theme.alpha` 同框線）；沒有公開 API 變更，`API_REVISION` 不變。

## [42.21.0-0.7.0] - 2026-10-05

### 變更

- **停用的按鈕與選項看得出是停用的，字也讀得到**：依賴本函式庫的 MOD 裡，暫時不能按的按鈕、開關、頁籤與輸入框，文字原本不是淡到幾乎看不見，就是和一般可按的灰字幾乎一樣。現在停用的文字改用一個固定的深灰，比一般灰字明顯更暗、但在深色底上仍清楚可讀；停用的金色主按鈕改成一般按鈕的樣子，不再出現看不清的暗金底配暗字。影響所有用到本函式庫按鈕、開關、頁籤、輸入框或日期欄的 MOD（目前為經濟系統、車輛管理、KnoxPass 門禁），更新後需完整重開客戶端

### 新增

- **家族工具列：家族 MOD 的浮動按鈕收成一條**：小地圖、公告欄、經濟系統、車輛管理、效能分析等家族 MOD 原本各自在畫面上放一顆浮動按鈕，現在改排進同一條直立工具列，放在畫面右側心情圖示欄的左邊。最上面的貓娘頭點一下就收合或展開（收合時她在睡覺），整條可以按住任一顆按鈕拖到別處；位置與收合狀態會記住。滑鼠停在按鈕上會顯示名稱、快捷鍵與目前狀態；有待領取的數量會顯示在按鈕角落，收合時只要有任何待處理就在貓娘頭上亮一個紅點，有需要注意的狀況則整條加上紅框。鍵盤按「.」（句點，可在選項的按鍵設定「Minidoracat 家族介面」分類裡改）會展開工具列並讓你用方向鍵選、Enter 開啟，Esc 收回；手把玩家在世界選單（X 鍵）選「開啟家族工具列」即可用方向鍵與 A 操作、B 離開。各 MOD 也更新到支援工具列的版本後才會加入；還沒更新的 MOD 照舊使用原本的浮動按鈕。更新後需完整重開客戶端
- **給 MOD 作者的新能力**：頁籤可以整列或單一頁籤停用；鍵盤焦點框旁的說明可以改放上方、右側或不顯示；表格欄位標題可以用鍵盤或手把選欄、按確認切換排序；篩選列可以把起訖日期收進「自訂日期...」按鈕、把類型改成一個下拉選單、改由表格欄位標題排序；右上角通知可以避開 MOD 指定的視窗（改排到視窗下方或左側）。現有 MOD 不改程式就不受影響

### 修正

- **用滑鼠操作後不再無故冒出鍵盤焦點框**：依賴本函式庫的 MOD 裡，用滑鼠開關選物框或建立拍賣這類疊層、再切換分頁後，畫面上其他按鈕（例如經濟中心左側導覽的「錢包」）會突然出現金色焦點框，像是被鍵盤選中。現在原本用滑鼠點的控制項消失時，焦點換到別的控制項也不會畫框；用鍵盤操作時照常顯示。0.6.0 加入鍵盤焦點以來都有這個問題，更新後需完整重開客戶端
- **篩選列的頁碼與翻頁按鈕不再被截成「...」**：依賴本函式庫的 MOD 裡（例如經濟系統管理台的伺服器交易），視窗拉小時頁碼後面的筆數只剩「1...」，「上一頁」按鈕的名稱也被切掉一半。現在空間不夠時翻頁按鈕先改成左右箭頭圖示（滑鼠停留或鍵盤選到時仍顯示完整名稱），還不夠就先拿掉筆數，頁碼永遠完整顯示。更新後需完整重開客戶端

> 技術要點：`API_REVISION` 12。新 theme token `textDisabled`（深色 0.40、淺色 0.52；深色黑底 3.66:1、與閒置 `textMuted` 差 2.15:1），Button 各樣式、TextField、Checkbox、Tabs、DatePicker 日曆鈕、FilterBar 箭頭的停用標籤改用它且不再乘停用淡化（chrome 照舊乘 0.45）；停用的 `primary` 改畫 `normal`。新 `CAPABILITIES`：`tabsEnabled`（`Tabs:setEnabled`／`isEnabled`／`setItemEnabled`／`isItemEnabled`）、`focusCaption`（描述欄位 `captionSide = "below"|"above"|"right"|"none"`、控制項 `_focusCaptionSide`、`Focus.drawCaption` 第 8 參數 `side`、控制項選用 `focusRect()`）、`tableHeaderFocus`（`TableHeader.new{ focusable?, focusLabel? }`、`header:focusDescriptor(label?)`、`onFocusKey`：左右換可排序欄、Enter／Space／A 呼叫 `onSort`；`live=false` 不可聚焦）、`filterBarModes`（`FilterBar.new` 選項 `dateToggle`／`kindsDropdown`／`sortInHeader`、方法 `toggleSort(key)`）、`toastAvoid`（`UI.Toast.setAvoid(owner, fn)`，`fn()` 每幀回螢幕座標 `x, y, w, h` 或 nil；與通知欄重疊時整疊移到矩形下方，放不下改左側；`fn = nil` 取消登記）。新翻譯鍵 `IGUI_MinidoracatUI_Filter_CustomDate`。`Focus.invalidate` 換替代目標時沿用原本的焦點框可見性。
> `Focus.drawCaption` 的 `side="right"` 畫成飛出標籤：不透明底（不乘 `theme.alpha`）連同 2px 外圈、標籤疊 18% accent 淡底與 accent 框、6px 尖角指向控制項、對框垂直置中、與光暈隔 3px，右側放不下翻左。FilterBar inline 分頁不再截字：文字鈕放不下改 `chevronLeft`／`chevronRight` 圖示鈕（`fullTitle`＋tooltip 留全名），再不夠拿掉筆數；先試本列剩餘空間、都不行才換列。
> 技術要點：`API_REVISION` 13，新 `CAPABILITIES.dock`（`Widgets/Dock.lua`，`UI.Dock.register(spec) -> boolean`／`unregister(id)`／`refresh()`／`isDocked(id)`；spec 欄位、排序分配表與繪製規則見 ARCHITECTURE §3.16）。consumer 在 `CAPABILITIES.dock` 為 true 且 `register` 回 true 時不建立自己的 FloatButton，否則照舊。位置與收合以 `ISLayoutManager` key `MinidoracatUIDock`（x、y、collapsed）存在 `layout.ini`，拖曳放開與切換收合時立即寫入；預設 x＝螢幕寬 −（10＋moodle 尺寸）−12 − Dock 寬、y＝120，換解析度先套預設再讀該解析度的記錄。新 keyBinding 區段 `[MinidoracatUI]`、`MinidoracatUI_Dock` 預設 `Keyboard.KEY_PERIOD`：原版 `keyBinding.lua` 未綁（也不是 `ISSearchManager` 的 END）、原版 Lua 與反編譯 Java 都沒有直接讀這個鍵、家族 MOD 未使用（MiniMap `/` `'` `;`、Economy `[`、DevProfiler `\`）、本機 Workshop 只有一個不作用的開發工具命中；Home／End／PgUp／PgDn 是面板內導覽鍵，不拿來開啟。手把入口走 `Events.OnFillWorldObjectContextMenu`（`ISWorldObjectContextMenu.lua:213`；手把 X 經 `ISButtonPrompt.lua:166-191`，先以 `test=true` 探測，`:1115`），只對 `JoypadState.players[1]` 的玩家 0 加選項，`test` 時回 `ISWorldObjectContextMenu.setTest()`；選項把手把焦點交給 Dock（`UI.Focus.takeJoypad`），B 或啟動入口時歸還（`ISContextMenu:onJoypadDown` 先 `closeAll()` 再呼叫選項，`ISContextMenu.lua:256-260`）。Toast 有 `toastAvoid` 時以 owner `MinidoracatUIDock` 登記 Dock 矩形。新增彩色貼圖 `mui_mascot_sleep.png`／`mui_mascot_awake.png`（64×64，來源記錄 `scripts/dock/mascot-source.json`）。

## [42.21.0-0.6.3] - 2026-10-05

### 修正

- **右上角通知不再擋住暫停與加速按鈕**：單人遊戲戴著手錶（畫面右上有時鐘）時，時鐘下方的暫停、播放、快轉按鈕剛好落在通知框底下；依賴本函式庫的 MOD 跳出通知時，這排按鈕點了沒反應，要等通知消失才按得到。自動駕駛到站後自動暫停時最明顯：遊戲停住了，卻要等幾秒通知淡出才能按播放。現在通知改排在這排按鈕下方，而且通知本身不再攔截滑鼠，就算蓋到其他介面也照常可以點。通知功能推出以來都有這個問題，更新後需完整重開客戶端

> 技術要點：Toast 建立時 `wantMouseEvents=false`（左鍵與滑鼠移動穿透），右鍵處理明確回 false；堆疊上緣在原版速度鈕可見、在 UI 清單內且與通知欄水平重疊時改為速度鈕下緣＋8px（單人、預設大時鐘時約為 y=118），否則維持 60。MP 與 Last Stand 不顯示速度鈕，位置不變。公開 API 不變，`API_REVISION` 仍為 11。

## [42.21.0-0.6.2] - 2026-10-03

### 修正

- **中日文夾英文的對話框與通知不再提早換行**：依賴本函式庫的 MOD 裡，確認對話框與多行通知的中文或日文內文夾著英文單字時（例如「之後玩家的 Steam 帳號要和帳號相符才算數…」），那一行常在英文字後面就斷掉，後面整段被擠到下一行，右邊空出一大塊。現在中日文會排滿整行才換行，英文單字仍不會從中間切開；逗號、句號、右括號不會出現在行首，左括號不會留在行尾。純英文的長句也不再偶爾少排一個剛好放得下的單字。多行通知自 0.5.0、確認對話框自 0.6.0 起都有這個問題。更新後需完整重開客戶端
- **中文介面的輸入候選提示不再黏成一句**：依賴本函式庫的 MOD 裡，輸入框下方的候選清單超過可顯示的列數時，最後一列的「還有幾個，請輸入更多字元」提示在繁體與簡體中文介面中，數字和後半句之間的刪節號顯示不出來，兩句黏在一起。現在改用逗號分隔，沒裝中文字型包的玩家也能正常閱讀。0.6.0 加入輸入候選以來都有這個問題，更新後需完整重開客戶端

> 技術要點：確認對話框內文與 `Toast.show{ maxLines > 1 }` 改用同一套斷行：截點兩側任一是中日韓字（含全形標點、補充平面字）或空白就直接斷，否則往回找最近的斷點（空白或中日韓字交界），整段都沒有斷點才硬切；行首／行尾禁則依 UAX #14 的收尾／起始標點。同一段文字的行數通常變少，禁則把前一字帶到下一行時可能多一行；對話框與通知的高度照舊依實際行數計算，`toast.lines`／`toast.message`（第一行）語意不變。單行通知（`maxLines` ≤ 1）照舊截字。公開 API 不變，`API_REVISION` 仍為 11。

## [42.21.0-0.6.1] - 2026-09-29

### 變更

- **對應遊戲 42.21.0**：已確認本函式庫在 42.21.0 正常運作，版本號前綴改為 42.21.0。最低支援版本維持 42.20.1，依賴本函式庫的 MOD 不受影響，舊版遊戲照常可用

### 修正

- **輸入框的提示文字太長時不再超出框外**：依賴本函式庫的 MOD 裡，空白輸入框會顯示灰色提示文字。提示比輸入框長時（英文介面常見，例如經濟系統對帳單的搜尋框），文字會畫到框外、壓住旁邊的標籤。現在改以省略號截短，滑鼠移到輸入框上可看到完整提示。0.6.0 加入輸入框以來都有這個問題

> 技術要點：`UI.TextField` 的 placeholder 依可用寬以 `UI.Text.fit` 截字，只在 placeholder 或寬度改變時重算。截到字且沒有手動 tooltip 時，以全文當 tooltip，規則同 Button 的自動 tooltip：`setTooltip(s)` 手動優先，`setTooltip(nil)` 交回自動。公開 API 不變，`API_REVISION` 仍為 11。

## [42.20.4-0.6.0] - 2026-09-27

### 新增

- **共用的現代視窗與控制元件**：依賴本函式庫的 MOD 可改用同一套圓角視窗、確認對話框、按鈕、輸入框、切換開關與分頁列，不再沿用遊戲原生的舊式外觀；視窗可拖曳標題列移動、可從右下角縮放並記住位置，確認對話框可用 Enter 確認、Esc 取消。介面資產缺失時自動退回直角外觀，功能不受影響
- **十六個車輛與地圖標記圖示**：加入轎車、掀背車、跑車、休旅車、皮卡、廂型車、貨運廂車、大卡車、救護車、警車、消防車、拖車的側視剪影，以及星星、愛心、旗子、皇冠標記，供依賴本函式庫的 MOD 在地圖上標示車輛並任意染色
- **共用的取色器**：依賴本函式庫的 MOD 可提供 24 色常用色卡，並能拖曳 R／G／B 三條滑桿或直接輸入 `#RRGGBB` 色碼，色卡、滑桿與色碼即時同步；色碼輸入錯誤時不會改變顏色
- **共用的滑桿**：依賴本函式庫的 MOD 可用同一款現代滑桿調整數值（例如圖示大小），可拖曳、點擊跳到指定位置或用滑鼠滾輪微調，旁邊即時顯示目前數值
- **鍵盤與手把操作**：依賴本函式庫的視窗可以不用滑鼠操作。鍵盤按 Tab／Shift+Tab 依畫面順序在按鈕、輸入框、清單、分頁與滑桿之間移動，焦點處有明顯外框；方向鍵在清單與分頁裡移動（點一下只移一格，按住才連續），Enter 或 Space 按下，Esc 收起外框；在輸入框裡按 Tab 或 Enter 也只移動一步。關掉對話框或子視窗後，下一次操作會回到開啟它的位置。沒按 Tab 時不攔任何按鍵，Enter 開聊天、Esc 開暫停選單照常。用手把的玩家開啟視窗會直接接手：方向鍵移動、A 按下、B 關閉並回到原本的操作、LB／RB 切換分頁，輸入框按 A 開遊戲的螢幕鍵盤；確認對話框同樣可用手把確認或取消
- **共用的日期選擇、表格、篩選列、物品挑選與輸入候選**：依賴本函式庫的 MOD 可提供同一套進階介面。日期欄可以直接輸入，也可以點旁邊的日曆挑選（切換年月、一鍵選今天或清除），輸入 `2026/9/7` 離開欄位後會自動整理成 `2026-09-07`；表格可點欄位標題排序，太長的內容自動截短；篩選列可依類型、關鍵字、起訖日期與排序條件過濾並分頁，視窗太小時可在「篩選條件」與結果之間切換；物品挑選視窗可依名稱或物品代碼搜尋遊戲本體與其他 MOD 的全部物品，並顯示圖示與類別；輸入玩家名稱等欄位時，下方會即時列出候選，點一下即可填入。日曆、候選清單與物品挑選同樣可用鍵盤與手把操作
- **按鈕文字放不下時自動截短**：依賴本函式庫的按鈕在窄視窗裡改以省略號截短標題，滑鼠移上去可看到完整文字；使用面板透明度設定的 MOD，介面的底色與邊框會跟著變淡，文字維持清楚

> 技術要點：API rev 6→7（純 additive，既有呼叫面不變）。新增 `Widgets/Controls.lua`：`UI.Button`（ISButton 基底、normal／primary／danger／ghost）、`UI.TextField`（內含透明原生 ISTextEntryBox，每幀比對文字觸發 `onChange`，涵蓋 IME）、`UI.Checkbox`（`Skin.toggle`）、`UI.Tabs`；`Widgets/Window.lua`：`UI.Window`（標題列拖曳、縮放下限、`SaveLayout`／`RestoreLayout` 可直接交給 `ISLayoutManager.RegisterWindow(name, UI.Window, win)`）與 `UI.Dialog.show/close`（全螢幕 guard、`onResult(ok, text)` 只呼叫一次、同時只有一個）。`CAPABILITIES.controls`／`window`／`dialog` 在對應檔載入成功後才翻 true；Controls 缺席時只提供 Window、`dialog` 維持 false。契約見 `docs/ARCHITECTURE.md` §3.7。

> 技術要點：API rev 7→8（純 additive）。Icons 新增 16 個 art key：`carSedan`／`carHatchback`／`carSports`／`carSuv`／`carPickup`／`carVan`／`carStepVan`／`carTruck`／`carAmbulance`／`carPolice`／`carFiretruck`／`carTrailer`／`markerStar`／`markerHeart`／`markerFlag`／`markerCrown`（AI 原圖 `scripts/icons/vehicle-sheet.png`，來源記錄 `vehicle-source.json`）。`Widgets/Controls.lua` 新增 `UI.ColorPicker.new{ x, y, width, color?, swatches?, theme?, font?, target?, onChange? }`，`onChange(target, color, picker)`、`getColor`／`setColor(c, silent)`／`setEnabled`、高度依內容自動計算，`CAPABILITIES.colorPicker` 載入成功才翻 true。契約見 `docs/ARCHITECTURE.md` §3.8。

> 技術要點：API rev 8→9（純 additive）。`Widgets/Controls.lua` 新增 `UI.Slider.new{ x, y, width, height?, min, max, step?, value?, theme?, font?, target?, onChange?, format? }`：`Skin.slider` 繪製、按 track 跳值並 setCapture 拖曳、滾輪 ±step（省略 step＝(max-min)/20）、值夾限並以 min 為基準依 step 量化；`onChange(target, value, slider)` 只在值實際改變時呼叫；`getValue`／`setValue(v, silent)`／`setEnabled`／`isEnabled`；`format(value)` 的文字寬以 `format(max)` 建構時量一次。`CAPABILITIES.slider` 載入成功才翻 true。`UI.ColorPicker` 的 R/G/B 數字欄改為三條 Slider（公開方法與簽章不變，高度依新版面重算）。契約見 `docs/ARCHITECTURE.md` §3.8／§3.9。

> 技術要點：API rev 9→10（純 additive）。新增 `MinidoracatUI/Focus.lua`：`UI.Focus` 鍵盤＋手把焦點引擎，收編自 MinidoracatEconomyFor42 的 `ECKeyboard`（函式名稱與語意相同：目標描述 `root:keyboardTargets()`、消耗帳本、輸入框文字焦點交接、`render(root, theme)`），另加 `onJoypadDown`／`onJoypadDir`／`takeJoypad`／`releaseJoypad`／`holdsJoypad`、`drawRing`／`drawCaption`、`collectTargets`、`pressed`／`repeatDue`（自行接 `onKeyRepeat` 的 popup 共用自動重複節奏）。相對 `ECKeyboard` 的行為修正：引擎每幀派送的 repeat 改為先等 400ms 再每 60ms 一步；輸入框放開鍵盤後，仍按著的 Tab／Enter 以 `GameKeyboard.eatKeyPress` 吞掉，不再於下一幀以新 press 到 root；目標可見判定不再要求視窗已進 UIManager 清單（`addToUIManager` 同一幀原生 `isReallyVisible` 為 false）；焦點下的控制項被移出目標清單（即使仍可見）就搬到有效目標，該次 Enter／Space／A 不啟動；手把還原對象以原生 `isReallyVisible` 判斷，螢幕鍵盤借著焦點時視窗被關也還給同一對象並放掉輸入框；手把 A 先問 `onFocusKey(KEY_RETURN)`；另一個 root 接手前記住焦點框，回來後的第一次輸入回到那個控制項。`UI.Window` 成為 root：轉發鍵盤與手把 hooks、預設依閱讀順序自動找目標、顯示時接手手把焦點且隱藏時還原；`UI.Dialog` 焦點框在其他按鈕上時 Enter 按那一顆。控制元件加 `_focusKind`、`Checkbox:forceClick`、`Tabs:selectRelative`／`onFocusKey`、`Slider:onFocusKey`；`UI.VirtualList` 新 opts `onHighlight`、`onKey`。`CAPABILITIES.focus` 載入成功才翻 true；Focus 缺席時 Window／Dialog 行為同 rev 9。契約見 `docs/ARCHITECTURE.md` §3.10。

> 技術要點：API rev 10→11（純 additive，既有呼叫面不變）。共用基礎：`UI.Text.fit(str, maxW, font)`（二分截字、不切開 surrogate pair／UTF-8 多位元組字元）、`Skin.arrow(element, x, y, up, color, alphaScale)`（7×4 排序箭頭，逐列 drawRect、無資產）；`UI.Button` 新增 `style="chip"`、`opts.active`／`setActive`／`isActive`（只有 chip 會畫出 active），標題依寬度自動截字，截到字時以全標題當 tooltip（手動 `setTooltip` 優先、`setTooltip(nil)` 交回自動）；`UI.TextField` 的 `setWidth`／`setHeight` 連內層 entry 一起重排、新增 `opts.clearButton`；`theme.alpha`（選用數值，缺省 1）由框架元件乘在 chrome（fill／border），文字與 icon 不乘，`theme:fill`／`theme:border` 便捷層不自動乘。新增五個能力（收編自 MinidoracatEconomyFor42）：`Widgets/DatePicker.lua`（`UI.Date` 純函式曆法、`UI.DateField.new{ …, onChange }`、session 共用月曆 popup 與 `UI.DatePicker.close(scope?)`，`CAPABILITIES.datePicker`）、`Widgets/Table.lua`（`UI.Table.new`＝已 initialise 的 VirtualList＋cell `onBind`／`onUnbind` 勾子、`rowBackground`、`TextCell`、`layoutColumns`；`UI.TableHeader` 拉取式排序狀態，`table`）、`Widgets/FilterBar.lua`（類型 chip 單選／多選＋extra、關鍵字、起訖日期、排序 chip、strip／inline 分頁、精簡切換；`apply(rows)` 本機過濾排序分頁，field 留 nil 即交給伺服器篩選，`filterBar`）、`Widgets/ItemPicker.lua`（`universe()` 全物品 script 宇宙＋搜尋疊層，以 `items`／`filter`／`revision`／`note` 注入 consumer 政策，`itemPicker`）、`Widgets/Autocomplete.lua`（非同步候選輸入框，`onQuery`／`setResults`／`queryFailed`，傳輸由 consumer 擁有，`autocomplete`）。各旗標在該檔與其相依（Controls／DatePicker／VirtualList／Table）載入成功才翻 true；鍵盤與手把接線依賴 `focus`，缺席時只能用滑鼠。框架翻譯新增 38 個鍵（四語）。Economy 改用這批元件後最低需求為 rev 11，框架須先於該版 Economy 發布。契約見 `docs/ARCHITECTURE.md` §3.11–§3.15（共用基礎見 §3.3／§3.7）。

## [42.20.4-0.5.0] - 2026-09-14

### 新增

- **十六個新的共用導覽圖示**：加入錢包、獎勵、商店、市場、拍賣、信箱、玩家、圖表、貨幣、整合、白名單、刊登、金流、稽核、系統與設定的實心剪影，供依賴本函式庫的 MOD 共用。
- **通知可以多行顯示**：依賴本函式庫的 MOD 可讓較長的通知自動換行（最多指定行數），不再被截成一行省略號；通知框會隨行數長高

### 修正

- 修正新增多行通知後，較長通知與其他 MOD 的單行通知同時出現會互相遮蓋；通知移除後也會依實際高度重新排列。更新後需完整重開客戶端。
- 修正共用清單自初版起在視窗縮放時未通知依賴 MOD 清理舊列的問題，讓列附帶的提示與操作狀態可正常釋放；不變更既有操作介面。更新後需完整重開客戶端。
- 修正通知原先未真正置頂、可能被後開視窗遮住的問題；浮動入口可明確維持一般視窗層級。更新後需完整重開客戶端。
- 修正共用清單單次內容更新失敗後，後續重新整理仍留下空白或舊內容的問題；正常選取與捲動方式不變。

> 技術要點：API rev 4→6。rev 5 的 `Toast.show` 新增 `maxLines`（預設 1＝原本單行截字，純 additive）；換行以 `MeasureStringX` 二分找每行最長前綴，拉丁文退到最後一個空白切，最後一行超出仍帶省略號；`toast.lines` 為各行、`toast.message` 維持第一行。rev 6 新增 16 個 `Icons` key：`wallet`、`gift`、`shop`、`market`、`auction`、`mail`、`users`、`chart`、`coins`、`plug`、`shieldCheck`、`tag`、`transactions`、`clipboardCheck`、`server`、`settings`；AI 原圖經既有 art 匯入流程轉為 32×32 純白 alpha，舊 key 與呼叫介面不變。
>
> `FloatButton.alwaysOnTop` 選項在實例化後套用，家族入口明確傳 `false` 保留原生層級；本版須搭配 MiniMap 0.28.1／NoticeBoard 0.4.1 的入口相容更新。VirtualList 綁定失敗後可重新整理恢復，正常選取與捲動介面不變。

## [42.20.4-0.4.0] - 2026-09-03

### 新增

- **十三個新的共用剪影圖示**：加入房屋、骷髏、爪印、方向盤，以及雞、牛、豬、羊、鹿、兔、浣熊、鼠、火雞的實心剪影圖示，供依賴本函式庫的 MOD 在地圖與設定視窗上共用（小地圖 MOD 的安全屋、殭屍、動物、載具圖標即改用這組）。資產缺失時依賴的 MOD 自行退回原有圖示

> 技術要點：API rev 3→4，`Icons` 新增 13 個 key（`house`／`skull`／`pawprint`／`steeringwheel`／`chicken`／`cow`／`pig`／`sheep`／`deer`／`rabbit`／`raccoon`／`rodent`／`turkey` → `mui_art_*.png`）。與既有 20 個幾何圖示不同：這批由 AI 生成剪影表（`scripts/icons/sheet.png`，codex image_generation）經 `scripts/import_icon_sheet.py` 轉 32×32 純白 alpha，`verify_mod.py` 第 12 項只驗尺寸／純白／1px 透明邊／AA／著墨比例，不比對幾何；`gen_ui_textures.py` 不生成、不覆寫這批檔。

## [42.20.4-0.3.0] - 2026-08-30

### 新增

- **共用的切換開關、滑條與膠囊外觀**：依賴本函式庫的 MOD 現在可呈現一致的膠囊、切換開關與現代滑條外觀，同時保留原有操作方式與設定範圍。介面資產缺失時自動退回直角或方形外觀，功能仍可使用
- **十二個新的共用圖示**：加入搜尋、向左箭頭、圖層、位置釘選、世界、調整、儀表、鎖定、解除鎖定、關閉、定位玩家與複製座標圖示，供依賴本函式庫的 MOD 共用

> 技術要點：`API_REVISION=3`；`Skin` additive 新增 `shape="pill"`、`toggle(element, x, y, width, height, on, colors, alphaScale)` 與 `slider(element, x, y, width, height, ratio, colors, alphaScale)`；新增 `search`／`chevronLeft`／`layers`／`pin`／`globe`／`sliders`／`gauge`／`lock`／`unlock`／`close`／`locate`／`copy` 十二個 icon key。pill 精確高度 20px；toggle 幾何不足回 `false`。toggle 固定 20px track／16px knob；slider 固定 4px track／12px knob，兩者零 per-frame table/closure 配置。consumer 以 `API_REVISION >= 3`＋函式探測；無對應資產或舊版框架仍走既有直角/文字退回。

## [42.20.4-0.2.0] - 2026-08-30

### 新增

- **共用的介面小圖示**：依賴本函式庫的 MOD 可以改用同一套小圖示（側邊欄、資料夾、文件、展開／收合箭頭、語言、重新載入、重設大小），取代各自畫的文字符號。圖示會跟著介面配色一起變色，各 MOD 的按鈕與清單不再一個 MOD 一種樣子。圖示資產若缺失，依賴的 MOD 會自動退回原本的文字顯示，功能不受影響

> 技術要點：facade 新增 `Icons`（`get(name)`／`draw(element, name, x, y, size, color, alpha)`），`API_REVISION` 由 1 升 2、`CAPABILITIES.icons=true`；純 additive，rev 1 的呼叫面未變動。八個 key：`sidebar`／`folder`／`document`／`chevronRight`／`chevronDown`／`language`／`reload`／`resetSize`，對應 32×32 純白貼圖（運行時頂點染色，設計供 14–16px 顯示），由 `gen_ui_textures.py` 確定性生成、發版閘門逐張驗證。未知 key、貼圖缺失、繪製拋錯一律回 `nil`／`false` 不拋錯，consumer 依回傳值退回文字表示。

## [42.20.4-0.1.1] - 2026-08-27

### 修正

- **虛擬清單的列表項點不動**：使用虛擬清單的介面（首個受影響者為清理系統 0.5.0 的清單管理器）會出現「滑鼠移過去有反應、點下去卻沒有動作」——點擊被清單裡的列元件自己吃掉，清單本體收不到。自 0.1.0 起存在，實機才會觸發（自動測試不模擬滑鼠事件分派）。已修正為點擊一律交回清單本體處理，依賴本函式庫的 MOD 更新後即恢復正常，無需額外設定。

> 技術要點：cell 建構時清掉 `wantMouseEvents`（引擎預設 true 會讓 ISPanel 衍生的 cell 在 onMouseDown 吞掉事件），instantiate 時同步 java 端 `setConsumeMouseEvents(false)`。煙霧 harness 的 stub 已改為忠於引擎預設值並加入對應斷言，防止此修正被無聲移除。

## [42.20.3-0.1.0] - 2026-08-25

### 新增

- **初始版本**：Minidoracat 家族 MOD 共用的介面函式庫。本體不新增任何遊戲內容、遊戲中看不到它，只讓依賴它的 MOD 共用同一套介面外觀與元件
- **統一的視窗外觀**：家族 MOD 的面板改用同一套圓角視窗與配色，各 MOD 的視窗不再各長一個樣。本函式庫未安裝或版本不符時，依賴它的 MOD 自動退回原本的直角外觀，功能不受影響
- **共用的提示訊息堆疊**：多個家族 MOD 同時彈提示時，訊息依序堆疊而不互相覆蓋
- **共用的浮動按鈕**：家族 MOD 的畫面浮鈕行為一致——可拖曳、位置自動記憶
- **長清單捲動優化**：清單只繪製畫面內看得到的項目，項目數很多時捲動仍然流暢

> 技術要點：facade `MinidoracatUI.v1`（`API_MAJOR=1`／`API_REVISION=1`），提供 Theme（雙色系 12 token）、Skin（九宮格圓角）、FloatButton、Toast（全域共用堆疊）、VirtualList。widget 逐項以 `CAPABILITIES` 探測，單一 widget 載入失敗只讓該項留 `false`，Theme／Skin 不受牽連；consumer 一律以 capability 探測而非版號硬判。
