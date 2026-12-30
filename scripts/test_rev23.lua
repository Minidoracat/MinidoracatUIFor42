-- 切片 rev 23：UI.ModOptionsBackup（ModOptionsBackup.lua，modOptionsBackup）
-- 照載本機遊戲的原版 client/PZAPI/ModOptions.lua 與 shared/luautils.lua（PZ_HOME 可改安裝目錄）；檔案系統用記憶體
-- stub：getFileWriter 只收 ini 等副檔名、一開就截斷（FileOutputStream append=false）、close 時落盤；getFileReader 照
-- BufferedReader.readLine（\r\n、\n、\r 都算行尾），createIfNull=false 時檔案不存在回 nil。
local ctx = ...
local UI, count = ctx.UI, 0
local function check(cond, label)
    count = count + 1
    ctx.check(cond, label)
end

local PZ_HOME = os.getenv("PZ_HOME") or "D:/SteamLibrary/steamapps/common/ProjectZomboid"
local MAIN = "ModOptions.ini"
local BK = "MinidoracatUI/ModOptions_MineMod.ini"

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

print("情境 rev23：ModOptionsBackup 設定備份與逐筆補回")
local VANILLA_MODOPTIONS = readFile(PZ_HOME .. "/media/lua/client/PZAPI/ModOptions.lua")
local VANILLA_LUAUTILS = readFile(PZ_HOME .. "/media/lua/shared/luautils.lua")
if not (VANILLA_MODOPTIONS and VANILLA_LUAUTILS) then
    check(false, "找不到原版 ModOptions.lua／luautils.lua（設 PZ_HOME 指到遊戲目錄）")
    return 1
end
if not VANILLA_MODOPTIONS:find("GameFile.MOD_OPTIONS", 1, true) then
    check(false, "原版 ModOptions.lua 沒有 GameFile.MOD_OPTIONS：框架需要 42.23.0（設 PZ_HOME 指到 42.23 以上的遊戲目錄）")
    return 1
end

-- ── 暫換的全域（檔尾還原） ───────────────────────────────────────────
local saved = { getFileReader = getFileReader, getFileWriter = getFileWriter, PZAPI = PZAPI, luautils = luautils,
    Events = Events, print = print, cacheFileExists = cacheFileExists, getModStorage = getModStorage,
    GameFile = GameFile, iter = iter, getActivatedMods = getActivatedMods, require = require }
getActivatedMods = nil
local prints = 0

local disk, writes, reads = {}, {}, {} -- reads：檔名 → getFileReader 開了幾次
local dropWrite = {} -- 檔名 → 下一次寫入這個檔時靜默丟掉內容
local ALLOWED = { ini = true, cfg = true, txt = true, log = true, json = true }
getFileWriter = function(name, create, append)
    if not ALLOWED[name:match("%.(%w+)$") or ""] then return nil end
    writes[name] = (writes[name] or 0) + 1
    local drop = dropWrite[name] == true
    dropWrite[name] = nil
    local buf = append and (disk[name] or "") or ""
    disk[name] = buf
    return {
        write = function(_, s) if not drop then buf = buf .. s end end,
        close = function() disk[name] = buf end,
    }
end
local readerThrows = false
getFileReader = function(name, create)
    if readerThrows then error("disk read failed") end
    reads[name] = (reads[name] or 0) + 1
    local data = disk[name]
    if data == nil then
        if not create then return nil end
        data = ""
        disk[name] = data
    end
    local pos = 1
    return {
        readLine = function()
            if pos > #data then return nil end
            local s = data:find("[\r\n]", pos)
            local line
            if not s then
                line = data:sub(pos); pos = #data + 1
            else
                line = data:sub(pos, s - 1)
                pos = (data:sub(s, s + 1) == "\r\n") and s + 2 or s + 1
            end
            return line
        end,
        close = function() end,
    }
