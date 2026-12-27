-- Escáner: con el juego en inglés, guarda ID -> nombre de todos los objetos.
-- /elscan todo busca a la vez sufijos ("of the Bear") y hechizos.
-- /elscan empieza o continúa, /elscan stop pausa, /elscan reset borra lo guardado.

local MAX_ID = 300000      -- último ID que se revisa
local IDS_PER_TICK = 500   -- IDs revisados por paso como máximo
local MAX_PENDING = 150    -- peticiones al servidor a la vez
local TIMEOUT = 3          -- segundos antes de dar un objeto por perdido
local TICK = 0.1

local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local ticker, nextID, pending, pendingCount, saved, lost, lastReport

local function Print(msg)
    print("|cff66ccffEnglishLink:|r " .. msg)
end

local function Stop()
    if ticker then ticker:Cancel() end
    ticker = nil
end

local function Store(id, name)
    EnglishLinkScanDB.names[id] = name
    saved = saved + 1
end

local function IsEnglish()
    return GetLocale() == "enUS" or GetLocale() == "enGB"
end

local function Tick()
    local now = GetTime()

    for id, sent in pairs(pending) do
        local name = GetInfo(id)
        if name then
            Store(id, name)
        elseif now - sent > TIMEOUT then
            EnglishLinkScanDB.lost[id] = true
            lost = lost + 1
        end
        if name or now - sent > TIMEOUT then
            pending[id] = nil
            pendingCount = pendingCount - 1
        end
    end

    local checked = 0
    while nextID <= MAX_ID and checked < IDS_PER_TICK and pendingCount < MAX_PENDING do
        local id = nextID
        if not EnglishLinkScanDB.names[id] and not EnglishLinkScanDB.lost[id] and GetInstant(id) then
            local name = GetInfo(id) -- si no está en caché, lo pide al servidor
            if name then
                Store(id, name)
            else
                pending[id] = now
                pendingCount = pendingCount + 1
            end
        end
        nextID = id + 1
        checked = checked + 1
    end

    -- guarda por dónde va: el ID más bajo que sigue sin resolver
    local resume = nextID
    for id in pairs(pending) do
        if id < resume then resume = id end
    end
    EnglishLinkScanDB.nextID = resume

    if nextID > MAX_ID and pendingCount == 0 then
        Stop()
        EnglishLinkScanDB.done = true
        Print(("TERMINADO. %d objetos guardados, %d sin respuesta."):format(saved, lost))
        if lost > 0 then Print("Escribe /elscan otra vez para reintentar los que faltan.") end
        Print("Ahora escribe /reload para que se guarde el archivo.")
    elseif now - lastReport >= 15 then
        lastReport = now
        Print(("%d%% - %d objetos"):format(math.floor(nextID / MAX_ID * 100), saved))
    end
end

local SUFFIX_ITEM = 10113  -- objeto verde que admite sufijos
local MAX_BONUS = 30000
local MAX_SPELL = 1500000
local BUDGET = 8           -- milisegundos por fotograma para cada búsqueda local
local jobs = {}            -- búsquedas en marcha, para poder pararlas

local function StopJobs()
    for _, timer in pairs(jobs) do timer:Cancel() end
    jobs = {}
end

-- recorre first..last usando solo un rato de cada fotograma
local function Walk(key, first, last, step, finish)
    local id = first
    jobs[key] = C_Timer.NewTicker(0, function()
        local start = debugprofilestop()
        repeat
            for _ = 1, 200 do
                if id > last then break end
                step(id)
                id = id + 1
            end
        until id > last or debugprofilestop() - start > BUDGET
        if id > last then
            jobs[key]:Cancel()
            jobs[key] = nil
            finish()
        end
    end)
end

local function ScanSuffixes(done)
    local base = GetInfo(SUFFIX_ITEM)
    if not base then -- aún no está en caché: se pide y se reintenta
        jobs.wait = C_Timer.NewTimer(1, function() ScanSuffixes(done) end)
        return
    end
    local found, total = {}, 0
    Walk("suffixes", 1, MAX_BONUS, function(bonus)
        local name = GetInfo(("item:%d::::::::60:::1:1:%d"):format(SUFFIX_ITEM, bonus))
        if name and name:sub(1, #base + 1) == base .. " " then
            found[bonus] = name:sub(#base + 2)
            total = total + 1
        end
    end, function()
        EnglishLinkScanDB.suffixes = found
        Print(("SUFIJOS TERMINADOS: %d."):format(total))
        done()
    end)
end

-- los nombres de hechizos vienen con el juego, no hay que pedirlos al servidor
local function ScanSpells(done)
    local getName = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end
    local found, total = {}, 0
    Walk("spells", 1, MAX_SPELL, function(id)
        local name = getName(id)
        if name and name ~= "" then
            found[id] = name
            total = total + 1
        end
    end, function()
        EnglishLinkScanDB.spells = found
        Print(("HECHIZOS TERMINADOS: %d."):format(total))
        done()
    end)
end

local function ScanAll()
    if next(jobs) then
        Print("Ya estoy escaneando.")
        return
    end
    EnglishLinkScanDB = EnglishLinkScanDB or {}
    local left = 2
    local function done()
        left = left - 1
        if left == 0 then Print("TODO TERMINADO. Escribe /reload.") end
    end
    Print("Escaneando sufijos y hechizos a la vez...")
    ScanSuffixes(done)
    ScanSpells(done)
end

local function Start()
    if not IsEnglish() then
        Print("El juego está en " .. GetLocale() .. ". Ponlo en English antes de escanear.")
        return
    end
    if ticker then
        Print("Ya estoy escaneando.")
        return
    end
    EnglishLinkScanDB = EnglishLinkScanDB or {}
    EnglishLinkScanDB.names = EnglishLinkScanDB.names or {}

    local db = EnglishLinkScanDB
    if db.done then -- pasada nueva: reintenta los que no respondieron
        db.done, db.nextID, db.lost = nil, nil, nil
    end
    db.lost = db.lost or {}

    nextID, pending, pendingCount, lost = db.nextID or 1, {}, 0, 0
    for _ in pairs(db.lost) do lost = lost + 1 end
    saved = 0
    for _ in pairs(EnglishLinkScanDB.names) do saved = saved + 1 end
    lastReport = GetTime()

    ticker = C_Timer.NewTicker(TICK, Tick)
    Print("Escaneando... no cierres el juego.")
end

SLASH_ENGLISHLINKSCAN1 = "/elscan"
SlashCmdList.ENGLISHLINKSCAN = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "stop" then
        Stop()
        StopJobs()
        Print("Pausado. /elscan para continuar.")
    elseif msg == "reset" then
        Stop()
        StopJobs()
        EnglishLinkScanDB = nil
        Print("Datos borrados.")
    elseif msg == "todo" then
        if IsEnglish() then
            ScanAll()
        else
            Print("Pon el juego en English antes de escanear.")
        end
    else
        Start()
    end
end
