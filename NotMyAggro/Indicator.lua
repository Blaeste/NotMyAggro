-- Not My Aggro : l'indicateur (barre, lueur, texte). Aucune API de menace ici : il dessine une « lecture ».
-- Sert aux nameplates (Plates.lua) et à l'aperçu des options (Options.lua).
-- RÈGLE : une valeur secrète ne passe que par SetValue / SetFormattedText ; jamais comparée, jamais gardée,
-- et on ne relit jamais nos widgets (GetText, GetValue, GetStringWidth).
local _, ns = ...
local A, L = ns.A, ns.L

local I = {}
ns.Indicator = I

local FONT = "Fonts\\ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GAP = 1            -- écart entre la barre de vie et nous
local SIDE_WIDTH = 60    -- largeur « auto » à gauche / à droite
local HALO_ALPHA = 0.35  -- second anneau de la lueur, plus pâle
local OVER_RAMP = 0.5    -- la barre d'alerte se remplit sur ce dernier demi-point avant le seuil

-- ancre -> point de notre élément, point de la référence, sens de l'écart x, y
local ANCHORS = {
    TOP    = { "BOTTOM", "TOP", 0, 1 },
    BOTTOM = { "TOP", "BOTTOM", 0, -1 },
    LEFT   = { "RIGHT", "LEFT", -1, 0 },
    RIGHT  = { "LEFT", "RIGHT", 1, 0 },
}

