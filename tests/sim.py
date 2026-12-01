import lupa, sys, os
lua = lupa.LuaRuntime()
d = sys.argv[1]
lua.execute(r'''
local function mk()
  local o = { _shown = true, scripts = {} }
  return setmetatable(o, {__index=function(t,k)
    if k == "SetText" then return function(self, s) self.text = s end end
    if k == "GetText" then return function(self) return self.text end end
    if k == "Show" then return function(self) self._shown = true end end
    if k == "Hide" then return function(self) self._shown = false end end
    if k == "SetShown" then return function(self, v) self._shown = not not v end end
    if k == "IsShown" then return function(self) return self._shown end end
    if k == "SetColorTexture" then return function(self, r, g, b) self.rgb = string.format("%.1f,%.1f,%.1f", r, g, b) end end
    if k == "SetTexture" then return function(self, t) self.tex = t end end
    if k == "SetEnabled" then return function(self, v) self.enabled = v end end
    if k == "SetAttribute" then return function(self, a, v) self.attr = self.attr or {}; self.attr[a] = v end end
    if k == "SetScript" then return function(self, e, f) self.scripts[e] = f end end
    if k == "HookScript" then return function(self, e, f) self.hooks = self.hooks or {}; self.hooks[e] = f end end
    if k == "CreateFontString" or k == "CreateTexture" or k:match("^CreateAnim") or k == "GetHighlightTexture" or k == "GetNormalTexture" or k == "GetPushedTexture" then return function() return mk() end end
    if k == "GetFontString" then return function() return mk() end end
    if k == "GetFrameLevel" or k == "GetWidth" or k == "GetHeight" or k == "GetStringWidth" or k == "GetUnboundedStringWidth" or k == "GetEffectiveScale" or k == "GetScale" then return function() return 10 end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    if k:match("^[a-z]") then return nil end
    return function() end
  end})
end
frames = {}
function CreateFrame(_, name) local f = mk(); frames[#frames+1] = f; if name then _G[name] = f end; return f end
UIParent = mk(); GameTooltip = mk(); Minimap = mk(); WorldMapFrame = mk(); WorldMapFrame._shown = false; UISpecialFrames = {}; tinsert = table.insert; TakeInboxMoney = function() end; AutoLootMailItem = function() end
GetLocale=function() return "frFR" end
TaxiServiceLLDB = {}
C_Timer = {After=function(_, f) f() end, NewTicker=function() return mk() end}
SlashCmdList = {}
UnitFactionGroup=function() return "Horde" end
UnitClass=function() return "Mage","MAGE" end
date = os.date; time = os.time
NOW = 1000
GetTime = function() return NOW end
Ambiguate = function(n) return n end
GROUP = {}
GetNumGroupMembers = function() return #GROUP > 0 and #GROUP + 1 or 0 end
IsInGroup = function() return #GROUP > 0 end
IsInRaid = function() return false end
GetMacroIndexByName = function() return 1 end
UnitName = function(u) if u == "NPC" then local n, r = NPC:match("^([^%-]+)%-?(.*)$"); return n, r end if u == "player" then return "Moi" end local i = tonumber(u:match("party(%d)")); local g = i and GROUP[i]; if g then local n, r = g:match("^([^%-]+)%-?(.*)$"); return n, r end end
UnitIsUnit = function() return false end
local function inG(n) for _, g in ipairs(GROUP) do if g == n then return true end end end
UnitInParty = function(n) return inG(n) end
UnitInRaid = function() return nil end
UnitIsGroupLeader = function() return true end
GetZoneText = function() return "Orgrimmar" end
SENT = {}
SendChatMessage = function(m, ch, _, to) SENT[#SENT+1] = (to or ch) .. " <- " .. m end
KICKS = {}
C_PartyInfo = { InviteUnit = function() end, UninviteUnit = function(n) KICKS[#KICKS+1] = n; local i; for j, g in ipairs(GROUP) do if g == n then i = j end end; if i then table.remove(GROUP, i) end end }
InCombatLockdown = function() return false end
GetRaidTargetIndex = function() return nil end
function hooksecurefunc(t, k, f) if type(t) == "string" then t, k, f = _G, t, k end local o = t[k]; t[k] = function(...) local r = {o(...)}; f(...); return unpack(r) end end
unpack = table.unpack
ERR_TRADE_COMPLETE = "Trade complete."
issecretvalue = function() return false end
PRINTS = {}
print = function(...) local t = {} for i=1,select('#',...) do t[#t+1]=tostring(select(i,...)) end PRINTS[#PRINTS+1] = table.concat(t," ") end
ns = {}
setmetatable(_G, {__index=function(_, k) if type(k)=="string" and k:match("^[A-Z][a-z]") then return function() end end end})
''')
for f in ["Locales.lua","Core.lua","Voice.lua","Detect.lua","Water.lua","Ledger.lua","UI.lua","Extras.lua"]:
    src = open(os.path.join(d,f),encoding='utf-8').read()
    lua.execute("local chunk = assert(load(...)); chunk('TaxiRide', ns)", src)
