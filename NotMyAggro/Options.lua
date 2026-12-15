-- Not My Aggro : fenêtre d'options (même style « plat » que AuraGrid). Aucun cadre protégé : utilisable en combat.
local ADDON, ns = ...
local A, L = ns.A, ns.L

local Options = {}
ns.Options = Options

local C = {
    bg = { 0.067, 0.071, 0.094, 0.97 }, header = { 0.095, 0.100, 0.135, 1 }, panel = { 0.105, 0.112, 0.150, 1 },
    btn = { 0.160, 0.168, 0.220, 1 }, border = { 0.200, 0.210, 0.275, 1 }, accent = { 0.545, 0.424, 1.000 },
    gold = { 1.000, 0.824, 0.353 }, text = { 0.910, 0.915, 0.950 }, muted = { 0.560, 0.580, 0.660 },
    red = { 1.000, 0.330, 0.330 }, green = { 0.300, 0.850, 0.540 },
}

local function MakeFont(name, size, color)
    local f = CreateFont(name)
    f:SetFont("Fonts\\ARIALN.TTF", size, "")
    f:SetTextColor(color[1], color[2], color[3])
    f:SetShadowOffset(1, -1)
    f:SetShadowColor(0, 0, 0, 0.7)
    return f
end
local F = {
    big = MakeFont("NotMyAggroFontBig", 15, C.text), n = MakeFont("NotMyAggroFontNormal", 13, C.text),
    s = MakeFont("NotMyAggroFontSmall", 11, C.muted), sec = MakeFont("NotMyAggroFontSection", 10, C.accent),
}

---------------------------------------------------------------------------
-- Briques
---------------------------------------------------------------------------
local function Tex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

local function Text(parent, font)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(font)
    fs:SetJustifyH("LEFT")
    return fs
end

