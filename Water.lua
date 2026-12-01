-- Taxi Ride - LindaLuna : selling conjured water (level 55: Conjured Crystal Water)
-- A "wtb mage water" in chat gets a whisper with the price; "yes" (or a number of stacks) invites
-- the buyer; when he opens the trade, the water is put in it; his payment is counted.
local ADDON, ns = ...
local L = ns.L

local WATER_ITEM = 8079     -- Conjured Crystal Water (requires level 55)
local WATER_SPELL = 10140   -- Conjure Water, rank 7
ns.WATER_SPELL = WATER_SPELL
local STACK = 20
local OFFER_AGAIN = 600     -- the same buyer gets the offer at most every 10 minutes
local ANSWER_TTL = 300      -- an offer waits 5 minutes for "yes"
local LOT = 6               -- the price is for 6 stacks (one full trade window, 120 water)

ns.waterBuyers = {}         -- short name (lower) -> { name, t, state = "offered" | "yes", want, given }

-- ---------------------------------------------------------------- detection
local WATER = { "water", "waters", "watter", "wter", "watr", "warer", "eau", "eaux", "flotte", "acqua", "wasser",
  "drink", "drinks", "drinking", "boisson", "boissons", "h2o", "agua" }
local WATER_PHRASE = { "crystal%s+water", "eau%s+cristal", "mage%s+water", "mage%s+eau", "conj%a*%s+water" }
local WANT = { "wtb", "wtt", "lf", "lfm", "need", "needs", "neeed", "nd", "any", "anyone", "anybody", "some", "buy",
  "buying", "pls", "plz", "please", "can", "who", "mage", "mages", "cherche", "besoin", "achete", "achète",
  "qqn", "quelqu'un", "svp", "stp", "cerco", "compro", "serve", "suche", "kaufe", "brauche" }
local SELL = { "wts", "selling", "sell", "sells", "vends", "vend", "vendo", "verkaufe", "free", "gratuit", "lfw",
  "guild", "guilde", "recruit", "recrute" }
local GROUP = { "tank", "tanks", "healer", "healers", "heal", "dps", "lfg", "lf1m", "lf2m", "lf3m", "lf4m", "raid",
  "dungeon", "donjon", "summon", "boost", "carry" }

local function has(msg, list)
  for _, w in ipairs(list) do
    if msg:find("%f[%w]" .. w:gsub("'", "%%'") .. "%f[%W]") then return true end
  end
  return false
end
local function hasPattern(msg, list)
  for _, p in ipairs(list) do if msg:find(p) then return true end end
  return false
end

-- The level asked for: "lvl 45", "level 55", "55 water", "water 45" (only the usual water levels count bare).
local LEVELS = { [5] = true, [15] = true, [25] = true, [35] = true, [45] = true, [55] = true, [60] = true }
local function levelOf(msg)
  local n = msg:match("lv?l?%s*(%d+)") or msg:match("level%s*(%d+)") or msg:match("niveau%s*(%d+)")
    or msg:match("livello%s*(%d+)") or msg:match("(%d+)%s*lv?l")
  if n then return tonumber(n) end
  for w in msg:gmatch("%f[%d](%d+)%f[%D]") do
    local v = tonumber(w)
    local after = msg:match("%f[%d]" .. w .. "%f[%D]%s*(%a*)") or ""
    if LEVELS[v] and not after:find("^stack") and not after:find("^x") then return v end
  end
end

-- How much: "3 stacks", "x3", "60 water". Returns a number of stacks, or nil.
local function stacksOf(msg)
  local n = msg:match("(%d+)%s*stacks?") or msg:match("(%d+)%s*stk") or msg:match("(%d+)%s*piles?")
    or msg:match("%f[%w]x%s*(%d+)") or msg:match("(%d+)%s*x%f[%W]")
  n = tonumber(n)
  if n and n > 12 then n = (n % STACK == 0) and n / STACK or nil end   -- "60x": 60 water, 3 stacks
  if n then return math.floor(math.max(1, math.min(12, n))) end
  for w in msg:gmatch("%f[%d](%d+)%f[%D]") do
    local v = tonumber(w)
    if v >= 20 and v % 20 == 0 and not LEVELS[v] then return math.floor(math.min(12, v / STACK)) end
  end
