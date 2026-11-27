-- Taxi Ride - LindaLuna : the thank-you popup for mages (optional, never blocking)
-- Everything about the voluntary tip to LindaLuna lives in this file only.
-- Delete this file and its line in the .toc to remove the feature entirely.
local ADDON, ns = ...
local L = ns.L

-- Alliance character that receives the mail (exact in-game mail name). Empty = popup switched off.
-- Mail never crosses factions, so Horde mages get the Alliance's answer instead of a tip popup.
ns.CASHIER = "Priestael LindaLuna"

local PERCENT = 0.01
local MIN_EARNED = 100   -- copper earned since last time before we say thank you (1 silver)

local function suggested(since)
  return math.max(1, math.floor(since * PERCENT))
end

local function prepareMail(copper)
  if MailFrameTab_OnClick then pcall(MailFrameTab_OnClick, nil, 2) end
  C_Timer.After(0.2, function()
    if SendMailNameEditBox then SendMailNameEditBox:SetText(ns.CASHIER) end
    if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText("Taxi Ride - LindaLuna") end
    if SendMailBodyEditBox then SendMailBodyEditBox:SetText(ns.SIGN) end
    if SendMailMoney and MoneyInputFrame_SetCopper then pcall(MoneyInputFrame_SetCopper, SendMailMoney, copper) end
    ns.Print(L.THANKS_READY:format(ns.CASHIER))
  end)
end

-- the gold / silver / copper box of the game's own popup (its name changed across client versions)
local function moneyBox(dialog)
  if not dialog then return end
  if dialog.GetMoneyInputFrame then
    local ok, f = pcall(dialog.GetMoneyInputFrame, dialog)
    if ok and f then return f end
  end
  local name = dialog.GetName and dialog:GetName()
  return dialog.moneyInputFrame or dialog.MoneyInputFrame or (name and _G[name .. "MoneyInputFrame"])
end

-- The mage picks the amount right in the note: 1% is filled in, any other amount (or 0) is fine.
StaticPopupDialogs["TAXISERVICELL_THANKS"] = {
  text = "%s",
  button1 = L.THANKS_PREPARE,
  button2 = L.THANKS_NOT_TODAY,
  hasMoneyInputFrame = 1,
  OnShow = function(self, data)
    local box = moneyBox(self)
    if box and MoneyInputFrame_SetCopper then pcall(MoneyInputFrame_SetCopper, box, data or self.data or 0) end
  end,
  OnAccept = function(self, data)
    local box = moneyBox(self)
    local copper = data or 0
    if box and MoneyInputFrame_GetCopper then
      local ok, c = pcall(MoneyInputFrame_GetCopper, box)
      if ok and type(c) == "number" then copper = c end
    end
    prepareMail(copper)
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

StaticPopupDialogs["TAXISERVICELL_HORDE"] = {
  text = "%s",
  button1 = L.HORDE_OK,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

-- Shown once a day, at the mailbox (mail can only be sent from there), and only after real earnings.
function ns.ShowThanks(force)
  local t = ns.db and ns.db.thanks
  if not t or ns.sleeping or not ns.IsMage() then return end
  if ns.CASHIER == "" then return end
  if not force then
    if t.last == ns.Today() or t.since < MIN_EARNED then return end
    if not (MailFrame and MailFrame:IsShown()) then return end
  end
  if UnitFactionGroup("player") == "Horde" then
    StaticPopup_Show("TAXISERVICELL_HORDE", L.HORDE_TEXT)
  else
    local copper = suggested(t.since)
    local text = L.THANKS_TEXT:format(t.trips, ns.Money(t.since), ns.Money(copper)) .. "\n\n" .. L.THANKS_AMOUNT
    local dialog = StaticPopup_Show("TAXISERVICELL_THANKS", text, nil, copper)
    if dialog and dialog.data == nil then dialog.data = copper end
  end
  t.last = ns.Today()
  t.since = 0
  t.trips = 0
end

local f = CreateFrame("Frame")
f:RegisterEvent("MAIL_SHOW")
f:SetScript("OnEvent", function() C_Timer.After(0.5, function() ns.ShowThanks(false) end) end)
