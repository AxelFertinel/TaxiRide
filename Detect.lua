-- Taxi Ride - LindaLuna : finds portal requests in chat from players without the addon
local ADDON, ns = ...

local SERVICE = { "port", "ports", "portal", "portals", "portail", "portails", "portale", "portali", "tp", "taxi",
  "prt", "portl", "protal", "portla", "tele", "teleport", "telep", "tps" }
-- "LF mage UC", "WTB mage to TB": a mage asked for by name counts when a city is said (or by whisper)
local MAGE = { "mage", "mages", "mago", "magier", "magus" }
local WANT = { "wtb", "lf", "lfm", "need", "needs", "any", "anyone", "pls", "plz", "please", "can", "who",
  "cherche", "besoin", "qqn", "quelqu'un", "svp", "stp", "cerco", "serve", "qualcuno", "suche", "brauche" }
-- without a city, only a clear request counts in public chat ("lf port", "wtb portal")
local STRONG = { "wtb", "lf", "lfm", "need", "cherche", "cerco", "suche" }
local SELL = { "wts", "wtt", "selling", "sell", "vends", "vend", "vendo", "verkaufe", "lfw", "guild", "guilde", "gilda", "recruit", "recrute" }
-- group finding, dungeons, summons: "LFM Stockade need tank, can port" is not a taxi call
local GROUP = { "tank", "tanks", "healer", "healers", "heal", "heals", "dps", "lfg", "lf1m", "lf2m", "lf3m", "lf4m",
  "raid", "dungeon", "donjon", "stockade", "stockades", "stocks", "deadmines", "summon", "summons", "boost", "carry",
  "run", "runs", "trainer", "formateur", "lehrer", "addon" }
-- names that contain a portal word but are places or things, not a ride
local NOISE = { "dark portal", "portail des t[^%s]*", "dunkle portal", "portale oscuro", "port of %a+", "port de %a+",
  "portal trainer", "portal reagent", "rune of portals" }

local function has(msg, list)
  for _, w in ipairs(list) do
    if msg:find("%f[%w]" .. w:gsub("'", "%%'") .. "%f[%W]") then return true end
  end
  return false
end

-- A portal / water seller's ad in public chat: "WTS Mage Portals", "selling water and ports, /w me".
local SELLS = { "wts", "wtt", "selling", "sell", "sells", "vends", "vend", "vendo", "verkaufe" }
local GOODS = { "port", "ports", "portal", "portals", "portail", "portails", "portale", "portali", "tp", "tps", "taxi",
  "mage", "mages", "mago", "magier", "water", "eau", "acqua", "wasser", "agua" }
function ns.IsSellerAd(raw)
  if type(raw) ~= "string" or ns.IsSecret(raw) then return false end
  local msg = raw:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|h.-|h", ""):gsub("|h", "")
  msg = ns.StripItems(msg)   -- "WTS [Essence of Water]" is not a mage
  if has(msg, STRONG) then return false end   -- "WTB portal": a rider
  return has(msg, GOODS) and (has(msg, SELLS) or ns.IsAd(msg))
end

-- words that mark where the rider IS ("in TB", "from TB", "@TB") and where he GOES ("to UC", "pour UC")
local FROM_W = { from = true, ["in"] = true, at = true, depuis = true, dans = true, da = true, von = true, aus = true }
local TO_W = { to = true, ["for"] = true, vers = true, pour = true, per = true, nach = true, a = true }