-- Textures de barre du jeu (toutes utilisées par Blizzard sur Retail et Forever). Clé enregistrée, libellé, fichier.
local TEXTURES = {
    { "flat", "Unie", WHITE },
    { "blizzard", "Barre du jeu", "Interface\\TargetingFrame\\UI-StatusBar" },
    { "target", "Barre de cible", "Interface\\TargetingFrame\\UI-TargetingFrame-BarFill" },
    { "skills", "Barre de compétence", "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
}

-- LibSharedMedia, seulement si un autre addon l'a chargée ; nil sinon
local function Media()
    local stub = _G.LibStub
    if type(stub) ~= "table" or type(stub.GetLibrary) ~= "function" then return nil end
    local ok, lib = pcall(stub.GetLibrary, stub, "LibSharedMedia-3.0", true)
    if ok and type(lib) == "table" and type(lib.HashTable) == "function" then return lib end
    return nil
end

local function MediaBars()
    local lib = Media()
    if not lib then return nil end
    local ok, bars = pcall(lib.HashTable, lib, "statusbar")
    return ok and type(bars) == "table" and bars or nil
end

-- Fichier d'une clé ; 2e retour faux si elle n'existe pas (addon retiré) : barre unie, le choix reste enregistré
function I:TexturePath(key)
    for _, t in ipairs(TEXTURES) do
        if t[1] == key then return t[3], true end
    end
    local name = type(key) == "string" and key:match("^lsm:(.+)$")
    local bars = name and MediaBars()
    local path = bars and bars[name]
    if type(path) == "string" or type(path) == "number" then return path, true end
    return WHITE, false
end

function I:TextureLabel(key)
    for _, t in ipairs(TEXTURES) do
        if t[1] == key then return L[t[2]] end
    end
    return type(key) == "string" and key:match("^lsm:(.+)$") or L["Unie"]
end

-- Toutes les clés : celles du jeu, puis LibSharedMedia par ordre alphabétique
function I:TextureKeys()
    local keys, names = {}, {}
    for _, t in ipairs(TEXTURES) do keys[#keys + 1] = t[1] end
    for name in pairs(MediaBars() or {}) do
        if type(name) == "string" then names[#names + 1] = name end
    end
    table.sort(names)
    for _, name in ipairs(names) do keys[#keys + 1] = "lsm:" .. name end
    return keys
end

-- Un autre addon ajoute la texture choisie après nous : la reprendre
function I:Init()
    local lib = Media()
    if not lib or type(lib.RegisterCallback) ~= "function" then return end
    pcall(lib.RegisterCallback, I, "LibSharedMedia_Registered", function(_, kind, name)
        if A.ready and kind == "statusbar" and A.db.settings.texture == "lsm:" .. tostring(name) then
            A:SettingsChanged()
        end
    end)
end

local UNKNOWN = { 0.85, 0.85, 0.85 }
local W = {}             -- méthodes copiées sur chaque widget

-- Anneau de 4 textures autour de `w`, de l'écart `from` à l'écart `to`
local function LayoutRing(w, ring, from, to)
    local size = to - from
    local top, bottom, left, right = ring[1], ring[2], ring[3], ring[4]
    top:ClearAllPoints()
    top:SetPoint("BOTTOMLEFT", w, "TOPLEFT", -to, from)
    top:SetPoint("BOTTOMRIGHT", w, "TOPRIGHT", to, from)
    top:SetHeight(size)
    bottom:ClearAllPoints()
    bottom:SetPoint("TOPLEFT", w, "BOTTOMLEFT", -to, -from)
    bottom:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", to, -from)
    bottom:SetHeight(size)
    left:ClearAllPoints()
    left:SetPoint("TOPRIGHT", w, "TOPLEFT", -from, from)
    left:SetPoint("BOTTOMRIGHT", w, "BOTTOMLEFT", -from, -from)
    left:SetWidth(size)
    right:ClearAllPoints()
    right:SetPoint("TOPLEFT", w, "TOPRIGHT", from, from)
    right:SetPoint("BOTTOMLEFT", w, "BOTTOMRIGHT", from, -from)
    right:SetWidth(size)
end

local function NewRing(holder)
    local ring = {}
    for i = 1, 4 do
        ring[i] = holder:CreateTexture(nil, "ARTWORK")
        ring[i]:SetTexture(WHITE)
        ring[i]:Hide()
    end
    return ring
end

local function PaintRing(ring, shown, c, alpha)
    for i = 1, 4 do
        ring[i]:SetVertexColor(c[1], c[2], c[3], alpha)
        ring[i]:SetShown(shown)
    end
end

function I:New(parent)
    local w = CreateFrame("Frame", nil, parent)
    w:Hide()
    w:EnableMouse(false)
    for k, f in pairs(W) do w[k] = f end

    w.bar = CreateFrame("StatusBar", nil, w)
    w.bar:EnableMouse(false)
    w.bar:SetStatusBarTexture(WHITE)
    w.bar:SetMinMaxValues(0, 100)
    w.bar:SetValue(0)
    w.bar.bg = w.bar:CreateTexture(nil, "BACKGROUND")
    w.bar.bg:SetAllPoints()
    w.bar.bg:SetColorTexture(0, 0, 0, 0.65)

    -- alerte au seuil pour un pourcentage SECRET : même place que la barre, vide sous le seuil, pleine à partir
    -- du seuil. Les bornes (Style) et la valeur vont au jeu, qui dessine ; nous ne comparons rien.
    w.over = CreateFrame("StatusBar", nil, w)
    w.over:EnableMouse(false)
    w.over:SetAllPoints(w.bar)
    w.over:SetFrameLevel(w.bar:GetFrameLevel() + 1)
    w.over:SetStatusBarTexture(WHITE)
    w.over:SetMinMaxValues(0, 100)
    w.over:SetValue(0)
    w.over:Hide()

    -- la lueur passe devant la barre : « PERDU » doit garder son cadre entier
    w.glow = CreateFrame("Frame", nil, w)
    w.glow:SetAllPoints()
    w.glow:EnableMouse(false)
    w.glow:SetFrameLevel(w.bar:GetFrameLevel() + 2)
    w.ring = NewRing(w.glow)
    w.halo = NewRing(w.glow)

    w.text = w:CreateFontString(nil, "OVERLAY")
    w.text:SetFont(FONT, 12, "OUTLINE")       -- une police AVANT tout SetText
    w.text:SetWordWrap(false)

    w.cleared = true
    w.known = false                           -- vrai : ce qui est dessiné vient d'une lecture sans secret
    return w
end

-- `w` recouvre exactement la barre de vie ; tout le reste se place par rapport à `w`
function W:Attach(anchorFrame)
    self:ClearAllPoints()
    self:SetAllPoints(anchorFrame)
end

-- Réglages -> taille, place, police. À faire suivre d'un Update (Style ne redessine pas la valeur).
function W:Style()
    local s = A.db.settings
    local name = ANCHORS[s.anchor] and s.anchor or "TOP"
    local a = ANCHORS[name]
    local vertical = name == "TOP" or name == "BOTTOM"
    local glow = math.max(1, s.glow)

    self:SetAlpha(s.alpha)
    LayoutRing(self, self.ring, 0, glow)
    LayoutRing(self, self.halo, glow, glow * 2)

    local bar = self.bar
    bar:ClearAllPoints()
    bar:SetHeight(math.max(1, s.height))
    local bx, by = s.x + a[3] * GAP, s.y + a[4] * GAP
    if s.width <= 0 and vertical then
        -- même largeur que la barre de vie : deux ancres, aucune mesure
        bar:SetPoint(a[1] .. "LEFT", self, a[2] .. "LEFT", bx, by)
        bar:SetPoint(a[1] .. "RIGHT", self, a[2] .. "RIGHT", bx, by)
    else
        bar:SetWidth(s.width > 0 and s.width or SIDE_WIDTH)
        bar:SetPoint(a[1], self, a[2], bx, by)
    end

    local path = I:TexturePath(s.texture)
    if path ~= self.texture then
        self.texture = path
        bar:SetStatusBarTexture(path)
        self.over:SetStatusBarTexture(path)       -- la couleur est reposée par le prochain Update
    end
    self.over:SetMinMaxValues(s.warnAt - OVER_RAMP, s.warnAt)

    local text = self.text
    text:SetFont(FONT, math.max(6, s.fontSize), "OUTLINE")
    text:ClearAllPoints()
    if s.mode ~= "numeric" and s.style == "bar" then
        -- à l'extérieur de la barre, sans la recouvrir
        local gap = vertical and 1 or 3
        text:SetPoint(a[1], bar, a[2], a[3] * gap, a[4] * gap)
    else
        -- pas de barre : contre la barre de vie, au-delà de la lueur s'il y en a une
        local gap = s.mode == "numeric" and 2 or glow * 2 + 1
        text:SetPoint(a[1], self, a[2], s.x + a[3] * gap, s.y + a[4] * gap)
    end

    self.known = false                        -- force le prochain Update à tout redessiner
end

-- Mot affiché quand il n'y a pas de pourcentage
local function StateWord(r)
    if r.level == "loose" then return L["Pas sur le tank"] end
    local state = r.state
    if state == 2 or state == 3 then return L["AGGRO"] end
    if state == 1 then return L["Haute"] end
    if state == 0 then return L["Basse"] end
    return "!"
end

-- r : objet « lecture » (SPEC §4)
function W:Update(r)
    local level = r.level
    if level == nil then return self:Clear() end

    local hasValue = r.hasValue and true or false
    local secret = hasValue and r.valueSecret and true or false
    local value                               -- seulement une valeur LISIBLE
    if hasValue and not secret then value = r.value end

    if not secret and self.known and self.level == level and self.state == r.state
        and self.value == value and self.kind == r.valueKind
        and self.tank == r.tank and self.test == r.test then
        return                                -- rien n'a changé
    end

    local s = A.db.settings
    local c = s.colors[level] or s.colors.warn
    local visual = s.mode ~= "numeric"
    local lost = r.tank and level == "bad"    -- mode tank : le monstre n'est pas sur moi

    -- barre : la mesure si on l'a, sinon pleine (signal d'état)
    local bar = self.bar
    if visual and s.style == "bar" then
        bar:SetStatusBarColor(c[1], c[2], c[3])
        if hasValue then bar:SetValue(r.value) else bar:SetValue(100) end
        bar:Show()
    else
        bar:Hide()
    end

    -- alerte au seuil (pourcentage secret). Jamais sur le rouge ni sur l'avertissement : r.overlay est alors faux
    local over = self.over
    if r.overlay and secret and visual and s.style == "bar" then
        local warn = s.colors.warn
        over:SetStatusBarColor(warn[1], warn[2], warn[3])
        over:SetValue(r.value)
        over:Show()
    else
        over:Hide()
        over:SetValue(0)
    end

    -- lueur : choisie, ou ajoutée à la barre quand le tank a perdu le monstre
    local glow = visual and (s.style == "glow" or lost) and true or false
    PaintRing(self.ring, glow, c, 1)
    PaintRing(self.halo, glow, c, HALO_ALPHA)

    -- texte ; en mode visuel seul, uniquement « TEST » pour une valeur factice
    local text = self.text
    if s.mode ~= "visual" then
        local prefix = r.test and "TEST " or ""
        if lost then prefix = prefix .. L["PERDU"] end
        -- état et pourcentage secrets : seule la barre d'alerte sait, le texte ne promet rien
        local ink = secret and r.state == nil and level == "good" and UNKNOWN or c
        text:SetTextColor(ink[1], ink[2], ink[3])
        if hasValue then
            if lost then prefix = prefix .. " " end
            local fmt = r.valueKind == "second" and L["2e %.0f%%"] or "%.0f%%"
            text:SetFormattedText(prefix .. fmt, r.value)
        elseif lost then
            text:SetText(prefix)
        else
            text:SetText(prefix .. StateWord(r))
        end
        text:Show()
    elseif r.test then
        text:SetTextColor(c[1], c[2], c[3])
        text:SetText("TEST")
        text:Show()
    else
        text:SetText("")
        text:Hide()
    end

    -- mémoire de ce qui est dessiné : jamais une valeur secrète
    self.known = not secret
    self.level, self.state, self.value = level, r.state, value
    self.kind, self.tank, self.test = r.valueKind, r.tank, r.test
    self.cleared = false
    self:Show()
end

-- Cache et oublie tout : rien du monstre précédent ne doit survivre au recyclage
function W:Clear()
    if self.cleared then return end
    self:Hide()
    self.bar:SetValue(0)
    self.over:Hide()
    self.over:SetValue(0)
    self.text:SetText("")
    self.known = false
    self.level, self.state, self.value = nil, nil, nil
    self.kind, self.tank, self.test = nil, nil, nil
    self.cleared = true
end
