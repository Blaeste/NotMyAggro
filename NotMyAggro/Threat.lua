-- Not My Aggro : lecture de la menace. Seul endroit (avec Diag) qui appelle l'API de menace.
-- Règle d'or : tester A.IsSecret(v) AVANT toute autre opération sur une valeur lue.
local ADDON, ns = ...
local A = ns.A

local Threat = {}
ns.Threat = Threat

local pcall, type = pcall, type

-- ---------------------------------------------------------------------------
-- Jetons d'unités précalculés (aucune chaîne fabriquée pendant une lecture)
-- ---------------------------------------------------------------------------
local PARTY, PARTYPET, RAID, RAIDPET = {}, {}, {}, {}
for i = 1, 4 do PARTY[i], PARTYPET[i] = "party" .. i, "partypet" .. i end
for i = 1, 40 do RAID[i], RAIDPET[i] = "raid" .. i, "raidpet" .. i end

local others, nOthers = {}, 0     -- membres du groupe sauf moi, leurs familiers, le mien
local tanks, nTanks = {}, 0       -- les AUTRES tanks du groupe
local wasTank = {}                -- [jeton] = dernier rôle lisible (repli si le rôle devient secret)
local rolesSure = true            -- faux si un rôle ou une identité n'a pas pu être lu
local inRaid, groupSize = false, 0
local stale = true

-- ---------------------------------------------------------------------------
-- Appels protégés : ne renvoient que du lisible, ou « inconnu »
-- ---------------------------------------------------------------------------
-- true / false, ou nil si la réponse est secrète ou refusée
local function SameUnit(a, b)
    local ok, v = pcall(UnitIsUnit, a, b)
    if not ok or A.IsSecret(v) then return nil end
    return v and true or false
end

-- `mob` (jeton de nameplate) est-il ma cible ? En donjon UnitIsUnit peut devenir secret :
-- on compare les cadres de nameplate, jamais secrets.
local function IsTarget(mob)
    local plate = C_NamePlate.GetNamePlateForUnit("target")
    return plate ~= nil and plate == C_NamePlate.GetNamePlateForUnit(mob)
end

-- lu (bool), état (nil ou 0..3). « lu » faux = état secret ou appel refusé.
local function State(who, mob)
    local ok, v = pcall(UnitThreatSituation, who, mob)
    if not ok or A.IsSecret(v) then return false, nil end
    if type(v) ~= "number" then v = nil end
    return true, v
end

-- État d'avance du jeu (0..3) : 0 = loin devant le deuxième, 1-2 = l'avance fond, 3 = pas premier. nil = inconnu.
-- Mesuré lisible même par la nameplate ; Blizzard s'en sert pour les nameplates des tanks.
local function Lead(who, mob)
    if not UnitThreatLeadSituation then return nil end
    local ok, v = pcall(UnitThreatLeadSituation, who, mob)
    if not ok or A.IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end

-- statut, pourcentage (chacun : lisible, secret ou nil). Mesuré : toujours secrets par « nameplateN »,
-- lisibles par « target » : `token` vaut « target » quand `mob` est ma cible. Rien par là : la nameplate.
local function Detailed(who, mob, token)
    local ok, _, status, scaled = pcall(UnitDetailedThreatSituation, who, token)
    if ok and type(scaled) ~= "nil" then return status, scaled end
    if token == mob then return nil, nil end
    ok, _, status, scaled = pcall(UnitDetailedThreatSituation, who, mob)
    if ok then return status, scaled end
    return nil, nil
end

local function Holds(who, mob)
    local known, state = State(who, mob)
    return known and state ~= nil and state >= 2
end

local function InCombat(unit)
    local ok, v = pcall(UnitAffectingCombat, unit)
    if not ok or A.IsSecret(v) then return false end
    return v and true or false
end

-- ---------------------------------------------------------------------------
-- Caches du groupe
-- ---------------------------------------------------------------------------
-- true / false, ou nil si le rôle est secret
local function ReadTankRole(unit)
    local unknown = false
    if UnitGroupRolesAssigned then
        local ok, role = pcall(UnitGroupRolesAssigned, unit)
        if not ok or A.IsSecret(role) then
            unknown = true
        elseif role == "TANK" then
            return true
        end
    end
    if inRaid and GetPartyAssignment then
        local ok, main = pcall(GetPartyAssignment, "MAINTANK", unit)
        if not ok or A.IsSecret(main) then
            unknown = true
        elseif main then
            return true
        end
    end
    if unknown then return nil end
    return false
