-- Not My Aggro : fenêtre d'options (surfaces du jeu : Theme.lua). Aucun cadre protégé : utilisable en combat.
local ADDON, ns = ...
local A, L = ns.A, ns.L

local Options = {}
ns.Options = Options

local Kit = ns.Kit
local C = Kit.C

local function Muted(parent) return Kit.Text(parent, 11, C.mut[1], C.mut[2], C.mut[3]) end

-- infobulle ; HookScript : la lueur de survol du bouton est gardée
local function Tip(b, text)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- 26 lettres au plus, sans couper un caractère accentué
local function Short(text)
    local n, i = 0, 1
    while i <= #text do
        n = n + 1
        if n > 26 then return text:sub(1, i - 1) .. "..." end
        local b = text:byte(i)
        i = i + (b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1)
    end
    return text
end

local function Hex(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5))
end

---------------------------------------------------------------------------
-- Sélecteur de couleur de Blizzard (API moderne, repli sur l'ancienne)
---------------------------------------------------------------------------
local function PickColor(key)
    local c = A.db.settings.colors[key]
    local r0, g0, b0 = c[1], c[2], c[3]
    local function Set(r, g, b)
        -- la table est relue à chaque fois : une réinitialisation peut l'avoir remplacée entre-temps
        local cur = A.db.settings.colors[key]
        if cur[1] == r and cur[2] == g and cur[3] == b then return end
        cur[1], cur[2], cur[3] = r, g, b
        A:SettingsChanged()
    end
    local function Changed()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        Set(r, g, b)
    end
    local function Cancel() Set(r0, g0, b0) end

    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r0, g = g0, b = b0, hasOpacity = false, swatchFunc = Changed, cancelFunc = Cancel,
        })
    else
        -- les rappels d'abord : SetColorRGB les déclenche, ceux d'une autre couleur seraient faux
        ColorPickerFrame.func = Changed
        ColorPickerFrame.cancelFunc = Cancel
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame:SetColorRGB(r0, g0, b0)
        ColorPickerFrame:Show()
    end
end

---------------------------------------------------------------------------
-- Libellés partagés (minimap, commandes)
---------------------------------------------------------------------------
function Options:ModeLabel(mode)
    if mode == "numeric" then return L["Numérique"] end
    if mode == "both" then return L["Les deux"] end
    return L["Visuel"]
end

local function LevelLabel(level)
    if level == "good" then return L["Tout va bien"] end
    if level == "warn" then return L["Attention"] end
    if level == "bad" then return L["Problème"] end
    if level == "other" then return L["Autre tank"] end
    if level == "loose" then return L["Pas sur le tank"] end
    return ""
end

