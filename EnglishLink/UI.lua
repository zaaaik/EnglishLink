-- Ventana, botón del minimapa y entrada en Opciones > AddOns.

local MEDIA = "Interface\\AddOns\\EnglishLink\\Media\\"
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetSpellName = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end

-- estilo EllesmereUI (con su fuente si está instalado); el color es el de tu clase
local BG = { 0.069, 0.058, 0.047 }
local ACCENT = { 12 / 255, 210 / 255, 157 / 255 }
local FONT, BOLD = STANDARD_TEXT_FONT, STANDARD_TEXT_FONT

local function UseClassColor()
    local _, class = UnitClass("player")
    local c = (C_ClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if c then ACCENT = { c.r, c.g, c.b } end
end

local function UseEllesmereFont()
    if not EllesmereUI then return end
    local path = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\"
    FONT, BOLD = path .. "EUI Highway.ttf", path .. "EUI Highway Black.ttf"
end

local DEFAULTS = {
    enabled = true, items = true, spells = true, plans = true, quests = true, professions = true,
    angle = 200, hideMinimap = false,
}

local db, window, minimapButton
local refreshers = {}

local function Refresh()
    for _, f in ipairs(refreshers) do f() end
end

local function Label(parent, size, alpha, text, font, color)
    local s = parent:CreateFontString(nil, "OVERLAY")
    s:SetFont(font or FONT, size, "")
    local c = color or { 1, 1, 1 }
    s:SetTextColor(c[1], c[2], c[3], alpha or 1)
    s:SetJustifyH("LEFT")
    s:SetText(text or "")
    return s
end

local function Fill(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(r, g, b, a)
    return t
end

-- borde de 1 px; devuelve la función para cambiarle el color
local function Border(frame, r, g, b, a)
    local sides = {}
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
        { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = Fill(frame, "BORDER", r, g, b, a)
        t:SetPoint(side[1])
        t:SetPoint(side[2])
        if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
        sides[i] = t
    end
    return function(cr, cg, cb, ca)
        for _, t in ipairs(sides) do t:SetColorTexture(cr, cg, cb, ca) end
    end
end

local function Line(parent, y, inset)
    local t = Fill(parent, "ARTWORK", 1, 1, 1, 0.07)
    t:SetPoint("TOPLEFT", inset, y)
    t:SetPoint("TOPRIGHT", -inset, y)
    t:SetHeight(1)
end

local function Tooltip(frame, title, line)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title)
        GameTooltip:AddLine(line, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Toggle(key)
    db[key] = not db[key]
    PlaySound(856) -- clic de casilla
    Refresh()
end

local function Switch(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(40, 20)
    local track = {}
    for i, anchor in ipairs({ "LEFT", "RIGHT" }) do
        local cap = b:CreateTexture(nil, "BACKGROUND")
        cap:SetTexture(MEDIA .. "circle")
        cap:SetSize(20, 20)
        cap:SetPoint(anchor)
        cap:SetTexCoord((i - 1) * 0.5, i * 0.5, 0, 1)
        cap:SetWidth(10)
        track[i] = cap
    end
    local middle = b:CreateTexture(nil, "BACKGROUND")
    middle:SetTexture("Interface\\Buttons\\WHITE8X8")
    middle:SetPoint("TOPLEFT", 10, 0)
    middle:SetPoint("BOTTOMRIGHT", -10, 0)
    track[3] = middle
    local knob = b:CreateTexture(nil, "ARTWORK")
    knob:SetTexture(MEDIA .. "circle")
    knob:SetSize(16, 16)
    b:SetScript("OnClick", function() Toggle("enabled") end)
    refreshers[#refreshers + 1] = function()
        for _, t in ipairs(track) do
            if db.enabled then
                t:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.75)
            else
                t:SetVertexColor(0.27, 0.27, 0.27, 0.8)
            end
        end
        local light = 0.3 * ACCENT[1] + 0.59 * ACCENT[2] + 0.11 * ACCENT[3] > 0.8
        if db.enabled and light then
            knob:SetVertexColor(BG[1], BG[2], BG[3], 1)
        else
            knob:SetVertexColor(1, 1, 1, db.enabled and 1 or 0.5)
        end
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", db.enabled and 22 or 2, 0)
    end
    return b
end

-- fila completa clicable con su casilla a la derecha
local function Check(parent, index, key, label, help)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(320, 36)
    row:SetPoint("TOPLEFT", 10, -160 - (index - 1) * 36)
    Fill(row, "BACKGROUND", 1, 1, 1, index % 2 == 1 and 0.035 or 0.01):SetAllPoints()
    local hover = Fill(row, "HIGHLIGHT", 1, 1, 1, 0.05)
    hover:SetAllPoints()
    local text = Label(row, 14, 0.85, label)
    text:SetPoint("LEFT", 12, 0)
    local box = CreateFrame("Frame", nil, row)
    box:SetSize(18, 18)
    box:SetPoint("RIGHT", -12, 0)
    Fill(box, "BACKGROUND", 0.112, 0.105, 0.098, 1):SetAllPoints()
    local paint = Border(box, 1, 1, 1, 0.18)
    local mark = Fill(box, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 1)
    mark:SetSize(10, 10)
    mark:SetPoint("CENTER")
    row:SetScript("OnClick", function() Toggle(key) end)
    Tooltip(row, label, help)
    refreshers[#refreshers + 1] = function()
        mark:SetShown(db[key])
        if db[key] then paint(ACCENT[1], ACCENT[2], ACCENT[3], 0.6) else paint(1, 1, 1, 0.18) end
        row:SetAlpha(db.enabled and 1 or 0.4)
    end
end

-- un ejemplo por tipo, traducido con la misma función que usa el chat
local function Samples()
    local item = GetInfo(6948) or "Piedra de hogar"
    local quest = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(2)
    return {
        { "a335ee", "|Hitem:6948::::::::60:::::|h[" .. item .. "]|h" },
        { "71d5ff", "|Hspell:133:0|h[" .. (GetSpellName(133) or "Bola de Fuego") .. "]|h" },
        { "ffffff", "|Hitem:12823::::::::60:::::|h[" .. (GetInfo(12823) or "Diseño: hacha de batalla de torio enorme") .. "]|h" },
        { "ffff00", "|Hquest:2:30|h[" .. (quest or "Misión") .. "]|h" },
        { "ffd000", "|Htrade:Player-0-0:9785:164|h[" .. (GetSpellName(9785) or "Herrería") .. "]|h" },
    }
end

local function Section(parent, y, text)
    Label(parent, 11, 1, text, BOLD, ACCENT):SetPoint("TOPLEFT", 20, y)
    Line(parent, y - 20, 20)
end

local function BuildWindow()
    local f = CreateFrame("Frame", "EnglishLinkWindow", UIParent)
    f:SetSize(340, 562)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        db.position = { point, relative, x, y }
    end)
    local p = db.position
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER") end
    Fill(f, "BACKGROUND", BG[1], BG[2], BG[3], 0.94):SetAllPoints()
    Border(f, 1, 1, 1, 0.1)
    local top = Fill(f, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 1)
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(2)
    tinsert(UISpecialFrames, "EnglishLinkWindow") -- se cierra con Esc

    local hex = ("%02x%02x%02x"):format(math.floor(ACCENT[1] * 255 + 0.5),
        math.floor(ACCENT[2] * 255 + 0.5), math.floor(ACCENT[3] * 255 + 0.5))
    Label(f, 22, 1, "English|cff" .. hex .. "Link|r", BOLD):SetPoint("TOPLEFT", 20, -18)
    local close = CreateFrame("Button", nil, f)
    close:SetSize(42, 42)
    close:SetPoint("TOPRIGHT", -6, -8)
    local x = Label(close, 32, 0.7, "×")
    x:SetPoint("CENTER")
    close:SetScript("OnClick", function() f:Hide() end)
    close:SetScript("OnEnter", function() x:SetTextColor(1, 1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetTextColor(1, 1, 1, 0.7) end)
    Line(f, -56, 1)

    local main = Fill(f, "BACKGROUND", 1, 1, 1, 0.035)
    main:SetPoint("TOPLEFT", 10, -68)
    main:SetSize(320, 44)
    Label(f, 14, 1, "Linkear en inglés"):SetPoint("TOPLEFT", 22, -83)
    Switch(f):SetPoint("TOPRIGHT", -22, -80)

    Section(f, -130, "QUÉ TRADUCIR")
    Check(f, 1, "items", "Objetos", "Armas, armaduras, materiales y objetos con sufijo. Los planos y patrones van aparte.")
    Check(f, 2, "spells", "Hechizos", "Hechizos del libro de hechizos.")
    Check(f, 3, "plans", "Recetas y planos", "Recetas de la ventana de profesión y los planos, patrones o fórmulas de tus bolsas.")
    Check(f, 4, "quests", "Misiones", "Misiones de tu registro.")
    Check(f, 5, "professions", "Profesiones", "El enlace de tu profesión completa.")

    Section(f, -356, "ASÍ SE VERÁ EN EL CHAT")
    local preview = CreateFrame("Frame", nil, f)
    preview:SetPoint("TOPLEFT", 20, -388)
    preview:SetSize(300, 142)
    Fill(preview, "BACKGROUND", 0.03, 0.023, 0.018, 0.6):SetAllPoints()
    Border(preview, 1, 1, 1, 0.12)
    local lines = {}
    for i = 1, 5 do
        lines[i] = Label(preview, 13)
        lines[i]:SetPoint("TOPLEFT", 12, -10 - (i - 1) * 26)
        lines[i]:SetWidth(276)
        lines[i]:SetWordWrap(false)
    end
    refreshers[#refreshers + 1] = function()
        for i, sample in ipairs(Samples()) do
            local shown = EnglishLinkTranslate(sample[2]):match("|h(%[.-%])|h")
            lines[i]:SetText("|cff8c8c8cTú dices:|r |cff" .. sample[1] .. shown .. "|r")
        end
    end

    Label(f, 11, 0.35, "Se aplica al momento"):SetPoint("BOTTOM", 0, 11)
    f:SetScript("OnShow", Refresh)
    f:Hide()
    return f
end

local function ToggleWindow()
    window:SetShown(not window:IsShown())
end

local function PlaceButton()
    local angle = math.rad(db.angle)
    local r = Minimap:GetWidth() / 2 + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function BuildMinimapButton()
    local b = CreateFrame("Button", "EnglishLinkMinimapButton", Minimap)
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local base = b:CreateTexture(nil, "BACKGROUND")
    base:SetTexture(MEDIA .. "minimap_base")
    base:SetAllPoints()
    local tint = b:CreateTexture(nil, "ARTWORK")
    tint:SetTexture(MEDIA .. "minimap_color")
    tint:SetAllPoints()
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then Toggle("enabled") else ToggleWindow() end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local atan = math.atan2 or math.atan
            db.angle = math.deg(atan(py / scale - my, px / scale - mx))
            PlaceButton()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    Tooltip(b, "EnglishLink", "Clic izquierdo: abrir\nClic derecho: activar o desactivar\nArrastrar: mover")
    refreshers[#refreshers + 1] = function()
        if db.enabled then
            tint:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3])
        else
            tint:SetVertexColor(0.47, 0.47, 0.47) -- gris cuando está desactivado
        end
        base:SetAlpha(db.enabled and 1 or 0.8)
    end
    return b
end

local function BuildOptions()
    local panel = CreateFrame("Frame")
    panel.name = "EnglishLink"
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(220, 32)
    open:SetPoint("CENTER")
    open:SetText("Open EnglishLink")
    open:SetScript("OnClick", function()
        if SettingsPanel and not InCombatLockdown() then HideUIPanel(SettingsPanel) end
        window:Show()
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "EnglishLink"))
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

SLASH_ENGLISHLINK1 = "/el"
SlashCmdList.ENGLISHLINK = function() ToggleWindow() end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    EnglishLinkDB = EnglishLinkDB or {}
    db = EnglishLinkDB
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then db[k] = v end
    end
    UseClassColor()
    UseEllesmereFont()
    window = BuildWindow()
    -- el nombre de un ejemplo puede llegar tarde del servidor
    local late = CreateFrame("Frame")
    late:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    late:SetScript("OnEvent", function(_, _, id)
        if id == 12823 and window:IsShown() then Refresh() end
    end)
    minimapButton = BuildMinimapButton()
    minimapButton:SetShown(not db.hideMinimap)
    PlaceButton()
    BuildOptions()
    Refresh()
end)