end

local function AddMember(unit, pet)
    nOthers = nOthers + 1
    others[nOthers] = unit
    nOthers = nOthers + 1
    others[nOthers] = pet
    local tank = ReadTankRole(unit)
    if tank == nil then
        rolesSure = false
        tank = wasTank[unit]
    else
        wasTank[unit] = tank
    end
    if tank then
        nTanks = nTanks + 1
        tanks[nTanks] = unit
    end
end

local function Rebuild()
    stale = false
    nOthers, nTanks, rolesSure = 0, 0, true
    local raid = IsInRaid() and true or false
    local size = IsInGroup() and GetNumGroupMembers() or 0
    -- groupe différent : les jetons ne désignent plus les mêmes joueurs
    if raid ~= inRaid or size ~= groupSize then wipe(wasTank) end
    inRaid, groupSize = raid, size
    if size == 0 then return end
    if raid then
        for i = 1, min(size, 40) do
            local me = SameUnit(RAID[i], "player")
            if me == nil then
                rolesSure = false         -- peut-être moi : ne pas le compter comme « autre »
            elseif not me then
                AddMember(RAID[i], RAIDPET[i])
            end
        end
    else
        for i = 1, min(size - 1, 4) do AddMember(PARTY[i], PARTYPET[i]) end
    end
    nOthers = nOthers + 1
    others[nOthers] = "pet"
end

function Threat:Invalidate() stale = true end

-- ---------------------------------------------------------------------------
-- Questions sur le groupe
-- ---------------------------------------------------------------------------
local function TankHolds(mob)
    for i = 1, nTanks do
        if Holds(tanks[i], mob) then return true end
    end
    return false
end

local function OtherHolds(mob)
    for i = 1, nOthers do
        if Holds(others[i], mob) then return true end
    end
    return false
end

-- Plus grand % parmi les autres ; nil si personne, ou si un seul est secret (un classement partiel mentirait).
-- En raid : seulement sur ma cible.
local function Chaser(mob, token)
    if inRaid and token == mob then return nil end
    local best
    for i = 1, nOthers do
        local _, scaled = Detailed(others[i], mob, token)
        if A.IsSecret(scaled) then return nil end
        if type(scaled) == "number" then
            if not best or scaled > best then best = scaled end
        end
    end
    return best
end

-- Mode DPS : monstre engagé, tenu par un membre du groupe qui n'est pas tank. Au moindre doute : non.
local function IsLoose(mob)
    if nTanks == 0 or not rolesSure then return false end
    if inRaid and not IsTarget(mob) then return false end
    if not InCombat(mob) then return false end
    for i = 1, nTanks do
        local known, state = State(tanks[i], mob)
        if not known or (state and state >= 2) then return false end
    end
    return OtherHolds(mob)
end

-- ---------------------------------------------------------------------------
-- Interface
-- ---------------------------------------------------------------------------
-- Mode choisi à la main par le joueur : aucune détection.
function Threat:IsTank() return A:Role() == "tank" end

-- Nombre d'autres tanks reconnus, et si tous les rôles ont pu être lus (diagnostic)
function Threat:TankCount()
    if stale then Rebuild() end
    return nTanks, rolesSure
end

-- Les réglages demandent-ils de ne rien montrer sur cette unité ? (ignoré par le diagnostic)
function Threat:Hidden(unit)
    local s = A.db.settings
    if s.when == "group" and not IsInGroup() then return true end
    if s.targetOnly and not IsTarget(unit) then return true end
    return false
end

local function Reset(r)
    r.level, r.state = nil, nil
    r.hasValue, r.value, r.valueSecret, r.valueKind = false, nil, false, "mine"
    r.tank, r.test = false, false
    r.overlay, r.onTarget = false, false
end

