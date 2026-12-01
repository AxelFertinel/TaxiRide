-- Taxi Ride - LindaLuna : core (network, rider client, mage client, trades)
local ADDON, ns = ...
local L = ns.L

ns.VERSION = "0.1.6"
ns.PREFIX = "TaxiSvcLL"          -- addon message prefix (max 16 chars)
ns.NET = nil                     -- hidden custom channel, one per faction (set at login)
ns.SIGN = "Might Luna guide you forward, always."

-- Capitals of both factions. Spell IDs are the Classic ones; names come from the client when known.
-- Keys: what players type in chat (EN, FR, DE, IT, ES and the usual shortcuts).
ns.DEST = {
  SW = { faction = "Alliance", portal = 10059, tele = 3561,
         keys = { "stormwind", "hurlevent", "sturmwind", "roccavento", "ventormenta", "%f[%w]sw%f[%W]",
                  "storm%s+wind", "%f[%w]stormw", "hurle%s+vent", "%f[%w]storm%f[%W]" } },
  IF = { faction = "Alliance", portal = 11416, tele = 3562,
         keys = { "ironforge", "forgefer", "eisenschmiede", "forgiardente", "forjaz", "iron%s+forge", "%f[%w]ironf",
                  "forge%s+fer",
                  "to if%f[%W]", "port if%f[%W]", "portal if%f[%W]", "tp if%f[%W]", "%f[%w]if[%s%?!%.]*$" } },
  DN = { faction = "Alliance", portal = 11419, tele = 3565,
         keys = { "darnassus", "%f[%w]darn%f[%W]", "%f[%w]darna%f[%W]", "%f[%w]darnas" } },
  OG = { faction = "Horde", portal = 11417, tele = 3567,
         keys = { "orgrimmar", "%f[%w]orgri%f[%W]", "%f[%w]org%f[%W]", "%f[%w]og%f[%W]", "%f[%w]orgrim",
                  "%f[%w]orgr%f[%W]", "%f[%w]ogri", "%f[%w]orgi", "%f[%w]orgim", "%f[%w]ogrim" } },
  UC = { faction = "Horde", portal = 11418, tele = 3563,
         keys = { "undercity", "fossoyeuse", "unterstadt", "sepulcra", "entrañas", "%f[%w]uc%f[%W]",
                  "under%s*ci?t", "%f[%w]under%s*c%f[%W]", "%f[%w]undrcity", "%f[%w]fosso" } },
  TB = { faction = "Horde", portal = 11420, tele = 3566,
         keys = { "thunder bluff", "thunderbluff", "pitons", "donnerfels", "picco del tuono", "cima del trueno",
                  "%f[%w]tb%f[%W]", "thunder%s*bluf", "%f[%w]thunder%f[%W]", "%f[%w]bluff%f[%W]", "%f[%w]piton%f[%W]", "%f[%w]thund", "%f[%w]tunder" } },
}
ns.ALL = { "SW", "IF", "DN", "OG", "UC", "TB" }
-- The capitals by map (Classic uiMapIDs): where a rider stands, whatever the language of his client.
ns.CITY_MAP = { [1453] = "SW", [1455] = "IF", [1457] = "DN", [1454] = "OG", [1458] = "UC", [1456] = "TB" }
-- Short names, as portal sellers write them in Trade (the same in every language).
ns.TAG = { SW = "SW", IF = "IF", DN = "DN", OG = "OG", UC = "UC", TB = "TB" }
ns.ORDER = {}   -- the three capitals of the player's faction (set at login)

