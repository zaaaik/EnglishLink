-- Cambia al inglés el nombre de los objetos que se ponen en la caja de chat.

local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- En Forever el sufijo ("del oso") es un bonus ID del enlace. Campos tras el ID:
-- [13] cuántos bonus hay y a partir de [14] cuáles son.
local function Suffix(extra)
    local f = { strsplit(":", extra) }
    for i = 14, 13 + (tonumber(f[13]) or 0) do
        local suffix = EnglishLinkSuffixes[tonumber(f[i])]
        if suffix then return suffix end
    end
end

-- ¿está activado este tipo? (lo elige el usuario en la ventana)
local function On(key)
    local db = EnglishLinkDB
    return not db or (db.enabled ~= false and db[key] ~= false)
end

local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local RECIPE_CLASS = 9 -- planos, patrones, fórmulas... (igual en todos los idiomas)

local function Translate(link, id, extra, name)
    id = tonumber(id)
    -- los planos de las bolsas son objetos, pero tienen su propia casilla
    local class = GetInstant and select(6, GetInstant(id))
    if not On(class == RECIPE_CLASS and "plans" or "items") then return end
    local english = EnglishLinkNames[id]
    if not english then return end
    local suffix = Suffix(extra)
    if suffix then
        english = english .. " " .. suffix
    elseif name ~= GetInfo(id) then
        -- lleva algo más que el nombre base y no sabemos traducirlo (o ya está traducido)
        return
    end
    return link .. extra .. "|h[" .. english .. "]|h"
end

-- las recetas se linkean como "Profesión: Receta"
local PROFESSIONS = {
    ["Alquimia"] = "Alchemy", ["Herrería"] = "Blacksmithing", ["Encantamiento"] = "Enchanting",
    ["Ingeniería"] = "Engineering", ["Peletería"] = "Leatherworking", ["Sastrería"] = "Tailoring",
    ["Cocina"] = "Cooking", ["Primeros auxilios"] = "First Aid", ["Minería"] = "Mining",
}

local TABLES = { spell = "EnglishLinkSpells", enchant = "EnglishLinkSpells", quest = "EnglishLinkQuests" }

local function TranslateOther(link, kind, id, extra, name)
    -- "enchant" es una receta de la ventana de profesión: va con los planos
    if not On(kind == "quest" and "quests" or kind == "enchant" and "plans" or "spells") then return end
    local names = TABLES[kind] and _G[TABLES[kind]]
    local english = names and names[tonumber(id)]
    if not english then return end
    if kind == "enchant" then
        local prof = name:match("^(.-): ")
        if prof then
            if not PROFESSIONS[prof] then return end
            english = PROFESSIONS[prof] .. ": " .. english
        end
    end
    return link .. extra .. "|h[" .. english .. "]|h"
end

-- enlace de la profesión entera: |Htrade:jugador:idHechizo:idProfesión|h[Herrería]|h
local function TranslateTrade(link, spell)
    if not On("professions") then return end
    local english = EnglishLinkSpells[tonumber(spell)]
    if english then return link .. "|h[" .. english .. "]|h" end
end

local function TranslateText(text)
    text = text:gsub("(|Htrade:[^:|]+:(%d+):%d+)|h%[.-%]|h", TranslateTrade)
    -- extra = los campos que siguen al ID: encantamiento, 4 gemas, sufijo...
    text = text:gsub("(|H(%a+):(%d+))([^|]*)|h%[(.-)%]|h", TranslateOther)
    return (text:gsub("(|Hitem:(%d+))([^|]*)|h%[(.-)%]|h", function(link, id, extra, name)
        return Translate(link, id, extra, name)
    end))
end

EnglishLinkTranslate = TranslateText -- la usa la vista previa

-- /eldebug muestra por dentro lo que se pone en la caja de chat
local debugOn
SLASH_ENGLISHLINKDEBUG1 = "/eldebug"
SlashCmdList.ENGLISHLINKDEBUG = function()
    debugOn = not debugOn
    print("EnglishLink debug: " .. (debugOn and "activado" or "desactivado"))
end

local function OnTextChanged(box)
    local text = box:GetText()
    if debugOn and text:find("|", 1, true) then
        print("EL: " .. text:gsub("|", "||"))
    end
    if not text:find("|H", 1, true) then return end
    local new = TranslateText(text)
    if new ~= text then -- al volver a entrar ya coincide, así que no hay bucle
        local cursor = box:GetCursorPosition()
        box:SetText(new)
        box:SetCursorPosition(math.max(0, cursor + #new - #text))
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local box = _G["ChatFrame" .. i .. "EditBox"]
        if box then box:HookScript("OnTextChanged", OnTextChanged) end
    end
end)