end

-- Is this a request for level 55 water? Returns true and the stacks wanted (or nil).
function ns.ParseWater(raw, isWhisper)
  if type(raw) ~= "string" then return nil end
  local msg = raw:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|h.-|h", ""):gsub("|h", "")
  msg = ns.StripItems(msg)   -- "[Essence of Water]", "Elemental Water": items, not mage water
  if not (has(msg, WATER) or hasPattern(msg, WATER_PHRASE)) then return nil end
  -- "anyone selling water?" is a buyer: the seller words count only when nobody is asked
  local asking = msg:find("any%a*%s+sell") or msg:find("who%s+sell") or msg:find("qqn%s+vend") or msg:find("qui%s+vend")
  if (has(msg, SELL) and not asking) or has(msg, GROUP) then return nil end
  -- a seller's ad ("55 Mage Water and Portals for a tip"): only a clear "wtb / lf / need" makes it a call
  if not isWhisper and ns.IsAd(msg) and not (has(msg, { "wtb", "lf", "lfm", "need", "buy", "buying", "cherche", "achete" }) or asking) then return nil end
  if not isWhisper and not (has(msg, WANT) or hasPattern(msg, WATER_PHRASE) or msg:find("%?")) then return nil end
  local lvl = levelOf(msg)
  if lvl and lvl < 55 then return nil end   -- lower water: ours needs level 55
  return true, stacksOf(msg)
end

-- ---------------------------------------------------------------- stock and price
local function count()
  local get = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(get, WATER_ITEM)
  return (ok and type(n) == "number" and not ns.IsSecret(n)) and n or 0
end
ns.WaterStock = count

function ns.CanSellWater()
  return ns.db and ns.db.water and ns.IsMage() and ns.db.onDuty and not ns.InPausedInstance()
    and (ns.Known(WATER_SPELL) or count() > 0)
end

-- silver: the price of a lot of 6 stacks, prorated for fewer
local function priceOf(stacks) return math.ceil((ns.db.waterPrice or 100) * stacks / LOT) end

local WATER_THANKS = "Thank you! Whisper me next time you need water, add me as a friend!"
local thanked = {}
local function key(name) return ns.Key(name) end
function ns.IsWaterBuyer(name)
  local b = name and ns.waterBuyers[key(name)]
  return b and b.state == "yes" and GetTime() - b.t < 900
end

-- ---------------------------------------------------------------- the sale
-- A water request: one whisper (price and where I am) and the invite, at once.
local function offer(author, stacks)
  local k = key(author)
  local b = ns.waterBuyers[k]
  if b and GetTime() - b.t < OFFER_AGAIN then return end
  stacks = stacks or LOT
  b = { name = author, t = GetTime(), state = "yes", want = stacks, given = 0 }
  ns.waterBuyers[k] = b
  ns.HourAdd("waterCalls")
  if ns.IsFreeName(author) then
    ns.SayLater(ns.Line("waterFree", { guild = ns.GuildOf(author), place = ns.WhereEN(), to = author }), "WHISPER", author)
  else
    ns.SayLater(ns.FormatMsg("water", { prix = ns.PriceText(ns.db.waterPrice or 100), lieu = ns.WhereText(),
      priceEN = ns.PriceEN(ns.db.waterPrice or 100), placeEN = ns.WhereEN(), silver = ns.db.waterPrice or 100, to = author }),
      "WHISPER", author)
  end
  if (not IsInGroup() or UnitIsGroupLeader("player")) and not ns.IsMageName(author) then
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if invite and GetNumGroupMembers() < 5 then
      pcall(invite, author); b.invited = true
      if ns.WantSkull then ns.WantSkull(300) end
    end
  end
  ns.Print(L.WATER_ASKED:format(ns.Short(author), stacks))
  local short = stacks * STACK - count()
  if short > 0 then ns.Print(L.WATER_SHORT:format(short, ns.Short(author))) end
