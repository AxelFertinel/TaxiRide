-- Taxi Ride: who paid, who did not ("Caisse" / cash box).
-- Every rider the mage takes (accepted call, "inv" whisper, anyone in his group while on duty) gets an
-- entry: destination, price, money received, portal cast or not, still in the group or gone.
-- A small window lists the group, one line each with a clear status, and below it the riders who took
-- the portal and left without paying (with a "Remind" whisper).
local _, ns = ...
local L = ns.L

-- what is said to the riders in the group chat is in English (they come from everywhere)
local ASK_DEST = "Thanks %s! Where do you want to go: %s?"
local WARN_WHISPER = "Hi! Last time you took my portal without paying. Please trade %s (last ride + this one) before the portal. If it happens again, you will be blacklisted from my portals."
local WARN_WHISPER_NOW = "Hi! Last time you took my portal without paying. Please trade %s before the portal. If it happens again, you will be blacklisted from my portals."
local UNPAID_WHISPER = "Hi! You took my portal without paying (%s). Please send the payment by trade or mail, otherwise you will be blacklisted from my portals."
local CITY_EN = { OG = "Orgrimmar", UC = "Undercity", TB = "Thunder Bluff", SW = "Stormwind", IF = "Ironforge", DN = "Darnassus" }
local KEEP = 500           -- entries kept (History tab)
local RECENT = 3 * 3600    -- an entry is "the same ride" for 3 hours
local LEFT_SHOWN = 2 * 3600 -- riders gone without paying stay in the box 2 hours
local ROW_H = 20
local secret = function(v) return ns.IsSecret and ns.IsSecret(v) end

local function db()
  ns.db.ledger = ns.db.ledger or {}
  return ns.db.ledger
end
local function key(name) return name and ns.Key(name) end

-- the latest entry for that player, within 3 hours
function ns.LedgerFind(name)
  local k = key(name)
  if not k then return end
  local now = time()
  for _, e in ipairs(db()) do
    if e.k == k and now - e.t < RECENT then return e end
  end
end

-- how many rides this player already paid (or got settled), all the history
function ns.LoyalCount(name)
  local k = key(name)
  if not k then return 0 end
  local n = 0
  for _, e in ipairs(db()) do
    if e.k == k and ((e.paid or 0) > 0 or e.ok) and not (e.water and not e.dest) then n = n + 1 end
  end
  return n
end

-- a real city ("?" = the rider did not say it)
local function validDest(k) return type(k) == "string" and ns.DEST[k] ~= nil end
-- the city of his call, while it is in the list (he may say it after being invited); the portal
-- actually cast for him wins over everything
local function syncDest(e)
  if e.portalDest or e.water and not e.dest then return end
  for _, q in pairs(ns.req) do
    if validDest(q.dest) and ns.Same(q.name, e.full or e.n) then e.dest = q.dest end
  end
end
-- the payment is settled (trade or "OK"): his line in the Mage tab is done too
local function clearCall(e)
  syncDest(e)
  for id, q in pairs(ns.req) do
    if q.taken and ns.Same(q.taken, ns.Me()) and ns.Same(q.name, e.full or e.n) then ns.Finish(id, true) end
  end
end

-- a warned player comes back: he is told once, by whisper, what he owes (the unpaid rides + this one)
local function warnWhisper(e)
  if not e or e.warnWhispered or e.water or ns.WarnCount(e.k) == 0 then return end
  e.warnWhispered = true
  local owed, old = e.price or ns.db.portalPrice or 50, 0
  for _, o in ipairs(db()) do
    if o ~= e and o.k == e.k and o.left and (o.portaled or o.unpaid) and not ((o.paid or 0) > 0 or o.ok) and not o.water then
      owed, old = owed + (o.price or ns.db.portalPrice or 50), old + 1
    end
  end
  -- unpaid rides in the history: the total; warned by hand without one: this ride only
  ns.SayLater(ns.Line(old > 0 and "warn" or "warnNow", { silver = owed, to = e.full or e.n }), "WHISPER", e.full or e.n)
end

local function add(name, dest, price, water)
  if not name or secret(name) then return end
  local e = ns.LedgerFind(name)
  -- a new ride once the previous one is over (he left the group after it)
  if e and e.left then e = nil end
  if not e then
    e = { n = ns.Base(name), k = key(name), t = time(), day = ns.Today(), paid = 0 }
    -- a returning customer: told once, when he comes back
    local before = ns.LoyalCount(name)
    if before > 0 then ns.Print("|cffffd100" .. L.LOYAL_MSG:format(e.n, before + 1) .. "|r") end
    -- he already left without paying: you are told before the portal
    local w = ns.WarnCount(e.k)
    if w > 0 then ns.Print("|cffff8800" .. L.WARN_BACK:format(e.n, w) .. "|r"); e.warnSaid = true end
    table.insert(db(), 1, e)
    if ns.LedgerDirty then ns.LedgerDirty() end   -- (defined further down)
    while #db() > KEEP do table.remove(db()) end
    ns.cashHidden = nil
  end
  -- "Name-Realm" when a source gives the realm (needed to whisper a player of another realm)
  -- the name to whisper: "Kael Voss", or "Name-Real Realm" for a player of a real other realm
  local w = ns.Whisperable(ns.Short(name))
  if not e.full or (w:find("-", 1, true) and not e.full:find("-", 1, true)) then e.full = w end
  if validDest(dest) and not e.portalDest then e.dest = dest end
  if e.dest and not validDest(e.dest) then e.dest = nil end
  if price and price > 0 then e.price = price end
  if water then e.water = true end
  warnWhisper(e)
  return e