end
cacheFileExists = function(name) return disk[name] ~= nil end
local diskReader, diskWriter = getFileReader, getFileWriter
-- 42.23 起框架只走 GameFile／getModStorage：舊全域一被呼叫就記下，檔尾斷言為 0
local legacyCalls = 0
local function legacy() legacyCalls = legacyCalls + 1 end
getFileReader, getFileWriter, cacheFileExists = legacy, legacy, legacy
local main = {
    exists = function() return disk[MAIN] ~= nil end,
    writer = function() return diskWriter(MAIN, true, false) end,
    lines = function()
        local r, values = diskReader(MAIN, false), {}
        if r then
            while true do
                local line = r:readLine()
                if not line then break end
                values[#values + 1] = line
            end
            r:close()
        end
        return { size = function() return #values end, get = function(_, i) return values[i + 1] end }
    end,
}
iter = function(list)
    local i = -1
    return function()
        i = i + 1
        if i < list:size() then return i, list:get(i) end
    end
end
local storage = {
    exists = function(_, name) return disk[name] ~= nil end,
    reader = function(_, name) return diskReader(name, false) end,
    writer = function(_, name) return diskWriter(name, true, false) end,
}
local function enableRC4()
    GameFile = { MOD_OPTIONS = main }
    getModStorage = function() return storage end
end
enableRC4()
luautils = {}
assert(load(VANILLA_LUAUTILS, "=luautils.lua"))()

local minuteHandlers, bootHandler = {}, nil
Events = { EveryOneMinute = { Add = function(fn) minuteHandlers[#minuteHandlers + 1] = fn end },
    OnGameBoot = { Add = function(fn) bootHandler = fn end } }

local function freshVanilla()
    PZAPI = nil
    assert(load(VANILLA_MODOPTIONS, "=ModOptions.lua"))()
end

local function lines(s)
    local out = {}
    for l in (s or ""):gmatch("([^\r\n]*)\r\n") do out[#out + 1] = l end
    return out
end

local function has(s, line)
    for _, l in ipairs(lines(s)) do
        if l == line then return true end
    end
    return false
end

local function sameList(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do
        if a[i] ~= b[i] then return false end
    end
    return true
end

local function regMine(skipLate)
    local o = PZAPI.ModOptions:create("MineMod", "Mine")
    o:addTitle("t")
    o:addTickBox("a", "x", false)
    o:addSlider("s", "x", 0, 100, 1, 50)
    local c = o:addComboBox("c", "x")
    c:addItem("1", true); c:addItem("2"); c:addItem("3")
    o:addTextEntry("txt", "x", "def")
    local m = o:addMultipleTickBox("m", "x")
    m:addTickBox("p", false); m:addTickBox("q", false)
    o:addColorPicker("col", "x", 1, 1, 1, 1)
    o:addKeyBind("k", "x", 10)
    o:addButton("btn", "x", nil, function() end)
    return o
end

local function regOther()
    local o = PZAPI.ModOptions:create("OtherMod", "Other")
    o:addTickBox("o1", "x", false)
    return o
end

local function setMine(o)
    o.dict.a.value = true
    o.dict.s.value = 80
    o.dict.c.selected = 3
    o.dict.txt.value = "hello"
    o.dict.m.values[2].value = true
    o.dict.col.color = { r = 0.5, g = 0.25, b = 1, a = 1 }
    o.dict.k.key = 42
end

local function isSet(o)
    return o.dict.a.value == true and o.dict.s.value == 80 and o.dict.c.selected == 3 and o.dict.txt.value == "hello"
        and o.dict.m.values[2].value == true and o.dict.col.color.r == 0.5 and o.dict.k.key == 42
end

local EXPECTED_BACKUP = {
    "tickbox|MineMod|a|true", "slider|MineMod|s|80", "combobox|MineMod|c|3", "textentry|MineMod|txt|hello",
    "multipletickbox|MineMod|m|false true ", "colorpicker|MineMod|col|0.5 0.25 1 1", "keybind|MineMod|k|42",
}

assert(minuteHandlers ~= nil)
dofile(ctx.MOD_LUA .. "ModOptionsBackup.lua")
local B = UI.ModOptionsBackup
check(UI.API_REVISION >= 23 and UI.CAPABILITIES.modOptionsBackup == true and B ~= nil
    and type(B.protect) == "function", "rev 23：modOptionsBackup 翻 true、UI.ModOptionsBackup 掛上 facade")
check(#minuteHandlers == 1, "載入時掛一個 EveryOneMinute 處理器")
local tick = minuteHandlers[1] or function() end

-- 呼叫模組時暫換 print 計數（框架預設零 log）；harness 自己的 PASS／FAIL 照常印
local realPrint = print
local function quiet(fn, ...)
    print = function() prints = prints + 1 end
    local ok, a = pcall(fn, ...)
    print = realPrint
    if not ok then error(a, 0) end
    return a
end
local function protect(o) return quiet(B.protect, o) end
local function runTick() return quiet(tick) end

-- 新的 Lua 環境：原版表重建、模組狀態清空（同 ResetLua 後重新載入）
local function session()
    freshVanilla()
    B._resetForTests()
end

-- 1. 第一次用：沒有設定檔也沒有備份 → 不建任何檔
do
    disk, writes = {}, {}
    session()
    local o = regMine()
    check(protect(o) == 0 and disk[MAIN] == nil and disk[BK] == nil,
        "沒有設定檔與備份：回 0，不建 ModOptions.ini 也不建備份")
end

-- 2. 平常：檔案裡有本 MOD 的設定 → 不改檔案，備份照 options.data 順序只收本 MOD 會存的選項
local goodFile
do
    disk, writes = {}, {}
    session()
    local o = regMine()
    regOther().dict.o1.value = true
    setMine(o)
    PZAPI.ModOptions:save()
    goodFile = disk[MAIN]
    session()
    o = regMine()
    regOther()
    local before = writes[MAIN] or 0
    check(protect(o) == 0 and disk[MAIN] == goodFile and (writes[MAIN] or 0) == before,
        "檔案裡都有：回 0，ModOptions.ini 一個位元組都沒動")
    check(sameList(lines(disk[BK]), EXPECTED_BACKUP),
        "備份＝本 MOD 七個會存的選項、照註冊順序（不含標題、按鈕與其他 MOD）")
    local bkWrites = writes[BK]
    check(protect(o) == 0 and writes[BK] == bkWrites, "再呼叫一次：內容沒變就不寫備份")
end

-- 3. 主選單沒有 MOD 選項時按套用（原版清空）→ 下一場 protect 全部補回
do
    session()
    PZAPI.ModOptions:save() -- 主選單：沒有任何 MOD 建選項
    check(disk[MAIN] == "", "對照：原版在沒有選項時 save 把 ModOptions.ini 清成 0 byte")
    local bkBefore = disk[BK]
    session()
    local o = regMine()
    regOther()
    check(protect(o) == 7, "清空後 protect 補回 7 個選項")
    PZAPI.ModOptions:load()
    check(isSet(o), "補回後原版 load 套上原本的值（tickbox／slider／combobox／textentry／multipletickbox／colorpicker／keybind）")
    check(disk[BK] == bkBefore, "補回後備份不變")
    check(PZAPI.ModOptions.Dict.OtherMod.dict.o1.value == false, "別的 MOD 不在範圍：OtherMod 照原版回預設")
end

-- 4. 部分遺失：檔案裡還有的以檔案為準，只補缺的；別的 MOD 的行原樣在前
do
    disk[MAIN] = "tickbox|MineMod|a|false\r\ntickbox|OtherMod|o1|true\r\nslider|MineMod|s|10\r\n"
    session()
    local o = regMine()
    regOther()
    check(protect(o) == 5, "缺 5 個：只補缺的")
    local got = lines(disk[MAIN])
    check(got[1] == "tickbox|MineMod|a|false" and got[2] == "tickbox|OtherMod|o1|true" and got[3] == "slider|MineMod|s|10"
        and #got == 8, "原本的三行原樣在前，補回的接在後面")
    PZAPI.ModOptions:load()
    check(o.dict.a.value == false and o.dict.s.value == 10 and o.dict.c.selected == 3 and o.dict.k.key == 42,
        "檔案裡有的（a、s）照檔案，缺的照備份")
    check(has(disk[BK], "tickbox|MineMod|a|false") and has(disk[BK], "slider|MineMod|s|10"),
        "備份跟上檔案裡的值")
end

-- 5. 黏行：本 MOD 的設定被黏在別的行裡 → 原版讀不到正確的值，protect 補回單獨一行
do
    local glued = "tickbox|MineMod|a|trueslider|MineMod|s|80\r\n"
    disk[MAIN] = glued
    session()
    local ctl = regMine()
    PZAPI.ModOptions:load()
    check(ctl.dict.a.value == false and ctl.dict.s.value == 50, "對照：原版讀黏行，a、s 都停在預設")
    disk[MAIN] = glued
    disk[BK] = table.concat(EXPECTED_BACKUP, "\r\n") .. "\r\n"
    session()
    local o = regMine()
    check(protect(o) == 7, "黏行的第一筆不算有：7 個都補")
    PZAPI.ModOptions:load()
    check(isSet(o), "補回的單獨行在後面，原版 load 以它為準")
end

-- 6. 備份裡改了型別的選項不補、備份丟掉；已刪除（沒註冊）的不補、備份留著（之後才加的選項靠它補回）
do
    disk[MAIN] = ""
    disk[BK] = "combobox|MineMod|s|2\r\ntickbox|MineMod|gone|true\r\ntickbox|MineMod|a|true\r\n"
    session()
    local o = regMine()
    check(protect(o) == 1 and disk[MAIN] == "tickbox|MineMod|a|true\r\n", "只補型別相同、還註冊的 a")
    check(not has(disk[BK], "combobox|MineMod|s|2") and has(disk[BK], "tickbox|MineMod|gone|true")
        and has(disk[BK], "tickbox|MineMod|a|true"), "備份丟掉改了型別的舊行，沒註冊的 gone 留著")
end

-- 7. 檔案裡同 id 的舊型別行算「有」：不補，原版的 .selected 遷移訊號照舊
do
    disk[MAIN] = "combobox|MineMod|s|2\r\n"
    disk[BK] = "slider|MineMod|s|80\r\n"
    session()
    local o = regMine()
    check(protect(o) == 0 and disk[MAIN] == "combobox|MineMod|s|2\r\n", "舊 combobox 行在：s 不補、檔案不動")
    PZAPI.ModOptions:load()
    check(o.dict.s.selected == 2 and o.dict.s.value == 50, "原版 load 照舊把舊值寫進 .selected（consumer 自己遷移）")
    check(disk[BK] == "slider|MineMod|s|80\r\n", "備份不收舊型別行、保留原本的 slider 行")
end

-- 8. 寫入被靜默丟掉 → 讀回不符，寫回原內容、不算補回
do
    disk[MAIN] = ""
    local bk = table.concat(EXPECTED_BACKUP, "\r\n") .. "\r\n"
    disk[BK] = bk
    session()
    local o = regMine()
    dropWrite[MAIN] = true
    check(protect(o) == 0 and disk[MAIN] == "", "寫入被丟：回 0、ModOptions.ini 寫回原本的空檔")
    check(disk[BK] == bk, "寫入被丟：備份不動")
end

-- 9. 遊戲中每分鐘跟上這一場改的值：兩次讀檔至少隔 60 秒真實時間（一天 1 小時的伺服器，遊戲 1 分鐘是真實 2.5 秒）；
--    備份寫入失敗時，設定檔沒再變也照樣重試
do
    disk[MAIN] = goodFile
    disk[BK] = nil
    session()
    local o = regMine()
    regOther()
    protect(o)
    PZAPI.ModOptions:load()
    o.dict.s.value = 33
    PZAPI.ModOptions:save()
    ctx.advance(5000)
    runTick()
    check(has(disk[BK], "slider|MineMod|s|33"), "改了值並存檔後，下一次每分鐘處理把備份跟上")
    o.dict.s.value = 44
    PZAPI.ModOptions:save()
    local mainReads = reads[MAIN]
    for _ = 1, 23 do
        ctx.advance(2500)
        runTick()
    end
    check(reads[MAIN] == mainReads and not has(disk[BK], "slider|MineMod|s|44"),
        "之後 57.5 秒（遊戲 23 分鐘）都不讀檔")
    ctx.advance(2500)
    runTick()
    check(has(disk[BK], "slider|MineMod|s|44"), "滿 60 秒：跟上新值")
    o.dict.s.value = 55
    PZAPI.ModOptions:save()
    dropWrite[BK] = true
    ctx.advance(60000)
    runTick()
    check(has(disk[BK], "slider|MineMod|s|44"), "備份寫入被丟：備份留著 44")
    ctx.advance(60000)
    runTick()
    check(has(disk[BK], "slider|MineMod|s|55"), "設定檔沒再變，下一次照樣重試：跟上 55")
    local bk = disk[BK]
    local bkWrites = writes[BK]
    disk[MAIN] = ""
    ctx.advance(60000)
    runTick()
    disk[MAIN] = nil
    ctx.advance(60000)
    runTick()
    check(disk[BK] == bk and writes[BK] == bkWrites, "設定檔變空或不見：備份不動")
end

-- 10. 之後才加的選項：再呼叫一次就補它
do
    disk[MAIN] = "tickbox|MineMod|a|true\r\n"
    disk[BK] = "tickbox|MineMod|a|true\r\ntickbox|MineMod|late|true\r\n"
    session()
    local o = PZAPI.ModOptions:create("MineMod", "Mine")
    o:addTickBox("a", "x", false)
    check(protect(o) == 0 and has(disk[BK], "tickbox|MineMod|late|true"), "late 還沒註冊：不補，備份裡的 late 留著")
    o:addTickBox("late", "x", false)
    check(protect(o) == 1 and has(disk[MAIN], "tickbox|MineMod|late|true"), "加了 late 再呼叫：補回 late")
end

-- 框架自己的選項頁：三個檔各加各的選項，全部載完（OnGameBoot）才接備份
do
    local OWN = "tickbox|MinidoracatUIFor42|dockShown|false"
    disk[MAIN], disk["MinidoracatUI/ModOptions_MinidoracatUIFor42.ini"] = "", OWN .. "\r\n"
    session()
    quiet(bootHandler)
    check(disk[MAIN] == "", "還沒有框架的選項頁：什麼都不做、不拋錯")
    local o = PZAPI.ModOptions:create("MinidoracatUIFor42", "x")
    o:addTickBox("dockShown", "x", true)
    quiet(bootHandler)
    PZAPI.ModOptions:load()
    check(has(disk[MAIN], OWN) and o.dict.dockShown.value == false, "主檔被清空：框架自己的設定也從備份補回")
end

-- 11. 參數不對、讀檔出錯：回 nil、不拋錯
do
    check(protect(nil) == nil and protect({}) == nil and protect({ modOptionsID = "x" }) == nil,
        "options 不是 create 的回傳值：回 nil")
    session()
    local o = regMine()
    protect(o)
    readerThrows = true
    local ok, r = pcall(B.protect, o)
    local okTick = pcall(function() ctx.advance(5000); runTick() end)
    readerThrows = false
    check(ok and r == nil, "讀檔拋錯：protect 自己接住、回 nil")
    check(okTick, "讀檔拋錯：每分鐘處理也不拋錯")
end

-- 12. 備份檔名只留英數與底線
do
    disk = {}
    session()
    local o = PZAPI.ModOptions:create("Weird Mod/../x", "W")
    o:addTickBox("a", "x", true)
    PZAPI.ModOptions:save()
    protect(o)
    check(disk["MinidoracatUI/ModOptions_Weird_Mod____x.ini"] ~= nil, "MOD ID 的非英數字元換成底線")
end

-- 13. 每分鐘處理的工作量（2026-10-25 實測 138 個 MOD 的組合每 2.5 秒卡 22-29 ms：每個 protect 過的 MOD 各切一次整份
--     檔案）：檔案沒變只讀檔比對；有變整份只切一次，protect 的 MOD 多幾個也不多切。量本模組執行的行數（line hook），
--     不量時間：harness 跑在標準 Lua，速度和 Kahlua 不同
do
    local SRC = "@" .. ctx.MOD_LUA .. "ModOptionsBackup.lua"
    local IO = "@" .. ctx.MOD_LUA .. "IniFiles.lua"
    local function moduleLines(fn)
        local n = 0
        debug.sethook(function()
            local source = debug.getinfo(2, "S").source
            if source == SRC or source == IO then n = n + 1 end
        end, "l")
        fn()
        debug.sethook()
        return n
    end
    local buf = {}
    for i = 1, 480 do buf[#buf + 1] = "tickbox|Other" .. (i % 40) .. "|opt" .. i .. "|true\r\n" end
    for m = 1, 5 do
        for k = 1, 4 do buf[#buf + 1] = "tickbox|Mod" .. m .. "|o" .. k .. "|true\r\n" end
    end
    local FILE, LINES = table.concat(buf), #buf
    -- protect n 個 MOD、跑掉 protect 之後那一次（一定重做），回傳檔案多一行之後那一次執行的行數
    local function changedTick(n)
        disk, writes = { [MAIN] = FILE }, {}
        session()
        for m = 1, n do
            local o = PZAPI.ModOptions:create("Mod" .. m, "M")
            for k = 1, 4 do o:addTickBox("o" .. k, "x", false) end
            protect(o)
        end
        ctx.advance(60000)
        runTick()
        disk[MAIN] = disk[MAIN] .. "tickbox|Other0|late|true\r\n"
        ctx.advance(60000)
        return moduleLines(runTick)
    end
    local one, five = changedTick(1), changedTick(5)
    ctx.advance(60000)
    local unchanged = moduleLines(runTick)
    check(unchanged <= 10 * LINES,
        string.format("檔案沒變：只讀檔比對（%d 行設定，執行 %d 行程式，上限每行 10）", LINES, unchanged))
    check(five < 1.5 * one,
        string.format("檔案有變：整份只切一次（5 個 MOD 執行 %d 行、1 個 %d 行，上限 1.5 倍）", five, one))
end

-- 主檔、UI 私檔與舊根各放相反內容，驗證 42.23 分流。
local yes, no = "tickbox|MineMod|a|true\r\n", "tickbox|MineMod|a|false\r\n"
local late, other = "tickbox|MineMod|late|true\r\n", "tickbox|OtherMod|o1|true\r\n"
local shadow, legacy = "ui/" .. MAIN, "legacy/" .. BK
local function privateKey(name)
    if name == MAIN then return shadow end
    if disk[name] == nil then return "legacy/" .. name end
    return name
end
storage.exists = function(_, name) return disk[privateKey(name)] ~= nil end
storage.reader = function(_, name) return diskReader(privateKey(name), false) end
storage.writer = function(_, name) return diskWriter(name == MAIN and shadow or name, true, false) end
local function restore()
    session()
    return protect(regMine())
end
disk = { [legacy] = yes .. late, [shadow] = no, [MAIN] = other }
check(restore() == 1 and disk[MAIN] == other .. yes and disk[shadow] == no and not disk[BK],
    "同名私檔反值不參與：真主檔保留他人行，從舊根補回，未修改備份不搬")
disk[MAIN] = no
ctx.advance(60000)
runTick()
check(disk[BK] == no .. late and disk[legacy] == yes .. late, "每分鐘跟真主檔改值，未註冊行一起寫新根，舊檔不動")
disk[MAIN] = nil
check(restore() == 1 and disk[MAIN] == no and restore() == 0, "新舊備份相反：缺主檔補新值，再重開不重複")
disk[MAIN], disk[BK] = "", ""
check(restore() == 0 and disk[MAIN] == "", "零長新根遮住舊根，不能回補舊值")
disk[BK] = "tickbox|MineMod|a|tru\r\nslider|MineMod|s|oops\r\ncolorpicker|MineMod|col|0 1\r\nmultipletickbox|MineMod|m|t\r\n"
check(restore() == 0 and disk[MAIN] == "", "壞值不算補回，不能寫進原版")
disk[BK] = "textentry|MineMod|txt|\r\n"
check(restore() == 1 and disk[MAIN] == disk[BK], "文字設定允許空值")
disk = { [MAIN] = other, [BK] = yes, [shadow] = no }
GameFile.MOD_OPTIONS = nil
check(restore() == nil and disk[MAIN] == other and disk[BK] == yes and disk[shadow] == no,
    "儲存已分根但缺主檔能力：停寫，不退到私檔")
GameFile.MOD_OPTIONS = main
getModStorage = nil
check(restore() == nil and disk[MAIN] == other and disk[BK] == yes and disk[shadow] == no, "缺 getModStorage：停寫")
getModStorage = function() return nil end
check(restore() == nil and disk[MAIN] == other and disk[BK] == yes and disk[shadow] == no, "getModStorage() 回 nil：停寫")
GameFile, getModStorage = nil, nil
check(restore() == nil and disk[MAIN] == other and disk[BK] == yes and disk[shadow] == no,
    "42.22 引擎（沒有 GameFile 與 getModStorage）：停寫")
enableRC4()
local before, open = main.lines, main.writer
local called = 0
main.writer = function() called = called + 1 end
check(restore() == nil and called == 1 and disk[MAIN] == other, "writer 開啟失敗不再次嘗試截斷")
main.writer = open
local readsMain = 0
main.lines = function()
    readsMain = readsMain + 1
    if readsMain == 1 then return { size = function() return 0 end } end
    return before()
end
check(restore() == nil and disk[MAIN] == other, "寫前讀到不同內容，不用先前的空快照覆蓋主檔")
main.lines = before
local openBackup = storage.reader
storage.reader = function() return nil end
check(restore() == nil and disk[BK] == yes and disk[MAIN] == other, "既有備份無法開啟：不視為缺檔")
storage.reader = function()
    local once = true
    return {
        readLine = function()
            if once then once = false; return "tickbox|MineMod|a|true" end
            -- Java 反射例外回零值，不是正常 EOF 的一個 nil。
        end,
        close = function() end,
    }
end
check(restore() == nil and disk[MAIN] == other, "備份讀到半途回零值，不拿前半段補設定")
storage.reader = openBackup
local exists = main.exists
main.exists = function() end
check(restore() == nil and disk[MAIN] == other, "無法判定主檔是否存在，不能當作缺檔")
main.exists = exists
main.lines = function() end
check(restore() == nil and disk[MAIN] == other and disk[BK] == yes, "GameFile 沒回清單時不動主檔和備份")
main.lines = before
dropWrite[MAIN] = true
check(restore() == 0 and disk[MAIN] == other and disk[BK] == yes, "主檔截斷後驗證失敗，回復其他 MOD 行")
disk[MAIN] = other .. no
ctx.advance(60000)
runTick()
check(disk[BK] == no, "主檔已確認回復後，同場仍跟上玩家另存的新值")
disk[MAIN], disk[BK] = other, yes
check(restore() == 1 and disk[MAIN] == other .. yes, "失敗未污染狀態，下次可補")
disk[BK], dropWrite[BK] = nil, true
check(restore() == 0 and disk[BK] == "", "首寫備份被丟，空檔不算已跟上")
ctx.advance(60000)
runTick()
check(disk[BK] == yes, "首寫留下空檔，下一輪仍更新備份")
local both = yes .. "slider|MineMod|s|80\r\n"
local writer = storage.writer
disk[MAIN], disk[BK] = both, nil
storage.writer = function(storageSelf, name)
    local w = writer(storageSelf, name)
    local write = w.write
    w.write = function(self, s)
        if write then write(self, s); write = nil end
    end
    return w
end
check(restore() == 0 and disk[BK] == yes, "首寫只存第一行，不算全部成功")
storage.writer = writer
ctx.advance(60000)
runTick()
check(disk[BK] == both, "首寫留下已確認的前綴，下輪把第二行也補齊")
disk[MAIN], disk[BK] = no .. yes, yes
local function shortOnce()
    main.lines = before
    return { size = function() return 1 end, get = function() return "tickbox|MineMod|a|false" end }
end
main.lines = shortOnce
check(restore() == 0 and disk[BK] == yes, "主檔只讀到同鍵第一行，沒有待補項也不能用短讀刷新備份")
main.lines = shortOnce
ctx.advance(60000)
runTick()
check(disk[BK] == yes, "分鐘處理也不採用單次短讀的舊值")

-- Fixes 由自己的模組處理整檔，UI 必須重讀，不能把備份的舊值蓋在拆開的新值後面。
getActivatedMods = function() return { contains = function(_, id) return id == "MinidoracatFixesFor42" end } end
local hook, required = nil, 0
require = function(path)
    assert(path == "Fixes/MDFX_ModOptionsPersist")
    required = required + 1
    return hook
end
disk = { [MAIN] = other, [BK] = no }
check(restore() == nil and disk[MAIN] == other, "Fixes 已啟用但載入失敗：停寫")
session()
PZAPI.ModOptions.MDFX_ModOptionsPersist = PZAPI.ModOptions.load
check(protect(regMine()) == 1 and disk[MAIN] == other .. no, "舊版 Fixes 已安裝但沒有預處理入口，仍逐項補回")
hook = function() return false end
disk[MAIN] = other
check(restore() == nil and disk[MAIN] == other, "Fixes 判定不安全，不改主檔")
disk[MAIN] = yes
ctx.advance(60000)
runTick()
check(disk[BK] == no, "預處理失敗後，每分鐘處理不覆寫備份")
disk[MAIN], disk[BK] = "tickbox|OtherMod|o1|true" .. yes, no .. "slider|MineMod|s|80\r\n"
hook = function() disk[MAIN] = other .. yes; return true end
check(restore() == 1 and disk[MAIN] == other .. yes .. "slider|MineMod|s|80\r\n" and has(disk[BK], "tickbox|MineMod|a|true"),
    "Fixes 拆開後重讀：真值優先、只補剩餘項，備份跟上新值")
disk, required = { [MAIN] = other }, 0
check(restore() == 0 and required == 1 and disk[MAIN] == other, "無 UI 備份也讓頂層 consumer 首次 load 用到已啟用的 Fixes")
check(prints == 0, "全程零 log")
check(legacyCalls == 0, "不再呼叫舊 getFileReader／getFileWriter／cacheFileExists")

getFileReader, getFileWriter, cacheFileExists = saved.getFileReader, saved.getFileWriter, saved.cacheFileExists
GameFile, getModStorage, iter = saved.GameFile, saved.getModStorage, saved.iter
getActivatedMods, require = saved.getActivatedMods, saved.require
PZAPI, luautils, Events, print = saved.PZAPI, saved.luautils, saved.Events, saved.print
return count