end

-- After the invite, a whisper can still change the amount ("3", "2 stacks") or say no.
local function answer(b, msg)
  local m = msg:lower()
  if m:find("%f[%w]no%f[%W]") or m:find("%f[%w]non%f[%W]") or m:find("%f[%w]nein%f[%W]") or m:find("no thanks") then
    ns.waterBuyers[key(b.name)] = { name = b.name, t = GetTime(), state = "no" }
    if b.invited and not (ns.InGroup(b.name) and (b.given or 0) > 0) then
      local un = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
      if un then pcall(un, ns.Short(b.name)) end
    end
    return true
  end
  local n = stacksOf(m) or tonumber(m:match("%f[%d](%d+)%f[%D]") or "")
  if n and n > 12 then n = (n % STACK == 0) and n / STACK or nil end
  if n then
    b.want = math.floor(math.max(1, math.min(12, n)))
    b.t = GetTime()
    ns.Print(L.WATER_ASKED:format(ns.Short(b.name), b.want))
    return true
  end
end

-- Put the buyer's water in the trade window (whole stacks first, six slots at most).
local function fillTrade(b)
  if InCombatLockdown() or not (C_Container and C_Container.GetContainerNumSlots and ClickTradeButton) then return 0 end
  local left = b.want * STACK - (b.given or 0)
  local slot, placed = 0, 0
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for s = 1, C_Container.GetContainerNumSlots(bag) do
      if left <= 0 or slot >= 6 then break end
      local info = C_Container.GetContainerItemInfo(bag, s)
      if info and info.itemID == WATER_ITEM and not info.isLocked then
        slot = slot + 1
        ClearCursor()
        C_Container.PickupContainerItem(bag, s)
        ClickTradeButton(slot)
        placed = placed + (info.stackCount or 0)
        left = left - (info.stackCount or 0)
      end
    end
  end
  ClearCursor()
  return placed
end

-- ---------------------------------------------------------------- counting the water sold
-- What is really in my side of the trade window: water put by the addon or by hand, to anyone.
local function tradeWater()
  if not GetTradePlayerItemLink then return 0 end
  local n = 0
  for i = 1, 6 do
    local ok, link = pcall(GetTradePlayerItemLink, i)
    if ok and type(link) == "string" and not ns.IsSecret(link) and link:find("item:" .. WATER_ITEM .. ":", 1, true) then
      local ok2, _, _, num = pcall(GetTradePlayerItemInfo, i)
      n = n + ((ok2 and type(num) == "number" and not ns.IsSecret(num)) and num or 0)
    end
  end
  return n
end

