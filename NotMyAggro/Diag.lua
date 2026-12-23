-- Not My Aggro : relevé de ce que l'API de menace renvoie vraiment en combat (lisible, secret, vide, erreur).
-- Des compteurs, jamais de liste ; jamais une valeur secrète dans la sauvegarde.
local ADDON, ns = ...
local A, L = ns.A, ns.L

local Diag = {}
ns.Diag = Diag

local pcall, type = pcall, type

local PERIOD = 2                  -- secondes entre deux échantillons
local MAX_PLATES = 2              -- nameplates relevées par échantillon
local MAX_LINES = 8               -- contextes affichés par le résumé
local UNITS = { "player", "pet", "party1", "raid1" }

local ticker
local barTested, textTested = false, false

-- ---------------------------------------------------------------------------
-- Outils
-- ---------------------------------------------------------------------------
-- Valeur lisible de fn(...), ou nil si absente, refusée ou secrète ; 2e retour vrai si secrète
local function Readable(fn, a, b)
    if not fn then return nil, false end
    local ok, v = pcall(fn, a, b)
    if not ok then return nil, false end
    if A.IsSecret(v) then return nil, true end
    return v, false
end

-- Message d'erreur enregistrable (il peut être secret lui aussi)
local function ErrorText(err)
    if A.IsSecret(err) then return "message secret" end
    return tostring(err):sub(1, 160)
end

local function FillMeta(d)
    local version, build, _, toc = GetBuildInfo()
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    d.meta = {
        addon = A.VERSION,
        client = version,
        build = build,
        toc = toc,
        date = date("%Y-%m-%d %H:%M"),
        plater = isLoaded and isLoaded("Plater") and true or false,
    }
end

-- ---------------------------------------------------------------------------
-- Contexte : taille du groupe / lieu / type de monstre / source du jeton
-- ---------------------------------------------------------------------------
local function MobKind(unit)
    if Readable(UnitIsBossMob, unit) then return "boss" end
    if Readable(UnitLevel, unit) == -1 then return "boss" end
    local class = Readable(UnitClassification, unit)
    if class == "worldboss" then return "boss" end
    if class == "elite" or class == "rareelite" then return "elite" end
    if type(class) == "string" then return "normal" end
    return "unknown"
end

local function ContextKey(unit, source)
    local group = IsInRaid() and "raid" or IsInGroup() and "party" or "solo"
    local ok, _, place = pcall(IsInInstance)
    if not ok or A.IsSecret(place) or type(place) ~= "string" then place = "unknown" end
    return group .. "/" .. place .. "/" .. MobKind(unit) .. "/" .. source
end

-- ---------------------------------------------------------------------------
-- Essai d'affichage d'une valeur secrète, sur nos widgets cachés (jamais relus ensuite)
-- ---------------------------------------------------------------------------
local function TestWidgets(v)
    if barTested and textTested then return end
    local w = A.db.diag.widgets
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:Hide()
    if not barTested then
        barTested = true
        local bar = CreateFrame("StatusBar", nil, holder)
        bar:SetMinMaxValues(0, 100)
        local ok, err = pcall(bar.SetValue, bar, v)
        w.bar = ok and "ok" or ErrorText(err)
    end
    if not textTested then
        textTested = true
        local text = holder:CreateFontString(nil, "OVERLAY")
        text:SetFont("Fonts\\ARIALN.TTF", 12, "OUTLINE")
        local ok, err = pcall(text.SetFormattedText, text, "%.0f%%", v)
        w.text = ok and "ok" or ErrorText(err)
    end
end

-- ---------------------------------------------------------------------------
-- Comptage
-- ---------------------------------------------------------------------------
-- Compteur utilisable ? (sauvegarde abîmée : on repart de zéro)
local function Sound(e)
    return type(e) == "table" and type(e.readable) == "number" and type(e.secret) == "number"
        and type(e.none) == "number" and type(e.error) == "number"
end

local function Count(ctx, key, ok, v)
    local e = ctx[key]
    if not Sound(e) then
        e = { readable = 0, secret = 0, none = 0, error = 0 }
        ctx[key] = e
    end
    if not ok then
        e.error = e.error + 1
        e.last = "error: " .. ErrorText(v)
    elseif A.IsSecret(v) then
        e.secret = e.secret + 1
        e.last = "secret"
    elseif v == nil then
        e.none = e.none + 1
        e.last = "none"
    else
        e.readable = e.readable + 1
        e.last = "readable"
        local t = type(v)
        if t == "number" or t == "boolean" or t == "string" then e.sample = v end
    end
