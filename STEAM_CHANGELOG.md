[h1]Minidoracat UI Library for B42 42.23.0-0.24.0[/h1]
[i]2026-12-14[/i]

[b]English summary[/b]
[list]
[*] Now requires Build 42.23.0 or later.
[*] On 42.23, mods that use this library to back up their settings no longer lose options after entering the game; the backup now restores the settings file the game actually reads.
[*] Mods can now open windows without interrupting your typing or movement and expand them only when new content needs more room.
[*] Small windows near the bottom right now reopen in the right place.
[*] Entering the game no longer undoes unsaved settings in other mods when the toolbar or update notes load.
[*] Hiding the interface while dragging a slider no longer leaves it following your mouse after you let go.
[*] With a controller, you can scroll text one line at a time at large font sizes without jumping to the next control.
[*] Notification lines no longer overlap, and Esc closes notification history without pausing the game.
[/list]

[h3]✨ 新增[/h3]
[list]
[*] [b]支援自動開窗時繼續打字或移動[/b]。採用這項功能的視窗，點入就能操作；沒有其他視窗接收輸入時，也可以按 Tab 先選取第一個項目。
[*] [b]視窗可以配合新增的內容調整最小尺寸[/b]。採用這項功能後，只有空間不足時才會自動放大；內容減少時保留你調好的大小。
[/list]

[h3]🔄 變更[/h3]
[list]
[*] [b]改為支援 Build 42.23.0[/b]：需要 42.23.0 以上的遊戲版本，單機與多人皆可。
[/list]

[h3]🔧 修正[/h3]
[list]
[*] [b]在 42.23 進遊戲後，部分 MOD 的設定不再變回預設值[/b]：使用這個函式庫備份設定的 MOD，現在會把缺少的選項補回遊戲實際讀取的設定檔。工具列隱藏的入口與看過的更新概要第一次會沿用舊紀錄；讀取失敗時也不覆蓋原有資料。
[*] [b]靠右下角的小視窗重新開啟時，不再往左上方偏移[/b]。
[*] [b]剛進遊戲時，其他 MOD 尚未存檔的選項不再變回舊值[/b]：從 0.14.0 起，家族工具列建立和判斷是否顯示通知鈴鐺時，可能會把其他 MOD 剛改的選項改回去。從 0.16.0 起，檢查更新概要時也可能發生。現在這三處都會保留變更。
[*] [b]拖曳滑桿時隱藏介面，放開後不會再跟著滑鼠改值[/b]。恢復顯示時也不會把原本的視窗換成已關掉的另一個視窗。畫面邊緣的方格說明會移到看得見的位置。
[*] [b]大字級下，手把能逐行捲動多行文字[/b]。十字鍵捲到頂端或底端再按一次才移到別處，右搖桿也能捲動。收合的視窗不再搶走手把，先收合主視窗再關子視窗也會還原操作。
[*] [b]切頁後不會被舊焦點捲回去[/b]。替補按鈕還在畫面外時，第一次按確認只會移到它，不會直接執行。用 Esc 關閉通知紀錄也不會同時暫停遊戲。
[*] [b]通知裡的換行不再讓兩行字疊在一起[/b]，通知紀錄可讀到長標題末尾的版本號。自動避開視窗時會按字級預留三則單行通知的高度；下方放不下時仍留在原位。
[/list]