-- Every capital named in the message, in the order it is written.
local function mentions(msg)
  local found, seen = {}, {}
  for _, k in ipairs(ns.ALL) do
    local best
    for _, p in ipairs(ns.DEST[k].keys) do
      local s = msg:find(p)
      if s and (not best or s < best) then best = s end
    end
    if best and not seen[k] then seen[k] = true; found[#found + 1] = { k = k, pos = best } end
  end
  table.sort(found, function(a, b) return a.pos < b.pos end)
  return found
end

-- "wtb port TB - UC", "from TB to UC", "in TB need UC", "UC pls, @TB": where the rider goes, and where he is.
function ns.ParseRoute(raw)
  if type(raw) ~= "string" then return nil end
  local msg = raw:lower()
  local m = mentions(msg)
  if #m == 0 then return nil end
  local dest, from
  for _, c in ipairs(m) do
    local before = msg:sub(1, c.pos - 1)
    local w = before:match("([%w']+)[%s]*$")
    if before:match("@%s*$") or (w and FROM_W[w]) then from = from or c.k
    elseif w and TO_W[w] then dest = dest or c.k end
  end
  if not dest and not from then
    dest = m[#m].k
    if #m >= 2 then from = m[1].k end
  elseif not dest then
    for _, c in ipairs(m) do if c.k ~= from then dest = c.k; break end end
  elseif not from and #m >= 2 then
    for _, c in ipairs(m) do if c.k ~= dest then from = c.k; break end end
  end
  return dest, from
end

-- Returns a destination key ("?" when the city is not said) and where the rider says he is,
-- or nil when it is not a request.
function ns.ParseRequest(raw, isWhisper)
  if type(raw) ~= "string" then return nil end
  local msg = raw:lower()
    :gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    :gsub("|h.-|h", ""):gsub("|h", "")
    :gsub("\226\134\146", " > "):gsub("\226\158\148", " > ")   -- the arrows (UTF-8) as ">"
  for _, n in ipairs(NOISE) do msg = msg:gsub(n, " ") end
  if has(msg, SELL) or has(msg, GROUP) then return nil end
  if not has(msg, SERVICE) and not (has(msg, MAGE) and (isWhisper or ns.ParseRoute(msg))) then return nil end
  if not isWhisper and ns.IsAd(msg) and not has(msg, STRONG) then return nil end   -- a seller's ad
  if not isWhisper and not (has(msg, WANT) or msg:find("%?")) then return nil end
  local dest, from = ns.ParseRoute(msg)
  if not dest and not isWhisper and not has(msg, STRONG) then return nil end
  return dest or "?", from
end

-- Places a mage cannot open a portal to on this server (Stonard, and the cities of later expansions).
-- A call naming one of them is not a call for me: ignored (a whisper gets a polite answer).
local NO_PORTAL = {
  { "%f[%a]ston+ard?%f[%A]", "Stonard" }, { "%f[%a]stonar%f[%A]", "Stonard" }, { "%f[%a]stonrad%f[%A]", "Stonard" },
  { "%f[%a]theramore", "Theramore" }, { "%f[%a]thera%f[%A]", "Theramore" },
  { "%f[%a]shatt?ra?t?h?%f[%A]", "Shattrath" }, { "%f[%a]shatt", "Shattrath" },
  { "%f[%a]dalaran", "Dalaran" }, { "%f[%a]dala%f[%A]", "Dalaran" },
  { "%f[%a]silvermoon", "Silvermoon" }, { "%f[%a]smc%f[%A]", "Silvermoon" }, { "%f[%a]exodar", "Exodar" },
  { "%f[%a]tol barad", "Tol Barad" },
}
function ns.NoPortalPlace(raw)
  if type(raw) ~= "string" then return nil end
  local msg = raw:lower()
  for _, p in ipairs(NO_PORTAL) do if msg:find(p[1]) then return p[2] end end
end

-- Only the city, for answers like "stormwind pls" after the mage asked which city.
-- All six capitals are recognised, so a call for the other faction's city is spotted and dropped.
function ns.ParseDest(raw)
  if type(raw) ~= "string" then return nil end
  local msg = raw:lower()
  for _, k in ipairs(ns.ALL) do
    for _, p in ipairs(ns.DEST[k].keys) do
      if msg:find(p) then return k end
    end
  end
end

-- General and LocalDefense belong to the zone you are in. Trade is shared by all the capitals,
-- like LookingForGroup and custom "world" channels: a rider there can be in any city.
local LOCAL_CHAN = { [1] = true, [22] = true }

local NO_PORTAL_WHISPER = "Sorry, there is no portal to %s on this server. I can open portals to %s."
local noPortalAnswered = {}
local chat = CreateFrame("Frame")
chat:SetScript("OnEvent", function(_, event, msg, author, _, _, _, _, zoneChannelID, _, _, _, guid)
  -- sellers ("WTS Mage Portals") and mages talking in public: remembered, never invited (even off duty)
  if ns.db and event ~= "CHAT_MSG_WHISPER" and author and not ns.IsSecret(author) and not ns.IsSecret(msg)
    and not ns.IsMe(author, guid) then
    if ns.IsSellerAd(msg) then ns.MarkMage(author, "seller")
    elseif ns.IsMageGUID(guid) then ns.MarkMage(author) end
  end
  if ns.sleeping or not ns.db or not ns.db.scanChat or not ns.DriverActive() then return end
  if ns.IsSecret(msg) or ns.IsSecret(author) or not author or ns.IsMe(author, guid) then return end
  if ns.IsBlocked(author) or ns.IsMuted(author) then return end
  local isWhisper = (event == "CHAT_MSG_WHISPER")
  ns.SetClassFromGUID(author, guid)
  ns.SetLang(author, msg)
  -- another mage selling ("55 Mage Water and Portals for a tip"): never a call
  if not isWhisper and ns.IsMageGUID(guid) then return end
  if isWhisper and ns.IsMageGUID(guid) then ns.MarkMage(author) end
  -- answer to a price we proposed by whisper: "yes" takes the ride, "no" drops it
  if isWhisper then
    for id, r in pairs(ns.req) do
      if r.offer and not r.taken and r.source == "chat" and ns.Same(r.name, author) then
        local m = msg:lower()
        if m:find("%f[%w]yes%f[%W]") or m:find("%f[%w]ok%f[%W]") or m:find("%f[%w]okay%f[%W]") or m:find("%f[%w]si%f[%W]")
          or m:find("sì") or m:find("%f[%w]oui%f[%W]") or m:find("%f[%w]ja%f[%W]") or m:find("%f[%w]y%f[%W]") then
          ns.OfferAccepted(id, r.offer)
        elseif m:find("%f[%w]no%f[%W]") or m:find("%f[%w]non%f[%W]") or m:find("%f[%w]nein%f[%W]") then
          ns.OfferRefused(id)
        end
        return
      end
    end
  end
  -- answer to "which city are you in?": that is where the ride starts
  if isWhisper then
    for _, r in pairs(ns.req) do
      if r.askWhere and not r.taken and ns.Same(r.name, author) then
        local d = ns.ParseDest(msg)
        if d then
          r.from, r.askWhere = d, nil
          if ns.Shown(r) then ns.Alert(r) end
          ns.Refresh()
          return
        end
      end
    end
  end
  -- answer to "which city?" from a rider we already accepted
  if isWhisper then
    for _, r in pairs(ns.req) do
      if r.taken and not r.dest and ns.Same(r.name, author) then
        local d = ns.ParseDest(msg)
        if d and ns.CanPortal(d) then r.dest = d; ns.SetPortal(d); ns.Refresh() end
        return
      end
    end
  end
  -- players with the addon already arrive through the network
  for _, r in pairs(ns.req) do
    if r.source == "net" and ns.Same(r.name, author) then return end
  end
  local dest, said = ns.ParseRequest(msg, isWhisper)
  if not dest then return end
  -- "wtb port stonard": no portal there on this server, not a call for me
  local nowhere = ns.NoPortalPlace(msg)
  if nowhere then
    if isWhisper then
      local k = ns.Key(author)
      noPortalAnswered[k] = noPortalAnswered[k] or 0
      if GetTime() - noPortalAnswered[k] > 300 or noPortalAnswered[k] == 0 then
        noPortalAnswered[k] = GetTime()
        ns.SayLater(ns.Line("noPortal", { where = nowhere, list = ns.TagList(), to = author }), "WHISPER", author)
      end
    end
    return
  end
  if dest == "?" then dest = nil elseif not ns.CanPortal(dest) then return end
  -- "WTB to OG" while I stand in OG: not a portal I can open for him (a whisper gets a short answer)
  local here = ns.MyCity()
  if dest and dest == here then
    if isWhisper then
      local k = ns.Key(author) .. ":same"
      if GetTime() - (noPortalAnswered[k] or -999) > 300 then
        noPortalAnswered[k] = GetTime()
        ns.SayLater(ns.Line("sameCity", { here = ns.TagEN(here), list = ns.TagList(here), to = author }), "WHISPER", author)
      end
    end
    return
  end
  if isWhisper then
    ns.AddChatRequest(author, dest, "?", nil, said, "whisper")
  elseif event == "CHAT_MSG_CHANNEL" and not LOCAL_CHAN[zoneChannelID or 0] then
    -- Trade: only the message can tell where the rider is ("TB - UC", "in TB"); otherwise "?"
    ns.AddChatRequest(author, dest, "?", nil, said, "wide")
  else
    -- Say, Yell, General: heard where I stand, the rider is in my city or my zone
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
    local zone = GetZoneText() or "?"
    ns.AddChatRequest(author, dest, zone, here, ns.CityAt(here, zone), "local")
  end
end)
for _, e in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER" }) do
  chat:RegisterEvent(e)
end