end

-- Fonction à une seule valeur. Absente du client : comptée comme erreur, avec sa raison.
local function CountOne(ctx, name, fn, who, mob)
    if not fn then
        Count(ctx, name .. ":" .. who, false, "fonction absente")
        return
    end
    local ok, v = pcall(fn, who, mob)
    Count(ctx, name .. ":" .. who, ok, v)
end

local function SampleUnit(ctx, who, mob)
    CountOne(ctx, "Situation", UnitThreatSituation, who, mob)
    CountOne(ctx, "Lead", UnitThreatLeadSituation, who, mob)
    CountOne(ctx, "PctOfLead", UnitThreatPercentageOfLead, who, mob)
    CountOne(ctx, "Secrets.State", C_Secrets and C_Secrets.ShouldUnitThreatStateBeSecret, who, mob)
    CountOne(ctx, "Secrets.Values", C_Secrets and C_Secrets.ShouldUnitThreatValuesBeSecret, who, mob)

    if not UnitDetailedThreatSituation then
        Count(ctx, "Detailed:" .. who, false, "fonction absente")
        return
    end
    local ok, tanking, status, scaled, raw, threat = pcall(UnitDetailedThreatSituation, who, mob)
    if not ok then
        Count(ctx, "Detailed:" .. who, false, tanking)      -- 2e retour de pcall = message
        return
    end
    Count(ctx, "Detailed.isTanking:" .. who, true, tanking)
    Count(ctx, "Detailed.status:" .. who, true, status)
    Count(ctx, "Detailed.scaled:" .. who, true, scaled)
    Count(ctx, "Detailed.raw:" .. who, true, raw)
    Count(ctx, "Detailed.threat:" .. who, true, threat)
    if A.IsSecret(scaled) then TestWidgets(scaled) end
end

-- Que vaut l'état d'avance (0..3) en pourcentage ? Seulement quand je suis premier et que tout est lisible.
local function SampleLead(mob)
    local state = Readable(UnitThreatSituation, "player", mob)
    if type(state) ~= "number" or state < 2 then return end
    local lead = Readable(UnitThreatLeadSituation, "player", mob)
    local pct = Readable(UnitThreatPercentageOfLead, "player", mob)
    if type(lead) ~= "number" or type(pct) ~= "number" or pct <= 0 or pct > 1000 then return end
    -- sans deuxième sur la liste, le jeu rend une valeur par défaut qui fausserait la bande
    local second = false
    for i = 1, 4 do
        if type(Readable(UnitThreatSituation, "party" .. i, mob)) == "number" then second = true end
    end
    if not second then return end
    local all = A.db.diag.lead
    local key = "lead" .. lead
    local e = all[key]
    if type(e) ~= "table" or type(e.n) ~= "number" or type(e.min) ~= "number" or type(e.max) ~= "number" then
        e = { n = 0, min = pct, max = pct }
        all[key] = e
    end
    e.n, e.min, e.max = e.n + 1, math.min(e.min, pct), math.max(e.max, pct)
end

-- Rôles du groupe au début d'un combat : des nombres, jamais un nom de joueur
local function SampleRoles()
    if not IsInGroup() then return end
    local raid = IsInRaid()
    local all = A.db.diag.roles
    local key = raid and "raid" or "party"
    local e = all[key]
    if type(e) ~= "table" or type(e.fights) ~= "number" then
        e = { fights = 0 }
        all[key] = e
    end
    e.fights = e.fights + 1
    local last = {}
    local size = GetNumGroupMembers()
    for i = 1, raid and size or size - 1 do
        local role, secret = Readable(UnitGroupRolesAssigned, (raid and "raid" or "party") .. i)
        if secret then role = "SECRET" elseif type(role) ~= "string" then role = "?" end
        last[role] = (last[role] or 0) + 1
    end
    e.last = last                                     -- sans moi en groupe de 5, avec moi en raid
    e.mine = Readable(UnitGroupRolesAssigned, "player")
    local tanks, sure = ns.Threat:TankCount()
    local field = not sure and "unsure" or tanks > 0 and "withTank" or "withoutTank"
    e[field] = (type(e[field]) == "number" and e[field] or 0) + 1