end
ns.LedgerAdd = add

-- ---------------------------------------------------------------- hooks
hooksecurefunc(ns, "Accept", function(id)
  local r = ns.req[id]
  if r and r.taken and ns.Same(r.taken, ns.Me()) then
    add(r.name, r.dest, ns.RidePrice(r))
  end
end)
if ns.InviteWhisperer then
  hooksecurefunc(ns, "InviteWhisperer", function(author) if ns.OnDutyNow() then add(author) end end)
end
-- "Unpaid" in the Mage tab: the entry says so too
local finish = ns.Finish
ns.Finish = function(id, paid, ...)
  local r = ns.req[id]
  if r and paid == false then
    local e = add(r.name, r.dest)
    if e then e.unpaid = true end
  end
  return finish(id, paid, ...)
end

-- money received in a trade (portal tip or water sale)
function ns.LedgerPaid(name, copper, water)
  if not name or secret(name) or not copper or secret(copper) or copper <= 0 or not ns.IsMage() then return end
  local e = ns.LedgerFind(name)
  if e and e.left and not water then e = nil end   -- his ride is over: the money is for an old debt
  if not e then
    -- someone who owes an old ride pays by trade, out of the group: the debt is settled
    if not water and ns.HasDebt(name) then ns.PayDebt(name, copper, "trade") return end
    -- a water sale counts even out of the group
    if not ns.InGroup(name) and not water then return end
    e = add(name)
  end
  -- the unpaid rides of before are paid first, then this one
  if not water and ns.HasDebt(name, e) then copper = ns.PayDebt(name, copper, "trade", e) end
  if copper > 0 then
    e.paid = (e.paid or 0) + copper
    e.unpaid = nil
  end
  if water then
    e.water = true
    if type(water) == "number" then e.waterQty = (e.waterQty or 0) + water end
  end
  if not water and ((e.paid or 0) > 0 or e.ok) then clearCall(e) end
  if ns.ApplyPortalButton then ns.ApplyPortalButton() end
  ns.CheckFullGroup()
  -- money accepted for a portal, city not known yet: ask him in the group chat
  local to = e.full or e.n
  if not e.water and not e.dest and not e.askedDest and ns.OnDutyNow() and ns.InGroup(to) then
    e.askedDest = true
    ns.SayLater(ns.Line("askPaid", { name = e.n, list = ns.TagList(), to = e.full or e.n }), ns.GroupChan())
  end
  ns.RefreshCashbox()
end

-- his answer, in the group chat or by whisper: "UC", "undercity pls", "fossoyeuse"...
local function onAnswer(msg, author)
  if not msg or not author or secret(msg) or secret(author) then return end
  local e = ns.LedgerFind(author)
  if not e or e.left or e.water or e.portalDest then return end
  if validDest(e.dest) and not e.askedDest then return end
  local k = ns.ParseDest and ns.ParseDest(msg)
  if not k then return end
  local mine = false
  for _, o in ipairs(ns.ORDER) do if o == k then mine = true end end
  if not mine then return end
  e.dest, e.askedDest = k, nil
  ns.Print(L.CB_DEST_SET:format(e.n, ns.DestName(k)))
  -- the portal button is set to his city when no other ride is under way
  if not ns.current and ns.CanPortal(k) then ns.SetPortal(k) end
  ns.RefreshCashbox()
end

