-- Not My Aggro : suivi des nameplates (qui porte quel indicateur, et quand le redessiner).
-- On ne touche que NOS cadres : rien n'est écrit, caché ni déplacé sur ceux de Blizzard ou de Plater.
local _, ns = ...
local A, L = ns.A, ns.L

local P = {}
ns.Plates = P

local STEP = 0.1         -- au plus un redessin toutes les 0,1 s
local SWEEP = 0.5        -- en combat : tout revoir (filet de sécurité)
local TEST_STEP = 1.5    -- mode test : durée d'un cas
local LIFT = 20          -- niveaux au-dessus de la barre de vie (passe devant la barre d'incantation)

local visible = {}                               -- jeton -> nameplate (toutes sauf interdites)
local active = {}                                -- jeton -> entrée (ennemis suivis)
local pool = setmetatable({}, { __mode = "k" })  -- nameplate -> entrée recyclée { w, unit, plate, anchor, style }
local dirty = {}                                 -- jetons à redessiner
local allDirty = false
local reading = {}                               -- l'unique lecture, partagée
local styleGen = 1                               -- augmente à chaque changement de réglage
local inCombat, inited, latePending = false, false, false
local test, testIndex, testTime = false, 1, 0
local acc, sweepTime = 0, 0

local driver = CreateFrame("Frame")              -- caché = OnUpdate arrêté (les événements arrivent quand même)
driver:Hide()

local function Enabled() return A.db.settings.enabled end

local function Mark(unit)
    dirty[unit] = true
    if Enabled() then driver:Show() end
end

function P:MarkAll()
    if not inited or not Enabled() then return end
    allDirty = true
    driver:Show()
end

-- ---------------------------------------------------------------- ancrage

-- Barre de vie affichée : celle de Plater si Plater gère cette nameplate, sinon celle de Blizzard.
-- 2e retour : le parent à donner à NOTRE widget. Plater attache ses cadres à UIParent : en devenir l'enfant
-- nous fait suivre sa transparence, son échelle et son ordre d'affichage. Jamais le UnitFrame de Blizzard.
-- Jamais gardée d'une unité à l'autre : Blizzard reprend ses UnitFrame dans une réserve commune.
local function AnchorOf(plate)
    local pf = plate.unitFrame
    if pf and pf.PlaterOnScreen and pf.healthBar then return pf.healthBar, pf end
    local uf = plate.UnitFrame
    if uf and not uf:IsForbidden() then
        local box = uf.HealthBarsContainer
        local bar = box and box.healthBar or uf.healthBar
        if bar and not bar:IsForbidden() then return bar, plate end
    end
    return plate, plate
end

-- Même strate que la barre de vie, un peu au-dessus. Plater change celles de la cible en cours de route.
local function Layer(e)
    local strata, level = e.anchor:GetFrameStrata(), e.anchor:GetFrameLevel()
    if A.IsSecret(strata) or A.IsSecret(level) then return end  -- repli : strate et niveau hérités de la nameplate
    local w = e.w
    if w:GetFrameStrata() ~= strata then w:SetFrameStrata(strata) end
    level = math.min(level + LIFT, 9990)
    if w:GetFrameLevel() ~= level then w:SetFrameLevel(level) end
end

local function Anchor(e, force)
    local anchor, parent = AnchorOf(e.plate)
    if force or anchor ~= e.anchor then
        e.anchor = anchor
        if e.w:GetParent() ~= parent then e.w:SetParent(parent) end
        e.w:Attach(anchor)
    end
    Layer(e)
end

local function AnchorAll(force)
    for unit, e in pairs(active) do
        -- la nameplate porte-t-elle toujours ce jeton ?
        if C_NamePlate.GetNamePlateForUnit(unit) == e.plate then Anchor(e, force) end
    end
end

-- Une image plus tard : Plater et Blizzard ont alors fini de préparer la nameplate
local function LateAnchor()
    latePending = false
    AnchorAll(false)
end

local function AnchorLater()
    if latePending then return end
    latePending = true
    C_Timer.After(0, LateAnchor)
end

-- ---------------------------------------------------------------- suivi

-- Ennemi attaquable et pas un joueur. Réponse secrète : on garde (sans menace lisible, rien ne s'affichera).
local function IsEnemy(unit)
    local attack = UnitCanAttack("player", unit)
    if not A.IsSecret(attack) and not attack then return false end
    local player = UnitIsPlayer(unit)
    if not A.IsSecret(player) and player then return false end
    return true
end

local function Detach(unit)
    local e = active[unit]
    if not e then return end
    e.w:Clear()
    e.w:ClearAllPoints()
    if e.w:GetParent() ~= e.plate then e.w:SetParent(e.plate) end
    e.unit, e.plate, e.anchor = nil, nil, nil
    e.level, e.onTarget = nil, nil
    active[unit] = nil
    dirty[unit] = nil
end

local function AttachTo(unit, plate)
    local e = pool[plate]
    if not e then
        e = { w = ns.Indicator:New(plate) }
        pool[plate] = e
    elseif e.unit then
        Detach(e.unit)                           -- REMOVED jamais reçu pour l'ancien monstre
    end
    e.w:Clear()
    e.unit, e.plate = unit, plate
    active[unit] = e
    Anchor(e, true)
    if e.style ~= styleGen then
        e.style = styleGen
        e.w:Style()
    end
    Mark(unit)
    AnchorLater()
end

-- Suit ou lâche l'unité selon qu'elle est ennemie (charme, changement de faction...)
local function Evaluate(unit)
    if IsEnemy(unit) then
        if active[unit] then Mark(unit) else AttachTo(unit, visible[unit]) end
    else
        Detach(unit)
    end
end

local function Remove(unit)
    Detach(unit)
    visible[unit] = nil
end

local function Add(unit)
    Remove(unit)                                 -- jeton encore lié à une autre nameplate
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or plate:IsForbidden() then return end
    visible[unit] = plate
    Evaluate(unit)
end

-- L'unité a changé d'état : vérifier d'abord que le jeton n'a pas changé de nameplate
local function Recheck(unit)
    if C_NamePlate.GetNamePlateForUnit(unit) == visible[unit] then Evaluate(unit) else Add(unit) end
end

local function IsPlateToken(unit)
    return type(unit) == "string" and not A.IsSecret(unit) and unit:find("^nameplate%d") ~= nil
end

-- Jeton d'une nameplate déjà là : le nom du champ dépend de qui l'a posé (Plater, Blizzard)
local function TokenOf(plate)
    if IsPlateToken(plate.namePlateUnitToken) then return plate.namePlateUnitToken end
    if IsPlateToken(plate.unitToken) then return plate.unitToken end
    local uf = plate.UnitFrame
    if uf and not uf:IsForbidden() and IsPlateToken(uf.unit) then return uf.unit end
end

local function Scan()
    for unit, plate in pairs(visible) do
        if C_NamePlate.GetNamePlateForUnit(unit) ~= plate then Remove(unit) end
    end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        if not plate:IsForbidden() then
            local unit = TokenOf(plate)
            if unit then
                if visible[unit] == plate then Evaluate(unit) else Add(unit) end
            end
        end
    end
end

-- fn(unit, entry) ; arrêt si fn renvoie true
function P:ForEach(fn)
    for unit, e in pairs(active) do
        if fn(unit, e) then return end
    end
end

-- ---------------------------------------------------------------- dessin

local function ClearAll()
    for _, e in pairs(active) do e.w:Clear() end
end

local function Redraw(unit, e)
    if test then
        ns.Threat:Fake(testIndex, reading)
    else
        ns.Threat:Read(unit, reading)
        -- la couleur vient de changer : le relevé la compte (niveau et cible ne sont jamais secrets)
        if reading.level ~= e.level or reading.onTarget ~= e.onTarget then
            e.level, e.onTarget = reading.level, reading.onTarget
            if reading.level then ns.Diag:Color(reading) end
        end
    end
    e.w:Update(reading)
end

local function Flush()
    if allDirty then
        allDirty = false
        wipe(dirty)
        for unit, e in pairs(active) do Redraw(unit, e) end
        return
    end
    for unit in pairs(dirty) do
        dirty[unit] = nil
        local e = active[unit]
        if e then Redraw(unit, e) end
    end
end

driver:SetScript("OnUpdate", function(self, elapsed)
    acc = acc + elapsed
    if acc < STEP then return end
    local dt = acc
    acc = 0
    if not Enabled() then self:Hide() return end
    if test then
        testTime = testTime + dt
        if testTime >= TEST_STEP then
            testTime = 0
            testIndex = testIndex + 1
            allDirty = true
        end
    end
    if inCombat then
        sweepTime = sweepTime + dt
        if sweepTime >= SWEEP then
            sweepTime = 0
            AnchorAll(false)
            allDirty = true
        end
    end
    Flush()
    if not inCombat and not test then self:Hide() end
end)

function P:RestyleAll()
    if not inited then return end
    ns.Threat:Invalidate()
    styleGen = styleGen + 1
    if not Enabled() then
        if test then self:SetTest(false) end
        allDirty = false
        wipe(dirty)
        ClearAll()
        driver:Hide()
        return
    end
    AnchorAll(true)
    for _, e in pairs(active) do
        e.style = styleGen
        e.w:Style()
    end
    self:MarkAll()
end

-- ---------------------------------------------------------------- mode test

function P:IsTest() return test end

-- Renvoie l'état réel (le test peut être refusé)
function P:SetTest(on)
    on = on and true or false
    if on and not test then
        if not inited then return false end
        if not Enabled() then
            A.Print(L["Active d'abord l'addon pour lancer le mode test."])
            on = false
        elseif inCombat or InCombatLockdown() then
            A.Print(L["Pas de mode test en combat."])
            on = false
        elseif next(active) == nil then
            A.Print(L["Mode test : aucune nameplate ennemie visible. Approche-toi d'un monstre ou affiche les nameplates ennemies."])
        end
    end
    if on ~= test then
        test = on
        testIndex, testTime = 1, 0
        if not on then ClearAll() end            -- aucune valeur factice ne doit rester à l'écran
        self:MarkAll()
    end
    if ns.Options then ns.Options:Refresh() end
    return test
end

-- ---------------------------------------------------------------- événements

local function AfterCombat() P:MarkAll() end

local ON = {}

function ON.NAME_PLATE_UNIT_ADDED(unit) Add(unit) end
function ON.NAME_PLATE_UNIT_REMOVED(unit) Remove(unit) end

-- liste de menace d'un monstre ; le jeton peut être « target » ou « boss1 » : on revoit alors tout
function ON.UNIT_THREAT_LIST_UPDATE(unit)
    if unit and active[unit] then Mark(unit)
    elseif not unit or not visible[unit] then P:MarkAll() end
end

-- ici l'unité est un membre du groupe, pas le monstre
function ON.UNIT_THREAT_SITUATION_UPDATE() P:MarkAll() end

function ON.UNIT_FLAGS(unit)
    if unit and visible[unit] then Recheck(unit) end
end

function ON.UNIT_FACTION(unit)
    if unit == "player" then Scan()              -- mon camp change : tout le monde est à revoir
    elseif unit and visible[unit] then Recheck(unit) end
end

function ON.PLAYER_TARGET_CHANGED()
    P:MarkAll()
    AnchorLater()                                -- Plater change la strate de la cible
end

function ON.PLAYER_REGEN_DISABLED()
    inCombat = true
    sweepTime = 0
    if test then
        P:SetTest(false)
        A.Print(L["Mode test coupé : combat."])
    end
    P:MarkAll()
end

function ON.PLAYER_REGEN_ENABLED()
    inCombat = false
    P:MarkAll()
    C_Timer.After(0.5, AfterCombat)              -- les listes de menace se vident parfois un peu après
end

function ON.PLAYER_ENTERING_WORLD()
    inCombat = InCombatLockdown() and true or false
    Scan()
    P:MarkAll()
end

function P:Init()
    if inited then return end
    inited = true
    inCombat = InCombatLockdown() and true or false
    driver:SetScript("OnEvent", function(_, event, unit)
        -- un jeton secret ne peut pas servir de clé : on revoit tout
        if A.IsSecret(unit) then P:MarkAll() return end
        ON[event](unit)
    end)
    for event in pairs(ON) do driver:RegisterEvent(event) end
    Scan()
    P:MarkAll()
end