-- Called at login: the player's faction decides the cities and the network.
function ns.SetupFaction()
  local f = UnitFactionGroup("player")
  if f ~= "Alliance" and f ~= "Horde" then return false end
  ns.faction = f
  ns.NET = (f == "Horde") and "TaxiRideLLH" or "TaxiRideLLA"
  ns.ORDER = {}
  for _, k in ipairs(ns.ALL) do if ns.DEST[k].faction == f then ns.ORDER[#ns.ORDER + 1] = k end end
  return true
end

ns.req = {}      -- mage client: calls received, by id
ns.mages = {}    -- rider client: mages on duty seen on the network
ns.my = nil      -- rider client: my current call
ns.declined = {} -- mage client: calls answered "No", by id
ns.muted = {}    -- mage client: riders muted after a "No", name -> until (GetTime)
ns.lowTip = {}   -- mage client: rider -> tip judged too low (calls at that tip or less stay away)
ns.offers = {}   -- rider client: prices proposed by mages for my call, by mage name

local SEP = "~"
local REQUEST_TTL = 600   -- seconds without news before a call disappears
local NO_SHOW = 90        -- seconds to accept an invite
local MAGE_TTL = 180
local AFK_PAUSE = 600     -- "Busy / AFK": off duty for 10 minutes
local OFFER_TTL = 60      -- a price proposed by a mage waits one minute for the rider's answer

local defaults = {
  tab = nil, onDuty = true, scanChat = true, sound = true, autoAccept = true, autoInvite = true, autoPickup = true, freeGuilds = "WaR LegenD", portalPrice = 50, pickupPrice = 100, water = true, waterPrice = 100, tip = 0,
  pauseInstances = true, muteAfterNo = true, fromHere = false, winScale = 0.85, winAlpha = 1, nearbyPopup = true, showDrivers = true, lunaButton = false, lunaSize = 32, lunaPos = nil,
  minimap = { angle = 210, hide = false }, pos = nil,
  stats = {}, blacklist = {}, reports = {}, warned = {}, msgs = {},
  thanks = { last = "", since = 0, trips = 0 },
}

-- ---------------------------------------------------------------- helpers
local function secret(v) return issecretvalue and issecretvalue(v) or false end
ns.IsSecret = secret

-- Is the author of a chat message a mage? (GUID given with the message.) A mage sells water and
-- portals, he never buys them: his messages are ads, never calls.
-- players seen as mages in chat (their class comes with the message): a mage of level 40+ opens
-- his own portals, so a mage is never invited automatically (his call stays in the list, Accept by hand)
ns.mageAuthors = {}
-- Am I the author? By the GUID of the message when there is one (sure), else by the name: the game may
-- give me "Elra" while the chat writes "Elra Nova".
function ns.IsMe(name, guid)
  if guid and not secret(guid) and UnitGUID and guid == UnitGUID("player") then return true end
  if type(name) ~= "string" or secret(name) then return false end
  if ns.Same(name, ns.Me()) then return true end
  local me, k = ns.Key(ns.Me()), ns.Key(name)
  return me ~= "?" and k:sub(1, #me + 1) == me .. " "
end
-- guilds: known when the player is in my group (or after a "Who?"); some guilds ride for free
ns.guildOf = {}
function ns.IsFreeGuild(g)
  if type(g) ~= "string" or g == "" or secret(g) then return false end
  g = g:lower():gsub("^%s+", ""):gsub("%s+$", "")
  for part in ((ns.db and ns.db.freeGuilds) or ""):gmatch("[^,]+") do
    if part:lower():gsub("^%s+", ""):gsub("%s+$", "") == g then return true end
  end
  return false
end
function ns.GuildOf(name)
  if type(name) ~= "string" or secret(name) then return nil end
  local g = ns.guildOf[ns.Key(name)]
  if g then return g end
  local e = ns.LedgerFind and ns.LedgerFind(name)
  return e and e.guild
end
function ns.IsFreeName(name) return ns.IsFreeGuild(ns.GuildOf(name)) end
-- the class of the players seen in chat (name colour in the Mage tab)
ns.classOf = {}
function ns.SetClassFromGUID(name, guid)
  if not guid or secret(guid) or guid == "" or not GetPlayerInfoByGUID or type(name) ~= "string" then return end
  local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
  if ok and type(class) == "string" and not secret(class) then ns.classOf[ns.Key(name)] = class end
end
-- the language a player writes in (answers in his language): fr, de, es, ru, or nil = English
ns.langOf = {}
local LANG_WORDS = {
  fr = { "svp", "stp", "merci", "bonjour", "salut", "%f[%a]slt%f[%A]", "s'il", "%f[%a]je%f[%A]", "%f[%a]tu%f[%A]",
         "%f[%a]vers%f[%A]", "%f[%a]pour%f[%A]", "%f[%a]eau%f[%A]", "portail", "%f[%a]oui%f[%A]", "%f[%a]moi%f[%A]" },
  de = { "bitte", "danke", "hallo", "%f[%a]ich%f[%A]", "%f[%a]nach%f[%A]", "wasser", "brauche", "kannst", "%f[%a]mir%f[%A]",
         "%f[%a]und%f[%A]", "%f[%a]bin%f[%A]" },
  es = { "por favor", "porfa", "gracias", "hola", "necesito", "%f[%a]agua%f[%A]", "puedes", "quiero", "%f[%a]para%f[%A]",
         "%f[%a]donde%f[%A]", "%f[%a]vale%f[%A]" },
}
function ns.SetLang(name, msg)
  if type(name) ~= "string" or type(msg) ~= "string" or secret(name) or secret(msg) then return end
  local m, best, bestN = msg:lower(), nil, 0
  -- Cyrillic letters, looked for in the original text (lower() may change bytes above 127)
  if msg:find("[\208\209][\128-\191]") then best, bestN = "ru", 9 end
  for lang, words in pairs(LANG_WORDS) do
    local n = 0
    for _, w in ipairs(words) do if m:find(w) then n = n + 1 end end
    if n > bestN then best, bestN = lang, n end
  end
  if best then ns.langOf[ns.Key(name)] = best end
end
function ns.LangOf(name) return type(name) == "string" and ns.langOf[ns.Key(name)] or nil end
-- Mages and portal/water sellers ("WTS Mage Portals..."): never invited by the addon.
-- Kept between sessions in ns.db.mages (removed by hand with /taxi mage <name>).
function ns.MarkMage(name, why)
  if type(name) ~= "string" or secret(name) then return end
  local k = ns.Key(name)
  ns.mageAuthors[k] = true
  if ns.db then
    ns.db.mages = ns.db.mages or {}
    if not ns.db.mages[k] then ns.db.mages[k] = { n = ns.Short(name), d = date("%d/%m/%Y"), why = why or "mage" } end
  end
end
function ns.IsMageName(name)
  if type(name) ~= "string" or secret(name) then return false end
  local k = ns.Key(name)
  return ns.mageAuthors[k] == true or (ns.db and ns.db.mages and ns.db.mages[k] ~= nil) or false
end
function ns.UnmarkMage(name)
  if type(name) ~= "string" then return false end
  local k = ns.Key(name)
  local was = ns.IsMageName(name)
  ns.mageAuthors[k] = nil
  if ns.db and ns.db.mages then ns.db.mages[k] = nil end
  return was
end
function ns.IsMageGUID(guid)
  if not guid or secret(guid) or guid == "" or not GetPlayerInfoByGUID then return false end
  local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
  return ok and class == "MAGE"
end
-- Sellers' ads: "Mage Water and Portals for a tip", "porting to all cities, pst", "/w me".
local AD = { "for a? ?tips?%f[%W]", "for tip", "%f[%w]pst%f[%W]", "/w me", "/w%s+%a+ for", "whisper me", "%f[%w]w me%f[%W]",
  "porting", "port service", "portal service", "taxi service", "water service", "open portals", "opening portals",
  "portals? to all", "all cities", "any city", "anywhere", "for donations?", "donation", "water and portals?",
  "portals? and water", "portals? & water", "water & portals?", "water for", "pour un pourboire", "contre un pourboire",
  "pour pourboire", "mpv", "/w moi", "chuchotez", "per una mancia", "offro", "offering" }
function ns.IsAd(msg)
  for _, p in ipairs(AD) do if msg:find(p) then return true end end
  return false
end
-- Items with "water" in their name ("[Essence of Water]", "Elemental Water", "Elixir of Water Breathing"):
-- not mage water, not a water seller. Takes a lower-case message, returns it without them.
local WATER_ITEMS = { "%f[%a]%a+s? of water", "elemental water", "water elementals?", "water breathing", "water walking",
  "spring water", "mineral water", "purified water", "%f[%a]%a+s? d'eau", "%f[%a]%a+s? de l'eau", "eau [^%s]*l[^%s]*mentaire",
  "eau de source", "%f[%a]%a+ d'acqua", "%f[%a]%a+ di acqua", "acqua elementale" }
function ns.StripItems(msg)
  msg = msg:gsub("%[.-%]", " ")   -- item links: their name never counts
  for _, p in ipairs(WATER_ITEMS) do msg = msg:gsub(p, " ") end
  return msg
end

function ns.Print(...) print("|cff9d7bffTaxi Ride|r:", ...) end
function ns.Short(name)
  if not name or secret(name) then return "?" end
  return Ambiguate and Ambiguate(name, "none") or name
end
-- Names are "First Last" ("Elra Nova"), and the realm can hold spaces too ("Elra Nova-Some Realm 4 PvP").
-- Chat gives the name with the realm, the trade window and the group list without it: a player is
-- recognised by his name alone (everything before the "-"), whatever the source.
--
-- On this server the group and trade APIs give the last name as if it were the realm:
-- chat says "Kael Voss", UnitName("party1") says "Kael", "Voss" (so "Kael-Voss"). Both are the same
-- player: a one-word part after the "-" is his last name. A real realm (with spaces, or mine) is dropped.
local myRealm
local function realmLike(rest)
  if not myRealm then myRealm = (GetRealmName and GetRealmName()) or "" end
  if secret(myRealm) then myRealm = "" end
  return rest:find("%s") ~= nil or rest == myRealm or rest:gsub("%s", "") == myRealm:gsub("%s", "")
end
local function split(name)
  local n, rest = name:match("^([^%-]+)%-(.+)$")
  if not n then return (name:gsub("%s+$", "")), nil end
  return (n:gsub("%s+$", "")), rest
end
function ns.Base(name)
  if type(name) ~= "string" or secret(name) then return "?" end
  local n, rest = split(name)
  if not rest or n:find("%s") or realmLike(rest) then return n end
  return n .. " " .. rest
end
-- the name to whisper / invite: "Kael Voss" (as chat writes it), or "Name-Real Realm" for a real realm
function ns.Whisperable(name)
  if type(name) ~= "string" or secret(name) then return name end
  local n, rest = split(name)
  if rest and not n:find("%s") and not realmLike(rest) then return n .. " " .. rest end
  return name
end
function ns.Key(name) return ns.Base(name):lower() end
function ns.Same(a, b) return a and b and ns.Key(a) == ns.Key(b) end
-- is this player in my group? (compares the names as above, whatever form they come in)
function ns.InGroup(name)
  if type(name) ~= "string" or secret(name) then return false end
  if UnitInParty(name) or UnitInRaid(name) then return true end
  local k = ns.Key(name)
  local n = GetNumGroupMembers() or 0
  if n == 0 then return false end
  local raid = IsInRaid()
  for i = 1, raid and n or (n - 1) do
    local u = raid and ("raid" .. i) or ("party" .. i)
    local f = ns.UnitFull(u)
    if f and ns.Key(f) == k then return true end
  end
  return false
end
-- full "Name-Realm" of a unit (the realm only when it is not mine), usable to whisper or invite
function ns.UnitFull(unit)
  local n, realm = UnitName(unit)
  if not n or secret(n) then return nil end
  if realm and not secret(realm) and realm ~= "" then n = n .. "-" .. realm end
  return n
end
function ns.Me() return UnitName("player") end
function ns.Today() return date("%Y-%m-%d") end
-- 123456 copper -> "12[gold] 34[silver] 56[copper]" (zero parts left out). Written here: on this
-- client the Blizzard helper may be missing (GetCoinTextureString) and the raw copper showed.
local COIN = { "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
  "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" }
function ns.Money(c)
  if secret(c) then return "?" end
  c = math.floor(tonumber(c) or 0)
  local neg = c < 0
  if neg then c = -c end
  local parts = { math.floor(c / 10000), math.floor(c / 100) % 100, c % 100 }
  local t = {}
  for i = 1, 3 do if parts[i] > 0 then t[#t + 1] = parts[i] .. COIN[i] end end
  if #t == 0 then t[1] = "0" .. COIN[3] end
  return (neg and "-" or "") .. table.concat(t, " ")
end
function ns.HasFaction() return ns.faction ~= nil end
-- "A" or "H": every call and heartbeat carries it, and the other faction's are dropped
function ns.FactionTag() return ns.faction == "Horde" and "H" or "A" end
function ns.IsMage() local _, c = UnitClass("player"); return c == "MAGE" end

function ns.Known(id)
  if not id then return false end
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    local ok, r = pcall(C_SpellBook.IsSpellKnown, id); if ok and r then return true end
  end
  if IsPlayerSpell then local ok, r = pcall(IsPlayerSpell, id); if ok and r then return true end end
  if IsSpellKnown then local ok, r = pcall(IsSpellKnown, id); if ok and r then return true end end
  return false
end
-- Portal spells: the Classic spell IDs first. If WoW Forever uses other IDs, the spellbook is read
-- once (and again when spells change) and portals are found by their name, in any client language.
local PORTAL_WORDS = { "portal", "portail", "portale", "portál" }
local found                                   -- key -> spellID found by name, rebuilt on SPELLS_CHANGED
local function plainKeys(key)
  local t = {}
  for _, k in ipairs(ns.DEST[key].keys) do if not k:find("[%%%[]") then t[#t + 1] = k end end
  return t
end
local function scanBook()
  found = {}
  local sb = C_SpellBook
  if not (sb and sb.GetNumSpellBookSkillLines and sb.GetSpellBookSkillLineInfo and sb.GetSpellBookItemInfo) then return end
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  local okN, lines = pcall(sb.GetNumSpellBookSkillLines)
  if not okN or type(lines) ~= "number" then return end
  for line = 1, lines do
    local ok, info = pcall(sb.GetSpellBookSkillLineInfo, line)
    if ok and info and info.itemIndexOffset and info.numSpellBookItems then
      for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
        local ok2, item = pcall(sb.GetSpellBookItemInfo, i, bank)
        local name = ok2 and item and item.name
        if type(name) == "string" and not secret(name) and item.spellID then
          local n = name:lower()
          local isPortal = false
          for _, w in ipairs(PORTAL_WORDS) do if n:find(w, 1, true) then isPortal = true end end
          if isPortal and not n:find("teleport", 1, true) and not n:find("téléport", 1, true) then
            for key in pairs(ns.DEST) do
              for _, city in ipairs(plainKeys(key)) do
                if n:find(city, 1, true) then found[key] = found[key] or item.spellID end
              end
            end
          end
        end
      end
    end
  end
end
function ns.ResetPortals() found = nil end
-- The spell ID that opens the portal to a city for this character, or nil.
function ns.PortalID(key)
  local d = key and ns.DEST[key]
  if not d then return nil end
  if ns.Known(d.portal) then return d.portal end
  if not found then scanBook() end
  return found and found[key]
end
function ns.CanPortal(key)
  local d = key and ns.DEST[key]
  return ns.IsMage() and d ~= nil and d.faction == ns.faction and ns.PortalID(key) ~= nil
end
function ns.AnyPortal()
  for _, k in ipairs(ns.ORDER) do if ns.CanPortal(k) then return true end end
  return false
end
-- Dungeons, raids, battlegrounds: no calls in or out (option, on by default)
function ns.InPausedInstance()
  if not (ns.db and ns.db.pauseInstances) or not IsInInstance then return false end
  local inside = IsInInstance()
  return inside and true or false
end
function ns.DriverActive()
  return ns.db and ns.db.onDuty and ns.HasFaction() and ns.AnyPortal() and not ns.InPausedInstance()
end
function ns.CanCall() return ns.HasFaction() and not ns.InPausedInstance() end
function ns.CityList()
  local t = {}
  for _, k in ipairs(ns.ORDER) do t[#t + 1] = L["CITY_" .. k] end
  return table.concat(t, ", ")
end
function ns.IsMuted(name)
  local until_ = ns.muted[ns.Key(name)]
  return until_ ~= nil and GetTime() < until_
end
-- Which capital is at this map / zone (nil outside the capitals).
function ns.CityAt(mapID, zone)
  if mapID and ns.CITY_MAP[mapID] then return ns.CITY_MAP[mapID] end
  if zone and zone ~= "?" and zone ~= "" and ns.ParseDest then return ns.ParseDest(zone) end
end
-- The capital I am standing in (nil outside the capitals)
function ns.MyCity()
  local myMap = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  return ns.CityAt(myMap, GetZoneText())
end
-- Where a call starts: the rider's capital, if he is in one.
function ns.Origin(r)
  if r.from then return r.from end
  return ns.CityAt(r.mapID, r.zone)
end
-- Is the rider where I am? Same capital, or same zone outside the capitals. A whisper is for me,
-- and a Trade call that does not say its city may be right here: both stay in view.
function ns.IsHere(r)
  if r.source == "chat" and r.zone == "?" then
    if r.chan ~= "wide" or not r.from then return true end
  end
  local myMap = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local myZone = GetZoneText()
  local mine = ns.CityAt(myMap, myZone)
  if mine then return ns.Origin(r) == mine end
  return r.zone == myZone or (r.mapID ~= nil and r.mapID == myMap) or (r.fromMap ~= nil and r.fromMap == myMap)
end
-- "From: here": the other calls stay hidden and silent; a ride already taken always shows.
function ns.Shown(r)
  return r.taken or r.pickup or not (ns.db and ns.db.fromHere) or ns.IsHere(r)
end
function ns.PendingCount(all)
  local n = 0
  for _, r in pairs(ns.req) do if not r.taken and (all or ns.Shown(r)) then n = n + 1 end end
  return n
end
function ns.DestName(key) return key and ns.DEST[key] and L["CITY_" .. key] or L.ASK_DEST end
function ns.PortalName(key)
  local id = ns.PortalID(key) or (ns.DEST[key] and ns.DEST[key].portal)
  local n = id and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
  return n or (L.PORTAL .. ": " .. ns.DestName(key))
end

function ns.MyPos()
  local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local x, y
  if mapID then
    local ok, p = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if ok and p then x, y = p:GetXY() end
  end
  if secret(x) or secret(y) then x, y = nil, nil end
  return mapID, x, y
end

-- Where I am, for whispers: the meeting spot set with "/taxi lieu" while I am in that zone,
-- otherwise "in Orgrimmar (Valley of Strength)".
function ns.WhereText()
  local zone = GetZoneText() or ""
  if ns.db and ns.db.spot and ns.db.spot ~= "" and ns.db.spotZone == zone then return ns.db.spot end
  local sub = GetSubZoneText() or ""
  if sub ~= "" and sub ~= zone then zone = zone .. " (" .. sub .. ")" end
  return L.AT_PLACE:format(zone)
end

-- Whispers the mage can rewrite (Prices tab). Empty = the default text of the language.
-- Variables: {prix} {lieu} {ville} (also {price} {place} {city}).
local MSG_DEFAULT = {
  -- the riders read English, short and never twice the same (Voice.lua)
  water  = function(v) return ns.Line("water", { price = v.priceEN or v.prix, silver = v.silver, to = v.to,
             place = v.placeEN or v.lieu, preview = v.preview }) end,
  pickup = function(v) return L.WHISPER_PICKUP:format(v.ville, v.prix) end,
  accept = function(v) return ns.Line("accept", { price = v.priceEN or v.prix, silver = v.silver, to = v.to,
             city = v.cityEN or v.ville, tag = v.tag or v.ville, place = v.placeEN or v.lieu, preview = v.preview }) end,
  -- the Trade ad, in English (the whole city reads it)
  ad     = function(v) return ("WTS Mage Portals to %s %s | Mage Water lvl 55: %s for 6 stacks | %s - whisper me \"inv\"!")
             :format(v.ville or "", v.prix or "", v.eau or "", v.lieu or "") end,
}
local ALIAS = { price = "prix", place = "lieu", city = "ville", prezzo = "prix", luogo = "lieu", citta = "ville" }
function ns.FormatMsg(key, v)
  local t = ns.db and ns.db.msgs and ns.db.msgs[key]
  if type(t) == "string" and t:find("%S") then
    return (t:gsub("{(%a+)}", function(k)
      k = k:lower()
      return v[ALIAS[k] or k] or ("{" .. k .. "}")
    end))
  end
  return MSG_DEFAULT[key](v)
end
function ns.DefaultMsg(key, v) return MSG_DEFAULT[key](v) end

-- "1", "1.5", "1,5", "1po 50pa", "1g50s", "50pa": a price typed by hand, in silver (nil if unreadable)
function ns.ParseGold(text)
  text = (text or ""):lower():gsub(",", ".")
  local n = tonumber(text)
  if n then return n >= 0 and math.floor(n * 100 + 0.5) or nil end
  local g = text:match("([%d%.]+)%s*po") or text:match("([%d%.]+)%s*g") or text:match("([%d%.]+)%s*o%f[%A]")
  local s = text:match("(%d+)%s*pa") or text:match("(%d+)%s*s") or text:match("(%d+)%s*a%f[%A]")
  if not g and not s then return nil end
  return math.floor((tonumber(g) or 0) * 100 + (tonumber(s) or 0) + 0.5)
end

function ns.Alert(r)
  if r and not ns.Shown(r) then return end
  if ns.db and ns.db.sound and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960) end
end

-- one sound per kind of event (option "sound")
local SFX = { call = 8960, paid = 120, unpaid = 8959, full = 8960, ad = 3175 }
local SFX_KIT = { call = "READY_CHECK", paid = "LOOT_WINDOW_COIN_SOUND", unpaid = "RAID_WARNING", full = "READY_CHECK", ad = "TELL_MESSAGE" }
function ns.PlaySfx(kind)
  if not (ns.db and ns.db.sound and PlaySound) then return end
  local id = (SOUNDKIT and SOUNDKIT[SFX_KIT[kind] or ""]) or SFX[kind] or 8960
  pcall(PlaySound, id)
end

function ns.Day()
  local d = ns.Today()
  ns.db.stats[d] = ns.db.stats[d] or { trips = 0, copper = 0 }
  return ns.db.stats[d]
end

function ns.Refresh()
  if ns.RefreshUI then ns.RefreshUI() end
  if ns.RefreshPins then ns.RefreshPins() end
  if ns.RefreshLuna then ns.RefreshLuna() end
end

-- ---------------------------------------------------------------- hours of the day (Stats tab)
-- For each hour of the day (0-23, local time), added up over the days: calls, water calls,
-- portals cast, water sold, gold received on duty, seconds on duty.
function ns.HourAdd(field, n)
  if not ns.db then return end
  local st = ns.db.hourStats
  if not st then st = { since = date("%Y-%m-%d"), h = {} }; ns.db.hourStats = st end
  local h = tonumber(date("%H")) or 0
  st.h[h] = st.h[h] or {}
  st.h[h][field] = (st.h[h][field] or 0) + (n or 1)
end

-- ---------------------------------------------------------------- gold received (session)
-- Only while on duty: the time on duty, and every gold coming in meanwhile (trades, tips, water,
-- mail, loot); spending does not lower it. A session goes on across /reload and short relogs;
-- 30 minutes away starts a new one.
local SESSION_GAP = 1800
local lastMoney
local function money()
  local m = GetMoney and GetMoney()
  if m == nil or secret(m) then return nil end
  return m
end
function ns.SessionStart(reset)
  local now, s = time(), ns.db.session
  if reset or not s or now - (s.seen or 0) > SESSION_GAP then
    ns.db.session = { start = now, copper = 0, seen = now, duty = 0 }
  end
  ns.db.session.duty = ns.db.session.duty or 0
  lastMoney = money()
end
function ns.OnDutyNow()
  return ns.db and ns.db.onDuty and ns.IsMage() and not ns.InPausedInstance()
end
-- time on duty, counted every 10 seconds
local lastTick
function ns.DutyTick()
  local s, now = ns.db and ns.db.session, GetTime()
  if s and lastTick and ns.OnDutyNow() then
    local dt = math.min(30, now - lastTick)
    s.duty = s.duty + dt
    ns.HourAdd("duty", dt)
  end
  lastTick = now
  if s then s.seen = time() end
end
function ns.OnMoney()
  local s, m = ns.db.session, money()
  if not s or not m then return end
  if lastMoney and m > lastMoney and ns.OnDutyNow() then
    s.copper = s.copper + (m - lastMoney)
    ns.HourAdd("copper", m - lastMoney)
  end
  lastMoney, s.seen = m, time()
  ns.Refresh()
end
function ns.Duration(sec) return ns.DurText(sec) end
local function dur(sec)
  local h, mn = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
  if h > 0 then return string.format("%dh%02d", h, mn) end
  return mn .. " min"
end
ns.DurText = dur
-- received, per hour (rounded to the silver), and how long
function ns.SessionInfo()
  local s = ns.db and ns.db.session
  if not s then return 0, nil, "0 min" end
  local el = s.duty or 0
  local rate = el >= 300 and math.floor(s.copper * 3600 / el / 100) * 100 or nil   -- after 5 minutes
  return s.copper, rate, dur(el)
end
function ns.SessionText()
  local c, rate, d = ns.SessionInfo()
  local line = L.SESSION_LINE:format(d, ns.Money(math.floor(c / 100) * 100), rate and ns.Money(rate) or "–")
  if not ns.OnDutyNow() then
    line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    line = "|cff999999" .. line .. "  (" .. L.SESSION_PAUSED .. ")|r"
  end
  return line
end

-- ---------------------------------------------------------------- network
local function netId()
  if not ns.NET then return end
  local id = GetChannelName(ns.NET)
  if id and id > 0 then return id end
end

local function hideNet()
  local rm = ChatFrame_RemoveChannel or (ChatFrameUtil and ChatFrameUtil.RemoveChannel)
  if not rm then return end
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = _G["ChatFrame" .. i]
    if f then pcall(rm, f, ns.NET) end
  end
end

function ns.JoinNet()
  if not ns.NET then return end
  if not netId() then
    local join = JoinTemporaryChannel or JoinChannelByName
    if join then pcall(join, ns.NET) end
  end
  C_Timer.After(2, hideNet)
end

function ns.Send(target, ...)
  local parts = { ... }
  for i = 1, #parts do parts[i] = tostring(parts[i] or ""):gsub(SEP, "-") end
  local msg = table.concat(parts, SEP)
  if target then
    return pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, msg, "WHISPER", target)
  end
  local id = netId()
  if not id then ns.JoinNet(); return end
  pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, msg, "CHANNEL", id)
end

-- ---------------------------------------------------------------- reputation
function ns.Block(name, share)
  local n = ns.Short(name)
  ns.db.blacklist[n:lower()] = ns.Today()
  if share then ns.Send(nil, "B", n) end
  ns.Print(L.BLOCKED:format(n))
end
function ns.IsBlocked(name) return ns.db.blacklist[ns.Key(name)] ~= nil end
-- "did not pay" warning: no ban (he is still invited), a mark everywhere he shows up.
-- Counted: each ride left without paying adds one. on = false removes it.
function ns.Warn(name, on)
  local k = ns.Key(name)
  ns.db.warned = ns.db.warned or {}
  if on == false then
    ns.db.warned[k] = nil
    ns.Print(L.UNWARNED_MSG:format(ns.Base(name)))
  else
    local w = ns.db.warned[k] or { n = 0 }
    w.n, w.d = w.n + 1, ns.Today()
    ns.db.warned[k] = w
    ns.Print("|cffff8800" .. L.WARNED_MSG:format(ns.Base(name), w.n) .. "|r")
  end
end
function ns.WarnCount(name)
  local w = ns.db.warned and name and ns.db.warned[ns.Key(name)]   -- a name or a key (Key of a key is the key)
  return w and w.n or 0
end
function ns.AddReport(target, reporter)
  local t = ns.Key(target)
  ns.db.reports[t] = ns.db.reports[t] or {}
  ns.db.reports[t][ns.Key(reporter)] = ns.Today()
end
function ns.ReportCount(name)
  local r = ns.db.reports[ns.Key(name)]
  local n = 0
  if r then for _ in pairs(r) do n = n + 1 end end
  return n
end

-- ---------------------------------------------------------------- rider client
local myTicker

function ns.BroadcastMy()
  local m = ns.my
  if not m then return end
  local mapID, x, y = ns.MyPos()
  m.mapID, m.x, m.y = mapID, x, y
  -- asked to one mage (Taxi map): a whisper to that mage only; otherwise the whole network
  ns.Send(m.target, "R", m.id, m.dest, GetZoneText() or "", GetSubZoneText() or "", m.tip,
    mapID or 0, x and string.format("%.4f", x) or "", y and string.format("%.4f", y) or "", ns.FactionTag())
end

local ASK_WAIT = 60   -- a mage asked directly has one minute, then every mage on duty is called

-- Right click on a mage of the Taxi map: ask that mage for a ride to one of the portals he knows.
function ns.AskMage(name, dest)
  local mg = ns.mages[ns.Short(name)]
  if not mg or ns.my or not ns.CanCall() then return false end
  local serves = false
  for _, k in ipairs(mg.portals or {}) do if k == dest then serves = true end end
  if not serves then return false end
  ns.CallTaxi(dest, ns.db.tip, mg.full)
  ns.Print(L.ASK_SENT:format(mg.name, ns.DestName(dest)))
  return true
end

function ns.CallTaxi(dest, tip, target)
  if ns.my or not ns.DEST[dest] or ns.DEST[dest].faction ~= ns.faction then return end
  if not ns.CanCall() then ns.Print(L.PAUSED_INSTANCE) return end
  ns.my = {
    id = ns.Short(ns.Me()) .. math.random(1000, 9999) .. (time() % 100000),
    dest = dest, tip = tonumber(tip) or 0, t = GetTime(), status = "wait", target = target,
  }
  ns.BroadcastMy()
  if myTicker then myTicker:Cancel() end
  myTicker = C_Timer.NewTicker(30, function()
    if not ns.my or ns.my.status ~= "wait" then return end
    if GetTime() - ns.my.t > REQUEST_TTL then ns.CancelTaxi(true) return end
    if not ns.CanCall() then ns.CancelTaxi() return end
    if ns.my.target and GetTime() - ns.my.t > ASK_WAIT then
      ns.Print(L.ASK_FALLBACK:format(ns.Short(ns.my.target)))
      ns.my.target = nil
    end
    ns.BroadcastMy()
  end)
  ns.Refresh()
end

-- ---------------------------------------------------------------- "taxi nearby" (rider side)
local NEAR_YARDS = 420      -- about one minute on foot (7 yards per second)
local NEAR_REPEAT = 600     -- the same mage is announced at most every 10 minutes
ns.nearbyShown = {}

-- Distance in yards between two map points, when they are on the same continent.
function ns.Distance(m1, x1, y1, m2, x2, y2)
  if not (m1 and x1 and y1 and m2 and x2 and y2 and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
  local ok1, c1, w1 = pcall(C_Map.GetWorldPosFromMapPos, m1, CreateVector2D(x1, y1))
  local ok2, c2, w2 = pcall(C_Map.GetWorldPosFromMapPos, m2, CreateVector2D(x2, y2))
  if not (ok1 and ok2 and c1 and c2 and w1 and w2) or c1 ~= c2 then return end
  local ax, ay = w1:GetXY()
  local bx, by = w2:GetXY()
  if secret(ax) or secret(bx) then return end
  return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- Mages on duty of my faction, nearest first, with their distance in yards when known.
function ns.SortedDrivers()
  local list, myMap, mx, my = {}, ns.MyPos()
  local myZone = GetZoneText()
  for _, mg in pairs(ns.mages) do
    mg.dist = ns.Distance(myMap, mx, my, mg.mapID, mg.x, mg.y)
    list[#list + 1] = mg
  end
  table.sort(list, function(a, b)
    if a.dist and b.dist then return a.dist < b.dist end
    if a.dist or b.dist then return a.dist ~= nil end
    local az, bz = (a.zone == myZone) and 0 or 1, (b.zone == myZone) and 0 or 1
    if az ~= bz then return az < bz end
    return (a.name or "") < (b.name or "")
  end)
  return list
end

function ns.CheckNearby(name, mg)
  if not (ns.db and ns.db.nearbyPopup) or ns.my or not ns.CanCall() then return end
  if ns.AnyPortal() then return end                 -- a mage with portals drives, no need for a taxi
  if InCombatLockdown() then return end
  local key = ns.Short(name)
  if ns.nearbyShown[key] and GetTime() - ns.nearbyShown[key] < NEAR_REPEAT then return end
  local mapID, x, y = ns.MyPos()
  local d = ns.Distance(mapID, x, y, mg.mapID, mg.x, mg.y)
  if not d or d > NEAR_YARDS then return end
  ns.nearbyShown[key] = GetTime()
  if ns.ShowNearby then ns.ShowNearby(key, math.max(5, math.floor(d / 7 + 0.5))) end
end

function ns.CancelTaxi(expired)
  if not ns.my then return end
  -- tell mages who proposed a price that it is over
  for _, o in pairs(ns.offers) do ns.Send(o.mage, "N", ns.my.id) end
  ns.offers = {}
  if ns.ShowOffers then ns.ShowOffers() end
  ns.Send(nil, "C", ns.my.id)
  if myTicker then myTicker:Cancel() myTicker = nil end
  ns.my = nil
  if expired then ns.Print(L.EXPIRED) end
  ns.Refresh()
end

-- A mage proposed a price for my call: accept it (the ride is his at once) or refuse (the call is cancelled).
function ns.AcceptOffer(mage)
  local m, o = ns.my, ns.offers[mage]
  if not (m and o) or m.status ~= "wait" then return end
  m.tip = o.price
  ns.Send(o.mage, "Y", m.id, o.price)
  ns.offers = {}
  if ns.ShowOffers then ns.ShowOffers() end
  ns.Refresh()
end
function ns.RefuseOffer(mage)
  if not ns.offers[mage] then return end
  ns.CancelTaxi()
end
function ns.ExpireOffers()
  local now, changed = GetTime(), false
  for mage, o in pairs(ns.offers) do
    if now - o.t > OFFER_TTL then ns.offers[mage] = nil; changed = true end
  end
  if changed and ns.ShowOffers then ns.ShowOffers() end
end

-- ---------------------------------------------------------------- mage client
-- Auto invite: a new call from a rider here (shown with the current filter) is accepted at once.
-- Several riders can share the group (one portal for all): only a full group, or not being the
-- leader, holds the call in the list.
local function rideUnderway()
  local c = ns.current
  return c and ns.req[c.id] == c and not c.portaled
end
-- Free places for invites: the leader (or an assistant in a raid) of a group that is not full.
local function invitePlaces()
  if not IsInGroup() then return 4 end
  local raid = IsInRaid()
  if not (UnitIsGroupLeader("player") or (raid and UnitIsGroupAssistant and UnitIsGroupAssistant("player"))) then return 0 end
  local pending = 0
  for _, r in pairs(ns.req) do
    if r.taken and ns.Same(r.taken, ns.Me()) and not ns.InGroup(r.name) then pending = pending + 1 end
  end
  return (raid and 40 or 5) - GetNumGroupMembers() - pending
end
-- A whisper that only asks for an invite: "inv", "invite", "inv pls", "inv me svp", "invit stp"...
local INV_WORDS = { inv = true, invite = true, invit = true, invi = true, invitation = true,
  inviteme = true, invme = true, ["inv?"] = true }
local INV_FILLER = { pls = true, plz = true, plez = true, please = true, me = true, moi = true, svp = true,
  stp = true, thx = true, ty = true, merci = true, hi = true, hey = true, hello = true, yo = true,
  bonjour = true, slt = true, salut = true, can = true, i = true, get = true, an = true, a = true,
  ["for"] = true, port = true, portal = true, water = true, eau = true, again = true, re = true }
function ns.IsInvWhisper(text)
  local t = text:lower():gsub("[%p]", " ")
  local inv, n = false, 0
  for w in t:gmatch("%S+") do
    n = n + 1
    if INV_WORDS[w] or w:match("^inv+i?t?e?$") then inv = true
    elseif not INV_FILLER[w] then return false end
  end
  return inv and n <= 6
end
local invitedAt = {}
-- invited by the addon in the last 2 minutes ("inv" whisper)
function ns.WasAutoInvited(name) return invitedAt[ns.Short(name):lower()] and GetTime() - invitedAt[ns.Short(name):lower()] < 120 end
function ns.InviteWhisperer(author)
  if not (ns.db and ns.db.autoInvite and ns.OnDutyNow()) then return end
  local name = ns.Short(author)
  if ns.Same(name, ns.Me()) or ns.InGroup(author) then return end
  if ns.IsMageName(author) then ns.Print(L.MAGE_NO_INV:format(ns.Base(author))) return end
  local key = name:lower()
  if GetTime() - (invitedAt[key] or -60) < 10 then return end   -- no double invite on "inv" "inv" "inv"
  if invitePlaces() <= 0 then
    ns.Print((IsInGroup() and not UnitIsGroupLeader("player")) and L.HELD_NOT_LEADER or L.HELD_FULL)
    return
  end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if not invite then return end
  invitedAt[key] = GetTime()
  pcall(invite, author)
  ns.WantSkull(120)
  ns.Print(L.INV_WHISPER:format(name))
end
-- On duty: a right click on a player's name in the chat invites him at once (no menu).
-- Shift + right click (or off duty) keeps the game's usual menu.
local function closeMenus()
  if type(Menu) == "table" and Menu.GetManager then
    local ok, m = pcall(Menu.GetManager)
    if ok and type(m) == "table" and m.CloseMenus then pcall(m.CloseMenus, m) end
  end
  if CloseDropDownMenus then pcall(CloseDropDownMenus) end
end
local lastLink, lastLinkAt = nil, 0
function ns.InviteFromChat(link, button, src)
  if ns.chatDebug then
    local sec = ns.IsSecret(link) or ns.IsSecret(button)
    ns.Print(("[debug %s] lien=%s bouton=%s secret=%s service=%s"):format(src or "?",
      sec and "?" or tostring(link), sec and "?" or tostring(button), tostring(sec and true or false),
      tostring(ns.db and ns.OnDutyNow() and true or false)))
  end
  if ns.IsSecret(link) or ns.IsSecret(button) then return end
  if button ~= "RightButton" or IsShiftKeyDown() or type(link) ~= "string" then return end
  if not (ns.db and ns.OnDutyNow()) then return end
  local who = link:match("^player:([^:]+)") or link:match("^playerGM:([^:]+)")
  if not who or who == "" then return end
  -- the same click can reach several hooks below: one invite only
  if lastLink == link and GetTime() - lastLinkAt < 0.5 then closeMenus() return end
  lastLink, lastLinkAt = link, GetTime()
  if ns.IsMageName(who) then
    ns.Print("|cffff8800" .. L.CHAT_INV_MAGE:format(ns.Short(who), ns.Short(who)) .. "|r")
    return
  end
  closeMenus()
  C_Timer.After(0, closeMenus)   -- the menu may open right after this hook
  local name = ns.Short(who)
  if ns.Same(name, ns.Me()) then return end
  if ns.InGroup(who) then ns.Print(L.CHAT_INV_IN_GROUP:format(name)) return end
  if invitePlaces() <= 0 then
    ns.Print((IsInGroup() and not UnitIsGroupLeader("player")) and L.HELD_NOT_LEADER or L.HELD_FULL)
    return
  end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if not invite then return end
  invitedAt[name:lower()] = GetTime()
  pcall(invite, who)
  ns.WantSkull(120)
  ns.Print(L.CHAT_INV:format(name))
end
-- the click can take several paths depending on the client and the chat addon: all are listened to
if hooksecurefunc then
  hooksecurefunc("SetItemRef", function(link, _, button) ns.InviteFromChat(link, button, "SetItemRef") end)
end
if type(EventRegistry) == "table" and EventRegistry.RegisterCallback then
  pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link, _, button)
    ns.InviteFromChat(link, button, "EventRegistry")
  end, ns)
end
local hookedChat = {}
function ns.HookChatClicks()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = _G["ChatFrame" .. i]
    if cf and not hookedChat[cf] and cf.HookScript then
      hookedChat[cf] = true
      cf:HookScript("OnHyperlinkClick", function(_, link, _, button) ns.InviteFromChat(link, button, "ChatFrame" .. i) end)
    end
  end
end
local heldNotice = 0
-- Party -> raid (leader only). The invites go on once the raid is there.
function ns.ToRaid()
  local conv = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
  if not conv then return false end
  if ns.convertingRaid then return true end
  ns.convertingRaid = true
  if not pcall(conv) then ns.convertingRaid = nil return false end
  ns.raidByMe = true
  ns.Print(L.RAID_ON)
  C_Timer.After(1.5, function() ns.convertingRaid = nil; ns.AutoNext() end)
  return true
end
-- The party is full (5): it becomes a raid at once; if not (option off, or the game refuses), I go off
-- duty for a while (no more calls, no invite) and back on duty by myself when a place is free.
function ns.CheckFullParty()
  if not ns.db then return end
  local full = IsInGroup() and not IsInRaid() and (GetNumGroupMembers() or 0) >= 5 and UnitIsGroupLeader("player")
  if full and ns.db.onDuty and ns.IsMage() then
    if ns.db.autoRaid ~= false and ns.ToRaid() then return end
    ns.fullPaused = true
    ns.SetDuty(false, true)
    ns.Print("|cffffd100" .. L.FULL_PAUSE .. "|r")
  elseif ns.fullPaused and not ns.db.onDuty and not full then
    ns.fullPaused = nil
    ns.SetDuty(true, true)
    ns.Print("|cff66ff66" .. L.FULL_RESUME .. "|r")
  end
end
-- Back to a party when the raid I made is small again (when the game allows it)
function ns.BackToParty()
  if not (ns.raidByMe and IsInRaid() and UnitIsGroupLeader("player")) then return end
  if (GetNumGroupMembers() or 0) > 4 then return end
  local conv = (C_PartyInfo and C_PartyInfo.ConvertToParty) or ConvertToParty
  if conv and pcall(conv) then ns.raidByMe = nil; ns.Print(L.RAID_OFF) end
end
function ns.AutoInvite(r)
  if not (ns.db and ns.db.autoInvite) or not r or r.taken or not ns.Shown(r) or not ns.IsHere(r) then return end
  -- a portal to the city I am in makes no sense ("WTB to OG" while I stand in OG)
  if r.dest and r.dest == ns.MyCity() then return end
  if ns.IsMageName(r.name) then
    if not r.mageSaid then r.mageSaid = true; ns.Print(L.MAGE_NO_INV:format(ns.Base(r.name))) end
    return
  end
  if invitePlaces() <= 0 then
    local notLeader = IsInGroup() and not UnitIsGroupLeader("player")
    -- the party is full and I lead it: it becomes a raid (40 places) instead of a queue
    if not notLeader and IsInGroup() and not IsInRaid() and ns.db.autoRaid ~= false then
      if ns.ToRaid() then return end
    end
    if GetTime() - heldNotice > 30 then
      heldNotice = GetTime()
      ns.Print(notLeader and L.HELD_NOT_LEADER or L.HELD_FULL)
    end
    -- group full: he is told once that he is in the queue (and his place), so he does not go elsewhere
    if not notLeader and not r.queueTold and r.source ~= "net" and ns.db.queueWhisper ~= false then
      r.queueTold = true
      local pos = 1
      for _, q in pairs(ns.req) do
        if q ~= r and not q.taken and ns.Shown(q) and ns.IsHere(q) and (q.first or 0) < (r.first or 0) then pos = pos + 1 end
      end
      ns.SayLater(ns.Line("queue", { pos = pos, to = r.name }), "WHISPER", r.name)
    end
    return
  end
  ns.Accept(r.id)
end
ns.THANKS_MSG = "Thank you for your trust, add me as a friend for next time! I can also port you to the capitals from any innkeeper."
-- price of a portal ride, in silver: my portal price, or the rider's tip (or agreed price) when higher
function ns.RidePrice(r)
  if r and ns.IsFreeName(r.name) then return 0 end   -- a free guild
  return math.max(ns.db.portalPrice or 50, (r and r.tip) or 0)
end
-- "1g 50s": a price in silver, written in English (for the messages the riders read in English)
function ns.PriceEN(silver)
  local g, s = math.floor(silver / 100), silver % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. "g" end
  if s > 0 or g == 0 then t[#t + 1] = s .. "s" end
  return table.concat(t, " ")
end
-- "1po 50pa": a price in silver, written for a whisper (no coin icons in chat)
function ns.PriceText(silver)
  local g, s = math.floor(silver / 100), silver % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. L.GOLD_SHORT end
  if s > 0 or g == 0 then t[#t + 1] = s .. L.SILVER_SHORT end
  return table.concat(t, " ")
end
-- A rider in another capital (or another zone): the mage offers to come and get him, at his price.
-- The answer goes through the usual price offer: "yes" (or Accept in the addon) invites him.
function ns.OfferPickup(r)
  if not (ns.db and ns.db.autoPickup) or not r or r.taken or r.offer or not r.dest then return end
  if rideUnderway() then return end
  local from = ns.Origin(r)
  local place = from and ns.DestName(from) or ((r.zone ~= "?" and r.zone) or nil)
  if not place then return end
  local price = math.max(ns.db.pickupPrice or 100, r.tip or 0)
  r.pickup = place
  local text = ns.FormatMsg("pickup", { ville = place, prix = ns.PriceText(price) })
  pcall(SendChatMessage, text, "WHISPER", nil, r.name)
  ns.Offer(r.id, price, true)
end
-- A new call: a rider here is invited. A rider in another capital is left alone (no pickup offer).
function ns.OnNewCall(r)
  ns.HourAdd("calls")
  if ns.IsHere(r) then ns.AutoInvite(r) end
end
-- The ride is over (portal cast, done, cancelled): the oldest call waiting is invited in turn.
function ns.AutoNext()
  if not (ns.db and ns.db.autoInvite) or not ns.DriverActive() then return end
  local list = {}
  for _, r in pairs(ns.req) do
    if not r.taken and not r.offer and ns.Shown(r) and ns.IsHere(r) then list[#list + 1] = r end
  end
  table.sort(list, function(a, b) return (a.first or 0) < (b.first or 0) end)
  for i = 1, math.min(#list, invitePlaces()) do ns.Accept(list[i].id) end
end

function ns.AddChatRequest(author, dest, zone, fromMap, from, chan)
  local id = "chat:" .. ns.Key(author)
  local r = ns.req[id]
  local isNew = not r
  r = r or { id = id, name = author, source = "chat", first = GetTime() }
  r.dest = dest
  r.zone = zone
  r.chan = chan
  -- Say and Yell: where I stand. Trade and whispers: only what the rider wrote (or answered).
  r.fromMap = fromMap
  r.from = from or r.from
  r.tip = 0
  r.t = GetTime()
  ns.req[id] = r
  if isNew then ns.Alert(r); ns.OnNewCall(r) end
  ns.Refresh()
end

function ns.SortedRequests()
  local list, myZone = {}, GetZoneText()
  for _, r in pairs(ns.req) do if ns.Shown(r) then list[#list + 1] = r end end
  table.sort(list, function(a, b)
    local az, bz = (a.zone == myZone) and 0 or 1, (b.zone == myZone) and 0 or 1
    if az ~= bz then return az < bz end
    return (a.first or 0) < (b.first or 0)
  end)
  return list
end

-- Mages on duty tell the network where they are, once a minute (like a taxi on the map).
function ns.Heartbeat()
  if not ns.DriverActive() then return end
  local mapID, x, y = ns.MyPos()
  local known = {}
  for _, k in ipairs(ns.ORDER) do if ns.CanPortal(k) then known[#known + 1] = k end end
  ns.Send(nil, "H", GetZoneText() or "", ns.FactionTag(), mapID or 0,
    x and string.format("%.4f", x) or "", y and string.format("%.4f", y) or "", table.concat(known, ","))
end

-- manual = chosen by a click on a city: kept until the portal is cast (the automatic order does not touch it)
function ns.SetPortal(key, manual)
  ns.portalManual = manual and key ~= nil or nil
  ns.portalKey = key
  if ns.ApplyPortalButton then ns.ApplyPortalButton() end
end

function ns.Waypoint(r)
  if not (r and r.mapID and r.x and r.y and UiMapPoint and C_Map.SetUserWaypoint) then return end
  if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(r.mapID) then return end
  pcall(function()
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(r.mapID, r.x, r.y))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
  end)
end

function ns.ShowOnMap(r)
  if InCombatLockdown() then return end
  local mapID = (r and r.mapID) or (C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
  if OpenWorldMap then
    pcall(OpenWorldMap, mapID)
  elseif ToggleWorldMap then
    if not WorldMapFrame:IsShown() then ToggleWorldMap() end
    if mapID then WorldMapFrame:SetMapID(mapID) end
  end
  if ns.RefreshPins then C_Timer.After(0.1, ns.RefreshPins) end
end

-- Tête de mort : SetRaidTarget est protégé sur ce client, l'addon ne peut pas l'appeler seul.
-- Quand le voyageur rejoint le groupe, un bouton sécurisé apparaît : un clic pose le crâne sur moi.
local skullBtn
local function SkullButton()
  if skullBtn then return skullBtn end
  local b = CreateFrame("Button", "TaxiRideSkullButton", UIParent, "SecureActionButtonTemplate")
  b:SetSize(48, 48)
  b:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
  b:SetFrameStrata("HIGH")
  b:RegisterForClicks("AnyUp", "AnyDown")
  -- clic gauche seulement (le clic droit sert à déplacer le bouton).
  -- Une vraie macro WoW (créée si absente) : le macrotext d'addon ne pose pas le marqueur au sol sur ce client.
  local MACRO, BODY = "TaxiCrane", "/wm [@player] 8\n/tm [@player] 8"
  local idx = GetMacroIndexByName(MACRO)
  if idx == 0 then
    pcall(CreateMacro, MACRO, "INV_Misc_Bone_HumanSkull_01", BODY, false)
  elseif GetMacroBody(idx) ~= BODY then
    pcall(EditMacro, idx, nil, nil, BODY)
  end
  b:SetAttribute("type1", "macro")
  if GetMacroIndexByName(MACRO) > 0 then
    b:SetAttribute("macro1", MACRO)
  else
    b:SetAttribute("macrotext1", BODY)
  end
  b:SetMovable(true)
  b:RegisterForDrag("RightButton")
  b:SetScript("OnDragStart", b.StartMoving)
  b:SetScript("OnDragStop", b.StopMovingOrSizing)
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetAllPoints()
  t:SetTexture("Interface/TargetingFrame/UI-RaidTargetingIcon_8")
  b:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Clic, puis clic au sol à tes pieds")
    GameTooltip:AddLine("Pose la lumière tête de mort au sol + l'icône sur toi", 1, 1, 1)
    GameTooltip:AddLine("Clic droit maintenu : déplacer", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
  -- se cacher APRÈS l'action : sinon le bouton disparaît à l'appui et la macro (au relâché) ne part jamais
  b:HookScript("OnClick", function(self, button, down)
    if button ~= "LeftButton" then return end
    C_Timer.After(0.5, function() if not InCombatLockdown() then self:Hide() end end)
  end)
  b:Hide()
  skullBtn = b
  return b
end

-- Someone was just invited: the skull button shows as soon as he is in the group.
function ns.WantSkull(seconds)
  ns.skullUntil = math.max(ns.skullUntil or 0, GetTime() + (seconds or 120))
  ns.MarkSkull()
end

-- Key binding (Options > Key Bindings > AddOns > Taxi Ride): one key press puts the skull on me.
BINDING_HEADER_TAXIRIDE = "Taxi Ride"
_G["BINDING_NAME_CLICK TaxiRideSkullButton:LeftButton"] = L.BIND_SKULL

function ns.MarkSkull()
  if not ns.skullUntil or GetTime() > ns.skullUntil then ns.skullUntil = nil return end
  if not IsInGroup() or GetNumGroupMembers() < 2 then return end
  if InCombatLockdown() then return end
  ns.skullUntil = nil
  if GetRaidTargetIndex("player") == 8 then return end
  local b = SkullButton()
  b:Show()
  C_Timer.After(60, function() if b:IsShown() and not InCombatLockdown() then b:Hide() end end)
end

function ns.Accept(id)
  local r = ns.req[id]
  if not r or r.taken then return end
  local keepPortal = rideUnderway() and ns.portalKey ~= nil
  r.taken = ns.Me()
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if invite then pcall(invite, r.name) end
  -- tête de mort sur moi dès que le voyageur est dans le groupe
  ns.WantSkull(120)
  -- he never accepts the invite: after 90 s it is withdrawn, his place goes to the next call
  local inviteTime = GetTime()
  r.invitedAt = inviteTime
  C_Timer.After(NO_SHOW, function()
    if ns.req[id] == r and r.invitedAt == inviteTime and r.taken and not ns.InGroup(r.name) then ns.NoShow(id) end
  end)
  local zone = GetZoneText() or ""
  if r.dest and ns.IsFreeName(r.name) then
    ns.SayLater(ns.Line("acceptFree", { guild = ns.GuildOf(r.name), tag = ns.TagEN(r.dest), place = ns.WhereEN(), to = r.name }),
      "WHISPER", r.name)
    if not keepPortal then ns.SetPortal(r.dest) end
  elseif r.dest then
    ns.SayLater(ns.FormatMsg("accept", { ville = ns.DestName(r.dest), lieu = ns.WhereText(),
      prix = ns.PriceText(ns.RidePrice(r)), priceEN = ns.PriceEN(ns.RidePrice(r)), cityEN = ns.CityEN(r.dest),
      tag = ns.TagEN(r.dest), placeEN = ns.WhereEN(), silver = ns.RidePrice(r), to = r.name }), "WHISPER", r.name)
    if not keepPortal then ns.SetPortal(r.dest) end
  else
    ns.SayLater(ns.Line("ask", { list = ns.TagList(), to = r.name }), "WHISPER", r.name)
  end
  if r.source == "net" then
    ns.Send(r.name, "A", r.id, zone)
    ns.Send(nil, "T", r.id, ns.Short(ns.Me()))
  end
  if not keepPortal then ns.current = r end
  ns.Waypoint(r)
  ns.Refresh()
end

-- "No": the call disappears; with the option on, that rider stays muted for 10 minutes.
-- The rider (with the addon) is told, and his call goes on to the other mages.
function ns.Decline(id)
  local r = ns.req[id]
  if not r then return end
  if ns.db.muteAfterNo then
    ns.declined[id] = true
    ns.muted[ns.Key(r.name)] = GetTime() + REQUEST_TTL
  end
  if r.source == "net" then ns.Send(r.name, "D", r.id, "NO") end
  ns.req[id] = nil
  ns.Refresh()
end

-- "Cancel": the rider did not accept the invite. The invite is withdrawn, the call is dropped
-- and that rider stays muted 10 minutes (no auto re-invite); his call goes on to the other mages.
function ns.CancelRide(id)
  local r = ns.req[id]
  if not r or not r.taken then return end
  local uninvite = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
  if uninvite then pcall(uninvite, ns.Short(r.name)) end
  ns.declined[id] = true
  ns.muted[ns.Key(r.name)] = GetTime() + REQUEST_TTL
  if r.source == "net" then ns.Send(r.name, "D", r.id, "CANCEL") end
  ns.req[id] = nil
  if ns.current == r then ns.current = nil; ns.SetPortal(nil) end
  ns.skullUntil = nil
  ns.Print(L.RIDE_CANCELLED:format(ns.Base(r.name)))
  ns.Refresh()
  ns.AutoNext()
end

-- The rider never joined (invite not accepted after 90 s, or he was in another group): the invite is
-- withdrawn, his call dropped, the history says "did not come", and the next call takes the place.
function ns.NoShow(id)
  local r = ns.req[id]
  if not r then return end
  if r.waitGroup and not r.noShowGrace then
    -- he was told to leave his other group: one more minute and a half
    r.noShowGrace = true
    local t = GetTime()
    r.invitedAt = t
    C_Timer.After(NO_SHOW, function() if ns.req[id] == r and r.invitedAt == t and not ns.InGroup(r.name) then ns.NoShow(id) end end)
    return
  end
  local uninvite = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
  if uninvite then pcall(uninvite, ns.Short(r.name)) end
  ns.declined[id] = true
  ns.muted[ns.Key(r.name)] = GetTime() + REQUEST_TTL
  if r.source == "net" then ns.Send(r.name, "D", r.id, "CANCEL") end
  ns.req[id] = nil
  if ns.current == r then ns.current = nil end
  if ns.LedgerNoShow then ns.LedgerNoShow(r.name) end
  ns.Print(L.NO_SHOW_MSG:format(ns.Base(r.name)))
  ns.Refresh()
  ns.AutoNext()
end

-- "Busy / AFK": the rider is not muted; the mage goes off duty for 10 minutes and comes back by himself.
function ns.DeclineBusy(id)
  local r = ns.req[id]
  if r and r.source == "net" then ns.Send(r.name, "D", r.id, "AFK") end
  if r then ns.req[id] = nil end
  ns.SetDuty(false, true)
  ns.paused = nil
  ns.afkUntil = GetTime() + AFK_PAUSE
  ns.Print(L.AFK_MSG)
  local mark = ns.afkUntil
  C_Timer.After(AFK_PAUSE, function()
    if ns.afkUntil == mark and not ns.db.onDuty then
      ns.afkUntil = nil
      ns.SetDuty(true, true)
      ns.Print(L.AFK_BACK)
    end
  end)
end

-- Pause (button in the Mage tab): off duty until the mage clicks "Resume", without closing the session.
-- Nothing is sent to the other mages: no "off duty" message, the heartbeat just stops.
function ns.PauseDuty()
  ns.paused = true
  ns.afkUntil = nil
  ns.SetDuty(false, true)
  ns.Print(L.PAUSE_MSG)
end
function ns.IsPaused() return ns.paused and not ns.db.onDuty end
function ns.ResumeDuty()
  ns.paused = nil
  ns.SetDuty(true)
end

-- "Tip too low": the mage proposes his price (silver). With the addon the rider gets Accept / Refuse;
-- from chat, a whisper asks for "yes". No answer within a minute: that rider's calls at that tip stay away.
function ns.Offer(id, price, whispered)
  local r = ns.req[id]
  price = math.floor(tonumber(price) or 0)
  if not r or r.taken or price <= 0 then return end
  r.offer, r.offerAt = price, GetTime()
  if r.source == "net" then
    ns.Send(r.name, "P", r.id, price)
  elseif not whispered then
    pcall(SendChatMessage, L.WHISPER_OFFER:format(price), "WHISPER", nil, r.name)
  end
  C_Timer.After(OFFER_TTL + 1, function()
    local q = ns.req[id]
    if q and q.offer and not q.taken and GetTime() - (q.offerAt or 0) >= OFFER_TTL then
      ns.lowTip[ns.Key(q.name)] = q.tip or 0
      ns.req[id] = nil
      ns.Print(L.OFFER_EXPIRED:format(ns.Short(q.name)))
      ns.Refresh()
    end
  end)
  ns.Refresh()
end

-- The rider said yes to the price: the ride is taken at that price.
function ns.OfferAccepted(id, price)
  local r = ns.req[id]
  if not (r and r.offer) or r.taken then return end
  r.tip = tonumber(price) or r.offer
  r.offer = nil
  ns.Print(L.OFFER_ACCEPTED:format(ns.Short(r.name), ns.Money(r.tip * 100)))
  ns.Accept(id)
end

function ns.OfferRefused(id)
  local r = ns.req[id]
  if not r then return end
  ns.lowTip[ns.Key(r.name)] = r.tip or 0
  ns.req[id] = nil
  ns.Print(L.OFFER_REFUSED:format(ns.Short(r.name)))
  ns.Refresh()
end

-- On / off duty (Luna's button, right click). Off duty = nothing reaches this mage.
function ns.SetDuty(v, quiet)
  local was = ns.DriverActive()
  if not quiet then ns.afkUntil = nil; ns.paused = nil end   -- a choice by hand ends any pause
  local wasOn = ns.db.onDuty
  ns.db.onDuty = v and true or false
  -- going off duty: the summary of the session
  if wasOn and not v and not quiet and ns.SessionSummary then ns.SessionSummary() end
  if was and not ns.DriverActive() then ns.GoQuiet() end
  if not was and ns.DriverActive() then ns.Heartbeat() end
  ns.wasActive = ns.DriverActive()
  if not quiet then ns.Print(ns.db.onDuty and L.DUTY_ON_MSG or L.DUTY_OFF_MSG) end
  ns.Refresh()
end

-- Tell the network we are gone, and forget calls not yet accepted
function ns.GoQuiet()
  if not ns.paused then ns.Send(nil, "O") end   -- a pause tells nobody
  for id, r in pairs(ns.req) do if not r.taken then ns.req[id] = nil end end
end

function ns.Finish(id, paid)
  local r = ns.req[id]
  if not r then return end
  if paid == false then ns.Block(r.name, true) end
  ns.req[id] = nil
  if ns.current == r then ns.current = nil end
  ns.Refresh()
  ns.AutoNext()
end

function ns.OnPaid(name, copper)
  if not name or not copper or copper <= 0 or not ns.IsMage() then return end
  local found
  for _, r in pairs(ns.req) do if ns.Same(r.name, name) then found = r end end
  -- a rider still in the list, in the group, or one who left without paying and pays later
  if not found and not ns.InGroup(name) and not (ns.LedgerFind and ns.LedgerFind(name))
    and not (ns.HasDebt and ns.HasDebt(name)) then return end
  if found then found.paid = (found.paid or 0) + copper end
  local d = ns.Day()
  d.copper = d.copper + copper
  ns.db.thanks.since = ns.db.thanks.since + copper
  ns.Print(L.PAID_MSG:format(ns.Base(name), ns.Money(copper)))
  ns.PlaySfx("paid")
  ns.Refresh()
end

local function isPortalSpell(spellID)
  if not spellID or secret(spellID) then return nil end
  for _, k in ipairs(ns.ORDER) do
    if ns.DEST[k].portal == spellID or ns.PortalID(k) == spellID then return k end
  end
end

-- ---------------------------------------------------------------- incoming addon messages
local function onAddonMessage(prefix, text, channel, sender)
  if prefix ~= ns.PREFIX or secret(text) or secret(sender) then return end
  if ns.Same(sender, ns.Me()) then return end
  local f = { strsplit(SEP, text) }
  local op = f[1]

  if op == "R" then
    if not ns.DriverActive() or f[10] ~= ns.FactionTag() then return end
    local dest = f[3]
    if not ns.CanPortal(dest) or ns.IsBlocked(sender) then return end
    if ns.declined[f[2]] or ns.IsMuted(sender) then return end
    local r = ns.req[f[2]]
    local key, tip = ns.Key(sender), tonumber(f[6]) or 0
    if not r and ns.lowTip[key] then
      if tip <= ns.lowTip[key] then return end
      ns.lowTip[key] = nil            -- the rider raised the tip: welcome back
    end
    local isNew = not r
    r = r or { id = f[2], name = sender, source = "net", first = GetTime() }
    r.dest, r.zone, r.sub, r.tip = dest, f[4], f[5], tonumber(f[6]) or 0
    r.mapID, r.x, r.y = tonumber(f[7]), tonumber(f[8]), tonumber(f[9])
    if r.mapID == 0 then r.mapID = nil end
    r.t = GetTime()
    ns.req[r.id] = r
    if isNew then ns.Alert(r); ns.OnNewCall(r) end
    ns.Refresh()

  elseif op == "C" then
    ns.req[f[2]] = nil
    ns.Refresh()

  elseif op == "T" then
    local r = ns.req[f[2]]
    if r and not ns.Same(r.taken, ns.Me()) then ns.req[f[2]] = nil; ns.Refresh() end

  elseif op == "A" then
    local m = ns.my
    if m and m.id == f[2] and m.status == "wait" then
      m.status, m.mage, m.mageZone = "taken", sender, f[3]
      ns.Alert()
      ns.Print(L.MAGE_COMING:format(ns.Short(sender)))
      ns.Refresh()
    end

  elseif op == "H" then
    if f[3] ~= ns.FactionTag() then return end
    local mg = { t = GetTime(), zone = f[2], mapID = tonumber(f[4]), x = tonumber(f[5]), y = tonumber(f[6]),
                 full = sender, name = ns.Short(sender), portals = {} }
    if mg.mapID == 0 then mg.mapID = nil end
    for k in (f[7] or ""):gmatch("[^,]+") do
      if ns.DEST[k] and ns.DEST[k].faction == ns.faction then mg.portals[#mg.portals + 1] = k end
    end
    ns.mages[ns.Short(sender)] = mg
    ns.CheckNearby(sender, mg)
    ns.Refresh()

  elseif op == "O" then
    ns.mages[ns.Short(sender)] = nil
    ns.Refresh()

  elseif op == "B" then
    ns.AddReport(f[2], sender)

  elseif op == "D" then             -- a mage said no to my call, with the reason
    local m = ns.my
    if m and m.id == f[2] and f[3] == "CANCEL" then
      if m.status == "taken" and ns.Same(m.mage, sender) then
        m.status, m.mage, m.mageZone, m.grouped = "wait", nil, nil, nil
        m.t = GetTime()
        if m.target and ns.Same(m.target, sender) then m.target = nil end
        ns.Print(L.MAGE_CANCELLED:format(ns.Short(sender)))
        ns.BroadcastMy()
        ns.Refresh()
      end
    elseif m and m.id == f[2] then
      ns.Print((f[3] == "AFK" and L.DECLINED_BUSY or L.DECLINED_NO):format(ns.Short(sender)))
      ns.offers[ns.Short(sender)] = nil
      if m.target and ns.Same(m.target, sender) then m.target = nil; ns.BroadcastMy() end
      ns.Refresh()
    end

  elseif op == "P" then             -- a mage proposes a price for my call
    local m = ns.my
    if m and m.id == f[2] and m.status == "wait" then
      ns.offers[ns.Short(sender)] = { mage = sender, price = tonumber(f[3]) or 0, t = GetTime() }
      ns.Alert()
      if ns.ShowOffers then ns.ShowOffers() end
      C_Timer.After(OFFER_TTL + 1, ns.ExpireOffers)
    end

  elseif op == "Y" then             -- the rider accepted my price
    ns.OfferAccepted(f[2], f[3])

  elseif op == "N" then             -- the rider refused my price (his call is cancelled)
    ns.OfferRefused(f[2])
  end
end

-- ---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
local trade

ev:SetScript("OnEvent", function(_, event, ...)
  if event == "ADDON_LOADED" then
    if ... ~= ADDON then return end
    TaxiServiceLLDB = TaxiServiceLLDB or {}
    ns.db = TaxiServiceLLDB
    local function fill(t, d)
      for k, v in pairs(d) do
        if t[k] == nil then t[k] = (type(v) == "table") and CopyTable(v) or v
        elseif type(v) == "table" and type(t[k]) == "table" then fill(t[k], v) end
      end
    end
    fill(ns.db, defaults)
    -- 0.1.6: the window is black and opaque (it used to be see-through by default)
    if not ns.db.blackWindow then ns.db.blackWindow = true; ns.db.winAlpha = 1 end

  elseif event == "PLAYER_LOGIN" then
    ns.HookChatClicks()
    if not ns.SetupFaction() then
      ns.Print(L.NO_FACTION)
      ev:UnregisterAllEvents()
      ns.sleeping = true
      return
    end
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX)
    C_Timer.After(6, ns.JoinNet)
    ns.wasActive = ns.DriverActive()
    -- driver check: only mages who know at least one portal can drive
    ns.hadPortals = ns.AnyPortal()
    if ns.IsMage() and not ns.hadPortals then ns.Print(L.NO_PORTALS_YET) end
    if ns.BuildUI then ns.BuildUI() end
    -- the skull button exists from login, so its key binding works at any time
    if not InCombatLockdown() then SkullButton() end
    -- heartbeat of mages on duty, and cleanup
    ns.SessionStart()
    ns.DutyTick()
    C_Timer.NewTicker(10, function() ns.DutyTick(); if ns.RefreshUI then ns.RefreshUI() end end)
    C_Timer.NewTicker(60, function()
      ns.Heartbeat()
      local now = GetTime()
      for id, r in pairs(ns.req) do
        if not r.taken and now - (r.t or 0) > REQUEST_TTL then ns.req[id] = nil end
      end
      for n, m in pairs(ns.mages) do if now - m.t > MAGE_TTL then ns.mages[n] = nil end end
      ns.Refresh()
    end)

  elseif event == "CHAT_MSG_SYSTEM" then
    -- "X is already in a group": the invite failed. He is told to leave his group; his next whisper
    -- (or the "invite" from Luna's list) invites him again.
    local msg = ...
    if not msg or secret(msg) or not ERR_ALREADY_IN_GROUP_S then return end
    local pat = "^" .. ERR_ALREADY_IN_GROUP_S:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%%s", "(.+)") .. "$"
    local who = msg:match(pat)
    if not who then return end
    local target
    for _, r in pairs(ns.req) do
      if r.taken and ns.Same(r.taken, ns.Me()) and ns.Same(r.name, who) then target = r end
    end
    local b = ns.waterBuyers and ns.waterBuyers[ns.Key(who)]
    if not target and not (b and b.invited) then return end
    if target then target.waitGroup = true end
    if b and b.invited then b.waitGroup = true; b.invited = nil end
    local to = (target and target.name) or b.name
    ns.SayLater(ns.Line("inGroup", { to = to }), "WHISPER", to)
    ns.Print(L.IN_GROUP_MSG:format(ns.Base(who)))
    ns.Refresh()

  elseif event == "CHAT_MSG_WHISPER" then
    -- the rider (or water buyer) who was in another group writes back: invite him again
    local text, author = ...
    if not author or secret(author) then return end
    if ns.IsMageGUID(select(12, ...)) then ns.MarkMage(author) end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    local done
    for _, r in pairs(ns.req) do
      if r.waitGroup and ns.Same(r.name, author) then
        r.waitGroup = nil
        if invite then pcall(invite, r.name) end
        done = true
      end
    end
    local b = ns.waterBuyers and ns.waterBuyers[ns.Key(author)]
    if b and b.waitGroup then
      b.waitGroup = nil
      if invite then pcall(invite, b.name); b.invited = true end
      done = true
    end
    -- "inv", "invite pls", "inv me svp"...: invite him straight away
    if not done and text and not secret(text) and ns.IsInvWhisper(text) then ns.InviteWhisperer(author) end

  elseif event == "PLAYER_MONEY" then
    ns.OnMoney()

  elseif event == "CHAT_MSG_ADDON" then
    onAddonMessage(...)

  elseif event == "PARTY_INVITE_REQUEST" then
    local inviter = ...
    local m = ns.my
    if ns.db.autoAccept and m and m.mage and ns.Same(inviter, m.mage) then
      if AcceptGroup then pcall(AcceptGroup) end
      if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
    end

  elseif event == "GROUP_ROSTER_UPDATE" then
    if not IsInGroup() then ns.raidByMe = nil end
    if ns.raidByMe then C_Timer.After(1, ns.BackToParty) end
    C_Timer.After(0.6, ns.CheckFullParty)
    if ns.skullUntil then ns.MarkSkull() end
    if ns.current then ns.Refresh() end
    if ns.DriverActive() then C_Timer.After(0.5, ns.AutoNext) end
    -- the rider left the mage's group after the ride: the call is over
    if ns.my and ns.my.status == "taken" then
      if IsInGroup() then ns.my.grouped = true
      elseif ns.my.grouped then
        if myTicker then myTicker:Cancel() myTicker = nil end
        ns.my = nil
        ns.Refresh()
      end
    end

  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    local active = ns.DriverActive()
    if ns.wasActive and not active then ns.GoQuiet() end
    if ns.wasActive == false and active then ns.Heartbeat() end
    ns.wasActive = active
    if ns.my and not ns.CanCall() then ns.CancelTaxi() end
    ns.Refresh()

  elseif event == "SPELLS_CHANGED" then
    -- a portal just learned (level 40): the mage client switches on by itself
    ns.ResetPortals()
    local now = ns.AnyPortal()
    if now and ns.hadPortals == false then
      ns.Print(L.PORTALS_LEARNED)
      ns.Heartbeat()
      ns.wasActive = ns.DriverActive()
      if ns.ApplyPortalButton then ns.ApplyPortalButton() end
      ns.Refresh()
    end
    if ns.hadPortals ~= nil then ns.hadPortals = now end

  elseif event == "TRADE_SHOW" then
    trade = { name = ns.UnitFull("NPC"), money = 0 }

  elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" then
    if trade and GetTargetTradeMoney then
      local m = GetTargetTradeMoney()
      if not secret(m) then trade.money = m or 0 end
    end

  elseif event == "UI_INFO_MESSAGE" then
    local _, msg = ...
    if trade and msg and not secret(msg) and msg == ERR_TRADE_COMPLETE then
      -- water in the trade: a water sale (counted there); otherwise a portal tip
      local water = ns.WaterTradeDone and ns.WaterTradeDone(trade.name, trade.money)
      if not water then ns.OnPaid(trade.name, trade.money) end
      if ns.LedgerPaid then ns.LedgerPaid(trade.name, trade.money, water) end
      trade = nil
    end

  elseif event == "UNIT_SPELLCAST_START" then
    -- a portal starts: the group is told which city, in /gr (button or action bar alike)
    local unit, _, spellID = ...
    local key = unit == "player" and isPortalSpell(spellID)
    -- off duty (a portal for friends, a dungeon group): nothing said
    if key and ns.db.sayPortal ~= false and IsInGroup() and ns.OnDutyNow() then
      ns.SayLater(ns.Line("castStart", { city = ns.CityEN(key), tag = ns.TagEN(key) }), ns.GroupChan(), nil, true)
    end

  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    local unit, _, spellID = ...
    local portalKey = unit == "player" and isPortalSpell(spellID)
    if portalKey then
      local d = ns.Day()
      d.trips = d.trips + 1
      ns.db.thanks.trips = ns.db.thanks.trips + 1
      ns.HourAdd("portals")
      -- (the thank-you is now a whisper to the first-time riders only, see LedgerPortal)
      if ns.db.session then ns.db.session.portals = (ns.db.session.portals or 0) + 1 end
      ns.portalManual = nil
      if ns.LedgerPortal then ns.LedgerPortal(portalKey) end
      if ns.current then ns.current.portaled = true end
      ns.Refresh()
      ns.AutoNext()
    end
  end
end)

for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "CHAT_MSG_ADDON", "PARTY_INVITE_REQUEST", "GROUP_ROSTER_UPDATE",
  "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "SPELLS_CHANGED",
  "TRADE_SHOW", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE", "PLAYER_MONEY",
  "CHAT_MSG_SYSTEM", "CHAT_MSG_WHISPER" }) do
  ev:RegisterEvent(e)
end
ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")

-- ---------------------------------------------------------------- slash
SLASH_TAXISERVICELL1 = "/taxi"
SLASH_TAXISERVICELL2 = "/ride"
SLASH_TAXISERVICELL3 = "/taxiride"
SlashCmdList.TAXISERVICELL = function(msg)
  local raw = (msg or ""):match("^%s*(.-)%s*$")
  -- "/taxi lieu sur le toit de la banque à OG": the meeting spot, kept as written (case included)
  local cmd, rest = raw:match("^(%S+)%s*(.-)$")
  cmd = cmd and cmd:lower()
  -- the list of mages and sellers never invited: "/taxi mages", "/taxi mage Name" adds or removes one
  if cmd == "mages" then
    local n = 0
    for _, m in pairs(ns.db.mages or {}) do
      n = n + 1
      ns.Print(("  %s  |cff888888(%s, %s)|r"):format(m.n or "?", m.why == "seller" and L.MAGES_WHY_SELLER or L.MAGE_TAG, m.d or ""))
    end
    ns.Print(L.MAGES_LIST:format(n))
    return
  end
  if cmd == "mage" and rest ~= "" then
    if ns.UnmarkMage(rest) then ns.Print(L.MAGES_REMOVED:format(rest))
    else ns.MarkMage(rest, "hand"); ns.Print(L.MAGES_ADDED:format(rest)) end
    ns.Refresh()
    return
  end
  if cmd == "debugchat" then
    ns.chatDebug = not ns.chatDebug
    ns.HookChatClicks()
    ns.Print("debug chat: " .. (ns.chatDebug and "on" or "off"))
    return
  end
  if (cmd == "lieu" or cmd == "spot" or cmd == "posto") and ns.db then
    if rest ~= "" then
      ns.db.spot, ns.db.spotZone = rest, GetZoneText()
      ns.Print(L.SPOT_SET:format(rest, ns.db.spotZone or "?"))
    else
      ns.db.spot, ns.db.spotZone = nil, nil
      ns.Print(L.SPOT_CLEARED)
    end
    return
  end
  msg = raw:lower()
  local lang = msg:match("^lang%s*(%a*)$") or msg:match("^langue%s*(%a*)$")
  if lang then
    TaxiServiceLLDB = TaxiServiceLLDB or {}
    if ns.LANGS[lang] then
      TaxiServiceLLDB.lang = lang
      print("|cff9d7bffTaxi Ride|r : langue = " .. lang .. ". Tape /reload pour mettre à jour la fenêtre.")
    elseif lang == "auto" then
      TaxiServiceLLDB.lang = nil
      print("|cff9d7bffTaxi Ride|r : langue = celle du client (" .. GetLocale() .. "). Tape /reload.")
    else
      print("|cff9d7bffTaxi Ride|r : /taxi lang fr | en | it | auto  (actuelle : " .. (TaxiServiceLLDB.lang or ("auto/" .. GetLocale())) .. ")")
    end
    return
  end
  if msg == "skull" or msg == "crane" then
    if InCombatLockdown() then return end
    SkullButton():Show()
    return
  end
  if ns.sleeping then ns.Print(L.NO_FACTION) return end
  local w = msg:match("^eau%s*(%S*)$") or msg:match("^water%s*(%S*)$") or msg:match("^acqua%s*(%S*)$")
  if w and ns.WaterSlash then ns.WaterSlash(w) return end
  if msg == "mage" or msg == "mago" then ns.OpenTab("mage")
  elseif msg == "rider" or msg == "passeggero" or msg == "voyageur" then ns.OpenTab("rider")
  elseif msg == "taximap" or msg == "drivers" then ns.OpenTab("map")
  elseif msg == "map" or msg == "mappa" or msg == "carte" then ns.ShowOnMap(ns.current)
  elseif msg == "thanks" or msg == "grazie" or msg == "merci" then if ns.ShowThanks then ns.ShowThanks(true) end
  elseif msg == "prix" or msg == "prices" or msg == "prezzi" then ns.OpenTab("prices")
  elseif msg == "stats" or msg == "heures" or msg == "ore" then ns.OpenTab("stats")
  elseif msg == "historique" or msg == "history" or msg == "storico" or msg == "hist" then ns.OpenTab("hist")
  elseif msg == "caisse" or msg == "cash" or msg == "cassa" or msg == "pay" then ns.ToggleCashbox()
  elseif msg == "dire" or msg == "say" or msg == "dici" then
    ns.db.sayPortal = (ns.db.sayPortal == false)
    ns.Print(ns.db.sayPortal and L.SAY_ON or L.SAY_OFF)
  elseif msg == "session" or msg == "reset" then ns.SessionStart(true); ns.Print(L.SESSION_RESET); ns.Refresh()
  elseif msg == "help" then ns.Print(L.HELP)
  else ns.ToggleUI() end
end
