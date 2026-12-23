-- « où afficher » : instance, boss, et leurs mélanges avec groupe / cible
local S = New(); local ns = S.Login({ settings = { when = "always", diag = true } })
local s = ns.A.db.settings
S.Combat(true)
S.AddMob("nameplate1", { combat = true, class = "elite", level = 60, threat = { player = { state = 3, scaled = 100 } } })
S.AddMob("nameplate2", { combat = true, class = "normal", level = -1, threat = { player = { state = 3, scaled = 100 } } })
local function seen(tok) ns.A:SettingsChanged(); S.Advance(0.3); return S.Level(tok) ~= nil end
for place, inside in pairs({ none = false, party = true, raid = true, scenario = true, pvp = false, arena = false }) do
    S.place = place
    s.where = "all"; eq(seen("nameplate1"), true, "partout/" .. place)
    s.where = "instance"; eq(seen("nameplate1"), inside, "instance/" .. place)
end
S.place = "party"; s.when = "group"; eq(seen("nameplate1"), false, "seul en instance, réglé sur groupe")
S.Group("party", 5, { party1 = "TANK" }); eq(seen("nameplate1"), true)
-- entrer et sortir sans toucher aux réglages
S.place = "none"; S.Fire("PLAYER_ENTERING_WORLD"); S.Advance(0.3); eq(S.Level("nameplate1"), nil, "sorti")
-- lieu secret ou fonction absente : on montre
local old = IsInInstance
IsInInstance = function() return S.Secret(false), S.Secret("none") end; eq(seen("nameplate1"), true, "lieu secret")
IsInInstance = nil; eq(seen("nameplate1"), true, "lieu inconnu")
IsInInstance = old; s.where = "all"

s.bossOnly = true
eq(seen("nameplate1"), false, "élite"); eq(seen("nameplate2"), false, "normal niveau ??")
local m = S.mobs.nameplate1
m.level = -1; eq(seen("nameplate1"), true, "élite ??"); eq(ns.Threat:BossKind("nameplate1"), "skull"); m.level = 60
m.class = "worldboss"; eq(seen("nameplate1"), true, "worldboss"); eq(ns.Threat:BossKind("nameplate1"), "world"); m.class = "elite"
m.bossMob = true; eq(seen("nameplate1"), true); eq(ns.Threat:BossKind("nameplate1"), "mob"); m.bossMob = nil
S.boss = { [2] = "nameplate1" }; eq(seen("nameplate1"), true); eq(ns.Threat:BossKind("nameplate1"), "frame"); eq(seen("nameplate2"), false)
S.boss = nil; m.hideClass = true; eq(seen("nameplate1"), false, "tout secret")
s.targetOnly = true; m.hideClass = nil; m.bossMob = true
eq(seen("nameplate1"), false, "boss mais pas ma cible"); S.Target("nameplate1"); eq(seen("nameplate1"), true)
-- le cadre de boss arrive après la nameplate, en combat, sans autre évènement
s.targetOnly = false; m.bossMob = nil; eq(seen("nameplate1"), false)
S.boss = { "nameplate1" }; S.Advance(0.8); eq(S.Level("nameplate1"), "bad", "cadre de boss tardif")
-- relevé
S.Fire("ENCOUNTER_START", 1, "x", 1, 5); S.Advance(2)
local b = NotMyAggroDB.diag.boss
eq(b.start, 1); eq(b.seen, 1); eq(b.frame, 1); eq(b.framePlate, 1); eq(b.plate, 1); eq(b.mob, nil); eq(b.class_elite, 1)