function Threat:Read(unit, r)
    Reset(r)
    local tank = self:IsTank()
    r.tank = tank
    if A.IsSecret(unit) or type(unit) ~= "string" then return r end
    if self:Hidden(unit) then return r end
    if stale then Rebuild() end
    local s = A.db.settings
    local token = unit
    if IsTarget(unit) then token, r.onTarget = "target", true end

    local known, state = State("player", unit)
    local status, scaled = Detailed("player", unit, token)
    if not known and not A.IsSecret(status) and type(status) == "number" then
        known, state = true, status
    end

    -- Je ne suis pas sur la liste de ce monstre : jamais de pourcentage
    if known and state == nil then
        if tank then
            if nOthers > 0 and InCombat(unit) then
                if TankHolds(unit) then
                    r.level = "other"
                elseif not inRaid and OtherHolds(unit) then
                    r.level = "bad"               -- monstre échappé
                end
            end
        elseif s.loose and IsLoose(unit) then
            r.level = "loose"
        end
        return r
    end

    r.state = state                               -- nil si l'état est inconnu

    -- Mon pourcentage : lisible (mine) ou secret
    local mine
    if A.IsSecret(scaled) then
        r.hasValue, r.value, r.valueSecret = true, scaled, true
    elseif type(scaled) == "number" then
        mine = scaled
        r.hasValue, r.value = true, scaled
    end

    if not known then
        if r.hasValue then r.level = "warn" end   -- l'état est secret, le chiffre reste vrai
    elseif tank then
        if state >= 2 then
            local second = s.second and Chaser(unit, token) or nil
            if second then
                r.hasValue, r.value, r.valueSecret, r.valueKind = true, second, false, "second"
            end
            local close
            if second then
                close = second >= s.warnAt        -- chiffre exact : c'est le seuil du joueur qui décide
            elseif nOthers > 0 then               -- pas de chiffre : le signal du jeu (seul : personne à craindre)
                local lead = Lead("player", unit)
                close = lead ~= nil and lead >= 1
            end
            r.level = (state == 2 or close) and "warn" or "good"
        else
            r.level = TankHolds(unit) and "other" or "bad"
        end
    elseif state >= 2 then
        r.level = "bad"
    elseif state == 1 or (mine and mine >= s.warnAt) then
        r.level = "warn"
    else
        r.level = "good"
    end

    if not tank and s.loose and (r.level == nil or r.level == "good") and IsLoose(unit) then
        r.level = "loose"
    end
    -- Pourcentage secret et rien d'urgent : l'indicateur superpose une barre que le JEU remplit au seuil
    r.overlay = not tank and r.valueSecret and (r.level == "good" or r.level == "loose")
    return r
end

-- ---------------------------------------------------------------------------
-- Valeurs factices (mode test et aperçu) : aucune API de menace
-- ---------------------------------------------------------------------------
local FAKE_DPS = {
    { level = "good",  state = 0, value = 35 },
    { level = "warn",  state = 0, value = 85 },
    { level = "bad",   state = 3, value = 100 },
    { level = "warn",  state = 1 },
    { level = "loose", state = 0, value = 20 },
}
local FAKE_TANK = {
    { level = "good",  state = 3, value = 40, kind = "second" },
    { level = "warn",  state = 3, value = 90, kind = "second" },
    { level = "warn",  state = 2, value = 100 },
    { level = "bad",   state = 0, value = 60 },
    { level = "other", state = 0, value = 30 },
}

function Threat:Fake(i, r)
    Reset(r)
    local tank = self:IsTank()
    local list = tank and FAKE_TANK or FAKE_DPS
    local c = list[(i - 1) % #list + 1]
    r.tank, r.test = tank, true
    r.level, r.state = c.level, c.state
    if c.value then
        r.hasValue, r.value = true, c.value
        r.valueKind = c.kind or "mine"
    end
    -- « Poursuivant le plus proche » coupé : un tank lit son propre 100 %, l'avertissement reste (signal du jeu)
    if c.kind == "second" and not A.db.settings.second then
        r.value, r.valueKind = 100, "mine"
    end
    return r
end

-- ---------------------------------------------------------------------------
-- Événements
-- ---------------------------------------------------------------------------
local function OnEvent(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if rolesSure then return end              -- sinon : des rôles étaient secrets, on réessaie
        stale = true
    elseif event ~= "UNIT_PET" then               -- les jetons de familiers sont fixes
        stale = true
    end
    if A.ready and ns.Plates then ns.Plates:MarkAll() end
end

function Threat:Init()
    if self.frame then return end
    local f = CreateFrame("Frame")
    self.frame = f
    f:SetScript("OnEvent", OnEvent)
    -- un événement inconnu du client lève une erreur : chacun est essayé séparément
    pcall(f.RegisterEvent, f, "GROUP_ROSTER_UPDATE")
    pcall(f.RegisterEvent, f, "PLAYER_ENTERING_WORLD")
    pcall(f.RegisterEvent, f, "PLAYER_ROLES_ASSIGNED")
    pcall(f.RegisterEvent, f, "ROLE_CHANGED_INFORM")
    pcall(f.RegisterEvent, f, "UNIT_PET")
    pcall(f.RegisterEvent, f, "PLAYER_REGEN_ENABLED")
    stale = true
end