local trade
-- Called by the core when a trade completes: true when water was sold (the core then does not count
-- the gold a second time as a portal tip).
function ns.WaterTradeDone(name, money)
  local t = trade
  if not t then return false end
  local given = t.waterAtAccept or t.water or 0
  trade = nil
  if given <= 0 then return false end
  -- water given while not selling (sale off, off duty, paused in a dungeon) and not to a buyer of
  -- mine: a gift, not a sale. Nothing counted, no whisper.
  if not t.buyer and not ns.CanSellWater() then return false end
  money = money or 0
  local d = ns.Day()
  d.water = (d.water or 0) + given
  ns.HourAdd("water", given)
  d.waterCopper = (d.waterCopper or 0) + money
  d.copper = d.copper + money
  ns.db.thanks.since = ns.db.thanks.since + money
  -- a thank-you whisper, so he calls me next time (once per buyer every 10 minutes)
  local who = name or t.name
  if who and money > 0 then
    local k = key(who)
    thanked[k] = thanked[k] or 0
    if GetTime() - thanked[k] > 600 or thanked[k] == 0 then
      thanked[k] = GetTime()
      ns.SayLater(ns.Line("waterThanks", { to = who }), "WHISPER", who)
    end
  end
  ns.Print(L.WATER_SOLD:format(ns.Base(name or t.name or "?"), ns.Money(money), given))
  local b = (name or t.name) and ns.waterBuyers[key(name or t.name)]
  if b and b.state == "yes" then
    b.given = (b.given or 0) + given
    if b.given >= (b.want or LOT) * STACK then
      ns.waterBuyers[key(b.name)] = { name = b.name, t = GetTime(), state = "done" }
      -- invited only for the water (not a portal rider): he leaves the group
      local rider = false
      for _, r in pairs(ns.req) do if ns.Same(r.name, b.name) then rider = true end end
      if b.invited and not rider then
        local un = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
        if un then pcall(un, ns.Short(b.name)) end
      end
    end
  end
  ns.Refresh()
  return given   -- how many waters (true for the core: it was a water sale)
end

-- ---------------------------------------------------------------- events
local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, ...)
  if ns.sleeping or not ns.db then return end
  if event == "TRADE_SHOW" then
    local n = ns.UnitFull("NPC")
    local b = n and ns.waterBuyers[key(n)]
    trade = { name = n, buyer = (b and b.state == "yes") and b or nil, water = 0 }
    if trade.buyer then
      C_Timer.After(0.3, function()
        if not trade or trade.buyer ~= b then return end
        local placed = fillTrade(b)
        local stacks = math.ceil(placed / STACK)
        ns.Print(L.WATER_PLACED:format(placed, ns.PriceText(priceOf(stacks))))
      end)
    end

  elseif event == "TRADE_PLAYER_ITEM_CHANGED" then
    if trade then trade.water = tradeWater() end

  elseif event == "TRADE_ACCEPT_UPDATE" then
    -- when I accept, what I give is final
    local mine = ...
    if trade then
      trade.water = tradeWater()
      if mine == 1 then trade.waterAtAccept = trade.water end
    end

  elseif event == "TRADE_CLOSED" then
    local t = trade
    C_Timer.After(2, function() if trade == t then trade = nil end end)

  elseif event == "BAG_UPDATE_DELAYED" then
    ns.Refresh()

  else -- chat
    local msg, author = ...
    local guid = select(12, ...)
    if not ns.CanSellWater() then return end
    if ns.IsSecret(msg) or ns.IsSecret(author) or not author or ns.IsMe(author, guid) then return end
    ns.SetLang(author, msg)
    if ns.IsBlocked(author) then return end
    local isWhisper = (event == "CHAT_MSG_WHISPER")
    if not isWhisper and ns.IsMageGUID(guid) then return end   -- another mage selling
    local b = ns.waterBuyers[key(author)]
    if isWhisper and b and b.state == "yes" and GetTime() - b.t < ANSWER_TTL then
      if answer(b, msg) then return end
    end
    local ok, stacks = ns.ParseWater(msg, isWhisper)
    if ok then offer(author, stacks) end
  end
end)
for _, e in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER",
  "TRADE_SHOW", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "BAG_UPDATE_DELAYED" }) do
  f:RegisterEvent(e)
end

-- /taxi eau [on | off | 1.5]
function ns.WaterSlash(arg)
  arg = arg or ""
  if arg == "on" then ns.db.water = true
  elseif arg == "off" then ns.db.water = false
  else
    local v = tonumber((arg:gsub(",", ".")))
    if v and v > 0 then ns.db.waterPrice = math.floor(v * 100 + 0.5) end
  end
  ns.Print((ns.db.water and L.WATER_ON or L.WATER_OFF):format(ns.PriceText(ns.db.waterPrice or 100), count()))
  ns.Refresh()
end
