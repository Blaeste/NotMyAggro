-- Not My Aggro : fausse API du jeu pour les tests (Lua 5.1 et LuaJIT). Ce n'est PAS le jeu : elle modélise seulement
-- les réponses documentées ou mesurées (menace, secrets, nameplates). Une méthode de cadre inconnue lève une erreur.
-- Valeur secrète : calcul, comparaison, concaténation, index lèvent une erreur, comme en jeu (« == » : LuaJIT seulement).
-- Lua ne permet PAS d'intercepter « if secret then » ni un secret comme clé de table : à contrôler à la lecture.
local ROOT, OPT = ...
OPT = OPT or {}
local S = { now = 1000, chat = {}, frames = {}, timers = {}, calls = {}, mobs = {}, roles = {}, absent = {}, cvars = { nameplateShowEnemies = "1" } }
local G = _G
local realType = type

-- ------------------------------------------------------------ secrets
local hidden = setmetatable({}, { __mode = "k" })
local function bad(op) return function() error("SECRET : " .. op .. " interdit", 2) end end
local ops = { __eq = bad("=="), __lt = bad("<"), __le = bad("<="), __add = bad("+"), __sub = bad("-"), __mul = bad("*"),
    __div = bad("/"), __mod = bad("%"), __unm = bad("-"), __concat = bad(".."), __index = bad("index"),
    __newindex = bad("index"), __call = bad("appel"), __len = bad("#"), __tostring = bad("tostring") }
local okffi, ffi = pcall(require, "ffi")
local isSecret, Secret
if okffi then
    local ct = ffi.metatype("struct { double id; }", ops)
    local id, values = 0, {}
    local raw = ffi.typeof("double *")
    local function key(v) return tonumber(ffi.cast(raw, v)[0]) end
    isSecret = function(v) return realType(v) == "cdata" end
    Secret = function(v) id = id + 1; values[id] = { v }; return ct(id) end
    S.Reveal = function(v) if isSecret(v) then return values[key(v)][1] end return v end
else
    isSecret = function(v) return realType(v) == "table" and hidden[v] ~= nil end
    Secret = function(v) local t = setmetatable({}, ops); hidden[t] = { v }; return t end
    S.Reveal = function(v) if isSecret(v) then return hidden[v][1] end return v end
end
if OPT.noSecretAPI then Secret = function(v) return v end end   -- client sans secrets
S.Secret, S.IsSecret = Secret, isSecret
G.type = function(v) if isSecret(v) then return realType(S.Reveal(v)) end return realType(v) end
if not OPT.noSecretAPI then G.issecretvalue = function(v) return isSecret(v) end end

