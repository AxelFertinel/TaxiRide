-- Taxi Ride: extras for the portal seller.
-- * auto answers to "how much?" / "where are you?" whispers
-- * the Trade ad (one click posts it, a reminder every 10 minutes)
-- * compact mode: a small bar instead of the window
-- * export of the history as text
local _, ns = ...
local L = ns.L

local secret = function(v) return ns.IsSecret and ns.IsSecret(v) end
local AD_EVERY = 600
-- answers to the riders: in English, like the other messages they read
local FAQ_PRICE = "Portal: %s to %s. Mage water lvl 55: %s for 6 stacks. Whisper me \"inv\" and I invite you!"
local FAQ_WHERE = "I'm %s. Whisper me \"inv\" and I invite you!"

-- where I am, in English (the riders read it): my meeting spot, or the zone
function ns.WhereEN()
  local zone = GetZoneText() or ""
  if ns.db.spot and ns.db.spot ~= "" and ns.db.spotZone == zone then return ns.db.spot end
  return "in " .. zone
end
local CITY_EN = { OG = "Orgrimmar", UC = "Undercity", TB = "Thunder Bluff", SW = "Stormwind", IF = "Ironforge", DN = "Darnassus" }
function ns.CitiesEN()
  local t = {}
  for _, k in ipairs(ns.ORDER) do if ns.CanPortal(k) then t[#t + 1] = CITY_EN[k] or ns.DestName(k) end end
  -- portals not known yet (just logged in): the three cities of the faction
  if #t == 0 then for _, k in ipairs(ns.ORDER) do t[#t + 1] = CITY_EN[k] or ns.DestName(k) end end
  return table.concat(t, " / ")
end

-- ---------------------------------------------------------------- automatic answers
local PRICE_Q = { "how much", "how mutch", "hw much", "how many gold", "price", "cost", "combien", "prix", "%f[%a]hm%?",
  "how much is", "what do you charge", "cuanto", "quanto" }
local WHERE_Q = { "where are you", "where r u", "where are u", "where you at", "where u at", "%f[%a]wru%f[%A]", "where r you",
  "location", "ou es tu", "où es tu", "ou est tu", "où êtes", "ou etes", "where is the portal", "where do i go" }
local answered = {}
local function asks(msg, list)
  for _, p in ipairs(list) do if msg:find(p) then return true end end
end
local function answer(msg, author)
  if not (ns.db.autoAnswer ~= false and ns.OnDutyNow and ns.OnDutyNow()) then return end
  local m = msg:lower()
  -- a call ("how much for a port to UC?") is answered by the call itself: no second whisper
  if ns.ParseRequest and ns.ParseRequest(msg, true) then return end
  local topic = (asks(m, PRICE_Q) and "price") or (asks(m, WHERE_Q) and "where")
  if not topic then return end
  local k = ns.Key(author) .. topic
  if GetTime() - (answered[k] or -999) < 60 then return end
  answered[k] = GetTime()
  local text
  if topic == "price" then
    text = ns.Line("faqPrice", { silver = ns.db.portalPrice or 50, list = ns.TagList(), waterSilver = ns.db.waterPrice or 100, to = author })
  else
    text = ns.Line("faqWhere", { place = ns.WhereEN(), to = author })
  end
  ns.SayLater(text, "WHISPER", author)
end

-- ---------------------------------------------------------------- the Trade ad
function ns.AdText()
  return ns.FormatMsg("ad", { prix = ns.PriceEN(ns.db.portalPrice or 50), eau = ns.PriceEN(ns.db.waterPrice or 100),
    lieu = ns.WhereEN(), ville = ns.CitiesEN() })
end
local function tradeChannel()
  for i = 1, 20 do
    local id, name = GetChannelName(i)
    if id and id > 0 and type(name) == "string" and not secret(name) then
      local n = name:lower()
      if n:find("trade") or n:find("commerce") or n:find("commercio") or n:find("handel") or n:find("comercio") then return id end
    end
  end
end
-- called from a click (a channel message needs one)
function ns.PostAd()
  local id = tradeChannel()
  if not id then ns.Print(L.AD_NO_TRADE) return end
  local ok = pcall(SendChatMessage, ns.AdText(), "CHANNEL", nil, id)
  if ok then
    ns.adAt = GetTime()
    ns.adReminded = nil
    ns.Print(L.AD_POSTED)
  end
  ns.Refresh()
end
-- seconds before the next ad (0 = ready)
function ns.AdWait()
  if not ns.adAt then return 0 end
  return math.max(0, math.floor(AD_EVERY - (GetTime() - ns.adAt)))
end

-- ---------------------------------------------------------------- compact mode
local mini
local function buildMini()
  mini = CreateFrame("Button", "TaxiRideMini", UIParent, "BackdropTemplate")
  mini:SetSize(300, 26)
  mini:SetFrameStrata("MEDIUM")
  mini:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  mini:SetBackdropColor(0, 0, 0, 0.95)
  mini:SetBackdropBorderColor(0.61, 0.48, 1, 0.8)
  mini:SetMovable(true)
  mini:SetClampedToScreen(true)
  mini:RegisterForDrag("LeftButton")
  mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mini:SetScript("OnDragStart", mini.StartMoving)
  mini:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local a, _, b, x, y = self:GetPoint()
    ns.db.miniPos = { a, b, x, y }
  end)
  if ns.db.miniPos then
    mini:SetPoint(ns.db.miniPos[1], UIParent, ns.db.miniPos[2], ns.db.miniPos[3], ns.db.miniPos[4])
  else
    mini:SetPoint("TOP", UIParent, "TOP", 0, -120)
  end
  mini.text = mini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  mini.text:SetPoint("LEFT", 8, 0)
  mini.text:SetPoint("RIGHT", -24, 0)
  mini.text:SetJustifyH("LEFT")
  mini.text:SetWordWrap(false)
  local close = CreateFrame("Button", nil, mini, "UIPanelCloseButton")
  close:SetSize(20, 20)
  close:SetPoint("RIGHT", -1, 0)
  close:SetScript("OnClick", function() ns.SetCompact(false) end)
  mini:SetScript("OnClick", function(_, btn)
    if btn == "RightButton" then ns.SetDuty(not ns.db.onDuty) else ns.OpenTab("mage") end
    ns.RefreshMini()
  end)
  mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(L.MINI_TIP_HEAD)
    GameTooltip:AddLine(L.MINI_TIP, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
  C_Timer.NewTicker(2, function() if mini:IsShown() then ns.RefreshMini() end end)
end

function ns.RefreshMini()
  if not ns.db then return end
  local main = ns.MainFrame
  local want = ns.db.compact and ns.IsMage() and not (main and main:IsShown())
  if not want then if mini then mini:Hide() end return end
  if not mini then buildMini() end
  local parts = { "|cff9d7bffTaxi|r" }
  parts[#parts + 1] = ns.db.onDuty and ("|cff66ff66" .. L.MINI_ON .. "|r") or ("|cffff5555" .. L.MINI_OFF .. "|r")
  local n = ns.PendingCount and ns.PendingCount() or 0
  parts[#parts + 1] = (n > 0 and "|cffffd100" or "|cff888888") .. L.MINI_CALLS:format(n) .. "|r"
  local unpaid = ns.UnpaidInGroup and #ns.UnpaidInGroup() or 0
  if unpaid > 0 then parts[#parts + 1] = "|cffff5555" .. L.CB_TO_PAY:format(unpaid) .. "|r" end
  local s = ns.SessionInfo and select(2, ns.SessionInfo())
  if s then parts[#parts + 1] = ns.Money(s) .. "/h" end
  mini.text:SetText(table.concat(parts, "  ·  "))
  mini:Show()
end

function ns.SetCompact(v)
  ns.db.compact = v and true or false
  if v and ns.MainFrame then ns.MainFrame:Hide() end
  ns.RefreshMini()
  ns.Print(v and L.MINI_ON_MSG or L.MINI_OFF_MSG)
end

-- ---------------------------------------------------------------- export of the history
local exportBox
function ns.ExportHistory()
  local lines = { "date;name;destination;paid_copper;status" }
  for _, e in ipairs(ns.db.ledger or {}) do
    local st = ((e.paid or 0) > 0 and "paid") or (e.ok and "settled") or ((e.unpaid or (e.portaled and e.left)) and "unpaid")
      or (e.left and "left") or "open"
    local dest = (e.water and e.dest and (ns.DestName(e.dest) .. "+water")) or (e.water and "water") or (e.dest and ns.DestName(e.dest)) or ""
    lines[#lines + 1] = table.concat({ date("%Y-%m-%d %H:%M", e.t), e.full or e.n, dest, tostring(e.paid or 0), st }, ";")
  end
  for k, d in pairs(ns.db.blacklist or {}) do lines[#lines + 1] = table.concat({ tostring(d), k, "", "0", "banned" }, ";") end
  if not exportBox then
    local f = CreateFrame("Frame", "TaxiRideExport", UIParent, "BackdropTemplate")
    f:SetSize(520, 360)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0, 0, 0, 0.97)
    f:EnableMouse(true)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetText(L.EXPORT_TITLE)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 12, -32)
    sf:SetPoint("BOTTOMRIGHT", -32, 12)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetFontObject("ChatFontNormal")
    eb:SetWidth(470)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    sf:SetScrollChild(eb)
    f.eb = eb
    tinsert(UISpecialFrames, "TaxiRideExport")
    exportBox = f
  end
  exportBox.eb:SetText(table.concat(lines, "\n"))
  exportBox:Show()
  exportBox.eb:SetFocus()
  exportBox.eb:HighlightText()
end

-- ---------------------------------------------------------------- "Who?": guild, level, class before the invite
-- A /who on his name (the game wants a click for each one). The answer fills his card: guild (a free
-- guild makes the ride free), level and class (a mage of level 40+ is not invited).
local whoAsk
function ns.WhoLookup(name)
  if type(name) ~= "string" or secret(name) then return end
  local send = (C_FriendList and C_FriendList.SendWho) or SendWho
  if not send then ns.Print(L.WHO_NONE) return end
  local toUi = (C_FriendList and C_FriendList.SetWhoToUi) or SetWhoToUI
  if toUi then pcall(toUi, true) end
  whoAsk = { k = ns.Key(name), first = ns.Base(name):lower():match("^(%S+)"), name = name, t = GetTime(),
    shown = type(FriendsFrame) == "table" and FriendsFrame:IsShown() }
  pcall(send, 'n-"' .. ns.Base(name) .. '"')
end
local function whoResult(i)
  if C_FriendList and C_FriendList.GetWhoInfo then
    local info = C_FriendList.GetWhoInfo(i)
    if info then return info.fullName, info.fullGuildName, info.level, info.filename end
  elseif GetWhoInfo then
    local n, g, lvl, _, _, _, file = GetWhoInfo(i)
    return n, g, lvl, file
  end
end
local function onWho()
  local a = whoAsk
  if not a or GetTime() - a.t > 10 then return end
  whoAsk = nil
  local count = (C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetNumWhoResults())
    or (GetNumWhoResults and GetNumWhoResults()) or 0
  local found
  for i = 1, count do
    local n, g, lvl, cls = whoResult(i)
    if type(n) == "string" and not secret(n) then
      local k = ns.Key(n)
      if k == a.k or k:match("^(%S+)") == a.first then found = { n, g, lvl, cls }; if k == a.k then break end end
    end
  end
  if found then
    ns.ApplyGuild(a.name, found[2], found[3], found[4])
    local cc = found[4] and RAID_CLASS_COLORS and RAID_CLASS_COLORS[found[4]]
    ns.Print(L.WHO_RESULT:format(ns.Base(a.name), tostring(found[3] or "?"),
      (cc and cc.colorStr and ("|c" .. cc.colorStr .. (found[4] or "") .. "|r")) or (found[4] or "?"),
      (found[2] and found[2] ~= "") and found[2] or L.WHO_NO_GUILD))
  else
    ns.Print(L.WHO_NOT_FOUND:format(ns.Base(a.name)))
  end
  -- the who window was opened by the game for my query: closed again
  if not a.shown and type(FriendsFrame) == "table" and FriendsFrame:IsShown() and HideUIPanel then HideUIPanel(FriendsFrame) end
  ns.Refresh()
end

-- ---------------------------------------------------------------- end of the session
function ns.SessionSummary()
  local s = ns.db.session
  if not s then return end
  local copper, rate = ns.SessionInfo()
  local paid, unpaid = 0, 0
  for _, e in ipairs(ns.db.ledger or {}) do
    if (e.t or 0) >= (s.start or 0) and not e.water then
      if (e.paid or 0) > 0 or e.ok then paid = paid + 1
      elseif e.left and (e.portaled or e.unpaid) then unpaid = unpaid + 1 end
    end
  end
  ns.Print("|cff9d7bff" .. L.SESSION_SUMMARY:format(ns.DurText(s.duty or 0), s.portals or 0, ns.Money(copper or 0),
    rate and ns.Money(rate) or "-", paid, unpaid) .. "|r")
end

-- ---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_WHISPER")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("WHO_LIST_UPDATE")
ev:SetScript("OnEvent", function(_, event, msg, author)
  if not ns.db then return end
  if event == "WHO_LIST_UPDATE" then onWho() return end
  if event == "PLAYER_LOGIN" then
    -- the ad reminder: once it is time again, a line and a sound (a click is still needed to post)
    C_Timer.NewTicker(15, function()
      if ns.adAt and not ns.adReminded and ns.AdWait() == 0 and ns.OnDutyNow() then
        ns.adReminded = true
        ns.Print(L.AD_REMIND)
        if ns.PlaySfx then ns.PlaySfx("ad") end
        ns.Refresh()
      end
    end)
    -- water stock low while on duty: a line and a sound every 10 minutes (button "Conjure" in the Mage tab)
    local lowAt = -9999
    C_Timer.NewTicker(30, function()
      if not (ns.CanSellWater and ns.CanSellWater() and ns.OnDutyNow() and ns.WaterStock) then return end
      local stock = ns.WaterStock()
      if stock < (ns.db.waterLow or 240) and GetTime() - lowAt > 600 then
        lowAt = GetTime()
        ns.Print("|cff66ccff" .. L.WATER_LOW:format(stock) .. "|r")
        ns.PlaySfx("ad")
      end
    end)
    C_Timer.After(1, ns.RefreshMini)
    return
  end
  if event ~= "CHAT_MSG_WHISPER" or type(msg) ~= "string" or type(author) ~= "string" then return end
  if secret(msg) or secret(author) or ns.IsMe(author) then return end
  answer(msg, author)
end)
hooksecurefunc(ns, "Refresh", function() ns.RefreshMini() end)