lua.execute(r'''
-- fire ADDON_LOADED to every frame handler
for _, f in ipairs(frames) do local h = f.scripts.OnEvent; if h then pcall(h, f, "ADDON_LOADED", "TaxiRide") end end
ns.db.onDuty = true
ns.IsMage = function() return true end
ns.InPausedInstance = function() return false end
function fire(ev, ...) for _, f in ipairs(frames) do local h = f.scripts.OnEvent; if h then local ok, e = pcall(h, f, ev, ...); if not ok then print("ERR "..ev..": "..e) end end end end
function show()
  local b = TaxiRideCashbox
  if not b or not b._shown then print("[caisse cachée]") return end
  local out = { "[" .. (b.title.text or "") .. "]", b.sec1.text }
  -- rows are frames created after the box; read them through the ledger refresh
  print(table.concat(out, " | "))
end
''')
def step(t, code):
    print("\n== " + t)
    lua.execute("PRINTS = {}; SENT = {}\n" + code)
    for p in lua.eval("PRINTS").values(): print("  chat:", p)
    for s in lua.eval("SENT").values(): print("  whisper:", s)
dump = r'''
  local b = TaxiRideCashbox
  if not b or not b._shown then print("  [caisse cachée]") else
    print("  ["..b.title.text.."]  "..b.sec1.text)
    if b.alert._shown then print("  ALERTE: " .. b.alert.text) end
    for _, f in ipairs(frames) do
      if f.entry and f._shown and f.name then print("     "..f.name.text.."  |  "..(f.dest and f.dest.text or "").."  |  "..f.status.text.."  | rappel:"..tostring(f.remind._shown)) end
    end
    if b.sec2._shown then print("  -- "..b.sec2.text) end
    print("  "..b.foot.text)
  end
'''
step("Trois clients invités (inv x2, appel accepté)", '''
ns.InviteWhisperer("Grom"); ns.InviteWhisperer("Zul")
ns.req["x1"] = { id="x1", name="Thrall", dest="UC", tip=0, zone="Orgrimmar" }
ns.Accept("x1")
GROUP = {"Grom","Zul","Thrall"}; fire("GROUP_ROSTER_UPDATE")
''' + dump)
step("Grom paie 1po par échange", '''
NPC="Grom"; fire("TRADE_SHOW")
GetTargetTradeMoney = function() return 10000 end
fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE or "Trade complete.")
''' + dump)
step("Portail lancé", '''
ns.SetupFaction(); ns.LedgerPortal("UC")
''' + dump)
step("Rappel à Thrall (dans le groupe)", '''
for _, f in ipairs(frames) do if f.entry and f.entry.n == "Thrall" and f._shown then f.remind.GetParent = function() return f end; f.remind.scripts.OnClick(f.remind) end end
''')
step("Zul et Grom partent (Zul sans payer)", '''
GROUP = {"Thrall"}; fire("GROUP_ROSTER_UPDATE")
''' + dump)
step("Rappel à Zul puis Zul paie plus tard (hors groupe)", '''
for _, f in ipairs(frames) do if f.entry and f.entry.n == "Zul" and f._shown then f.remind.GetParent = function() return f end; f.remind.scripts.OnClick(f.remind) end end
NPC="Zul"; fire("TRADE_SHOW")
fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE or "Trade complete.")
''' + dump)
step("Thrall marqué OK à la main, puis groupe vide", '''
for _, f in ipairs(frames) do if f.entry and f.entry.n == "Thrall" and f._shown then f.ok.GetParent = function() return f end; f.ok.scripts.OnClick(f.ok) end end
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
''' + dump)

