-- raid de 40 : rôles absents, plusieurs tanks, familiers, groupe qui change en combat, coût
local function game(role, roles, opt, boss)
    local S = New(opt)
    S.Login({ settings = { mode = "both", diag = true, bossOnly = boss } }, { role = role })
    S.pets = { raidpet5 = true, raidpet6 = true }
    S.Group("raid", 40, roles or {}, 7)
    S.Combat(true)
    return S
end
local function mob(threat, more)
    local m = { combat = true, class = "elite", level = 62, threat = threat }
    for k, v in pairs(more or {}) do m[k] = v end
    return m
end
-- aucun rôle : pas de « pas sur le tank », mais mes propres couleurs restent
do
    local S = game("dps")
    S.AddMob("nameplate1", mob({ player = { state = 0, scaled = 10 }, raid2 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate2", mob({ player = { state = 3, scaled = 100 } }))
    S.Target("nameplate1"); S.Advance(2)
    eq(S.Level("nameplate1"), "good", "sans rôle"); eq(S.Level("nameplate2"), "bad", "sans rôle")
    -- le chef donne le rôle en plein combat ; un autre DPS tient le monstre
    S.mobs.nameplate1.threat = { player = { state = 0, scaled = 10 }, raid3 = { state = 3, scaled = 100 }, raid2 = { state = 0, scaled = 90 } }
    S.mainTank = "raid2"; S.Fire("GROUP_ROSTER_UPDATE"); S.Advance(2)
    eq(S.Level("nameplate1"), "loose", "tank principal reconnu")
    -- un second tank tient : bon
    S.roles.raid3 = "TANK"; S.Fire("PLAYER_ROLES_ASSIGNED"); S.Advance(1)
    eq(S.Level("nameplate1"), "good", "deux tanks")
    -- le raid se réduit puis redevient un groupe, en plein combat
    S.Group("raid", 11, S.roles, 7); S.Advance(1); eq(S.Level("nameplate1"), "good", "raid de 11")
    S.Group("party", 5, { party1 = "TANK" }); S.Advance(1); eq(S.Level("nameplate1"), "good", "devenu groupe")
    S.Group(nil); S.Advance(1); eq(S.Level("nameplate1"), nil, "seul, réglage groupe")
    eq(S.HasSecret(NotMyAggroDB), false)
end
-- identités et rôles secrets : silence plutôt qu'une fausse alerte
for _, field in ipairs({ "hideRoles", "hideIdentity" }) do
    local S = New(); S.Login({ settings = { mode = "both" } }); S[field] = true
    S.Group("raid", 40, { raid2 = "TANK" }, 7); S.Combat(true)
    S.AddMob("nameplate1", mob({ player = { state = 0, scaled = 10 }, raid3 = { state = 3, scaled = 100 } }))
    S.Target("nameplate1"); S.Advance(2)
    eq(S.Level("nameplate1"), field == "hideRoles" and "good" or "loose", field)
    S[field] = nil; S.Combat(false); S.Advance(1); S.Combat(true); S.Advance(1.5)
    eq(S.Level("nameplate1"), "loose", field .. " redevenu lisible")
end
-- familier qui arrive en combat et prend le monstre
do
    local S = game("dps", { raid2 = "TANK" })
    S.AddMob("nameplate1", mob({ player = { state = 0, scaled = 10 }, raidpet9 = { state = 3, scaled = 100 } }))
    S.Target("nameplate1"); S.Advance(1.5); eq(S.Level("nameplate1"), "good", "familier inconnu")
    S.pets.raidpet9 = true; S.Fire("UNIT_PET", "raid9"); S.Advance(1.5); eq(S.Level("nameplate1"), "loose", "familier connu")
end
-- familier arrivé sans évènement : le combat suivant le voit
do
    local S = game("dps", { raid2 = "TANK" }); S.pets.raidpet9 = true
    S.AddMob("nameplate1", mob({ player = { state = 0, scaled = 10 }, raidpet9 = { state = 3, scaled = 100 } })); S.Target("nameplate1")
    S.Combat(false); S.Combat(true); S.Advance(1.5); eq(S.Level("nameplate1"), "loose", "familier sans UNIT_PET")
end
-- rôles lus hors combat, illisibles ensuite : on garde ce qu'on sait, sauf si le groupe change
do
    local S = New(); S.Login({ settings = { mode = "both" } }); S.Group("party", 5, { party1 = "TANK" }); S.Advance(0.3)
    S.AddMob("nameplate1", mob({ player = { state = 0, scaled = 10 }, party2 = { state = 3, scaled = 100 } })); S.Advance(0.3)
    S.hideRoles = true; S.Combat(true); S.Advance(1.5); eq(S.Level("nameplate1"), "loose", "rôles déjà lus")
    S.Fire("UNIT_PET", "party2"); S.Advance(1); eq(S.Level("nameplate1"), "loose", "familier, rôles déjà lus")
    S.Fire("GROUP_ROSTER_UPDATE"); S.Fire("UNIT_PET", "party2"); S.Advance(1); eq(S.Level("nameplate1"), "good", "groupe changé : doute")
    S.Fire("UNIT_PET", "party2"); S.Advance(1); eq(S.Level("nameplate1"), "good", "le doute reste")
end
-- tank
do
    local S = game("tank", { raid2 = "TANK", raid3 = "TANK" })
    S.AddMob("nameplate1", mob({ player = { state = 3, scaled = 100, lead = 0 }, raid9 = { state = 0, scaled = 85 }, raidpet5 = { state = 0, scaled = 20 } }))
    S.AddMob("nameplate2", mob({ raid3 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate3", mob({ player = { state = 0, scaled = 50 }, raid9 = { state = 3, scaled = 100 } }))
    S.Target("nameplate1"); S.Advance(1)
    eq(S.Level("nameplate1"), "warn", "poursuivant à 85 %"); eq(S.Widget("nameplate1").text:GetText(), "2e 85%")
    eq(S.Level("nameplate2"), "other"); eq(S.Level("nameplate3"), "bad")
end
-- le poursuivant n'est cherché qu'une fois par période, et jamais gardé pour un autre monstre
do
    local S = game("tank", { raid2 = "TANK" })
    S.AddMob("nameplate1", mob({ player = { state = 3, scaled = 100 }, raid9 = { state = 0, scaled = 85 } })); S.Target("nameplate1"); S.Advance(1)
    S.calls.UnitDetailedThreatSituation = 0
    local r = {}
    for _ = 1, 3 do S.ns.Threat:Read("nameplate1", r) end
    assert(S.calls.UnitDetailedThreatSituation <= 45, "poursuivant recherché à chaque lecture : " .. S.calls.UnitDetailedThreatSituation)
    S.RemoveMob("nameplate1"); S.AddMob("nameplate1", mob({ player = { state = 3, scaled = 100 }, raid9 = { state = 0, scaled = 20 } }))
    S.ns.Threat:Read("nameplate1", r); eq(r.value, 20, "poursuivant d'un autre monstre")
    -- cibler 5 fois un court instant n'est pas un clignotement
    S.ns.A:SetRole("dps"); S.mobs.nameplate1.threat = { raid9 = { state = 3, scaled = 100 } }
    for _ = 1, 5 do S.Target("nameplate1"); S.Advance(0.3); S.Target(nil); S.Advance(0.3) end
    eq(NotMyAggroDB.diag.loose.brief, nil, "faux clignotement")
end
-- coût : 40 joueurs, 30 nameplates, un évènement de menace par joueur toutes les 0,1 s
for _, c in ipairs({ { "dps", 750 }, { "tank", 1050 }, { "dps", 950, true }, { "tank", 950, true } }) do
    local role = c[1]
    local S = game(role, { raid2 = "TANK", raid3 = "TANK" }, nil, c[3])
    for i = 1, 30 do
        S.AddMob("nameplate" .. i, mob({ player = { state = role == "tank" and 3 or 0, scaled = 30, lead = 0 }, raid2 = { state = role == "tank" and 0 or 3, scaled = 100 } }))
    end
    S.Target("nameplate1"); S.Advance(1)
    NotMyAggroDB.settings.diag, NotMyAggroDB.settings.bossOnly = false, c[3] or false
    for k in pairs(S.calls) do S.calls[k] = nil end
    for _ = 1, 100 do
        for i = 1, 40 do S.Fire("UNIT_THREAT_SITUATION_UPDATE", "raid" .. i) end
        S.Advance(0.1)
    end
    local n = 0
    for _, c in pairs(S.calls) do n = n + c end
    print = nil
    io.write(("      raid 40 x 30 nameplates, %s%s : %d appels au jeu par seconde\n"):format(role, c[3] and " boss seulement" or "", n / 10))
    assert(n / 10 < c[2], "trop d'appels : " .. n / 10)
    CASES = CASES + 1
end
