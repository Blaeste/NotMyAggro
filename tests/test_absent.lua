-- chaque fonction du jeu absente, en erreur, vide ou secrète, l'une après l'autre : jamais d'erreur Lua
local NAMES = { "UnitThreatSituation", "UnitDetailedThreatSituation", "UnitThreatLeadSituation", "UnitThreatPercentageOfLead", "UnitExists",
    "UnitAffectingCombat", "UnitIsBossMob", "UnitClassification", "UnitLevel", "UnitGroupRolesAssigned", "GetPartyAssignment", "UnitIsUnit",
    "UnitInRaid", "IsInInstance", "C_CVar", "C_Secrets", "C_AddOns" }
local KINDS = { absent = function() return nil end, erreur = function() return function() error("refusé") end end,
    vide = function() return function() end end,
    secret = function(S, f) return function(...) local a, b, c, d, e = f(...)
        local function h(v) if v ~= nil and not S.IsSecret(v) then return S.Secret(v) end return v end
        return h(a), h(b), h(c), h(d), h(e) end end }
for _, opt in ipairs({ {}, { noSecretAPI = true } }) do
    for _, name in ipairs(NAMES) do
        for kind, make in pairs(KINDS) do
            if not (kind ~= "absent" and name:find("^C_")) and not (opt.noSecretAPI and kind == "secret") then
                for _, role in ipairs({ "dps", "tank" }) do
                    for _, group in ipairs({ "party", "raid" }) do
                        local S = New(opt);
                        local ns
                        local ok, err = pcall(function()
                            _G[name] = make(S, _G[name])
                            ns = S.Login({ settings = { mode = "both", diag = true, bossOnly = false } }, { role = role })
                            S.place = group
                            S.Group(group, group == "raid" and 12 or 5, { party1 = "TANK", raid1 = "TANK" }, 3)
                            for i = 1, 4 do
                                S.AddMob("nameplate" .. i, { combat = true, class = "elite", level = -1,
                                    threat = { player = { state = i - 1, scaled = 30 * i, lead = i - 1 }, party1 = { state = 3, scaled = 100 }, raid2 = { state = 1, scaled = 70 } } })
                            end
                            S.Target("nameplate2"); S.Combat(true); S.Advance(2.5)
                            S.Fire("ENCOUNTER_START"); S.Advance(2); S.Slash("status"); S.Slash("diag report")
                            for _, set in ipairs({ "bossOnly", "targetOnly" }) do ns.A.db.settings[set] = true; ns.A:SettingsChanged(); S.Advance(0.6); S.Slash("status") end
                            S.Combat(false); S.Group(nil); S.Advance(1)
                        end)
                        if not ok then error(name .. " " .. kind .. " " .. role .. " " .. group .. (opt.noSecretAPI and " sans secrets" or "") .. " : " .. tostring(err)) end
                        eq(S.HasSecret(NotMyAggroDB), false, name .. " " .. kind .. " : secret sauvegardé")
                    end
                end
            end
        end
    end
end