end

local function SampleMob(mob, source)
    local key = ContextKey(mob, source)
    local all = A.db.diag.ctx
    local ctx = all[key]
    if type(ctx) ~= "table" then
        ctx = {}
        all[key] = ctx
    end
    for i = 1, #UNITS do
        local who = UNITS[i]
        if who == "player" or Readable(UnitExists, who) then SampleUnit(ctx, who, mob) end
    end
end

-- Attaquable, ou réponse secrète (dans le doute on mesure)
local function Attackable(unit)
    local can, secret = Readable(UnitCanAttack, "player", unit)
    return secret or (can and true or false)
end

local plateCount = 0
local function SamplePlate(unit)
    -- un monstre qui ne se bat pas n'apprend rien : on garde la place pour un autre
    local fighting, secret = Readable(UnitAffectingCombat, unit)
    if not (fighting or secret) or not Attackable(unit) then return false end
    SampleMob(unit, "plate")
    plateCount = plateCount + 1
    return plateCount >= MAX_PLATES
end

local function Tick()
    if not A.ready or not A.db.settings.diag then return end
    if Readable(UnitExists, "target") and Attackable("target") then
        SampleMob("target", "target")
        SampleLead("target")
    end
    plateCount = 0
    ns.Plates:ForEach(SamplePlate)
end

local function Start()
    if not A.db.settings.diag then return end
    SampleRoles()
    if not ticker then ticker = C_Timer.NewTicker(PERIOD, Tick) end
end

local function Stop()
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- ---------------------------------------------------------------------------
-- Interface
-- ---------------------------------------------------------------------------
local PARTS = { "ctx", "widgets", "colors", "roles", "lead", "loose", "boss" }

local function Add(t, key, n) t[key] = (type(t[key]) == "number" and t[key] or 0) + n end

-- Une couleur vient d'apparaître sur une nameplate (appelé par Plates, jamais en mode test).
-- Clé : mode/source/niveau ; puis d'où venait le pourcentage. « overlay » : barre d'alerte au seuil en place
-- (le jeu ne dit pas si elle s'est remplie). Renvoie la clé, à redonner à Spent quand la couleur disparaît.
function Diag:Color(r)
    if not A.ready or not A.db.settings.diag then return nil end
    local all = A.db.diag.colors
    local key = (r.tank and "tank/" or "dps/") .. (r.onTarget and "target/" or "plate/") .. r.level
    local e = all[key]
    if type(e) ~= "table" then
        e = {}
        all[key] = e
    end
    local field = r.overlay and "overlay" or not r.hasValue and "none" or r.valueSecret and "secret"
        or r.valueKind == "second" and "second" or "readable"
    Add(e, field, 1)
    return key
end

-- Durée d'affichage d'une couleur : beaucoup d'apparitions et peu de secondes = clignotement
function Diag:Spent(key, seconds)
    local e = A.ready and A.db.settings.diag and A.db.diag.colors[key]
    if type(e) == "table" then Add(e, "sec", math.floor(seconds * 10 + 0.5) / 10) end
end

-- Un « pas sur le tank » trop court pour être affiché
function Diag:Brief()
    if A.ready and A.db.settings.diag then Add(A.db.diag.loose, "brief", 1) end
end

-- Début d'une rencontre de boss : par quels moyens le jeu le fait-il reconnaître ?
local function SampleBoss()
    if not A.db.settings.diag then return end
    local b = A.db.diag.boss
    Add(b, "seen", 1)
    if Readable(UnitExists, "boss1") then
        Add(b, "frame", 1)
        if Readable(C_NamePlate and C_NamePlate.GetNamePlateForUnit, "boss1") then Add(b, "framePlate", 1) end
        if Readable(UnitIsBossMob, "boss1") then Add(b, "mob", 1) end
        if Readable(UnitLevel, "boss1") == -1 then Add(b, "skull", 1) end
        local class = Readable(UnitClassification, "boss1")
        if type(class) == "string" then Add(b, "class_" .. class, 1) end
    end
    local plates = 0
    ns.Plates:ForEach(function(unit)
        if ns.Threat:BossKind(unit) then plates = plates + 1 end
    end)
    if plates > 0 then Add(b, "plate", 1) end
end

function Diag:Init()
    if self.frame then return end
    if type(A.db.diag) ~= "table" then A.db.diag = {} end
    local d = A.db.diag
    -- autre version : les anciens compteurs ne se mélangent pas aux nouveaux
    local fresh = type(d.meta) ~= "table" or d.meta.addon ~= A.VERSION
    for _, part in ipairs(PARTS) do
        if fresh or type(d[part]) ~= "table" then d[part] = {} end
    end
    FillMeta(d)

    local f = CreateFrame("Frame")
    self.frame = f
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            Start()
        elseif event == "PLAYER_REGEN_ENABLED" then
            Stop()
        elseif A.db.settings.diag then
            Add(d.boss, "start", 1)
            C_Timer.After(1.5, SampleBoss)            -- les cadres de boss arrivent un peu après
        end
    end)
    pcall(f.RegisterEvent, f, "ENCOUNTER_START")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    if InCombatLockdown() then Start() end        -- /reload en plein combat
