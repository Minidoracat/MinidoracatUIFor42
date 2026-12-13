-- Internal: only the vanilla options file is shared. All other names belong to this UI mod.
local Files = { MAIN = "ModOptions.ini", MISSING = {} }

-- The Java bridge returns one nil at EOF, but zero results on a read exception.
local function checkedLine(...)
    return select("#", ...) == 1, ...
end

local function readAll(reader)
    local lines = {}
    while true do
        local ok, line = checkedLine(reader:readLine())
        if not ok then return nil end
        if line == nil then break end
        lines[#lines + 1] = line
    end
    return lines
end

-- An unreadable file is nil, distinct from a missing file and a readable empty file.
local function read(name)
    local reader
    if name == Files.MAIN and GameFile ~= nil and GameFile.MOD_OPTIONS ~= nil then
        local main = GameFile.MOD_OPTIONS
        local exists = main:exists()
        if exists == false then return Files.MISSING end
        if exists ~= true then return nil end
        local list = main:lines()
        local size = list and list:size()
        if not size then return nil end
        local lines = {}
        for i = 0, size - 1 do
            local line = list:get(i)
            if line == nil then return nil end
            lines[i + 1] = line
        end
        return lines
    elseif getModStorage ~= nil then
        if name == Files.MAIN then return nil end
        local storage = getModStorage()
        if not storage then return nil end
        local exists = storage:exists(name)
        if exists == false then return Files.MISSING end
        if exists ~= true then return nil end
        reader = storage:reader(name)
    -- compat-4222: 穩定後刪舊 reader 與 cacheFileExists，保留 GameFile 和 UI 私檔分流。
    else
        reader = getFileReader(name, false)
        if not reader and cacheFileExists(name) == false then return Files.MISSING end
    end
    if not reader then return nil end
    local ok, lines = pcall(readAll, reader)
    reader:close()
    if ok then return lines end
    return nil
end

function Files.read(name)
    local ok, lines = pcall(read, name)
    if ok then return lines end
    return nil
end

function Files.same(a, b)
    if not a or not b then return false end
    if a == b then return true end
    if a == Files.MISSING or b == Files.MISSING or #a ~= #b then return false end
    for i = 1, #a do
        if a[i] ~= b[i] then return false end
    end
    return true
end

local function emit(writer, lines)
    for i = 1, #lines do writer:write(lines[i] .. "\r\n") end
end

local function replace(name, lines)
    local writer
    if name == Files.MAIN and GameFile ~= nil and GameFile.MOD_OPTIONS ~= nil then
        writer = GameFile.MOD_OPTIONS:writer()
    elseif getModStorage ~= nil then
        if name == Files.MAIN then return false end
        writer = getModStorage():writer(name)
    -- compat-4222: 穩定後刪舊 writer，保留 GameFile 和 UI 私檔分流。
    else
        writer = getFileWriter(name, true, false)
    end
    if not writer then return false end
    pcall(emit, writer, lines)
    writer:close()
    return true -- opened and truncated; only a read-back can establish success
end

-- GameFile.lines can return a partial read on I/O failure. Never overwrite a changed snapshot.
-- true = verified, false = original restored, nil = unsafe or unknown. Never delete to expose an older root.
function Files.replace(name, lines, previous)
    if not Files.same(Files.read(name), previous) then return nil end
    local ok, opened = pcall(replace, name, lines)
    if not ok or not opened then return nil end
    local actual = Files.read(name)
    if Files.same(actual, lines) then return true end
    if not actual or actual == Files.MISSING then return nil end
    if previous == Files.MISSING then
        -- Retry a torn first backup only against a verified prefix, never unrelated contents.
        if #actual >= #lines then return nil end
        for i = 1, #actual do
            if actual[i] ~= lines[i] then return nil end
        end
        if Files.same(Files.read(name), actual) then return nil, actual end
        return nil
    end
    if not Files.same(actual, previous) then
        if not Files.same(Files.read(name), actual) then return nil end
        ok, opened = pcall(replace, name, previous)
        if not ok or not opened or not Files.same(Files.read(name), previous) then return nil end
    end
    return false
end

return Files
