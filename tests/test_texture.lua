-- textures : jeu, LibSharedMedia présente, absente, tardive, abîmée ; l'aperçu suit
local FLAT = "Interface\\Buttons\\WHITE8X8"
local function game(tex, lib)
    local S = New()
    if lib then LibStub = lib end
    local ns = S.Login({ settings = { when = "always", texture = tex } })
    S.AddMob("nameplate1", { combat = true, threat = { player = { state = 3, scaled = 100 } } }); S.Combat(true); S.Advance(0.3)
    return S, ns
end
local function Lib(bars)
    local cb = {}
    local media = { HashTable = function(_, kind) return kind == "statusbar" and bars or {} end,
        RegisterCallback = function(owner, event, fn) cb[event] = fn end }
    return setmetatable({ GetLibrary = function(_, name, silent) assert(silent == true); return name == "LibSharedMedia-3.0" and media or nil end },
        { __call = function(self, ...) return self:GetLibrary(...) end }), cb
end
local S, ns = game()
eq(#ns.Indicator:TextureKeys(), 4, "sans la bibliothèque")
eq(S.Widget("nameplate1").bar._bar:upper(), FLAT:upper())
ns.Options:Toggle()
for _, key in ipairs(ns.Indicator:TextureKeys()) do
    ns.A.db.settings.texture = key; ns.A:SettingsChanged(); S.Advance(0.2)
    local path, found = ns.Indicator:TexturePath(key)
    eq(found, true)
    local w, p = S.Widget("nameplate1"), ns.Options.frame.preview
    eq(w.bar._bar, path, key); eq(w.over._bar, path, key); eq(p.bar._bar, path, "aperçu " .. key); eq(p.over._bar, path, "aperçu " .. key)
    eq(w.bar._ink[1], 1, "couleur gardée après " .. key)
end
-- une nameplate née après le changement
S.AddMob("nameplate2", { combat = true, threat = { player = { state = 3, scaled = 100 } } }); S.Advance(0.2)
eq(S.Widget("nameplate2").bar._bar, (ns.Indicator:TexturePath(ns.A.db.settings.texture)))

local bars = { Zed = "Interface\\AddOns\\X\\zed", Alpha = 12345, Casse = {} }
local lib, cb = Lib(bars)
S, ns = game("lsm:Tardive", lib)
eq(S.Widget("nameplate1").bar._bar:upper(), FLAT:upper(), "absente : barre unie")
eq(ns.A.db.settings.texture, "lsm:Tardive", "le choix reste")
local keys = ns.Indicator:TextureKeys(); eq(keys[5], "lsm:Alpha"); eq(keys[#keys], "lsm:Zed")
bars.Tardive = "Interface\\AddOns\\Y\\t"; cb.LibSharedMedia_Registered("LibSharedMedia_Registered", "statusbar", "Tardive"); S.Advance(0.2)
eq(S.Widget("nameplate1").bar._bar, "Interface\\AddOns\\Y\\t", "arrivée tardive")
ns.A.db.settings.texture = "lsm:Casse"; ns.A:SettingsChanged(); eq(S.Widget("nameplate1").bar._bar:upper(), FLAT:upper())
ns.A.db.settings.texture = "lsm:Alpha"; ns.A:SettingsChanged(); eq(S.Widget("nameplate1").bar._bar, 12345)
-- bibliothèques anormales
for _, bad in ipairs({ 5, {}, { GetLibrary = function() error("boum") end }, { GetLibrary = function() return {} end },
    { GetLibrary = function() return { HashTable = function() error("boum") end, RegisterCallback = function() error("boum") end } end } }) do
    S, ns = game("lsm:X", bad); eq(#ns.Indicator:TextureKeys(), 4); eq(S.Widget("nameplate1").bar._bar:upper(), FLAT:upper())
end