end

function Diag:Toggle()
    local s = A.db.settings
    s.diag = not s.diag
    if not s.diag then Stop() elseif InCombatLockdown() then Start() end
    A:SettingsChanged()
    A.Print(s.diag and L["Relevé de menace activé : il se remplit tout seul en combat."]
        or L["Relevé de menace désactivé."])
end

function Diag:Clear()
    local d = A.db.diag
    for _, part in ipairs(PARTS) do d[part] = {} end
    barTested, textTested = false, false
    FillMeta(d)
    A.Print(L["Relevé de menace effacé."])
end

local function Numbers(e)
    if not Sound(e) then return 0, 0, 0, 0 end
    return e.readable, e.secret, e.none, e.error
end

function Diag:Report()
    local d = A.db.diag
    local m = d.meta
    A.Print(L["Relevé de menace"] .. " " .. tostring(m.addon) .. ", client " .. tostring(m.client)
        .. "." .. tostring(m.build) .. ", Plater : " .. (m.plater and L["oui"] or L["non"]))

    local keys = {}
    for key, ctx in pairs(d.ctx) do
        if type(key) == "string" and type(ctx) == "table" then keys[#keys + 1] = key end
    end
    if #keys == 0 then
        A.Print(L["Rien de mesuré pour l'instant : fais un combat, puis recommence."])
        return
    end
    table.sort(keys)
    for i = 1, min(#keys, MAX_LINES) do
        local ctx = d.ctx[keys[i]]
        print("  |cffffd25a" .. keys[i] .. "|r")
        print("    " .. L["état : lisible %d, secret %d, vide %d, erreur %d"]
            :format(Numbers(ctx["Situation:player"])))
        local pct = ctx["Detailed.scaled:player"]
        local r, s, n, e = Numbers(pct)
        -- un appel refusé en bloc est compté sous « Detailed:player »
        local failed = ctx["Detailed:player"]
        if Sound(failed) then e = e + failed.error end
        print("    " .. L["pourcentage : lisible %d, secret %d, vide %d, erreur %d"]:format(r, s, n, e))
    end
    if #keys > MAX_LINES then
        print("  " .. L["... et %d autres situations"]:format(#keys - MAX_LINES))
    end
    print("  " .. L["Affichage d'une valeur secrète : barre %s, texte %s"]
        :format(d.widgets.bar or L["pas encore essayé"], d.widgets.text or L["pas encore essayé"]))
    local colors = {}
    for key, e in pairs(d.colors) do
        if type(key) == "string" and type(e) == "table" then
            local n = 0
            for k, v in pairs(e) do if k ~= "sec" and type(v) == "number" then n = n + v end end
            colors[#colors + 1] = key .. " " .. n
        end
    end
    table.sort(colors)
    if #colors > 0 then print("  " .. L["Couleurs apparues : %s"]:format(table.concat(colors, ", "))) end
    local count, sure = ns.Threat:TankCount()
    print("  " .. L["Autres tanks reconnus dans le groupe : %d"]:format(count)
        .. (sure and "" or " " .. L["(rôles en partie illisibles)"]))
    print("  " .. L["Le détail est écrit dans NotMyAggroDB après un /reload."])
end
