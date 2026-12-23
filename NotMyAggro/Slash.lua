-- Not My Aggro : commandes /nma et /notmyaggro
local ADDON, ns = ...
local A, L = ns.A, ns.L

local function Help()
    A.Print(L["commandes :"])
    print("  /nma : " .. L["ouvrir les options"])
    print("  /nma " .. L["visuel, chiffres, deux"] .. " : " .. L["choisir l'affichage"])
    print("  /nma dps, tank : " .. L["mode de jeu de ce personnage"])
    print("  /nma " .. L["groupe, toujours"] .. " : " .. L["quand afficher"])
    print("  /nma status : " .. L["dire pourquoi rien ne s'affiche"])
    print("  /nma instance : " .. L["en instance seulement, oui ou non"])
    print("  /nma boss : " .. L["boss seulement, oui ou non"])
    print("  /nma " .. L["cible"] .. " : " .. L["cible seulement, oui ou non"])
    print("  /nma test : " .. L["fausses valeurs sur les nameplates, oui ou non"])
    print("  /nma on, off : " .. L["activer ou désactiver"])
    print("  /nma diag, diag report, diag clear : " .. L["relevé de test : oui ou non, résumé, effacer"])
    print("  /nma reset : " .. L["remettre les réglages à zéro"])
end

local function SetMode(mode)
    A.db.settings.mode = mode
    A:SettingsChanged()
    A.Print(string.format(L["Affichage : %s"], ns.Options:ModeLabel(mode)))
end

local function SetRole(role)
    A:SetRole(role)
    A.Print(role == "tank" and L["mode tank pour ce personnage."] or L["mode DPS / soigneur pour ce personnage."])
end

local function SetWhen(when)
    A.db.settings.when = when
    A:SettingsChanged()
    A.Print(when == "always" and L["affiché toujours, même en solo."] or L["affiché en groupe seulement."])
end

local function SetEnabled(on)
    A.db.settings.enabled = on
    A:SettingsChanged()
    A.Print(on and L["activé."] or L["désactivé."])
end

local function Status()
    local _, text = ns.Plates:Status()
    A.Print(text)
    ns.Threat:Notes(function(note) print("  " .. note) end)
end

local COMMANDS = {
    status = Status,
    instance = function()
        local s = A.db.settings
        s.where = s.where == "instance" and "all" or "instance"
        A:SettingsChanged()
        A.Print(s.where == "instance" and L["affiché en instance seulement (donjons, raids, scénarios)."]
            or L["« En instance » : désactivé."])
    end,
    boss = function()
        local s = A.db.settings
        s.bossOnly = not s.bossOnly
        A:SettingsChanged()
        A.Print(s.bossOnly and L["affiché sur les boss seulement."] or L["« Boss seulement » : désactivé."])
    end,
    [""] = function() ns.Options:Toggle() end,
    visual = function() SetMode("visual") end,
    numeric = function() SetMode("numeric") end,
    both = function() SetMode("both") end,
    tank = function() SetRole("tank") end,
    dps = function() SetRole("dps") end,
    group = function() SetWhen("group") end,
    always = function() SetWhen("always") end,
    target = function()
        local s = A.db.settings
        s.targetOnly = not s.targetOnly
        A:SettingsChanged()
        A.Print(s.targetOnly and L["affiché sur ta cible seulement."] or L["« Cible seulement » : désactivé."])
    end,
    test = function()
        local want = not ns.Plates:IsTest()
        -- SetTest renvoie l'état réel ; s'il refuse, c'est lui qui explique pourquoi
        if ns.Plates:SetTest(want) == want then
            A.Print(want and L["Mode test : ON"] or L["Mode test : OFF"])
        end
    end,
    on = function() SetEnabled(true) end,
    off = function() SetEnabled(false) end,
    diag = function(rest)
        if rest == "report" then
            ns.Diag:Report()
        elseif rest == "clear" then
            ns.Diag:Clear()
        elseif rest == "" then
            ns.Diag:Toggle()
        else
            Help()
        end
    end,
    reset = function()
        A:ResetSettings()
        A.Print(L["Réglages remis à zéro."])
    end,
    help = Help,
}
COMMANDS.statut = Status
COMMANDS.visuel = COMMANDS.visual
COMMANDS.chiffres = COMMANDS.numeric
COMMANDS.deux = COMMANDS.both
COMMANDS.groupe = COMMANDS.group
COMMANDS.toujours = COMMANDS.always
COMMANDS.cible = COMMANDS.target

SLASH_NOTMYAGGRO1 = "/nma"
SLASH_NOTMYAGGRO2 = "/notmyaggro"
SlashCmdList.NOTMYAGGRO = function(msg)
    if not A.ready then return end               -- réglages et modules pas encore prêts
    local cmd, rest = strtrim(strlower(msg or "")):match("^(%S*)%s*(.-)$")
    local run = COMMANDS[cmd] or Help
    run(rest)
end
