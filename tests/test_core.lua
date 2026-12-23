-- réglages : premier lancement, migration depuis 0.1.4, sauvegarde abîmée, remise à zéro
local S = New()
local ns = S.Login()
local s = ns.A.db.settings
eq(s.where, "all"); eq(s.bossOnly, false); eq(s.texture, "flat"); eq(s.when, "group"); eq(s.diag, false)
eq(ns.A.VERSION, "0.2.0")

-- une vraie sauvegarde 0.1.4 : rien de ce que le joueur a choisi ne bouge, et l'affichage reste le même
local old = { settings = { enabled = true, mode = "both", style = "glow", second = false, loose = false, when = "always",
    targetOnly = true, warnAt = 75, anchor = "LEFT", x = 3, y = -4, width = 120, height = 9, glow = 5, fontSize = 15, alpha = 0.6,
    colors = { good = { 0.1, 0.2, 0.3 }, warn = { 1, 1, 0 }, bad = { 1, 0, 0 }, other = { 0, 0, 1 }, loose = { 1, 0, 1 } },
    minimap = false, minimapAngle = 33, lang = "en", diag = true }, diag = { ctx = { x = {} }, meta = { addon = "0.1.4" } } }
local before = {}
for k, v in pairs(old.settings) do if type(v) ~= "table" then before[k] = v end end
S = New(); ns = S.Login(old, { role = "tank" })
for k, v in pairs(before) do eq(ns.A.db.settings[k], v, "réglage " .. k) end
eq(ns.A.db.settings.colors.good[1], 0.1, "couleur gardée")
eq(ns.A:Role(), "tank")
eq(ns.A.db.settings.where, "all", "migration"); eq(ns.A.db.settings.bossOnly, false, "migration"); eq(ns.A.db.settings.texture, "flat", "migration")
eq(next(ns.A.db.diag.ctx), nil, "ancien relevé remis à zéro")

-- abîmée
S = New(); ns = S.Login({ settings = { where = "lune", bossOnly = "oui", texture = 12, warnAt = 4, height = 0/0, colors = 3, when = true }, diag = 5 }, 7)
s = ns.A.db.settings
eq(s.where, "all"); eq(s.bossOnly, false); eq(s.texture, "flat"); eq(s.warnAt, 80); eq(s.height, 4); eq(s.when, "group")
eq(s.colors.bad[1], 1); eq(ns.A:Role(), "dps")

-- remise à zéro
s.where, s.bossOnly, s.texture, s.lang, s.diag = "instance", true, "blizzard", "en", true
ns.A:ResetSettings()
eq(s.where, "all"); eq(s.bossOnly, false); eq(s.texture, "flat"); eq(s.lang, "en"); eq(s.diag, true)