-- ------------------------------------------------------------ Lua de WoW
G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
G.strlower, G.tinsert, G.min, G.max, G.format = string.lower, table.insert, math.min, math.max, string.format
G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
G.print = function(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    S.chat[#S.chat + 1] = table.concat(t, " ")
end
G.date = function() return "2026-01-01 00:00" end
G.GetTime = function() return S.now end
G.GetLocale = function() return OPT.locale or "frFR" end
G.GetBuildInfo = function() return "1.60.1", "1", "", 16001 end

-- ------------------------------------------------------------ cadres
local Frame = {}
local function noop() end
for m in ([[SetToplevel SetMovable EnableMouse SetClampedToScreen RegisterForDrag RegisterForClicks StartMoving
    StopMovingOrSizing SetWordWrap SetJustifyH SetShadowOffset SetShadowColor SetHighlightTexture SetTexCoord
    SetBlendMode SetGradient SetDesaturated SetHitRectInsets SetClipsChildren Raise SetDuration SetSmoothing SetVertexColor
    SetPropagateKeyboardInput SetAtlas SetDrawLayer SetHorizTile SetVertTile SetMask SetOwner AddLine_ Play_]]):gmatch("%S+") do
    Frame[m] = noop
end
local function New(kind, name, parent)
    local o = { _kind = kind, _shown = true, _parent = parent, _w = 100, _h = 20, _scripts = {}, _points = {}, _level = 1,
        _strata = parent and parent._strata or "MEDIUM", _alpha = 1, _events = {} }
    setmetatable(o, { __index = function(_, k)
        local m = Frame[k]
        if m then return m end
        if realType(k) == "string" and k:find("^[A-Z]%l+[A-Z]%l") and not S.fieldOK[k] then
            error("méthode de cadre inconnue du simulateur : " .. k, 2)
        end
    end })
    if name then G[name] = o end
    S.frames[#S.frames + 1] = o
    return o
end
-- champs que l'addon teste, et méthodes facultatives
S.fieldOK = { UnitFrame = true, HealthBarsContainer = true, PlaterOnScreen = true, SetTextureSliceMargins = true }
S.New = New
function Frame:Show() local was = self._shown; self._shown = true; local f = self._scripts.OnShow; if f and not was then f(self) end end
function Frame:Hide() local was = self._shown; self._shown = false; local f = self._scripts.OnHide; if f and was then f(self) end end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:IsShown() return self._shown end
function Frame:IsVisible() local o = self; while o do if not o._shown then return false end o = o._parent end return true end
function Frame:SetParent(p) self._parent = p end
function Frame:GetParent() return self._parent end
function Frame:IsForbidden() return self._forbidden or false end
function Frame:SetPoint(...) for i = 1, select("#", ...) do if (select(i, ...)) == nil then error("SetPoint : argument nil", 2) end end self._points[#self._points + 1] = { ... } end
function Frame:ClearAllPoints() self._points = {} end
function Frame:SetAllPoints(r) self._points = { { "ALL", r or self._parent } } end
local function num(v, what) if realType(v) ~= "number" or v ~= v then error(what .. " : nombre attendu", 3) end return v end
function Frame:SetSize(w, h) self._w, self._h = num(w, "SetSize"), num(h, "SetSize") end
function Frame:SetWidth(w) self._w = num(w, "SetWidth") end
function Frame:SetHeight(h) self._h = num(h, "SetHeight") end
function Frame:GetWidth() return self._w end
function Frame:GetHeight() return self._h end
function Frame:GetCenter() return 100, 100 end
function Frame:GetEffectiveScale() return 1 end
function Frame:SetAlpha(a) self._alpha = num(a, "SetAlpha") end
function Frame:GetAlpha() return self._alpha end
function Frame:SetFrameLevel(l) self._level = num(l, "SetFrameLevel") end
function Frame:GetFrameLevel() return self._level end
function Frame:SetFrameStrata(s) self._strata = s end
function Frame:GetFrameStrata() return self._strata end
function Frame:SetScript(n, f) self._scripts[n] = f end
function Frame:GetScript(n) return self._scripts[n] end
function Frame:HookScript(n, f) local o = self._scripts[n]; self._scripts[n] = o and function(...) o(...) f(...) end or f end
function Frame:RegisterEvent(e) if S.absent[e] then error("évènement inconnu : " .. e, 2) end self._events[e] = true end
function Frame:UnregisterEvent(e) self._events[e] = nil end
function Frame:CreateTexture() return New("Texture", nil, self) end
function Frame:CreateMaskTexture() return New("Texture", nil, self) end
function Frame:CreateFontString() return New("FontString", nil, self) end
function Frame:SetTexture(t) self._texture = t end
function Frame:SetColorTexture(...) self._color = { ... } end
function Frame:SetFont(f) self._font = f; return true end
function Frame:GetFont() return self._font, 12, "" end
function Frame:SetText(t) if not self._font and self._kind == "FontString" and not self._template then error("SetText avant SetFont", 2) end self._text = t end
function Frame:SetFormattedText(f, v) if not self._font then error("SetFormattedText avant SetFont", 2) end self._text = f:format(S.Reveal(v)) end
function Frame:GetText() return self._text end
function Frame:GetUnboundedStringWidth() return self:GetStringWidth() end
function Frame:GetStringWidth() return #tostring(self._text or "") * 5 end
function Frame:SetTextColor(r, g, b) self._ink = { num(r, "couleur"), num(g, "couleur"), num(b, "couleur") } end
function Frame:SetChecked(v) self._checked = v end
function Frame:IsEnabled() return true end
function Frame:SetCheckedTexture(t) self._check = New("Texture", nil, self) end
function Frame:GetCheckedTexture() return self._check end
function Frame:SetStatusBarTexture(t) if realType(t) ~= "string" and realType(t) ~= "number" then error("texture", 2) end self._bar = t end
function Frame:SetStatusBarColor(r, g, b) self._ink = { num(r, "couleur"), num(g, "couleur"), num(b, "couleur") } end
function Frame:SetMinMaxValues(a, b) self._min, self._max = num(a, "borne"), num(b, "borne") end
function Frame:SetValue(v) self._value = num(S.Reveal(v), "SetValue") end
function Frame:CreateAnimationGroup() return New("Group", nil, self) end
function Frame:CreateAnimation() return New("Anim", nil, self) end
function Frame:Play() local f = self._scripts.OnFinished; if f then f(self) end end
function Frame:Stop() end
function Frame:GetSmoothProgress() return 1 end
function Frame:AddLine(t) S.tip[#S.tip + 1] = t end
function Frame:IsOwned() return false end
function Frame:Click(b) local f = self._scripts.OnClick; if f then f(self, b or "LeftButton") end end
-- part remplie d'une barre (0..1), comme le moteur la dessinerait
function S.Fill(bar) return math.max(0, math.min(1, (bar._value - bar._min) / (bar._max - bar._min))) end

G.CreateFrame = function(kind, name, parent, template)
    local f = New(kind, name, parent)
    if template == "UIPanelButtonTemplate" then f._font = "x" end
    return f
end
local baseFS = Frame.CreateFontString
function Frame:CreateFontString(n, l, template) local f = baseFS(self); f._template = template; if template then f._font = "x" end return f end
G.UIParent, G.Minimap = New("Frame"), New("Frame")
S.tip = {}
G.GameTooltip = New("GameTooltip")
function G.GameTooltip:SetOwner() S.tip = {} end
rawset(G.GameTooltip, "SetOwner", function() S.tip = {} end)
G.UISpecialFrames, G.SlashCmdList = {}, {}
G.IsShiftKeyDown = function() return false end
G.GetCursorPosition = function() return 0, 0 end
G.C_Timer = { After = function(t, f) S.timers[#S.timers + 1] = { at = S.now + t, f = f } end,
    NewTicker = function(p, f) local t = { at = S.now + p, f = f, every = p }; S.timers[#S.timers + 1] = t
        t.Cancel = function() t.dead = true end return t end }
G.C_AddOns = { IsAddOnLoaded = function(n) return n == "Plater" and S.plater or false end }
G.ColorPickerFrame = { SetupColorPickerAndShow = function(_, info) S.picker = info end, GetColorRGB = function() return 0.1, 0.2, 0.3 end }
G.Settings = { RegisterCanvasLayoutCategory = function(p, n) S.panel = p; return { n } end, RegisterAddOnCategory = noop }
G.C_CVar = { GetCVar = function(n) return S.cvars[n] end }

-- ------------------------------------------------------------ monde : monstres, groupe, menace
-- mob = { combat, level, class, bossMob, player, friend, hideState, hideValues, threat = { [unité] = { state, scaled, lead } } }
local function Mob(token)
    if token == "target" then return S.target and S.mobs[S.target], false end
    local n = token:match("^boss(%d)$")
    if n then local t = S.boss and S.boss[tonumber(n)]; return t and S.mobs[t], false end
    return S.mobs[token], true
end
local function Member(u)
    if u == "player" then return true end
    if u == "pet" then return S.pet end
    local p = u:match("^party(%d+)$"); if p then return S.group == "party" and tonumber(p) < S.size end
    local r = u:match("^raid(%d+)$"); if r then return S.group == "raid" and tonumber(r) <= S.size end
    if u:find("pet") then return S.pets and S.pets[u] and Member((u:gsub("pet", ""))) or false end
    return false
end
local function api(name, fn)
    G[name] = function(...) S.calls[name] = (S.calls[name] or 0) + 1; return fn(...) end
end
local function maybe(v, secret) if secret and v ~= nil then return Secret(v) end return v end
local function Threat(who, tok)
    if realType(who) ~= "string" or realType(tok) ~= "string" then error("bad argument") end
    local m, plate = Mob(tok)
    if not m then return nil end
    return m.threat and m.threat[who], m, plate
end
api("UnitThreatSituation", function(who, tok) local t, m = Threat(who, tok)
    if m and m.hideState == "all" then return Secret(0) end      -- le jeu cache même « pas sur la liste »
    return maybe(t and t.state, m and m.hideState)
end)
api("UnitThreatLeadSituation", function(who, tok)
    local t, m = Threat(who, tok); if not m or not m.threat then return nil end
    return maybe(t and t.lead or 3, m.hideState)
end)
api("UnitDetailedThreatSituation", function(who, tok)
    local t, m, plate = Threat(who, tok); if not t then return end
    local h = plate or m.hideValues
    return maybe(t.state and t.state >= 2 or false, h), maybe(t.state, h or m.hideState), maybe(t.scaled or 0, h), maybe(t.scaled or 0, h), maybe(1, h)
end)
api("UnitThreatPercentageOfLead", function(who, tok) local t, m, plate = Threat(who, tok); return maybe(t and t.scaled or 0, plate or m and m.hideValues) end)
G.C_Secrets = { ShouldUnitThreatStateBeSecret = function() return false end, ShouldUnitThreatValuesBeSecret = function() return true end }
api("UnitExists", function(u) return maybe(Mob(u) ~= nil or Member(u) or false, false) end)
api("UnitAffectingCombat", function(u) local m = Mob(u); return maybe(m and m.combat or false, m and m.hideCombat) end)
api("UnitCanAttack", function(_, u) local m = Mob(u); return m ~= nil and not m.friend end)
api("UnitIsPlayer", function(u) local m = Mob(u); return m and m.player or false end)
api("UnitIsBossMob", function(u) local m = Mob(u); return maybe(m and m.bossMob or false, m and m.hideClass) end)
api("UnitClassification", function(u) local m = Mob(u); return maybe(m and m.class or "normal", m and m.hideClass) end)
api("UnitLevel", function(u) local m = Mob(u); return maybe(m and m.level or 60, m and m.hideClass) end)
api("UnitGroupRolesAssigned", function(u) return maybe(S.roles[u] or "NONE", S.hideRoles) end)
api("GetPartyAssignment", function(_, u) return S.mainTank == u end)
api("UnitIsUnit", function(a, b) return maybe(a == b or (b == "player" and a == "raid" .. tostring(S.me)), S.hideIdentity) end)
api("UnitInRaid", function() return S.group == "raid" and S.me or nil end)
G.IsInRaid = function() return S.group == "raid" end
G.IsInGroup = function() return S.group ~= nil end
G.GetNumGroupMembers = function() return S.group and S.size or 0 end
G.IsInInstance = function() return (S.place or "none") ~= "none", S.place or "none" end
G.InCombatLockdown = function() return S.combat or false end
local plates = {}
G.C_NamePlate = {
    GetNamePlateForUnit = function(u) S.calls.plate = (S.calls.plate or 0) + 1; if u == "target" then return S.target and plates[S.target] end
        local n = u:match("^boss(%d)$"); if n then local t = S.boss and S.boss[tonumber(n)]; return t and plates[t] end
        return plates[u] end,
    GetNamePlates = function() local t = {}; for _, p in pairs(plates) do t[#t + 1] = p end return t end,
}

-- ------------------------------------------------------------ déroulement
function S.Fire(e, ...)
    for i = 1, #S.frames do
        local f = S.frames[i]
        if f._events[e] and f._scripts.OnEvent then f._scripts.OnEvent(f, e, ...) end
    end
end
function S.Advance(t, step)
    step = step or 0.05
    local stop = S.now + t - 1e-9
    while S.now < stop do
        S.now = S.now + step
        for i = 1, #S.timers do
            local x = S.timers[i]
            if not x.dead and S.now >= x.at then
                if x.every then x.at = x.at + x.every else x.dead = true end
                x.f()
            end
        end
        for i = 1, #S.frames do
            local f = S.frames[i]
            if f._scripts.OnUpdate and f:IsVisible() then f._scripts.OnUpdate(f, step) end
        end
    end
end
function S.AddMob(token, mob)
    S.mobs[token] = mob
    local p = S.New("Frame", nil, G.UIParent)
    p.namePlateUnitToken = token
    if S.plater then
        p.unitFrame = S.New("Frame", nil, p); p.unitFrame.PlaterOnScreen = true; p.unitFrame.healthBar = S.New("StatusBar", nil, p.unitFrame)
    else
        p.UnitFrame = S.New("Frame", nil, p); p.UnitFrame.healthBar = S.New("StatusBar", nil, p.UnitFrame)
    end
    plates[token] = p
    S.Fire("NAME_PLATE_UNIT_ADDED", token)
    return p
end
function S.RemoveMob(token) S.Fire("NAME_PLATE_UNIT_REMOVED", token); plates[token] = nil; S.mobs[token] = nil end
function S.Target(token) S.target = token; S.Fire("PLAYER_TARGET_CHANGED") end
function S.Combat(on) S.combat = on; S.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED") end
function S.Group(kind, size, roles, me)
    S.group, S.size, S.roles, S.me = kind, size or 0, roles or {}, me
    S.Fire("GROUP_ROSTER_UPDATE")
end
-- charge l'addon dans l'ordre du .toc, puis ouvre la session
function S.Login(db, char)
    G.NotMyAggroDB, G.NotMyAggroCharDB = db, char
    local ns = {}
    for line in io.lines(ROOT .. "/NotMyAggro/NotMyAggro.toc") do
        line = line:gsub("\r", "")
        if line:match("%S") and not line:match("^#") then
            local path = ROOT .. "/NotMyAggro/" .. line:gsub("\\", "/")
            local f, err = loadfile(path); if not f then error(err, 0) end
            f("NotMyAggro", ns)
        end
    end
    S.ns = ns
    S.Fire("ADDON_LOADED", "NotMyAggro"); S.Fire("PLAYER_LOGIN"); S.Fire("PLAYER_ENTERING_WORLD")
    S.Advance(0.3)
    return ns
end
-- widget de l'addon posé sur la nameplate d'un jeton (nil s'il n'y en a pas)
function S.Widget(token)
    local w
    S.ns.Plates:ForEach(function(u, e) if u == token then w = e.w return true end end)
    return w
end
-- niveau affiché sur un jeton, ou nil si rien n'est visible
function S.Level(token) local w = S.Widget(token); if w and w:IsShown() then return w.level end end
function S.Slash(text) G.SlashCmdList.NOTMYAGGRO(text) end
function S.HasSecret(t, seen)
    seen = seen or {}
    if isSecret(t) then return true end
    if realType(t) ~= "table" or seen[t] then return false end
    seen[t] = true
    for k, v in pairs(t) do if S.HasSecret(k, seen) or S.HasSecret(v, seen) then return true end end
    return false
end
return S