-- members of my group (names), me excluded
local function members()
  local list = {}
  local n = GetNumGroupMembers() or 0
  if n == 0 then return list end
  if IsInRaid() then
    for i = 1, n do
      local u = "raid" .. i
      if not UnitIsUnit(u, "player") then
        local nm = ns.UnitFull(u)
        if nm then list[#list + 1] = nm end
      end
    end
  else
    for i = 1, n - 1 do
      local nm = ns.UnitFull("party" .. i)
      if nm then list[#list + 1] = nm end
    end
  end
  return list
end

-- a portal was cast: everyone in the group took (or can take) it, to that city
function ns.LedgerPortal(dest)
  for _, nm in ipairs(members()) do
    local e = ns.LedgerFind(nm) or (ns.OnDutyNow() and add(nm))
    -- someone who asked for another city waits for his own portal: this one is not his
    local other = validDest(dest) and validDest(e and e.dest) and e.dest ~= dest and not e.portalDest
    if e and not e.left and not other then
      e.portaled = true
      if validDest(dest) and not e.water then e.dest = dest; e.portalDest = true end
      local paid = (e.paid or 0) > 0 or e.ok
      -- first ride with me and paid: a thank-you whisper, once
      if paid and not e.thanked and not e.water and ns.db.sayPortal ~= false and ns.LoyalCount(e.full or e.n) <= 1 then
        e.thanked = true
        ns.SayLater(ns.Line("thanks", { to = e.full or e.n, list = ns.TagList() }), "WHISPER", e.full or e.n)
      end
      -- paid and gone through: out of the group after a while, the place goes to the next call
      if paid and not e.water and ns.db.autoKick ~= false and ns.OnDutyNow() then
        local who = nm
        C_Timer.After(25, function()
          if not (IsInGroup() and UnitIsGroupLeader("player")) or not ns.InGroup(who) then return end
          local un = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
          if un and pcall(un, who) then ns.Print(L.KICKED:format(ns.Base(who))) end
        end)
      end
    end
  end
  ns.RefreshCashbox()
end

local function isPaid(e) return (e.paid or 0) > 0 or e.ok end

-- ---------------------------------------------------------------- what a player took with me (History)
-- portals taken, waters bought (older sales without the count: estimated from the price, 6 stacks = 120),
-- gold paid, unpaid rides, first and last time.
-- All players in one pass over the history, kept until something changes (the History tab refreshes
-- every second: 500 lines x every player each time would stutter).
local cache
local function dirty() cache = nil end
ns.LedgerDirty = dirty
local function buildCache()
  local by, order = {}, {}
  local lot = (ns.db.waterPrice or 100) * 100
  for _, e in ipairs(db()) do
    local k = e.k
    if k then
      local st = by[k]
      if not st then
        st = { portals = 0, water = 0, waterGuess = false, paid = 0, unpaid = 0, rides = 0, noShow = 0 }
        by[k] = st
        order[#order + 1] = k
      end
      st.n = st.n or e.n
      st.guild = st.guild or e.guild   -- the newest line comes first
      st.rides = st.rides + 1
      st.paid = st.paid + (e.paid or 0)
      if e.portaled and (e.dest or not e.water) then st.portals = st.portals + 1 end
      if e.water then
        if e.waterQty then st.water = st.water + e.waterQty
        elseif (e.paid or 0) > 0 then st.water = st.water + math.floor((e.paid / lot) * 120 + 0.5); st.waterGuess = true end
      end
      if e.left and (e.portaled or e.unpaid) and not isPaid(e) and not e.water then st.unpaid = st.unpaid + 1 end
      if e.noShow then st.noShow = st.noShow + 1 end
      if not st.first or e.t < st.first then st.first = e.t end
      if not st.last or e.t > st.last then st.last = e.t end
    end
  end
  cache = { by = by, order = order }
  return cache
end
local EMPTY = { portals = 0, water = 0, waterGuess = false, paid = 0, unpaid = 0, rides = 0, noShow = 0 }
function ns.PlayerStats(name)
  local c = cache or buildCache()
  return c.by[ns.Key(name)] or EMPTY
end
-- every player of the history (Clients view)
function ns.AllPlayers()
  return (cache or buildCache()).order
end
hooksecurefunc(ns, "Refresh", dirty)

-- he never joined (invite not accepted): "did not come" in the history
function ns.LedgerNoShow(name)
  local e = ns.LedgerFind(name)
  if e and not e.inGroup and not isPaid(e) then
    e.noShow, e.left = true, time()
  end
  dirty()
end

-- ---------------------------------------------------------------- debts (rides taken and not paid)
local function debts(k, except)
  local list = {}
  for _, o in ipairs(db()) do
    if o ~= except and o.k == k and o.left and (o.portaled or o.unpaid) and not isPaid(o) and not o.water then
      list[#list + 1] = o
    end
  end
  table.sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
  return list
end
function ns.HasDebt(name, except) return #debts(ns.Key(name), except) > 0 end

-- Money from someone who owes: his oldest unpaid rides are paid first (at their price).
-- When nothing is owed any more, his "did not pay" warning goes. Returns what is left of the money.
function ns.PayDebt(name, copper, via, current)
  local k = ns.Key(name)
  local list = debts(k, current)
  local paidRides, total = 0, copper
  for i, o in ipairs(list) do
    if copper <= 0 then break end
    local due = (o.price or ns.db.portalPrice or 50) * 100
    -- the last debt takes what is left when no current ride is waiting for it
    local give = (i == #list and not current) and copper or math.min(due, copper)
    o.paid, o.unpaid, o.via = (o.paid or 0) + give, nil, via
    copper = copper - give
    paidRides = paidRides + 1
  end
  if paidRides == 0 then return copper end
  local who = (list[1] and list[1].n) or ns.Base(name)
  local left = #debts(k, current)
  ns.Print("|cff66ff66" .. L.DEBT_PAID:format(who, ns.Money(total - copper),
    via == "mail" and L.VIA_MAIL or L.VIA_TRADE, paidRides) .. "|r")
  if left == 0 and ns.WarnCount(k) > 0 then ns.Warn(name, false) end
  ns.PlaySfx("paid")
  if ns.ApplyPortalButton then ns.ApplyPortalButton() end
  ns.Refresh()
  ns.RefreshCashbox()
  return copper
end

-- ---------------------------------------------------------------- money received by mail
-- Normal payments are by trade; the mail is for the one who forgot. When you take the gold of a
-- letter whose sender owes a ride (or has a warning), it settles his debt and removes the warning.
local lastMail = {}
local function onMailMoney(index)
  if type(index) ~= "number" or not GetInboxHeaderInfo then return end
  local ok, _, _, sender, _, money, cod, _, _, _, wasReturned = pcall(GetInboxHeaderInfo, index)
  if not ok or type(sender) ~= "string" or secret(sender) or type(money) ~= "number" or secret(money) then return end
  if money <= 0 or wasReturned or (cod and cod > 0) then return end
  -- the same letter clicked twice (or "open all" then "take money") counts once
  local sig = sender .. ":" .. money
  if lastMail[sig] and GetTime() - lastMail[sig] < 10 then return end
  lastMail[sig] = GetTime()
  if ns.HasDebt(sender) then
    local left = ns.PayDebt(sender, money, "mail")
    local d = ns.Day()
    d.copper = d.copper + (money - left)
  elseif ns.WarnCount(sender) > 0 then
    -- warned by hand, no ride recorded: his gold is the payment he owed
    ns.Print("|cff66ff66" .. L.DEBT_PAID:format(ns.Base(sender), ns.Money(money), L.VIA_MAIL, 1) .. "|r")
    ns.Warn(sender, false)
    ns.Refresh()
  end
end
if type(TakeInboxMoney) == "function" then hooksecurefunc("TakeInboxMoney", onMailMoney) end
if type(AutoLootMailItem) == "function" then hooksecurefunc("AutoLootMailItem", onMailMoney) end

-- the riders in my group who have not paid yet (not the water buyers)
function ns.UnpaidInGroup()
  local list = {}
  if not ns.db or not IsInGroup() then return list end
  for _, nm in ipairs(members()) do
    local e = ns.LedgerFind(nm)
    if e and not e.left and not isPaid(e) and not e.water then list[#list + 1] = e.n end
  end
  return list
end
-- full group (5) and everybody paid: time for the portal (said once per full group)
local fullSaid = false
function ns.CheckFullGroup()
  local full = IsInGroup() and not IsInRaid() and GetNumGroupMembers() >= 5
  if not full then fullSaid = false return end
  if fullSaid or not ns.OnDutyNow() or #ns.UnpaidInGroup() > 0 then return end
  fullSaid = true
  ns.Print("|cff66ff66" .. L.GROUP_FULL_PAID .. "|r")
  ns.PlaySfx("full")
end

-- group changed: who joined, who left (and did he pay?)
local grouped = false
-- A mage of level 40 or more opens his own portals: one who joined as my rider (a call or an "inv"
-- the addon took, not one accepted by hand) is removed from the group and forgotten as a client.
local function removeMages()
  if not (ns.OnDutyNow() and IsInGroup() and UnitIsGroupLeader("player")) then return end
  local n, raid = GetNumGroupMembers() or 0, IsInRaid()
  for i = 1, raid and n or (n - 1) do
    local u = raid and ("raid" .. i) or ("party" .. i)
    local _, cls = UnitClass(u)
    local lvl = UnitLevel(u)
    if cls == "MAGE" and not secret(cls) and type(lvl) == "number" and not secret(lvl) and lvl >= 40
      and not UnitIsUnit(u, "player") then
      local who = ns.UnitFull(u)
      local rider, manual = ns.WasAutoInvited and ns.WasAutoInvited(who), false
      for _, q in pairs(ns.req) do
        if q.taken and ns.Same(q.taken, ns.Me()) and ns.Same(q.name, who) then rider = true; manual = q.manual end
      end
      if who and rider and not manual then
        ns.MarkMage(who)
        local un = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
        if un then pcall(un, who) end
        for id, q in pairs(ns.req) do if ns.Same(q.name, who) then ns.req[id] = nil end end
        if ns.current and ns.Same(ns.current.name, who) then ns.current = nil end
        local list = db()
        for j = #list, 1, -1 do
          local e = list[j]
          if e.k == ns.Key(who) and not e.left and (e.paid or 0) == 0 then table.remove(list, j) end
        end
        ns.Print(L.MAGE_KICKED:format(ns.Base(who), lvl))
      end
    end
  end
end

-- A guild learnt (group, or "Who?"): kept on his line; a free guild settles his ride at once.
function ns.ApplyGuild(name, guild, level, class)
  if type(name) ~= "string" or secret(name) then return end
  local k = ns.Key(name)
  if type(guild) == "string" and guild ~= "" and not secret(guild) then ns.guildOf[k] = guild end
  if type(level) == "number" and not secret(level) then ns.levelOf = ns.levelOf or {}; ns.levelOf[k] = level end
  if type(class) == "string" and class ~= "" and not secret(class) then ns.classOf[k] = class end
  -- a mage of level 40+ (seen by "Who?"): never invited automatically
  if class == "MAGE" and type(level) == "number" and not secret(level) and level >= 40 then ns.MarkMage(name) end
  local g = ns.guildOf[k]
  local e = ns.LedgerFind(name)
  if e and g then e.guild = g end
  if e and not e.left and ns.IsFreeGuild(g) and not e.free then
    e.free, e.ok, e.unpaid = true, true, nil
    clearCall(e)
    ns.Print("|cff66ff66" .. L.FREE_MSG:format(e.n, g) .. "|r")
    if ns.InGroup(e.full or e.n) and not e.freeSaid then
      e.freeSaid = true
      ns.SayLater(ns.Line("free", { guild = g, to = e.full or e.n }), "WHISPER", e.full or e.n)
    end
    if ns.ApplyPortalButton then ns.ApplyPortalButton() end
  end
  if ns.LedgerDirty then ns.LedgerDirty() end
end

-- the guild of everyone in my group (the game gives it for group members)
local function scanGuilds()
  local n, raid = GetNumGroupMembers() or 0, IsInRaid()
  for i = 1, raid and n or (n - 1) do
    local u = raid and ("raid" .. i) or ("party" .. i)
    if not UnitIsUnit(u, "player") and GetGuildInfo then
      local g = GetGuildInfo(u)
      local _, cls = UnitClass(u)
      if g then ns.ApplyGuild(ns.UnitFull(u), g, UnitLevel(u), cls) end
    end
  end
end

local function onRoster()
  removeMages()
  -- a group just formed while on duty: the cash box opens (even if it was closed before)
  if IsInGroup() and not grouped and ns.OnDutyNow() then ns.cashHidden = nil end
  grouped = IsInGroup()
  local here = {}
  for _, nm in ipairs(members()) do
    here[key(nm)] = true
    local e = ns.LedgerFind(nm)
    if e and e.left then e = nil end
    -- invited by hand while on duty: tracked too
    if not e and ns.OnDutyNow() and UnitIsGroupLeader("player") then e = add(nm) end
    -- a warned player ("did not pay") just joined: said out loud, the cash box shows it in red
    if e and not e.inGroup then
      local w = ns.WarnCount(e.k)
      if w > 0 and not e.warnSaid then
        e.warnSaid = true
        ns.Print("|cffff5555" .. L.WARN_JOIN:format(e.n, w) .. "|r")
        ns.PlaySfx("unpaid")
        ns.cashHidden = nil
      end
    end
    if e then e.inGroup = true end
  end
  local now = time()
  for _, e in ipairs(db()) do
    if e.inGroup and not here[e.k] then
      e.inGroup = nil
      e.left = now
      if e.portaled and not isPaid(e) and not e.water and now - e.t < RECENT then
        ns.Print("|cffff5555" .. L.CB_LEFT_UNPAID:format(e.n) .. "|r")
        ns.PlaySfx("unpaid")
        -- a warning is added by itself (no ban; the History tab can ban or remove it)
        ns.Warn(e.full or e.n, true)
        -- the other mages with the addon are told (a report: "reported by N mages" on their side)
        if ns.db.shareReports ~= false then ns.Send(nil, "B", ns.Base(e.full or e.n)) end
        -- and he is asked for the money by whisper, once (English: the riders come from everywhere)
        if not e.dunned then
          e.dunned = true
          ns.SayLater(ns.Line("unpaid", { silver = e.price or ns.db.portalPrice or 50, to = e.full or e.n }), "WHISPER", e.full or e.n)
        end
      end
    end
  end
  scanGuilds()
  ns.CheckFullGroup()
  ns.RefreshCashbox()
  if ns.ApplyPortalButton then ns.ApplyPortalButton() end
end

-- ---------------------------------------------------------------- "waiting for X and Y to pay"
-- Said in the group when riders wait for the same portal and some have not paid. Again only when the
-- list changes (at most every 45 s), or when I click the locked portal button (at most every 20 s).
local lastWaitSig, lastWaitAt = nil, 0
local function names(list)
  local t = {}
  for _, e in ipairs(list) do t[#t + 1] = e.n end
  if #t <= 1 then return t[1] or "" end
  return table.concat(t, ", ", 1, #t - 1) .. " & " .. t[#t]
end
function ns.AnnounceWaitPay(city, unpaid, clicked)
  if ns.db.waitPayMsg == false or not ns.OnDutyNow() or not IsInGroup() or not city or #unpaid == 0 then return end
  local keys = {}
  for _, e in ipairs(unpaid) do keys[#keys + 1] = e.k end
  table.sort(keys)
  local sig = city .. ":" .. table.concat(keys, ",")
  local now = GetTime()
  if clicked then
    if now - lastWaitAt < 20 then return end
  elseif sig == lastWaitSig or now - lastWaitAt < 45 then
    return
  end
  lastWaitSig, lastWaitAt = sig, now
  ns.SayLater(ns.Line("waitPay", { names = names(unpaid), tag = ns.TagEN(city),
    price = ns.PriceEN(unpaid[1].price or ns.db.portalPrice or 50) }), ns.GroupChan(), nil, true)
end
-- the unpaid riders of a city in my group (locked portal button)
function ns.UnpaidFor(city)
  local list = {}
  for _, nm in ipairs(members()) do
    local e = ns.LedgerFind(nm)
    if e and not e.left and not isPaid(e) and not e.water and (not city or e.dest == city or not validDest(e.dest)) then
      list[#list + 1] = e
    end
  end
  return list
end

-- ---------------------------------------------------------------- status of an entry
local function status(e)
  if e.free then return "|cff66ff66" .. L.CB_FREE .. "|r", true end
  if (e.paid or 0) > 0 then return "|cff66ff66" .. L.CB_PAID:format(ns.Money(e.paid)) .. "|r", true end
  if e.ok then return "|cff66ff66" .. L.CB_OK .. "|r", true end
  if e.unpaid then return "|cffff5555" .. L.CB_MARKED_UNPAID .. "|r" end
  if e.portaled then return "|cffff5555" .. L.CB_PORTAL_UNPAID .. "|r" end
  return "|cffffd100" .. L.CB_WAITING .. "|r"
end

-- in the group chat (/gr) while he is in the group; by whisper once he has left
local function remind(e)
  local msg = ns.Line("remind", { name = e.n, silver = e.price or ns.db.portalPrice or 50, to = e.full or e.n })
  local to = e.full or e.n
  -- clicked by me: it goes at once
  if not e.left and ns.InGroup(to) then
    pcall(SendChatMessage, msg, ns.GroupChan())
  else
    pcall(SendChatMessage, msg, "WHISPER", nil, to)
  end
  e.reminded = time()
  ns.Print(L.CB_REMINDED:format(e.n))
  ns.RefreshCashbox()
end

local function ago(t)
  local m = math.floor((time() - t) / 60)
  return m < 1 and L.CB_NOW or L.CB_AGO:format(m)
end

-- ---------------------------------------------------------------- window
local box, rows = nil, {}

local function text(parent, font)
  local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  t:SetJustifyH("LEFT")
  return t
end
local function smallButton(parent, label, w)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 18)
  b:SetText(label)
  local fs = b:GetFontString()
  if fs then fs:SetFontObject("GameFontHighlightSmall") end
  return b
end

local function getRow(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Frame", nil, box)
  r:SetSize(428, ROW_H)
  r.name = text(r)
  r.name:SetPoint("LEFT", 4, 0)
  r.name:SetWidth(100)
  r.name:SetWordWrap(false)
  r.warnBg = r:CreateTexture(nil, "BACKGROUND")
  r.warnBg:SetAllPoints()
  r.warnBg:SetColorTexture(0.8, 0.1, 0.1, 0.35)
  r.warnBg:Hide()
  r.status = text(r)
  r.dest = text(r)
  r.dest:SetPoint("LEFT", 108, 0)
  r.dest:SetWidth(104)
  r.dest:SetWordWrap(false)
  r.status:SetPoint("LEFT", 216, 0)
  r.status:SetWidth(122)
  r.status:SetWordWrap(false)
  r.ok = smallButton(r, "OK", 26)
  r.ok:SetPoint("RIGHT", -2, 0)
  r.ok:SetScript("OnClick", function(self)
    local e = self:GetParent().entry
    if not e then return end
    e.ok = not e.ok or nil
    if e.ok then e.unpaid = nil; clearCall(e) end
    ns.RefreshCashbox()
    if ns.ApplyPortalButton then ns.ApplyPortalButton() end
  end)
  r.ok:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.CB_OK_TIP, 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  r.ok:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r.remind = smallButton(r, L.CB_REMIND, 58)
  r.remind:SetPoint("RIGHT", r.ok, "LEFT", -2, 0)
  r.remind:SetScript("OnClick", function(self)
    local e = self:GetParent().entry
    if e then remind(e) end
  end)
  r.remind:SetScript("OnEnter", function(self)
    local e = self:GetParent().entry
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.CB_REMIND_TIP, 1, 1, 1, 1, true)
    if e then GameTooltip:AddLine(L.CB_REMIND_MSG:format(e.n, ns.PriceText(e.price or ns.db.portalPrice or 50)), 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
  end)
  r.remind:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

local function build()
  box = CreateFrame("Frame", "TaxiRideCashbox", UIParent, "BackdropTemplate")
  box:SetSize(436, 100)
  box:SetFrameStrata("MEDIUM")
  box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  box:SetBackdropColor(0.05, 0.04, 0.1, 0.9)
  box:SetBackdropBorderColor(0.61, 0.48, 1, 0.8)
  box:SetMovable(true)
  box:EnableMouse(true)
  box:RegisterForDrag("LeftButton")
  box:SetClampedToScreen(true)
  box:SetScript("OnDragStart", box.StartMoving)
  box:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local a, _, b, x, y = self:GetPoint()
    ns.db.cashPos = { a, b, x, y }
  end)
  if ns.db.cashPos then
    box:SetPoint(ns.db.cashPos[1], UIParent, ns.db.cashPos[2], ns.db.cashPos[3], ns.db.cashPos[4])
  else
    box:SetPoint("RIGHT", UIParent, "RIGHT", -260, 80)
  end
  box.title = text(box, "GameFontNormal")
  box.title:SetPoint("TOPLEFT", 8, -7)
  local close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
  close:SetSize(20, 20)
  close:SetPoint("TOPRIGHT", -1, -1)
  close:SetScript("OnClick", function() ns.cashHidden = true; box:Hide() end)
  box.sec1 = text(box, "GameFontDisableSmall")
  box.alert = text(box, "GameFontHighlightSmall")
  box.alert:SetWidth(412)
  box.alert:SetWordWrap(true)
  box.sec2 = text(box, "GameFontDisableSmall")
  box.foot = text(box, "GameFontDisableSmall")
  box.foot:SetWidth(416)
  box.foot:SetWordWrap(true)
  box:Hide()
end

local function fill(i, y, e, extra)
  local r = getRow(i)
  r.entry = e
  r:ClearAllPoints()
  r:SetPoint("TOPLEFT", 4, y)
  -- destination: the call's city, or the portal I cast for him
  syncDest(e)
  if e.dest and not validDest(e.dest) then e.dest = nil end
  r.warnBg:SetShown(ns.WarnCount(e.k) > 0 and not isPaid(e) and not e.left)
  local loyal = ns.LoyalCount(e.full or e.n)
  local w = ns.WarnCount(e.k)
  r.name:SetText(e.n .. (loyal >= 2 and ("  |cffffd100x" .. loyal .. "|r") or "") .. (w > 0 and ("  |cffff8800!" .. (w > 1 and w or "") .. "|r") or ""))
  if e.water and e.dest then r.dest:SetText("|cff9d7bff" .. ns.DestName(e.dest) .. "|r + |cff66ccff" .. L.CB_WATER .. "|r")
  elseif e.water then r.dest:SetText("|cff66ccff" .. L.CB_WATER .. "|r")
  elseif e.dest then r.dest:SetText("|cff9d7bff" .. ns.DestName(e.dest) .. "|r")
  else r.dest:SetText("|cff888888?|r") end
  local s, paid = status(e)
  -- gone without paying: the section says it, the line says when
  if extra then s = "|cffff5555" .. extra .. "|r" end
  r.status:SetText(s)
  r.remind:SetShown(not paid and not e.water)
  r.remind:SetEnabled(not (e.reminded and time() - e.reminded < 60))
  r.ok:SetShown(true)
  r:Show()
end

function ns.RefreshCashbox()
  if not ns.db or not ns.IsMage() then if box then box:Hide() end return end
  if not box then build() end
  -- the group, then the riders gone without paying
  local group, gone = {}, {}
  for _, nm in ipairs(members()) do
    local e = ns.LedgerFind(nm)
    if e and not e.left then group[#group + 1] = e end
  end
  local now = time()
  for _, e in ipairs(db()) do
    if e.left and now - e.left < LEFT_SHOWN and (e.portaled or e.unpaid) and not isPaid(e) and not e.water then
      gone[#gone + 1] = e
    end
  end
  -- (computed even when the box is closed: the portal order and the "waiting for X to pay" line)
  -- who waits for which portal ("uc 3 · tb 1"); the portal button follows the biggest group
  local wait, best, bestN = {}, nil, 0
  for _, e in ipairs(group) do
    if validDest(e.dest) and not e.portaled and not e.water then
      local w = wait[e.dest] or { n = 0, paid = 0, unpaid = {} }
      w.n = w.n + 1
      if isPaid(e) then w.paid = w.paid + 1 else w.unpaid[#w.unpaid + 1] = e end
      wait[e.dest] = w
    end
  end
  local parts = {}
  for _, k in ipairs(ns.ORDER) do
    local w = wait[k]
    if w then
      parts[#parts + 1] = ns.TagEN(k) .. " " .. w.n
      local score = w.paid * 10 + w.n
      if score > bestN then best, bestN = k, score end
    end
  end
  -- the button goes to the city with the most (paid) riders; a city clicked by hand is kept
  local cur = wait[ns.portalKey or ""]
  local curScore = cur and (cur.paid * 10 + cur.n) or 0
  if best and ns.db.autoOrder ~= false and best ~= ns.portalKey and not ns.portalManual and bestN > curScore
    and ns.CanPortal(best) and not InCombatLockdown() then
    ns.SetPortal(best)
  end
  -- several riders for the portal of the button, some have paid, others not: the group is told
  local w = wait[ns.portalKey or ""]
  if w and w.n >= 2 and w.paid >= 1 and #w.unpaid > 0 then ns.AnnounceWaitPay(ns.portalKey, w.unpaid) end
  local onDutyGroup = IsInGroup() and ns.OnDutyNow()
  local show = (#group > 0 or #gone > 0 or onDutyGroup) and not ns.cashHidden and ns.db.cashbox ~= false
  if not show and not ns.cashForced then box:Hide() return end

  local unpaidHere = 0
  for _, e in ipairs(group) do if not isPaid(e) then unpaidHere = unpaidHere + 1 end end
  box.title:SetText(L.CB_TITLE .. (unpaidHere > 0 and ("  |cffffd100" .. L.CB_TO_PAY:format(unpaidHere) .. "|r") or ""))
  local y, i = -26, 0
  -- warned players in the group who have not paid: a red line at the top
  local warned = {}
  for _, e in ipairs(group) do
    local w = ns.WarnCount(e.k)
    if w > 0 and not isPaid(e) then warned[#warned + 1] = L.CB_WARN_LINE:format(e.n, w) end
  end
  if #warned > 0 then
    box.alert:ClearAllPoints()
    box.alert:SetPoint("TOPLEFT", 10, y)
    box.alert:SetText("|cffff5555" .. table.concat(warned, "\n") .. "|r")
    box.alert:Show()
    y = y - 14 * #warned - 4
  else
    box.alert:Hide()
  end
  box.sec1:ClearAllPoints()
  box.sec1:SetPoint("TOPLEFT", 10, y)
  box.sec1:SetText((#group > 0 and L.CB_GROUP or L.CB_GROUP_EMPTY) .. (#parts > 0 and ("   |cff9d7bff" .. table.concat(parts, " · ") .. "|r") or ""))
  y = y - 14
  for _, e in ipairs(group) do
    i = i + 1
    fill(i, y, e)
    y = y - ROW_H
    if i >= 10 then break end
  end
  if #gone > 0 then
    y = y - 4
    box.sec2:ClearAllPoints()
    box.sec2:SetPoint("TOPLEFT", 10, y)
    box.sec2:SetText("|cffff5555" .. L.CB_GONE .. "|r")
    box.sec2:Show()
    y = y - 14
    for j = 1, math.min(#gone, 6) do
      i = i + 1
      fill(i, y, gone[j], ago(gone[j].left))
      y = y - ROW_H
    end
  else
    box.sec2:Hide()
  end
  for j = i + 1, #rows do rows[j]:Hide(); rows[j].entry = nil end
  -- today: paid / not paid
  local today, nPaid, nUnpaid, cash = ns.Today(), 0, 0, 0
  for _, e in ipairs(db()) do
    if e.day == today and not e.water then
      if isPaid(e) then nPaid = nPaid + 1; cash = cash + (e.paid or 0)
      elseif e.left and (e.portaled or e.unpaid) then nUnpaid = nUnpaid + 1 end
    end
  end
  y = y - 6
  box.foot:ClearAllPoints()
  box.foot:SetPoint("TOPLEFT", 10, y)
  box.foot:SetText(L.CB_TODAY:format(nPaid, ns.Money(cash), nUnpaid))
  box:SetHeight(-y + 32)
  box:Show()
end

function ns.ToggleCashbox()
  if box and box:IsShown() then
    ns.cashHidden = true; ns.cashForced = nil
    box:Hide()
  else
    ns.cashHidden = nil; ns.cashForced = true
    ns.RefreshCashbox()
  end
end

-- ---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_WHISPER" }) do
  ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, event, ...)
  if not ns.db then return end
  if event:find("^CHAT_MSG") then onAnswer(...) return end
  if event == "PLAYER_LOGIN" then
    -- entries saved before the "Kael-Voss" = "Kael Voss" fix: same key, same name
    for _, e in ipairs(db()) do
      if e.full and e.full:find("-", 1, true) and ns.Key(e.full) ~= e.k then
        e.k, e.n, e.full = ns.Key(e.full), ns.Base(e.full), ns.Whisperable(e.full)
      end
    end
    -- the doubles of that time (his call "Kael Voss" + the group's "Kael", a few minutes apart): one line
    local list = db()
    local i = 1
    while i <= #list do
      local e = list[i]
      local j = i + 1
      while j <= #list do
        local o = list[j]
        if o.k == e.k and math.abs((o.t or 0) - (e.t or 0)) < 900 then
          -- the city asked in the call wins over the portal guess
          if validDest(o.dest) and (not validDest(e.dest) or (e.portalDest and not o.portalDest)) then
            e.dest, e.portalDest = o.dest, o.portalDest
          end
          e.paid = (e.paid or 0) + (o.paid or 0)
          for _, f in ipairs({ "portaled", "left", "ok", "unpaid", "water", "price", "reminded", "dunned", "askedDest" }) do
            if e[f] == nil then e[f] = o[f] end
          end
          if (o.t or 0) < (e.t or 0) then e.t = o.t end
          if e.full and not e.full:find("%s") and o.full then e.full = o.full end
          table.remove(list, j)
        else
          j = j + 1
        end
      end
      i = i + 1
    end
    -- after a /reload the group is still there: no "left" for the ones who were in it
    C_Timer.After(2, onRoster)
    C_Timer.NewTicker(30, function() if box and box:IsShown() then ns.RefreshCashbox() end end)
  else
    C_Timer.After(0.3, onRoster)
    C_Timer.After(2, onRoster)
  end
end)
hooksecurefunc(ns, "Refresh", function() if box and box:IsShown() then ns.RefreshCashbox() end end)