local LANG_ORDER = { "auto", "fr", "en" }
local LANG_LABEL = { auto = "Auto", fr = "Français", en = "English" }   -- noms de langue, jamais traduits
local function NextLang(cur)
    for i, v in ipairs(LANG_ORDER) do
        if v == cur then return LANG_ORDER[i % #LANG_ORDER + 1] end
    end
    return "auto"
end

-- Réglages à boutons - / + : bornes, pas et affichage
local STEPS = {
    width = {
        -- 0 = automatique, puis 40 à 200
        step = function(v, d)
            if d > 0 then return v < 40 and 40 or math.min(200, v + 10) end
            return v <= 40 and 0 or v - 10
        end,
        show = function(v) return v == 0 and L["Auto"] or tostring(v) end,
    },
    height = { step = function(v, d) return Clamp(v + d, 1, 20) end, show = tostring },
    glow = { step = function(v, d) return Clamp(v + d, 1, 10) end, show = tostring },
    fontSize = { step = function(v, d) return Clamp(v + d, 8, 24) end, show = tostring },
    alpha = {
        step = function(v, d) return Clamp(math.floor(v * 10 + 0.5) + d, 2, 10) / 10 end,
        show = function(v) return string.format("%d %%", math.floor(v * 100 + 0.5)) end,
    },
}

---------------------------------------------------------------------------
-- Construction (une seule fois, à la première ouverture)
---------------------------------------------------------------------------
local W, H = 640, 619
local PAD = 12                                  -- marge intérieure des panneaux
local COL_W = (W - 9 * 2 - 8) / 2               -- 307
local IN_W = COL_W - PAD * 2                    -- 283
local STATUS_Y = -57                            -- ligne « pourquoi rien ne s'affiche »
local PANEL_Y, PANEL_H = -178, 399
local PREVIEW_TIME = 1.5

local function Create()
    local o = CreateFrame("Frame", "NotMyAggroOptions", UIParent)
    o:SetSize(W, H)
    o:SetPoint("CENTER")
    o:SetFrameStrata("HIGH")                    -- sous DIALOG : le sélecteur de couleur passe devant
    o:SetToplevel(true)
    o:SetMovable(true)
    o:EnableMouse(true)
    o:SetClampedToScreen(true)
    o:Hide()
    o.radios, o.toggles, o.steppers, o.swatches = {}, {}, {}, {}

    -- cadre du jeu, titre, logo dans le rond
    local frame, title = Kit.Window(o, A.TITLE, true)
    local version = Muted(frame)
    version:SetPoint("LEFT", title, "RIGHT", 6, -1)
    version:SetText(A.VERSION)
    local function Movable(f)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function() o:StartMoving() end)
        f:SetScript("OnDragStop", function() o:StopMovingOrSizing() end)
    end
    local band = CreateFrame("Frame", nil, o)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT", -26, 0)
    band:SetHeight(24)
    Movable(band)
    local logo = CreateFrame("Frame", nil, o)
    logo:SetSize(56, 56)
    logo:SetPoint("CENTER", o, "TOPLEFT", 25, -22)
    logo:SetFrameLevel(o:GetFrameLevel() + 5)
    Movable(logo)
    local face = logo:CreateTexture(nil, "ARTWORK")
    face:SetAllPoints()
    face:SetTexture(A.LOGO .. "Round")
    local close = Kit.Close(frame, 24)
    close:SetPoint("TOPRIGHT", 1, 1)
    close:SetScript("OnClick", function() o:Hide() end)

    -- fabriques liées à cette fenêtre
    local function Section(p, y, text)
        local fs = Kit.Title(p, 12)
        fs:SetPoint("TOPLEFT", PAD, y)
        fs:SetText(text)
        local line = Kit.Rule(p)
        line:SetPoint("TOPLEFT", PAD, y - 16)
        line:SetPoint("TOPRIGHT", -PAD, y - 16)
    end
    local function Link(p, x, y, w, label)
        local b = Kit.Link(p, label, 18)
        b:SetWidth(w)
        b:SetPoint("TOPLEFT", x, y)
        return b
    end
    -- choix exclusif : opts = { {valeur, libellé}, ... }
    local function Radio(p, x, y, w, gap, key, opts, tip)
        for i, opt in ipairs(opts) do
            local b = Link(p, x + (i - 1) * (w + gap), y, w, opt[2])
            b:SetScript("OnClick", function()
                A.db.settings[key] = opt[1]
                A:SettingsChanged()
            end)
            if tip then Tip(b, tip) end
            b.key, b.value = key, opt[1]
            o.radios[#o.radios + 1] = b
        end
    end
    local function Toggle(p, x, y, key, label, tip)
        local b = Kit.Check(p, label)
        b:SetPoint("TOPLEFT", x, y)
        b:SetScript("OnClick", function()
            A.db.settings[key] = not A.db.settings[key]
            A:SettingsChanged()
        end)
        if tip then Tip(b, tip) end
        b.key = key
        o.toggles[#o.toggles + 1] = b
        return b
    end
    local function Panel(x)
        local p = Kit.Panel(CreateFrame("Frame", nil, o))
        p:SetSize(COL_W, PANEL_H)
        p:SetPoint("TOPLEFT", x, PANEL_Y)
        return p
    end

    -- rangée du haut
    Toggle(o, 70, -33, "enabled", L["Activé"])
    Toggle(o, 180, -33, "minimap", L["Bouton minimap"])
    local reset = Kit.Button(o, L["Réinitialiser"], 110, 20)
    reset:SetPoint("TOPRIGHT", -11, -31)
    reset:SetScript("OnClick", function()
        -- deux clics en moins de 5 s : un clic égaré ne doit pas effacer les réglages
        if o.resetUntil and GetTime() < o.resetUntil then
            o.resetUntil = nil
            A:ResetSettings()
            o.msg:SetText(L["Réglages remis à zéro."])
        else
            o.resetUntil = GetTime() + 5
            o.msg:SetText(L["Clique encore une fois pour tout remettre à zéro."])
        end
    end)

    o.status = Kit.Text(o, 11)
    o.status:SetPoint("TOPLEFT", 15, STATUS_Y - 4)
    o.status:SetWidth(W - 30)

    -- aperçu : fausse barre de vie, avec le même widget que les nameplates
    local pv = Kit.Panel(CreateFrame("Frame", nil, o))
    pv:SetSize(W - 18, 92)
    pv:SetPoint("TOPLEFT", 9, -78)
    pv:SetClipsChildren(true)                   -- un grand décalage ne doit pas déborder sur les réglages
    Section(pv, -10, L["Aperçu"])
    local hp = CreateFrame("Frame", nil, pv)
    hp:SetSize(130, 12)
    hp:SetPoint("CENTER", 0, -8)
    local life = hp:CreateTexture(nil, "BACKGROUND")
    life:SetAllPoints()
    life:SetColorTexture(0.45, 0.12, 0.12, 1)
    Kit.Border(hp, C.edge, 1)
    local hpText = Kit.Text(hp, 10)
    hpText:SetPoint("CENTER")
    hpText:SetText("TEST")
    o.previewCase = Muted(pv)
    o.previewCase:SetPoint("BOTTOMLEFT", PAD, 8)
    o.previewBar = hp
    o.preview = ns.Indicator:New(hp)
    o.reading, o.case, o.elapsed = {}, 1, 0

    -- colonne gauche : à quoi ça ressemble
    local lp = Panel(9)
    Section(lp, -10, L["Affichage"])
    Radio(lp, PAD, -31, 91, 5, "mode", {
        { "visual", L["Visuel"] }, { "numeric", L["Numérique"] }, { "both", L["Les deux"] } })
    Section(lp, -57, L["Style visuel"])
    Radio(lp, PAD, -78, 139, 5, "style", { { "bar", L["Barre"] }, { "glow", L["Lueur"] } })
    Section(lp, -104, L["Texture de la barre"])
    local function StepTexture(d)
        local keys, s, at = ns.Indicator:TextureKeys(), A.db.settings, 1
        for i, key in ipairs(keys) do if key == s.texture then at = i end end
        s.texture = keys[(at - 1 + d) % #keys + 1]
        A:SettingsChanged()
    end
    for _, d in ipairs({ -1, 1 }) do
        local b = Kit.Button(lp, d < 0 and "<" or ">", 28, 18)
        b:SetPoint("TOPLEFT", d < 0 and PAD or PAD + IN_W - 28, -126)
        b:SetScript("OnClick", function() StepTexture(d) end)
    end
    o.texture = Kit.Button(lp, "", IN_W - 2 * 32, 18)
    o.texture:SetPoint("TOPLEFT", PAD + 32, -126)
    o.texture:SetScript("OnClick", function(self)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then return StepTexture(1) end
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:SetScrollMode(20 * 16)          -- une liste LibSharedMedia peut être très longue
            for _, key in ipairs(ns.Indicator:TextureKeys()) do
                root:CreateRadio(ns.Indicator:TextureLabel(key),
                    function() return A.db.settings.texture == key end,
                    function()
                        A.db.settings.texture = key
                        A:SettingsChanged()
                    end)
            end
        end)
    end)
    Tip(o.texture, L["Textures du jeu, plus celles de LibSharedMedia si un autre addon la fournit."])
    Section(lp, -151, L["Position autour de la barre de vie"])
    Radio(lp, PAD, -172, 67, 5, "anchor", {
        { "TOP", L["Haut"] }, { "BOTTOM", L["Bas"] }, { "LEFT", L["Gauche"] }, { "RIGHT", L["Droite"] } })
    Section(lp, -198, L["Décalage (Maj + clic = 1 px)"])
    for i, a in ipairs({ { "<", -1, 0 }, { ">", 1, 0 }, { "^", 0, 1 }, { "v", 0, -1 } }) do
        local b = Kit.Button(lp, a[1], 28, 18)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * 32, -220)
        b:SetScript("OnClick", function()
            local s, n = A.db.settings, IsShiftKeyDown() and 1 or 5
            s.x = Clamp(s.x + a[2] * n, -100, 100)
            s.y = Clamp(s.y + a[3] * n, -100, 100)
            A:SettingsChanged()
        end)
    end
    o.coords = Muted(lp)
    o.coords:SetPoint("TOPLEFT", PAD + 4 * 32 + 8, -224)
    Section(lp, -247, L["Dimensions"])
    for i, st in ipairs({
        { "width", L["Largeur"] }, { "height", L["Hauteur"] }, { "glow", L["Épaisseur de la lueur"] },
        { "fontSize", L["Taille du texte"] }, { "alpha", L["Opacité"] } }) do
        local key, y = st[1], -269 - (i - 1) * 24
        local label = Kit.Text(lp, 12)
        label:SetPoint("TOPLEFT", PAD, y - 3)
        label:SetText(st[2])
        for _, d in ipairs({ -1, 1 }) do
            local b = Kit.Button(lp, d < 0 and "-" or "+", 26, 18)
            b:SetPoint("TOPLEFT", d < 0 and PAD + 160 or PAD + IN_W - 26, y)
            b:SetScript("OnClick", function()
                local s = A.db.settings
                s[key] = STEPS[key].step(s[key], d)
                A:SettingsChanged()
            end)
        end
        local value = Kit.Text(lp, 12)
        value:SetPoint("TOPLEFT", PAD + 186, y - 3)
        value:SetWidth(IN_W - 186 - 26)
        value:SetJustifyH("CENTER")
        o.steppers[key] = value
    end

    -- colonne droite : quand et pour qui
    local rp = Panel(9 + COL_W + 8)
    Section(rp, -10, L["Mode de jeu (ce personnage)"])
    o.roles = {}
    for i, ro in ipairs({ { "dps", L["DPS / Soigneur"] }, { "tank", L["Tank"] } }) do
        local b = Link(rp, PAD + (i - 1) * 144, -31, 139, ro[2])
        b:SetScript("OnClick", function() A:SetRole(ro[1]) end)
        b.value = ro[1]
        o.roles[i] = b
    end
    o.roleText = Muted(rp)
    o.roleText:SetPoint("TOPLEFT", PAD, -54)
    o.roleText:SetWidth(IN_W)
    o.roleText:SetWordWrap(true)
    o.second = Toggle(rp, PAD, -86, "second", L["Poursuivant le plus proche (mode tank)"],
        L["Quand tu as l'aggro, affiche le pourcentage du joueur le plus près de te la prendre."])
    o.loose = Toggle(rp, PAD, -108, "loose", L["Signaler « pas sur le tank » (mode DPS)"],
        L["Colore un monstre qui attaque un membre du groupe au lieu du tank. Les rôles du groupe doivent être attribués."])
    Section(rp, -135, L["Quand"])
    Radio(rp, PAD, -156, 72, 2, "when", { { "group", L["En groupe"] }, { "always", L["Toujours"] } })
    Toggle(rp, PAD + 158, -156, "targetOnly", L["Cible seulement"])
    Section(rp, -182, L["Où"])
    Radio(rp, PAD, -203, 72, 2, "where", { { "all", L["Partout"] }, { "instance", L["En instance"] } },
        L["En instance : donjons, raids et scénarios seulement."])
    Toggle(rp, PAD + 158, -203, "bossOnly", L["Boss seulement"],
        L["Seulement sur les monstres que le jeu présente comme des boss. Certains boss de donjon sont de simples élites pour lui : ils ne sont alors pas reconnus."])
    Section(rp, -229, L["Avertir à partir de (%)"])
    local warn = {}
    for v = 60, 95, 5 do warn[#warn + 1] = { v, tostring(v) } end
    Radio(rp, PAD, -250, 33, 2, "warnAt", warn,
        L["Sur ta cible, le seuil porte sur le pourcentage exact. Sur les autres monstres, le jeu cache ce chiffre aux addons : au seuil, seule la barre change de couleur, sur toute sa longueur ; le texte et la lueur attendent que ta menace dépasse celle du tank. En mode tank, le seuil porte sur le poursuivant de ta cible, s'il est affiché ; ailleurs, l'addon suit le signal du jeu."])
    Section(rp, -276, L["Couleurs (clic pour changer)"])
    for i, key in ipairs({ "good", "bad", "warn", "other", "loose" }) do
        local b = CreateFrame("Button", nil, rp)
        b:SetSize(139, 20)
        b:SetPoint("TOPLEFT", PAD + ((i - 1) % 2) * 144, -297 - math.floor((i - 1) / 2) * 24)
        local sw = CreateFrame("Frame", nil, b)
        sw:SetSize(14, 14)
        sw:SetPoint("LEFT", 2, 0)
        Kit.Border(sw, { 0.45, 0.40, 0.33 }, 1)
        local fill = sw:CreateTexture(nil, "ARTWORK")
        fill:SetAllPoints()
        local label = Kit.Text(b, 11)
        label:SetPoint("LEFT", 24, 0)
        label:SetText(LevelLabel(key))
        local hl = b:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints()
        if not Kit.AtlasCrop(hl, "options_list_hover", 0, 1, 0, 1) then hl:SetColorTexture(1, 1, 1, 0.08) end
        b:SetScript("OnClick", function() PickColor(key) end)
        Kit.Glow(b, hl)
        o.swatches[key] = fill
    end
    local swap = Kit.Button(rp, L["Inverser bon / mauvais"], 139, 18)
    swap:SetPoint("TOPLEFT", PAD + 144, -297 - 2 * 24)
    swap:SetScript("OnClick", function()
        local c = A.db.settings.colors
        c.good, c.bad = c.bad, c.good
        A:SettingsChanged()
    end)

    -- barre du bas
    o.test = Kit.Button(o, L["Mode test"], 120, 20, "red")
    o.test:SetPoint("BOTTOMRIGHT", -11, 13)
    o.test:SetScript("OnClick", function()
        ns.Plates:SetTest(not ns.Plates:IsTest())
        Options:Refresh()
    end)
    Tip(o.test, L["Affiche de fausses valeurs, marquées TEST, sur les nameplates ennemies visibles. Hors combat seulement."])
    o.lang = Kit.Button(o, "", 120, 20)
    o.lang:SetPoint("RIGHT", o.test, "LEFT", -6, 0)
    o.lang:SetScript("OnClick", function()
        A.db.settings.lang = NextLang(A.db.settings.lang)
        o.msg:SetText(L["Langue enregistrée : tape /reload pour l'appliquer."])
        A:SettingsChanged()
    end)
    o.msg = Muted(o)
    o.msg:SetPoint("BOTTOMLEFT", 15, 17)
    o.msg:SetWidth(W - 26 - 120 * 2 - 6 - 10)

    -- OnUpdate ne tourne que fenêtre ouverte : l'aperçu ne coûte rien le reste du temps
    o:SetScript("OnUpdate", function(_, dt)
        o.elapsed = o.elapsed + dt
        if o.elapsed < PREVIEW_TIME then return end
        o.elapsed = 0
        o.case = o.case + 1
        Options:UpdatePreview()
        Options:UpdateStatus()
    end)
    o:SetScript("OnShow", function()
        o.msg:SetText("")
        o.resetUntil = nil
        o.case, o.elapsed = 1, 0
        Options:Refresh()
    end)
    tinsert(UISpecialFrames, "NotMyAggroOptions")
    return o
end

---------------------------------------------------------------------------
-- Rafraîchissement
---------------------------------------------------------------------------
function Options:UpdatePreview()
    local o = self.frame
    local r = ns.Threat:Fake(o.case, o.reading)
    o.preview:Update(r)
    local c = r.level and A.db.settings.colors[r.level]
    o.previewCase:SetText(c and (Hex(c) .. LevelLabel(r.level) .. "|r") or "")
end

-- une ligne : ce qui empêche l'affichage en ce moment, ou que tout va bien
function Options:UpdateStatus()
    local _, text, blocked = ns.Plates:Status()
    self.frame.status:SetText(text)
    local c = blocked and C.gold or C.mut
    self.frame.status:SetTextColor(c[1], c[2], c[3])
end

function Options:Refresh()
    local o = self.frame
    if not o or not o:IsShown() then return end       -- OnShow rafraîchit à l'ouverture
    local s, tank = A.db.settings, A:Role() == "tank"

    for _, b in ipairs(o.radios) do Kit.SetActive(b, s[b.key] == b.value) end
    for _, b in ipairs(o.toggles) do b:SetChecked(s[b.key] and true or false) end
    for _, b in ipairs(o.roles) do Kit.SetActive(b, b.value == A:Role()) end
    -- réglage sans effet dans le mode courant : estompé, mais toujours modifiable
    o.second:SetAlpha(tank and 1 or 0.45)
    o.loose:SetAlpha(tank and 0.45 or 1)

    local col = s.colors
    o.roleText:SetText(string.format(
        tank and L["Avoir l'aggro est bon signe : %sje la tiens|r, %sje la perds|r, %sje ne l'ai pas|r."]
            or L["Avoir l'aggro est mauvais signe : %selle est basse|r, %sje vais la prendre|r, %sje l'ai|r."],
        Hex(col.good), Hex(col.warn), Hex(col.bad)))
    for key, tex in pairs(o.swatches) do
        local c = col[key]
        tex:SetColorTexture(c[1], c[2], c[3], 1)
    end

    local _, found = ns.Indicator:TexturePath(s.texture)
    o.texture:SetLabel(Short(ns.Indicator:TextureLabel(s.texture)) .. (found and "" or " " .. L["(absente)"]))
    o.coords:SetText(string.format("x %d   y %d", s.x, s.y))
    for key, fs in pairs(o.steppers) do fs:SetText(STEPS[key].show(s[key])) end
    o.lang:SetLabel(string.format(L["Langue : %s"], LANG_LABEL[s.lang] or LANG_LABEL.auto))
    local test = ns.Plates:IsTest()
    o.test:SetLabel(test and L["Mode test : ON"] or L["Mode test"])

    o.preview:Attach(o.previewBar)
    o.preview:Style()
    self:UpdatePreview()
    self:UpdateStatus()
end

function Options:Toggle()
    if not self.frame then self.frame = Create() end
    self.frame:SetShown(not self.frame:IsShown())
end

---------------------------------------------------------------------------
-- Entrée dans Options > AddOns du jeu : un bouton qui ouvre notre fenêtre
-- (« Settings » est ici l'API du jeu : ne jamais nommer une locale ainsi)
---------------------------------------------------------------------------
local function OpenFromGame()
    -- en combat, le jeu peut refuser qu'un addon ferme son panneau : on le laisse ouvert derrière
    if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then HideUIPanel(SettingsPanel) end
    if not Options.frame or not Options.frame:IsShown() then Options:Toggle() end
    Options.frame:Raise()
end

function Options:RegisterGamePanel()
    if self.gamePanel then return end
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    panel:Hide()
    local logo = panel:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(A.LOGO)
    logo:SetSize(48, 48)
    logo:SetPoint("TOPLEFT", 16, -16)
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", logo, "RIGHT", 10, 6)
    title:SetText(A.TITLE .. " " .. A.VERSION)
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    sub:SetText(L["Les réglages sont dans la fenêtre de l'addon (/nma)."])
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(220, 24)
    open:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -16)
    open:SetText(L["Ouvrir les options"])
    open:SetScript("OnClick", OpenFromGame)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, A.TITLE))
    self.gamePanel = panel
end
