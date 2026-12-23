-- Not My Aggro : noyau (nom, réglages, outils communs). Écrit par le leader, fichier figé.
local ADDON, ns = ...
local L = ns.L

local A = {}
ns.A = A

A.TITLE = "Not My Aggro"                     -- nom affiché (le seul endroit à changer, avec le .toc)
A.TITLE_COLORED = "Not My |cffffd25aAggro|r"
A.LOGO = "Interface\\AddOns\\NotMyAggro\\Logo"
A.LOGO_ROUND = A.LOGO .. "Round"          -- LogoRound.tga : version ronde, pour le bouton minimap
A.VERSION = "0.2.0"

A.DEFAULTS = {
    enabled = true,
    mode = "visual",          -- "visual" | "numeric" | "both"
    style = "bar",            -- "bar" | "glow"       (partie visuelle)
    second = true,            -- mode tank : montrer le % du poursuivant le plus proche
    loose = true,             -- mode DPS : signaler un monstre qui n'est pas sur le tank du groupe
    when = "group",           -- "group" (en groupe seulement) | "always" (aussi en solo)
    where = "all",            -- "all" (partout) | "instance" (donjons, raids et scénarios seulement)
    bossOnly = false,         -- seulement sur les boss que le jeu fait reconnaître (Threat:BossKind)
    targetOnly = false,       -- seulement sur ma cible
    warnAt = 80,              -- avertissement à partir de ce % (DPS : le mien ; tank : le poursuivant)
    anchor = "TOP",           -- "TOP" | "BOTTOM" | "LEFT" | "RIGHT"  autour de la barre de vie
    x = 0, y = 0,
    width = 0, height = 4,    -- barre ; width 0 = même largeur que la barre de vie
    texture = "flat",         -- texture de la barre : clé de Indicator.lua, ou "lsm:Nom" (LibSharedMedia)
    glow = 2,                 -- épaisseur de la lueur
    fontSize = 12,
    alpha = 1,
    colors = {
        good  = { 0.25, 0.85, 0.35 },   -- tout va bien
        warn  = { 1.00, 0.75, 0.10 },   -- attention
        bad   = { 1.00, 0.20, 0.20 },   -- problème
        other = { 0.35, 0.60, 1.00 },   -- mode tank : un autre tank le tient
        loose = { 0.75, 0.40, 1.00 },   -- mode DPS : pas sur le tank
    },
    minimap = true,
    minimapAngle = 200,
    lang = "auto",
    diag = false,             -- relevé automatique en combat (/nma diag) : coupé pour un nouveau joueur
}

local function Merge(dst, def)
    for k, v in pairs(def) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            Merge(dst[k], v)
        elseif type(dst[k]) ~= type(v) then
            dst[k] = v
        end
    end
end

-- Valeurs permises, aux mêmes bornes que les boutons : une sauvegarde abîmée reprend le défaut
local CHOICES = {
    mode = { visual = true, numeric = true, both = true },
    style = { bar = true, glow = true },
    when = { group = true, always = true },
    where = { all = true, instance = true },
    anchor = { TOP = true, BOTTOM = true, LEFT = true, RIGHT = true },
    lang = { auto = true, fr = true, en = true },
}
local RANGES = {
    warnAt = { 60, 95 }, x = { -100, 100 }, y = { -100, 100 }, width = { 0, 200 }, height = { 1, 20 },
    glow = { 1, 10 }, fontSize = { 8, 24 }, alpha = { 0.2, 1 },
}
local function Repair(s)
    for key, allowed in pairs(CHOICES) do
        if not allowed[s[key]] then s[key] = A.DEFAULTS[key] end
    end
    for key, r in pairs(RANGES) do
        if not (s[key] >= r[1] and s[key] <= r[2]) then s[key] = A.DEFAULTS[key] end
    end
end

local function Copy(t)
    local c = {}
    for k, v in pairs(t) do c[k] = type(v) == "table" and Copy(v) or v end
    return c
end

function A.Print(msg)
    print("|cffffd25a" .. A.TITLE .. "|r : " .. tostring(msg))
end

-- Vrai si la valeur est « secrète » : aucun calcul, aucune comparaison, aucun index de table permis.
local issecret = issecretvalue
function A.IsSecret(v)
    if type(v) == "nil" then return false end     -- le client n'accepte peut-être pas nil
    if issecret then return issecret(v) and true or false end
    return false
end

-- Mode du personnage : "dps" (DPS et soigneur, par défaut) ou "tank". Jamais changé automatiquement.
function A:Role() return self.char.role end
function A:SetRole(role)
    if role ~= "tank" then role = "dps" end
    self.char.role = role
    self:SettingsChanged()
end

-- À appeler après TOUT changement de réglage
function A:SettingsChanged()
    if ns.Plates then ns.Plates:RestyleAll() end
    if ns.Options then ns.Options:Refresh() end
    if ns.Minimap then ns.Minimap:Refresh() end
end

function A:ResetSettings()
    local keepLang, keepDiag = self.db.settings.lang, self.db.settings.diag
    wipe(self.db.settings)
    Merge(self.db.settings, Copy(self.DEFAULTS))
    self.db.settings.lang, self.db.settings.diag = keepLang, keepDiag
    self:SettingsChanged()
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        f:UnregisterEvent("ADDON_LOADED")
        if type(NotMyAggroDB) ~= "table" then NotMyAggroDB = {} end
        A.db = NotMyAggroDB
        if type(A.db.settings) ~= "table" then A.db.settings = {} end
        Merge(A.db.settings, Copy(A.DEFAULTS))
        Repair(A.db.settings)
        if type(NotMyAggroCharDB) ~= "table" then NotMyAggroCharDB = {} end
        A.char = NotMyAggroCharDB
        if A.char.role ~= "tank" then A.char.role = "dps" end
        ns.SetLanguage(A.db.settings.lang)
    else
        -- ordre imposé : la lecture d'abord, puis l'affichage, puis le confort
        ns.Indicator:Init()
        ns.Threat:Init()
        ns.Diag:Init()
        ns.Plates:Init()
        ns.Minimap:Init()
        ns.Options:RegisterGamePanel()
        A.ready = true
    end
end)

function NotMyAggro_OnCompartmentClick()
    if A.ready then ns.Options:Toggle() end
end