step("Autre royaume : Elra Nova-Some Realm 4 PvP", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
ns.req["x2"] = { id="x2", name="Elra Nova-Some Realm 4 PvP", dest="TB", tip=0, zone="Orgrimmar" }
ns.Accept("x2")
GROUP = {"Elra Nova-Some Realm 4 PvP"}; fire("GROUP_ROSTER_UPDATE")
NPC = "Elra Nova-Some Realm 4 PvP"; fire("TRADE_SHOW"); GetTargetTradeMoney = function() return 5000 end
fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
print("  req paid:", tostring(ns.req["x2"] and ns.req["x2"].paid), " Same:", tostring(ns.Same("Elra Nova", "elra nova-Some Realm 4 PvP")))
""" + dump)
step("Portail vers TB lancé (début du sort)", """
GROUP = {"Thrall"}; ns.SetupFaction(); print("order", #ns.ORDER)
local id = ns.DEST["TB"].portal
print("id", tostring(id), "group", tostring(IsInGroup()), "say", tostring(ns.db.sayPortal)); fire("UNIT_SPELLCAST_START", "player", "x", id)
""")
step("Fin du cast", """
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", ns.DEST["TB"].portal)
""")
step("Vente d'eau à Grom (120 eaux, 1po)", """
NPC = "Grom"; fire("TRADE_SHOW")
GetTradePlayerItemLink = function(i) if i == 1 then return "item:8079:" end end
GetTradePlayerItemInfo = function(i) return nil, nil, 120 end
GetTargetTradeMoney = function() return 10000 end
fire("TRADE_PLAYER_ITEM_CHANGED"); fire("TRADE_ACCEPT_UPDATE", 1, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
""")
step("Deuxième vente juste après (pas de 2e merci)", """
NPC = "Grom"; fire("TRADE_SHOW"); fire("TRADE_PLAYER_ITEM_CHANGED"); fire("TRADE_ACCEPT_UPDATE", 1, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
""")
step("Nouveau client Kro par inv, paie 50pa (ville inconnue)", """
ns.current = nil
ns.InviteWhisperer("Kro"); GROUP = {"Kro"}; fire("GROUP_ROSTER_UPDATE")
NPC = "Kro"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
""" + dump)
step("Kro répond en /gr : 'uc pls'", """
fire("CHAT_MSG_PARTY", "uc pls", "Kro")
print("  portail sur:", tostring(ns.portalKey))
""" + dump)

step("Onglet Historique", """
ns.Block("Zul", false)
ns.BuildUI()
for _, f in ipairs({"all","paid","unpaid","ban"}) do
  ns.OpenTab("hist")
  -- find the history panel: it has .fbtn
  local hp
  for _, fr in ipairs(frames) do if fr.fbtn then hp = fr end end
  hp.filter = f; hp.offset = 0; ns.RefreshUI()
  print("  --- filtre " .. f .. "  [" .. hp.heads[1].text .. " | " .. hp.heads[2].text .. " | " .. tostring(hp.heads[3].text) .. " | " .. tostring(hp.heads[4].text) .. "]")
  for _, r in ipairs(hp.rows) do
    if r._shown then print("     " .. (r.c1.text or "") .. " | " .. (r.c2.text or "") .. " | " .. (r.c3.text or "") .. " | " .. (r.c4.text or "") .. (r.btn._shown and ("  [" .. tostring(r.btn.text) .. "]") or "")) end
  end
  print("  " .. hp.total.text)
end
""")

step("FEATURES: client Kro revient (fidèle)", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
ns.InviteWhisperer("Kro")
""")
step("Garde du portail : Kro dans le groupe, pas payé", """
GROUP = {"Kro"}; fire("GROUP_ROSTER_UPDATE")
ns.CanPortal = function() return true end; ns.PortalID = function() return 11418 end; ns.SetPortal("UC")
local pb = TaxiServiceLLPortalButton
print("  bouton: " .. tostring(pb.text) .. "  type=" .. tostring(pb.attr.type) .. " type2=" .. tostring(pb.attr.type2))
pb.hooks.OnClick(pb, "LeftButton", false)
""")
step("Kro paie -> bouton normal", """
NPC = "Kro"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
local pb = TaxiServiceLLPortalButton
print("  bouton: " .. tostring(pb.text) .. "  type=" .. tostring(pb.attr.type) .. " type2=" .. tostring(pb.attr.type2))
""")
step("Réponses auto", """
ns.db.spot = "top of OG bank"; ns.db.spotZone = "Orgrimmar"
fire("CHAT_MSG_WHISPER", "how much for a port?", "Bob")
fire("CHAT_MSG_WHISPER", "where are you?", "Bob")
fire("CHAT_MSG_WHISPER", "how much?", "Bob")
""")
step("Annonce Commerce", """
GetChannelName = function(i) if i == 2 then return 2, "Commerce - Ville" end return 0 end
ns.PostAd()
print("  attente: " .. ns.AdWait())
""")
step("Groupe plein payé", """
for _, n in ipairs({"A1","A2","A3"}) do ns.InviteWhisperer(n) end
GROUP = {"Kro","A1","A2","A3"}; fire("GROUP_ROSTER_UPDATE")
for _, n in ipairs({"A1","A2","A3"}) do NPC = n; fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE) end
""")
step("Mode compact", """
ns.SetCompact(true)
print("  barre: " .. tostring(TaxiRideMini and TaxiRideMini.text.text))
""")
step("Export", """
ns.ExportHistory()
local t = TaxiRideExport.eb.text
local n = 0; for line in t:gmatch("[^" .. string.char(10) .. "]+") do n = n + 1; if n <= 4 then print("  " .. line) end end
print("  lignes: " .. n)
""")
step("FIX: groupe vide, caisse fermée par l'utilisateur", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
ns.cashHidden = true; ns.RefreshCashbox()
print("  caisse visible: " .. tostring(TaxiRideCashbox._shown))
""")
step("FIX: demande sans ville acceptée, Tom rejoint -> caisse s'ouvre", """
ns.AddChatRequest("Tom", nil, "Orgrimmar", nil, nil, "local")
GROUP = {"Tom"}; fire("GROUP_ROSTER_UPDATE")
print("  caisse visible: " .. tostring(TaxiRideCashbox._shown))
""" + dump)
step("FIX: Tom chuchote 'undercity pls'", """
fire("CHAT_MSG_WHISPER", "undercity pls", "Tom")
""" + dump)
step("FIX: Tom paie -> sa ligne disparaît de l'onglet Mage", """
print("  avant: req tom = " .. tostring(ns.req["chat:tom"] ~= nil))
NPC = "Tom"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
print("  après: req tom = " .. tostring(ns.req["chat:tom"] ~= nil))
""" + dump)
step("FIX: OK sur Lea (appel UC) -> sa ligne disparaît aussi", """
ns.AddChatRequest("Lea", "TB", "Orgrimmar", nil, nil, "local")
GROUP = {"Tom", "Lea"}; fire("GROUP_ROSTER_UPDATE")
for _, f in ipairs(frames) do if f.entry and f.entry.n == "Lea" and f._shown then f.ok.GetParent = function() return f end; f.ok.scripts.OnClick(f.ok) end end
print("  req lea = " .. tostring(ns.req["chat:lea"] ~= nil))
""" + dump)
step("HIST: Zed part sans payer -> avertissement auto", """
ns.InviteWhisperer("Zed Ombre"); GROUP = {"Zed Ombre"}; fire("GROUP_ROSTER_UPDATE")
ns.LedgerPortal("OG"); GROUP = {}; fire("GROUP_ROSTER_UPDATE")
""")
step("HIST: Zed revient", """
ns.InviteWhisperer("Zed Ombre")
""")
step("HIST: onglet, recherche 'omb', pages, filtre bannis/avertis", """
for _, n in ipairs({"B1","B2","B3","B4","B5","B6","B7","B8","B9","B10","B11","B12","B13","B14","B15","B16","B17","B18","B19","B20","B21","B22","B23","B24","B25"}) do ns.LedgerAdd(n, "UC") end
local hp; for _, fr in ipairs(frames) do if fr.fbtn then hp = fr end end
ns.OpenTab("hist"); hp.filter = "all"; hp.page = 1; ns.RefreshUI()
print("  tous: page " .. hp.pageText.text .. "  next=" .. tostring(hp.next.enabled))
hp.search = "omb"; hp.page = 1; ns.RefreshUI()
for _, r in ipairs(hp.rows) do if r._shown then print("     " .. r.c2.text .. " | " .. r.c3.text .. " | " .. r.c4.text .. "  [" .. tostring(r.wbtn.text) .. "] [" .. tostring(r.btn.text) .. "]") end end
-- ban him from the history
for _, r in ipairs(hp.rows) do if r._shown and r.key == "zed ombre" then r.btn.GetParent = function() return r end; r.btn.scripts.OnClick(r.btn); break end end
hp.search = ""; hp.filter = "ban"; hp.page = 1; ns.RefreshUI()
print("  [" .. hp.heads[1].text .. " | " .. hp.heads[2].text .. " | " .. hp.heads[3].text .. "]")
for _, r in ipairs(hp.rows) do if r._shown then print("     " .. r.c1.text .. " | " .. r.c2.text .. " | " .. r.c3.text .. "  [" .. tostring(r.wbtn.text) .. "] [" .. tostring(r.btn.text) .. "]") end end
print("  " .. hp.total.text)
""")
step("NOMS: demande chat 'Kael Voss' -> UC, le groupe dit Kael + Voss", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
print("  Base(Kael-Voss)=" .. ns.Base("Kael-Voss") .. "  Base(Elra Nova-Some Realm 4 PvP)=" .. ns.Base("Elra Nova-Some Realm 4 PvP") .. "  Whisperable(Kael-Voss)=" .. ns.Whisperable("Kael-Voss"))
ns.AddChatRequest("Kael Voss", "UC", "Orgrimmar", nil, nil, "local")
GROUP = {"Kael-Voss"}; fire("GROUP_ROSTER_UPDATE")
print("  InGroup('Kael Voss') = " .. tostring(ns.InGroup("Kael Voss")))
""" + dump)
step("NOMS: Kael paie (l'échange dit Kael + Voss)", """
NPC = "Kael-Voss"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
print("  demande encore dans l'onglet Mage: " .. tostring(ns.req["chat:kael voss"] ~= nil))
local n = 0; for _, e in ipairs(ns.db.ledger) do if e.k:find("kael") then n = n + 1 end end
print("  entrées Kael dans l'historique: " .. n)
""" + dump)
step("VILLES: portail UC avec Bag (TB), Ken (UC), Kim (?)", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
ns.AddChatRequest("Bag Uette", "TB", "Orgrimmar", nil, nil, "local")
ns.AddChatRequest("Ken Ji", "UC", "Orgrimmar", nil, nil, "local")
ns.InviteWhisperer("Kim")
GROUP = {"Bag-Uette", "Ken-Ji", "Kim"}; fire("GROUP_ROSTER_UPDATE")
ns.LedgerPortal("UC")
for _, n in ipairs({"Bag Uette", "Ken Ji", "Kim"}) do local e = ns.LedgerFind(n); print("  " .. n .. " -> " .. tostring(e.dest) .. "  portail pris: " .. tostring(e.portaled)) end
""")
step("FUSION sur une copie de tes vraies données", """
local env = {}
TaxiServiceLLDB_saved = nil
local fh = io.open("sv_copy.lua"); if not fh then print("  (pas de sv_copy.lua : étape sautée)") return end
local chunk = load(fh:read("a"), "sv", "t", env); chunk()
ns.db.ledger = env.TaxiServiceLLDB.ledger
local before = #ns.db.ledger
for _, fr in ipairs(frames) do local h = fr.scripts.OnEvent; if h then pcall(h, fr, "PLAYER_LOGIN") end end
print("  lignes: " .. before .. " -> " .. #ns.db.ledger)
for i = 1, 14 do local e = ns.db.ledger[i]; print("  " .. os.date("%H:%M", e.t) .. "  " .. e.n .. "  dest=" .. tostring(e.dest) .. "  payé=" .. tostring(e.paid) .. "  parti=" .. tostring(e.left ~= nil)) end
""")

step("AVERTI: Zed Ombre (averti) rejoint le groupe", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
ns.db.blacklist["zed ombre"] = nil
ns.Warn("Zed Ombre", true)
ns.InviteWhisperer("Zed Ombre")
GROUP = {"Zed-Ombre"}; fire("GROUP_ROSTER_UPDATE")
for _, f in ipairs(frames) do if f.entry and f.entry.n == "Zed Ombre" and f._shown then print("  fond rouge: " .. tostring(f.warnBg._shown)) end end
""" + dump)
step("AVERTI: Zed paie", """
NPC = "Zed-Ombre"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
for _, f in ipairs(frames) do if f.entry and f.entry.n == "Zed Ombre" and f._shown then print("  fond rouge: " .. tostring(f.warnBg._shown)) end end
""" + dump)
step("STONARD", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
ns.db.scanChat = true; ns.DriverActive = function() return true end
local function count() local n = 0; for _ in pairs(ns.req) do n = n + 1 end; return n end
for _, m in ipairs({"WTB portal Stonard", "wtb port org to stonard", "LF mage port stonnard pls", "anyone port to theramore?", "WTB port UC", "lf port tb, im in valley of strength"}) do
  local before = count()
  fire("CHAT_MSG_CHANNEL", m, "Pla" .. #m, "", "", "", "", 2, 0, "", "", 0, "")
  print("  " .. m .. "  -> demande créée: " .. tostring(count() > before))
end
fire("CHAT_MSG_WHISPER", "can u port me to stonard?", "Wisp")
print("  whisper stonard -> demande créée: " .. tostring(ns.req["chat:wisp"] ~= nil))
""")
step("DETTE: Rob part sans payer 2 fois", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
for i = 1, 2 do
  ns.InviteWhisperer("Rob Hood"); invitedAtReset = true
  GROUP = {"Rob-Hood"}; fire("GROUP_ROSTER_UPDATE"); ns.LedgerPortal("UC")
  GROUP = {}; fire("GROUP_ROSTER_UPDATE")
  NOW = NOW + 20
end
print("  avertissements: " .. ns.WarnCount("Rob Hood") .. "  dette: " .. tostring(ns.HasDebt("Rob Hood")))
""")
step("DETTE: Rob envoie 50s par courrier (1 voyage sur 2)", """
GetInboxHeaderInfo = function(i) return nil, nil, "Rob Hood", "sorry", 5000, 0, 30, false, false, false end
TakeInboxMoney(1)
print("  avertissements: " .. ns.WarnCount("Rob Hood") .. "  dette: " .. tostring(ns.HasDebt("Rob Hood")))
""")
step("DETTE: Rob paie le reste par échange, hors groupe", """
NPC = "Rob-Hood"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
print("  avertissements: " .. ns.WarnCount("Rob Hood") .. "  dette: " .. tostring(ns.HasDebt("Rob Hood")))
""")
step("DETTE: Max averti à la main (sans voyage) envoie 1g par courrier", """
ns.Warn("Max Payne", true)
GetInboxHeaderInfo = function(i) return nil, nil, "Max Payne", "", 10000, 0, 30, false, false, false end
TakeInboxMoney(2)
print("  avertissements Max: " .. ns.WarnCount("Max Payne"))
GetInboxHeaderInfo = function(i) return nil, nil, "Auction House", "", 90000, 0, 30, false, false, false end
TakeInboxMoney(3)
""")

step("NOUVEAU: session — 3 clients, groupe, paiements, portail", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE"); KICKS = {}
ns.PortalID = function(k) return ns.DEST[k].portal end
ns.SessionStart(true)
ns.AddChatRequest("Neo Anders", "UC", "Orgrimmar", nil, nil, "local")
ns.AddChatRequest("Tri Nity", "TB", "Orgrimmar", nil, nil, "local")
ns.AddChatRequest("Mor Pheus", nil, "Orgrimmar", nil, nil, "local")
GROUP = {"Neo-Anders", "Tri-Nity", "Mor-Pheus"}; fire("GROUP_ROSTER_UPDATE")
for _, n in ipairs({"Neo-Anders", "Mor-Pheus"}) do NPC = n; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
  fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE) end
fire("CHAT_MSG_PARTY", "uc pls", "Mor Pheus")
ns.RefreshCashbox()
print("  caisse: " .. TaxiRideCashbox.sec1.text .. "   bouton portail sur: " .. tostring(ns.portalKey))
""")
step("NOUVEAU: portail UC lancé (début + fin)", """
local id = ns.DEST["UC"].portal
fire("UNIT_SPELLCAST_START", "player", "x", id)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", id)
print("  retirés du groupe: " .. table.concat(KICKS, ", ") .. "   groupe: " .. table.concat(GROUP, ", "))
fire("GROUP_ROSTER_UPDATE"); ns.RefreshCashbox()
print("  caisse: " .. TaxiRideCashbox.sec1.text .. "   bouton portail sur: " .. tostring(ns.portalKey))
""")
step("NOUVEAU: groupe plein, une demande attend", """
GROUP = {"Tri-Nity", "X1", "X2", "X3"}; fire("GROUP_ROSTER_UPDATE")
ns.AddChatRequest("Wai Ting", "UC", "Orgrimmar", nil, nil, "local")
""")
step("NOUVEAU: questions + hors service", """
fire("CHAT_MSG_WHISPER", "how much?", "Q1")
fire("CHAT_MSG_WHISPER", "where r u", "Q1")
ns.SetDuty(false)
""")
step("CLIENTS: Ana Lyse prend 2 TP et achète 120 eaux", """
ns.SetDuty(true, true)
GROUP = {}; fire("GROUP_ROSTER_UPDATE"); KICKS = {}
for i = 1, 2 do
  ns.AddChatRequest("Ana Lyse", "UC", "Orgrimmar", nil, nil, "local")
  GROUP = {"Ana-Lyse"}; fire("GROUP_ROSTER_UPDATE")
  NPC = "Ana-Lyse"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
  fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
  ns.LedgerPortal("UC")
  GROUP = {}; fire("GROUP_ROSTER_UPDATE")
  ns.req["chat:ana lyse"] = nil
end
-- water: 120 waters for 1g
ns.CanSellWater = function() return true end
NPC = "Ana-Lyse"
GetTradePlayerItemLink = function(i) if i == 1 then return "item:8079:" end end
GetTradePlayerItemInfo = function(i) return nil, nil, 120 end
GetTargetTradeMoney = function() return 10000 end
fire("TRADE_SHOW"); fire("TRADE_PLAYER_ITEM_CHANGED"); fire("TRADE_ACCEPT_UPDATE", 1, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
local st = ns.PlayerStats("Ana Lyse")
print("  stats: TP=" .. st.portals .. " eau=" .. st.water .. " payé=" .. st.paid .. " impayés=" .. st.unpaid)
local hp; for _, fr in ipairs(frames) do if fr.fbtn then hp = fr end end
ns.OpenTab("hist"); hp.filter = "clients"; hp.page = 1; hp.search = ""; ns.RefreshUI()
print("  [" .. hp.heads[1].text .. " | " .. hp.heads[2].text .. " | " .. hp.heads[3].text .. " | " .. hp.heads[4].text .. "]")
local n = 0
for _, r in ipairs(hp.rows) do if r._shown and n < 6 then n = n + 1; print("     " .. r.c1.text .. " | " .. r.c2.text .. " | " .. r.c3.text .. " | " .. r.c4.text) end end
GameTooltip.AddLine = function(_, a) print("     bulle: " .. tostring(a)) end
GameTooltip.AddDoubleLine = function(_, a, b) print("     bulle: " .. tostring(a) .. " = " .. tostring(b)) end
for _, r in ipairs(hp.rows) do if r._shown and r.key == "ana lyse" then r.scripts.OnEnter(r) end end
""")
step("MAGE: 'inv' chuchoté par un mage", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE"); KICKS = {}
GetPlayerInfoByGUID = function(g) if g == "G-MAGE" then return "Mage", "MAGE" end return "Guerrier", "WARRIOR" end
fire("CHAT_MSG_WHISPER", "inv", "Jai Na", "", "", "", "", 0, 0, "", 0, 0, "G-MAGE")
""")
step("MAGE: demande 'port uc pls' chuchotée par un mage", """
fire("CHAT_MSG_WHISPER", "port uc pls", "Kel Thuz", "", "", "", "", 0, 0, "", 0, 0, "G-MAGE")
print("  demande dans la liste: " .. tostring(ns.req["chat:kel thuz"] ~= nil) .. "  invitée: " .. tostring(ns.req["chat:kel thuz"] and ns.req["chat:kel thuz"].taken ~= nil))
""")
step("MAGE: un mage 60 rejoint quand même (demande prise par l'addon)", """
ns.AddChatRequest("Ant Onidas", "UC", "Orgrimmar", nil, nil, "local")
CLS = { ["Ant-Onidas"] = {"MAGE", 60} }
UnitClass = function(u) local i = tonumber((u or ""):match("party(%d)")); local g = i and GROUP[i]; local c = g and CLS[g]; if c then return "Mage", c[1] end return "Guerrier", "WARRIOR" end
UnitLevel = function(u) local i = tonumber((u or ""):match("party(%d)")); local g = i and GROUP[i]; local c = g and CLS[g]; return c and c[2] or 50 end
GROUP = {"Ant-Onidas"}; fire("GROUP_ROSTER_UPDATE")
print("  retirés: " .. table.concat(KICKS, ", ") .. "   demande encore là: " .. tostring(ns.req["chat:ant onidas"] ~= nil))
""")
step("CAPITALES", """
print("  " .. ns.Line("castStart", { city = "Undercity", tag = ns.TagEN("UC") }) .. "  |  " .. ns.Line("ask", { list = ns.TagList() }) .. "  |  route: " .. ns.TAG.OG .. " » " .. ns.TAG.UC)
""")
step("MEME VILLE: je suis à Orgrimmar", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
print("  ma ville: " .. tostring(ns.MyCity()))
local function count() local n = 0; for _ in pairs(ns.req) do n = n + 1 end; return n end
for i, m in ipairs({"WTB to OG", "WTB port UC -> OG", "LF mage port org", "WTB port UC", "wtb portal thunder bluff"}) do
  local before = count()
  fire("CHAT_MSG_CHANNEL", m, "Ville" .. i, "", "", "", "", 2, 0, "", "", 0, "")
  print("  " .. m .. "  -> demande créée: " .. tostring(count() > before))
end
fire("CHAT_MSG_WHISPER", "port to org pls", "Wisp Two")
print("  chuchotement org -> demande: " .. tostring(ns.req["chat:wisp two"] ~= nil))
""")
step("V2: personne qui ne vient pas (90 s)", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE"); KICKS = {}
local saved = C_Timer.After
local pendingT = {}
C_Timer.After = function(d, f) if d >= 60 then pendingT[#pendingT + 1] = f else f() end end
ns.AddChatRequest("Gho Stly", "TB", "Orgrimmar", nil, nil, "local")
print("  invité: " .. tostring(ns.req["chat:gho stly"] and ns.req["chat:gho stly"].taken ~= nil))
for _, f in ipairs(pendingT) do f() end
C_Timer.After = saved
print("  demande encore là: " .. tostring(ns.req["chat:gho stly"] ~= nil) .. "  annulé: " .. table.concat(KICKS, ","))
local e = ns.LedgerFind("Gho Stly"); print("  historique: noShow=" .. tostring(e and e.noShow))
""")
step("V2: c'est moi ? (nom court / long / GUID)", """
UnitGUID = function() return "G-ME" end
print("  'Moi'=" .. tostring(ns.IsMe("Moi")) .. "  'Moi La'=" .. tostring(ns.IsMe("Moi La")) .. "  'Moira'=" .. tostring(ns.IsMe("Moira")) .. "  guid=" .. tostring(ns.IsMe("X", "G-ME")))
""")
step("V2: langues", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
local tests = { {"Fra Nck", "salut, un portail pour fossoyeuse svp"}, {"Han Sel", "hallo, portal nach uc bitte"},
  {"Jua Nito", "hola, portal a uc por favor"}, {"Iva Nov", "портал в uc пожалуйста"}, {"Jo Hn", "wtb port uc pls"} }
for _, t in ipairs(tests) do fire("CHAT_MSG_WHISPER", t[2], t[1], "", "", "", "", 0, 0, "", 0, 0, "G-X") end
for _, t in ipairs(tests) do print("  " .. t[1] .. " -> " .. tostring(ns.LangOf(t[1]))) end
print("  faq fr: " .. ns.Line("faqPrice", { silver = 50, waterSilver = 100, list = "OG/UC/TB", to = "Fra Nck" }))
""")
step("V2: onglet Mage (cartes) + Stats jours + Clients (cache)", """
ns.OpenTab("mage")
local mp; for _, fr in ipairs(frames) do if fr.dutyBtn then mp = fr end end
print("  en-tête: [" .. tostring(mp.dutyBtn.text) .. "]  " .. tostring(mp.status.text))
ns.db.stats[date("%Y-%m-%d")] = { trips = 12, copper = 61000, water = 240 }
ns.db.stats[date("%Y-%m-%d", time() - 86400)] = { trips = 30, copper = 155000, water = 0 }
local sp; for _, fr in ipairs(frames) do if fr.dayBars then sp = fr end end
ns.OpenTab("stats"); sp.metric = "days"; ns.RefreshUI()
print("  stats: " .. tostring(sp.best.text)); print("  " .. tostring(sp.total.text))
local t0 = os.clock()
local hp; for _, fr in ipairs(frames) do if fr.fbtn then hp = fr end end
ns.OpenTab("hist"); hp.filter = "clients"; hp.search = ""; hp.page = 1
for i = 1, 20 do ns.RefreshUI() end
print(string.format("  20 rafraîchissements Clients: %.1f ms", (os.clock() - t0) * 1000))
""")
step("V2: cartes de l'onglet Mage", """
ns.req = {}
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
local saved = C_Timer.After; C_Timer.After = function(d, f) if d < 60 then f() end end
ns.classOf["nou veau"] = "PRIEST"
ns.db.autoInvite = false
ns.AddChatRequest("Nou Veau", "TB", "Orgrimmar", nil, nil, "local")
ns.db.autoInvite = true
ns.AddChatRequest("Pay Eur", "UC", "Orgrimmar", nil, nil, "local")
ns.AddChatRequest("Pas Paye", "UC", "Orgrimmar", nil, nil, "local")
GROUP = {"Pay-Eur", "Pas-Paye"}; fire("GROUP_ROSTER_UPDATE")
NPC = "Pay-Eur"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
RAID_CLASS_COLORS = { PRIEST = { colorStr = "ffffffff" } }
ns.OpenTab("mage"); ns.RefreshUI()
for _, fr in ipairs(frames) do
  if fr.bar and fr.icon and fr.l1 and fr._shown and fr.id then
    local c = fr.bar.color or {}
    print("     " .. tostring(fr.l1.text) .. "   | icône: " .. tostring(fr.icon.tex) .. "   | barre: " .. tostring(fr.bar.rgb))
  end
end
C_Timer.After = saved
""")
step("RAID: groupe plein, une 5e demande arrive", """
ns.req = {}
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
local saved = C_Timer.After; C_Timer.After = function(d, f) if d < 60 then f() end end
RAID = false
IsInRaid = function() return RAID end
ConvertToRaid = function() RAID = true; print("  >> ConvertToRaid()") end
local oldName = UnitName
UnitName = function(u)
  local i = tonumber((u or ""):match("^raid(%d+)$"))
  if i then if i == #GROUP + 1 then return "Moi" end local g = GROUP[i]; if g then local n, r = g:match("^([^%-]+)%-?(.*)$"); return n, r end return nil end
  return oldName(u)
end
UnitIsUnit = function(a, b) return b == "player" and a == "raid" .. (#GROUP + 1) end
GROUP = {"R1", "R2", "R3", "R4"}; fire("GROUP_ROSTER_UPDATE")
ns.AddChatRequest("Cin Quieme", "UC", "Orgrimmar", nil, nil, "local")
print("  raid: " .. tostring(RAID) .. "   5e invité: " .. tostring(ns.req["chat:cin quieme"] and ns.req["chat:cin quieme"].taken ~= nil))
C_Timer.After = saved
""")
step("GUILDE: Lyr Ia (WaR LegenD) demande UC et rejoint", """
ns.req = {}; RAID = false
GROUP = {}; fire("GROUP_ROSTER_UPDATE"); KICKS = {}
local saved = C_Timer.After; C_Timer.After = function(d, f) if d < 60 then f() end end
GUILD = { ["Lyr-Ia"] = "WaR LegenD", ["Bob-Lee"] = "Les Autres" }
GetGuildInfo = function(u) local i = tonumber((u or ""):match("party(%d)")); local g = i and GROUP[i]; return g and GUILD[g] end
ns.AddChatRequest("Lyr Ia", "UC", "Orgrimmar", nil, nil, "local")
GROUP = {"Lyr-Ia"}; fire("GROUP_ROSTER_UPDATE")
local e = ns.LedgerFind("Lyr Ia")
print("  guilde: " .. tostring(e and e.guild) .. "  gratuit: " .. tostring(e and e.free) .. "  demande encore dans l'onglet Mage: " .. tostring(ns.req["chat:lyr ia"] ~= nil))
print("  pas payés dans le groupe: " .. #ns.UnpaidInGroup())
""" + dump)
step("GUILDE: elle revient plus tard, sa guilde est connue avant l'invitation", """
GROUP = {}; fire("GROUP_ROSTER_UPDATE"); ns.req = {}
ns.AddChatRequest("Lyr Ia", "TB", "Orgrimmar", nil, nil, "local")
""")
step("GUILDE: Qui ? sur un mage 60 d'une autre guilde", """
ns.req = {}
ns.db.autoInvite = false
ns.AddChatRequest("Mag Ister", "UC", "Orgrimmar", nil, nil, "local")
C_FriendList = { SendWho = function(f) print("  >> /who " .. f) end, SetWhoToUi = function() end,
  GetNumWhoResults = function() return 1 end,
  GetWhoInfo = function(i) return { fullName = "Mag Ister", fullGuildName = "Les Autres", level = 60, filename = "MAGE" } end }
ns.WhoLookup("Mag Ister")
fire("WHO_LIST_UPDATE")
ns.db.autoInvite = true
ns.AutoInvite(ns.req["chat:mag ister"])
print("  invité: " .. tostring(ns.req["chat:mag ister"].taken ~= nil))
""")
step("GUILDE: eau demandée par Lyr Ia", """
ns.CanSellWater = function() return true end
fire("CHAT_MSG_WHISPER", "wtb water", "Lyr Ia", "", "", "", "", 0, 0, "", 0, 0, "G-X")
C_Timer.After = function(_, f) f() end
""")
step("ATTENTE: 3 pour UC, 1 a payé", """
ns.req = {}; RAID = false; ns.raidByMe = nil
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
local saved = C_Timer.After; C_Timer.After = function(d, f) if d < 60 then f() end end
GUILD = {}
NOW = NOW + 100
ns.cashHidden = true   -- the cash box closed: the line must go anyway
for _, n in ipairs({"Ama Ra", "Bel Le", "Cyr Il"}) do ns.AddChatRequest(n, "UC", "Orgrimmar", nil, nil, "local") end
GROUP = {"Ama-Ra", "Bel-Le", "Cyr-Il"}; fire("GROUP_ROSTER_UPDATE")
NPC = "Ama-Ra"; GetTradePlayerItemLink = function() end; GetTargetTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
ns.RefreshCashbox()
C_Timer.After = saved
""")
step("PLEIN: 5 dans le groupe, option raid", """
local saved = C_Timer.After; C_Timer.After = function(d, f) if d < 60 then f() end end
RAID = false; ns.raidByMe = nil; ns.db.autoRaid = true
GROUP = {"Ama-Ra", "Bel-Le", "Cyr-Il", "Dan Te"}; fire("GROUP_ROSTER_UPDATE")
print("  raid: " .. tostring(RAID) .. "  en service: " .. tostring(ns.db.onDuty))
C_Timer.After = saved
""")
step("PLEIN: 5 dans le groupe, sans raid -> pause puis reprise", """
local saved = C_Timer.After; C_Timer.After = function(d, f) if d < 60 then f() end end
RAID = false; ns.raidByMe = nil; ns.db.autoRaid = false; ns.db.onDuty = true
GROUP = {"Ama-Ra", "Bel-Le", "Cyr-Il", "Dan Te"}; fire("GROUP_ROSTER_UPDATE")
print("  en service: " .. tostring(ns.db.onDuty))
GROUP = {"Ama-Ra", "Bel-Le", "Cyr-Il"}; fire("GROUP_ROSTER_UPDATE")
print("  en service: " .. tostring(ns.db.onDuty))
ns.db.autoRaid = true
C_Timer.After = saved
""")
step("WARN: Vic Tor part sans payer, revient, puis Avertir depuis l'historique", """
ns.req = {}; RAID = false
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
C_Timer.After = function(d, f) if d < 60 then f() end end
NOW = NOW + 200
ns.AddChatRequest("Vic Tor", "UC", "Orgrimmar", nil, nil, "local")
GROUP = {"Vic-Tor"}; fire("GROUP_ROSTER_UPDATE"); ns.LedgerPortal("UC")
GROUP = {}; fire("GROUP_ROSTER_UPDATE")
print("  -- il revient")
ns.req = {}; ns.muted = {}
ns.AddChatRequest("Vic Tor", "TB", "Orgrimmar", nil, nil, "local")
print("  -- un clic sur le bouton de l'historique")
local hp; for _, fr in ipairs(frames) do if fr.fbtn then hp = fr end end
ns.OpenTab("hist"); hp.filter = "all"; hp.search = "vic"; hp.page = 1; ns.RefreshUI()
for _, r in ipairs(hp.rows) do if r._shown and r.key == "vic tor" then
  r.wbtn.GetParent = function() return r end
  ns.RefreshUI(); print("  bouton: " .. tostring(r.wbtn.text))
  r.wbtn.scripts.OnClick(r.wbtn)   -- "Prévenir": the message goes
  ns.RefreshUI(); print("  bouton: " .. tostring(r.wbtn.text))
  break end end
""")
