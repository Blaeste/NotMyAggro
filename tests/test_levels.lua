-- couleurs en groupe de 5 : DPS et tank, valeurs lisibles, secrètes ou absentes
local function game(role, opt)
    local S = New(opt); S.plater = opt and opt.plater
    S.Login({ settings = { mode = "both", diag = true } }, { role = role })
    S.Group("party", 5, { party1 = "TANK", party2 = "HEALER", party3 = "DAMAGER", party4 = "DAMAGER" })
    return S
end
local function mob(threat, more)
    local m = { combat = true, class = "elite", level = 61, threat = threat }
    for k, v in pairs(more or {}) do m[k] = v end
    return m
end
for _, plater in ipairs({ false, true }) do
    local S = game("dps", { plater = plater })
    local P = "plater " .. tostring(plater) .. " "
    S.Combat(true)
    S.AddMob("nameplate1", mob({ player = { state = 0, scaled = 40 }, party1 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate2", mob({ player = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate3", mob({ player = { state = 1, scaled = 105 }, party1 = { state = 2, scaled = 100 } }))
    S.AddMob("nameplate4", mob({ player = { state = 0, scaled = 85 }, party1 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate5", mob({ party1 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate6", mob({ player = { state = 0, scaled = 10 }, party3 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate7", mob({ party4 = { state = 3, scaled = 100 } }))
    S.Advance(0.3)
    eq(S.Level("nameplate1"), "good", P); eq(S.Level("nameplate2"), "bad", P); eq(S.Level("nameplate3"), "warn", P)
    eq(S.Level("nameplate4"), "good", P .. "secret : barre d'alerte")
    local over = S.Widget("nameplate4").over
    eq(over:IsShown(), true, P); eq(S.Fill(over), 1, P .. "85 % >= 80 : pleine")
    eq(S.Fill(S.Widget("nameplate1").over), 0, P .. "40 % : vide")
    eq(S.Level("nameplate5"), nil, P .. "le tank tient, je ne suis pas sur la liste")
    eq(S.Level("nameplate6"), "good", P .. "pas encore : délai"); eq(S.Level("nameplate7"), nil, P .. "délai")
    S.Advance(1.2)
    eq(S.Level("nameplate6"), "loose", P); eq(S.Level("nameplate7"), "loose", P)
    S.Target("nameplate4"); S.Advance(0.2)
    eq(S.Level("nameplate4"), "warn", P .. "lisible sur la cible"); eq(S.Widget("nameplate4").text:GetText(), "85%", P)
    -- le tank reprend : la couleur part tout de suite
    S.mobs.nameplate7.threat.party1 = { state = 3, scaled = 100 }; S.mobs.nameplate7.threat.party4.state = 0
    S.Fire("UNIT_THREAT_LIST_UPDATE", "nameplate7"); S.Advance(0.2)
    eq(S.Level("nameplate7"), nil, P)
    eq(S.HasSecret(NotMyAggroDB), false, P .. "secret dans la sauvegarde")
end

-- un changement de main bref ne clignote jamais
do
    local S = game("dps"); S.Combat(true)
    local m = mob({ player = { state = 0, scaled = 10 }, party1 = { state = 3, scaled = 100 }, party3 = { state = 0, scaled = 50 } })
    S.AddMob("nameplate1", m); S.Advance(0.3)
    local function swap(loose)
        m.threat.party1.state = loose and 0 or 3; m.threat.party3.state = loose and 3 or 0
        S.Fire("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    end
    for _ = 1, 20 do
        swap(true); S.Advance(0.25); eq(S.Level("nameplate1"), "good", "clignotement")
        swap(false); S.Advance(0.25); eq(S.Level("nameplate1"), "good", "clignotement")
    end
    eq(NotMyAggroDB.diag.loose.brief, 20, "brefs comptés")
end

-- les autres se battent sans moi : la couleur vient quand même, sans nouvel évènement
do
    local S = game("dps")
    S.AddMob("nameplate1", mob({ party3 = { state = 3, scaled = 100 } })); S.Advance(1)
    eq(S.Level("nameplate1"), "loose", "hors combat")
    -- jeton repris par un autre monstre : l'ancien délai ne compte pas
    S.RemoveMob("nameplate1"); S.AddMob("nameplate1", mob({ party3 = { state = 3, scaled = 100 } })); S.Advance(0.2)
    eq(S.Level("nameplate1"), nil, "recyclage")
end

-- tank
do
    local S = game("tank"); S.roles.party1 = "HEALER"; S.roles.party4 = "TANK"; S.Fire("GROUP_ROSTER_UPDATE"); S.Combat(true)
    S.AddMob("nameplate1", mob({ player = { state = 3, scaled = 100, lead = 0 }, party2 = { state = 0, scaled = 30 } }))
    S.AddMob("nameplate2", mob({ player = { state = 3, scaled = 100, lead = 1 }, party2 = { state = 0, scaled = 90 } }))
    S.AddMob("nameplate3", mob({ player = { state = 0, scaled = 60 }, party2 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate4", mob({ player = { state = 0, scaled = 60 }, party4 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate5", mob({ party2 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate6", mob({ party4 = { state = 3, scaled = 100 } }))
    S.AddMob("nameplate7", mob({}, { combat = false }))
    S.Advance(0.3)
    local want = { "good", "warn", "bad", "other", "bad", "other" }
    for i = 1, 6 do eq(S.Level("nameplate" .. i), want[i], "tank " .. i) end
    eq(S.Level("nameplate7"), nil)
    S.Target("nameplate2"); S.Advance(0.2)
    eq(S.Widget("nameplate2").text:GetText(), "2e 90%", "poursuivant")
end

-- état refusé : jamais « tout va bien » si le chiffre lisible dit le contraire ; rien d'inventé si tout est caché
for _, c in ipairs({ { "dps", 100, "bad" }, { "dps", 85, "warn" }, { "dps", 20, "good" }, { "tank", 100, "good" }, { "tank", 60, "bad" } }) do
    local S = game(c[1]); S.Combat(true)
    S.AddMob("nameplate1", mob({ player = { state = 3, scaled = c[2] } }, { hideState = true })); S.Target("nameplate1"); S.Advance(0.3)
    eq(S.Level("nameplate1"), c[3], "état secret " .. c[1] .. c[2])
end
-- tout est secret et j'ai l'aggro : jamais un vert rassurant
for _, c in ipairs({ { "numeric", "bar", "warn" }, { "visual", "glow", "warn" }, { "both", "bar", "good" } }) do
    local S = game("dps"); S.Combat(true)
    local s = NotMyAggroDB.settings; s.mode, s.style = c[1], c[2]; S.ns.A:SettingsChanged()
    S.AddMob("nameplate1", mob({ player = { state = 3, scaled = 100 } }, { hideState = true, hideValues = true })); S.Advance(0.3)
    eq(S.Level("nameplate1"), c[3], "tout secret " .. c[1])
    if c[3] == "good" then
        local w = S.Widget("nameplate1")
        eq(S.Fill(w.over), 1, "barre d'alerte pleine"); eq(w.text._ink[1], 0.85, "texte neutre")
    end
end
-- tank, état refusé, un autre tank tient
do
    local S = game("tank"); S.Combat(true)
    S.AddMob("nameplate1", mob({ player = { state = 0, scaled = 50 }, party1 = { state = 3, scaled = 100 } })); S.Target("nameplate1")
    local real, detail = UnitThreatSituation, UnitDetailedThreatSituation
    UnitThreatSituation = function(who, t) if who == "player" then return S.Secret(0) end return real(who, t) end
    UnitDetailedThreatSituation = function(who, t) local a, b, c = detail(who, t); if who == "player" then b = S.Secret(0) end return a, b, c end
    S.Advance(0.6); eq(S.Level("nameplate1"), "other", "autre tank")
end
do
    local S = game("dps"); S.Combat(true)
    S.AddMob("nameplate1", mob({}, { hideState = true })); S.Advance(1)
    eq(S.Level("nameplate1"), nil, "rien de connu : rien d'affiché")
end