local function Skin(f, bg, border)
    f.bg = Tex(f, "BACKGROUND", unpack(bg))
    f.bg:SetAllPoints()
    local edges = {}
    for i, s in ipairs({ { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false },
        { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
        local e = f:CreateTexture(nil, "BORDER")
        e:SetPoint(s[1])
        e:SetPoint(s[2])
        if s[3] then e:SetWidth(1) else e:SetHeight(1) end
        edges[i] = e
    end
    f.SetBorderColor = function(_, r, g, b, a)
        for _, e in ipairs(edges) do e:SetColorTexture(r, g, b, a or 1) end
    end
    f:SetBorderColor(unpack(border))
end

local function Button(parent, w, h, label)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    Skin(b, C.btn, C.border)
    local fs = Text(b, F.n)
    fs:SetPoint("CENTER")
    fs:SetJustifyH("CENTER")
    b:SetFontString(fs)
    b:SetText(label)
    Tex(b, "HIGHLIGHT", 1, 1, 1, 0.07):SetAllPoints()
    return b
end

-- Pilule : violette = un choix parmi plusieurs, verte = oui / non
local function Pill(parent, w, h, label, color)
    local b = Button(parent, w, h, label)
    local fs = b:GetFontString()
    fs:SetFontObject(F.s)
    b.color = color or C.accent
    b.SetOn = function(self, on)
        if on then
            self.bg:SetColorTexture(self.color[1], self.color[2], self.color[3], 0.9)
            self:SetBorderColor(self.color[1], self.color[2], self.color[3], 1)
            fs:SetTextColor(0.06, 0.06, 0.09)
        else
            self.bg:SetColorTexture(unpack(C.btn))
            self:SetBorderColor(unpack(C.border))
            fs:SetTextColor(unpack(C.muted))
        end
    end
    b:SetOn(false)
    return b
end

local function Tip(b, text)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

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
local W, H = 640, 600
local PAD = 14                                  -- marge intérieure des panneaux
local COL_W = (W - 16 * 2 - 12) / 2             -- 298
local IN_W = COL_W - PAD * 2                    -- 270
local PANEL_Y, PANEL_H = -198, 358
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
    Skin(o, C.bg, { 0, 0, 0, 1 })
    o.radios, o.toggles, o.steppers, o.swatches = {}, {}, {}, {}

    -- en-tête
    local h = CreateFrame("Frame", nil, o)
    h:SetPoint("TOPLEFT", 1, -1)
    h:SetPoint("TOPRIGHT", -1, -1)
    h:SetHeight(40)
    Tex(h, "BACKGROUND", unpack(C.header)):SetAllPoints()
    local line = Tex(h, "ARTWORK", unpack(C.accent))
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(2)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() o:StartMoving() end)
    h:SetScript("OnDragStop", function() o:StopMovingOrSizing() end)
    local logo = h:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(A.LOGO)
    logo:SetSize(24, 24)
    logo:SetPoint("LEFT", 12, 0)
    local title = Text(h, F.big)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(A.TITLE_COLORED)
    local version = Text(h, F.s)
    version:SetPoint("LEFT", title, "RIGHT", 8, -1)
    version:SetText(A.VERSION)
    local close = CreateFrame("Button", nil, h)
    close:SetSize(28, 28)
    close:SetPoint("RIGHT", -8, 0)
    local cx = Text(close, F.big)
    cx:SetPoint("CENTER")
    cx:SetText("X")
    cx:SetTextColor(unpack(C.muted))
    close:SetScript("OnEnter", function() cx:SetTextColor(unpack(C.red)) end)
    close:SetScript("OnLeave", function() cx:SetTextColor(unpack(C.muted)) end)
    close:SetScript("OnClick", function() o:Hide() end)

    -- fabriques liées à cette fenêtre
    local function Section(p, y, text)
        local fs = Text(p, F.sec)
        fs:SetPoint("TOPLEFT", PAD, y)
        fs:SetText(text)
    end
    -- choix exclusif : opts = { {valeur, libellé}, ... }
    local function Radio(p, x, y, w, gap, key, opts, tip)
        for i, opt in ipairs(opts) do
            local b = Pill(p, w, 22, opt[2], C.accent)
            b:SetPoint("TOPLEFT", x + (i - 1) * (w + gap), y)
            b:SetScript("OnClick", function()
                A.db.settings[key] = opt[1]
                A:SettingsChanged()
            end)
            if tip then Tip(b, tip) end
            b.key, b.value = key, opt[1]
            o.radios[#o.radios + 1] = b
        end
    end
    local function Toggle(p, x, y, w, ht, key, label, tip)
        local b = Pill(p, w, ht, label, C.green)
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
        local p = CreateFrame("Frame", nil, o)
        p:SetSize(COL_W, PANEL_H)
        p:SetPoint("TOPLEFT", x, PANEL_Y)
        Skin(p, C.panel, C.border)
        return p
    end

    -- barre du haut
    Toggle(o, 16, -52, 110, 26, "enabled", L["Activé"])
    Toggle(o, 134, -52, 130, 26, "minimap", L["Bouton minimap"])
    local reset = Button(o, 130, 26, L["Réinitialiser"])
    reset:SetPoint("TOPRIGHT", -16, -52)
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

    -- aperçu : fausse barre de vie, avec le même widget que les nameplates
    local pv = CreateFrame("Frame", nil, o)
    pv:SetSize(W - 32, 100)
    pv:SetPoint("TOPLEFT", 16, -88)
    pv:SetClipsChildren(true)                   -- un grand décalage ne doit pas déborder sur les réglages
    Skin(pv, C.panel, C.border)
    Section(pv, -10, L["APERÇU"])
    local hp = CreateFrame("Frame", nil, pv)
    hp:SetSize(130, 12)
    hp:SetPoint("CENTER")
    Skin(hp, { 0.45, 0.12, 0.12, 1 }, { 0, 0, 0, 1 })
    local hpText = Text(hp, F.sec)
    hpText:SetPoint("CENTER")
    hpText:SetText("TEST")
    hpText:SetTextColor(unpack(C.text))
    o.previewCase = Text(pv, F.s)
    o.previewCase:SetPoint("BOTTOMLEFT", PAD, 8)
    o.previewBar = hp
    o.preview = ns.Indicator:New(hp)
    o.reading, o.case, o.elapsed = {}, 1, 0

    -- colonne gauche : à quoi ça ressemble
    local lp = Panel(16)
    Section(lp, -12, L["AFFICHAGE"])
    Radio(lp, PAD, -28, 86, 6, "mode", {
        { "visual", L["Visuel"] }, { "numeric", L["Numérique"] }, { "both", L["Les deux"] } })
    Section(lp, -60, L["STYLE VISUEL"])
    Radio(lp, PAD, -76, 132, 6, "style", { { "bar", L["Barre"] }, { "glow", L["Lueur"] } })
    Section(lp, -108, L["POSITION AUTOUR DE LA BARRE DE VIE"])
    Radio(lp, PAD, -124, 63, 6, "anchor", {
        { "TOP", L["Haut"] }, { "BOTTOM", L["Bas"] }, { "LEFT", L["Gauche"] }, { "RIGHT", L["Droite"] } })
    Section(lp, -156, L["DÉCALAGE  (MAJ + CLIC = 1 PX)"])
    for i, a in ipairs({ { "<", -1, 0 }, { ">", 1, 0 }, { "^", 0, 1 }, { "v", 0, -1 } }) do
        local b = Button(lp, 30, 22, a[1])
        b:SetPoint("TOPLEFT", PAD + (i - 1) * 34, -172)
        b:SetScript("OnClick", function()
            local s, n = A.db.settings, IsShiftKeyDown() and 1 or 5
            s.x = Clamp(s.x + a[2] * n, -100, 100)
            s.y = Clamp(s.y + a[3] * n, -100, 100)
            A:SettingsChanged()
        end)
    end
    o.coords = Text(lp, F.s)
    o.coords:SetPoint("TOPLEFT", PAD + 4 * 34 + 8, -177)
    Section(lp, -204, L["DIMENSIONS"])
    for i, st in ipairs({
        { "width", L["Largeur"] }, { "height", L["Hauteur"] }, { "glow", L["Épaisseur de la lueur"] },
        { "fontSize", L["Taille du texte"] }, { "alpha", L["Opacité"] } }) do
        local key, y = st[1], -220 - (i - 1) * 26
        local label = Text(lp, F.n)
        label:SetPoint("TOPLEFT", PAD, y - 5)
        label:SetText(st[2])
        for _, d in ipairs({ -1, 1 }) do
            local b = Button(lp, 26, 22, d < 0 and "-" or "+")
            b:SetPoint("TOPLEFT", d < 0 and PAD + 150 or PAD + IN_W - 26, y)
            b:SetScript("OnClick", function()
                local s = A.db.settings
                s[key] = STEPS[key].step(s[key], d)
                A:SettingsChanged()
            end)
        end
        local value = Text(lp, F.n)
        value:SetPoint("TOPLEFT", PAD + 176, y - 5)
        value:SetWidth(IN_W - 176 - 26)
        value:SetJustifyH("CENTER")
        o.steppers[key] = value
    end

    -- colonne droite : quand et pour qui
    local rp = Panel(16 + COL_W + 12)
    Section(rp, -12, L["MODE DE JEU  (CE PERSONNAGE)"])
    o.roles = {}
    for i, ro in ipairs({ { "dps", L["DPS / Soigneur"] }, { "tank", L["Tank"] } }) do
        local b = Pill(rp, 132, 22, ro[2], C.gold)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * 138, -28)
        b:SetScript("OnClick", function() A:SetRole(ro[1]) end)
        b.value = ro[1]
        o.roles[i] = b
    end
    o.roleText = Text(rp, F.s)
    o.roleText:SetPoint("TOPLEFT", PAD, -55)
    o.roleText:SetWidth(IN_W)
    o.second = Toggle(rp, PAD, -88, IN_W, 22, "second", L["Poursuivant le plus proche (mode tank)"],
        L["Quand tu as l'aggro, affiche le pourcentage du joueur le plus près de te la prendre."])
    o.loose = Toggle(rp, PAD, -114, IN_W, 22, "loose", L["Signaler « pas sur le tank » (mode DPS)"],
        L["Colore un monstre qui attaque un membre du groupe au lieu du tank. Les rôles du groupe doivent être attribués."])
    Section(rp, -146, L["QUAND"])
    Radio(rp, PAD, -162, 86, 6, "when", { { "group", L["En groupe"] }, { "always", L["Toujours"] } })
    Toggle(rp, PAD + 2 * 92, -162, 86, 22, "targetOnly", L["Cible seulement"])
    Section(rp, -194, L["AVERTIR À PARTIR DE (%)"])
    local warn = {}
    for v = 60, 95, 5 do warn[#warn + 1] = { v, tostring(v) } end
    Radio(rp, PAD, -210, 30, 4, "warnAt", warn,
        L["Sur ta cible, le seuil porte sur le pourcentage exact. Sur les autres monstres, le jeu cache ce chiffre aux addons : au seuil, seule la barre change de couleur, sur toute sa longueur ; le texte et la lueur attendent que ta menace dépasse celle du tank. En mode tank, le seuil porte sur le poursuivant de ta cible, s'il est affiché ; ailleurs, l'addon suit le signal du jeu."])
    Section(rp, -242, L["COULEURS  (CLIC POUR CHANGER)"])
    for i, key in ipairs({ "good", "bad", "warn", "other", "loose" }) do
        local b = CreateFrame("Button", nil, rp)
        b:SetSize(132, 22)
        b:SetPoint("TOPLEFT", PAD + ((i - 1) % 2) * 138, -258 - math.floor((i - 1) / 2) * 26)
        Tex(b, "HIGHLIGHT", 1, 1, 1, 0.07):SetAllPoints()
        local sw = CreateFrame("Frame", nil, b)
        sw:SetSize(18, 18)
        sw:SetPoint("LEFT", 2, 0)
        Skin(sw, C.btn, { 0, 0, 0, 1 })
        local label = Text(b, F.s)
        label:SetPoint("LEFT", 26, 0)
        label:SetText(LevelLabel(key))
        b:SetScript("OnClick", function() PickColor(key) end)
        o.swatches[key] = sw.bg
    end
    local swap = Button(rp, 132, 22, L["Inverser bon / mauvais"])
    swap:GetFontString():SetFontObject(F.s)
    swap:SetPoint("TOPLEFT", PAD + 138, -258 - 2 * 26)
    swap:SetScript("OnClick", function()
        local c = A.db.settings.colors
        c.good, c.bad = c.bad, c.good
        A:SettingsChanged()
    end)

    -- barre du bas
    o.test = Pill(o, 140, 24, L["Mode test"], C.gold)
    o.test:SetPoint("BOTTOMRIGHT", -16, 10)
    o.test:SetScript("OnClick", function()
        ns.Plates:SetTest(not ns.Plates:IsTest())
        Options:Refresh()
    end)
    Tip(o.test, L["Affiche de fausses valeurs, marquées TEST, sur les nameplates ennemies visibles. Hors combat seulement."])
    o.lang = Button(o, 120, 24, "")
    o.lang:GetFontString():SetFontObject(F.s)
    o.lang:SetPoint("RIGHT", o.test, "LEFT", -8, 0)
    o.lang:SetScript("OnClick", function()
        A.db.settings.lang = NextLang(A.db.settings.lang)
        o.msg:SetText(L["Langue enregistrée : tape /reload pour l'appliquer."])
        A:SettingsChanged()
    end)
    o.msg = Text(o, F.s)
    o.msg:SetPoint("BOTTOMLEFT", 16, 16)
    o.msg:SetWidth(W - 32 - 140 - 120 - 8 * 2)

    -- OnUpdate ne tourne que fenêtre ouverte : l'aperçu ne coûte rien le reste du temps
    o:SetScript("OnUpdate", function(_, dt)
        o.elapsed = o.elapsed + dt
        if o.elapsed < PREVIEW_TIME then return end
        o.elapsed = 0
        o.case = o.case + 1
        Options:UpdatePreview()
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

function Options:Refresh()
    local o = self.frame
    if not o or not o:IsShown() then return end       -- OnShow rafraîchit à l'ouverture
    local s, tank = A.db.settings, A:Role() == "tank"

    for _, b in ipairs(o.radios) do b:SetOn(s[b.key] == b.value) end
    for _, b in ipairs(o.toggles) do b:SetOn(s[b.key]) end
    for _, b in ipairs(o.roles) do b:SetOn(b.value == A:Role()) end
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

    o.coords:SetText(string.format("x %d   y %d", s.x, s.y))
    for key, fs in pairs(o.steppers) do fs:SetText(STEPS[key].show(s[key])) end
    o.lang:SetText(string.format(L["Langue : %s"], LANG_LABEL[s.lang] or LANG_LABEL.auto))
    local test = ns.Plates:IsTest()
    o.test:SetOn(test)
    o.test:SetText(test and L["Mode test : ON"] or L["Mode test"])

    o.preview:Attach(o.previewBar)
    o.preview:Style()
    self:UpdatePreview()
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
