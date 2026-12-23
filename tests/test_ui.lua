-- fenêtre, tous les boutons, commandes, bouton minimap, dans les deux langues
for _, lang in ipairs({ "frFR", "enUS" }) do
    for _, role in ipairs({ "dps", "tank" }) do
        local S = New({ locale = lang }); local ns = S.Login(nil, { role = role })
        S.AddMob("nameplate1", { combat = true, threat = { player = { state = 0, scaled = 50 } } })
        ns.Options:Toggle(); S.Advance(3)
        local opened = false
        MenuUtil = { CreateContextMenu = function(_, build)
            opened = true
            local root = { SetScrollMode = function() end, CreateRadio = function(_, label, sel, set)
                eq(type(label), "string"); sel(); set(); eq(sel(), true, "choix du menu") end }
            build(nil, root)
        end }
        local n = 0
        for i = 1, #S.frames do
            local f = S.frames[i]
            if f._scripts.OnClick then n = n + 1; f:Click(); S.Advance(0.1); if not ns.Options.frame:IsShown() then ns.Options:Toggle() end end
            if f._scripts.OnEnter then f._scripts.OnEnter(f); if f._scripts.OnLeave then f._scripts.OnLeave(f) end end
        end
        assert(n > 40, "boutons trouvés : " .. n); eq(opened, true, "menu des textures")
        for _, c in ipairs({ "visuel", "chiffres", "deux", "tank", "dps", "groupe", "toujours", "cible", "cible", "instance", "instance", "boss",
            "boss", "test", "test", "status", "statut", "diag", "diag report", "diag clear", "help", "n'importe quoi", "off", "on", "reset" }) do
            local before = #S.chat; S.Slash(c); S.Advance(0.2); assert(#S.chat > before, "/nma " .. c .. " muet")
        end
        local s = ns.A.db.settings
        S.Slash("instance"); eq(s.where, "instance"); S.Slash("instance"); eq(s.where, "all")
        S.Slash("boss"); eq(s.bossOnly, true); S.Slash("boss"); eq(s.bossOnly, false)
        if lang == "enUS" then
            for i = 1, #S.chat do assert(not S.chat[i]:find("[\195][\160-\191]"), "texte français en anglais : " .. S.chat[i]) end
        end
    end
end
