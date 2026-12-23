-- chaque raison d'un écran vide, dite une seule fois et seulement à la demande
for _, lang in ipairs({ "frFR", "enUS" }) do
    local S = New({ locale = lang }); local ns = S.Login()
    local s, L = ns.A.db.settings, ns.L
    local function code(want, blocked)
        S.Advance(0.3)
        local c, text, stop = ns.Plates:Status()
        eq(c, want, lang); eq(stop, blocked, want .. " bloquant")
        assert(type(text) == "string" and #text > 10)
        local n = #S.chat; S.Slash("status")
        assert(S.chat[n + 1]:find(text, 1, true), "/nma status dit autre chose : " .. S.chat[n + 1])
        if ns.Options.frame then eq(ns.Options.frame.status:GetText(), text, "ligne des options") end
    end
    code("group", true)
    ns.Options:Toggle(); ns.A:SettingsChanged(); code("group", true)
    s.when = "always"; ns.A:SettingsChanged(); code("none", false)
    s.where = "instance"; ns.A:SettingsChanged(); code("place", true)
    s.where = "all"; S.cvars.nameplateShowEnemies = "0"; ns.A:SettingsChanged(); code("plates", true)
    S.cvars.nameplateShowEnemies = "1"
    S.AddMob("nameplate1", { combat = false, class = "normal" }); ns.A:SettingsChanged(); code("ready", false)
    S.Combat(true); S.Advance(1.5); code("idle", false)
    s.targetOnly = true; ns.A:SettingsChanged(); code("target", true); s.targetOnly = false
    s.bossOnly = true; ns.A:SettingsChanged(); code("boss", true); s.bossOnly = false
    S.mobs.nameplate1.hideState = "all"; ns.A:SettingsChanged(); code("mute", true); S.mobs.nameplate1.hideState = nil
    S.mobs.nameplate1.threat = { player = { state = 0, scaled = 20 } }; ns.A:SettingsChanged(); S.Advance(1.5); code("ok", false)
    S.Combat(false); S.Slash("test"); code("test", false); S.Slash("test")
    S.Slash("off"); code("off", true); S.Slash("on")
    local a, b = UnitThreatSituation, UnitDetailedThreatSituation
    UnitThreatSituation, UnitDetailedThreatSituation = nil, nil; ns.A:SettingsChanged(); code("api", true)
    UnitThreatSituation, UnitDetailedThreatSituation = a, b
    -- aucun message automatique : 30 s de jeu avec un réglage qui cache tout
    s.when = "group"; ns.A:SettingsChanged()
    local n = #S.chat
    for _ = 1, 10 do S.Combat(true); S.Advance(1.5); S.Fire("PLAYER_ENTERING_WORLD"); S.Combat(false); S.Advance(1.5) end
    eq(#S.chat, n, "message non demandé")
    -- réglage du jeu à 0 mais nameplates visibles : on croit l'écran
    s.when = "always"; S.cvars.nameplateShowEnemies = "0"; ns.A:SettingsChanged(); S.Combat(true); S.Advance(2); code("ok", false); S.cvars.nameplateShowEnemies = "1"
    -- cible + boss : la cible est visible, c'est « boss » qui bloque, quel que soit l'ordre
    for i = 2, 6 do S.AddMob("nameplate" .. i, { combat = true, class = "elite" }) end
    S.Target("nameplate3"); s.targetOnly, s.bossOnly = true, true; ns.A:SettingsChanged(); code("boss", true)
    s.bossOnly = false; ns.A:SettingsChanged(); code("idle", false)
    assert(select(2, ns.Plates:Status()) == L["Le monstre à afficher ne t'a pas sur sa liste de menace : attaque ou soigne pour y entrer."])
    s.targetOnly = false; S.Combat(false); s.when = "group"; ns.A:SettingsChanged()
    -- remarques selon le groupe
    local function notes() local t = 0; ns.Threat:Notes(function() t = t + 1 end) return t end
    eq(notes(), 0); S.Group("party", 5, {}); eq(notes(), 1, "sans tank"); S.Group("party", 5, { party1 = "TANK" }); eq(notes(), 0)
    S.Group("raid", 20, { raid1 = "TANK" }, 5); eq(notes(), 1, "raid"); ns.A:SetRole("tank"); eq(notes(), 0); S.Group("raid", 20, {}, 5); eq(notes(), 1)
    ns.A:SetRole("dps"); S.hideRoles = true; S.Group("party", 5, { party1 = "TANK" }); local said
    ns.Threat:Notes(function(t) said = t end); eq(said, L["Des rôles sont illisibles : « pas sur le tank » est coupé pour ne pas se tromper."])
end
