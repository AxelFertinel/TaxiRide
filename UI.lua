-- Taxi Ride - LindaLuna : window with the Mage client and the Rider client, minimap button
local ADDON, ns = ...
local L = ns.L

local W, H = 640, 660
local ROWS = 10
local frame, riderPanel, magePanel, mapPanel, tabs = nil, nil, nil, nil, {}
local driverRows = {}
local destButtons, rows = {}, {}
local selectedDest

local function label(parent, text, font)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  fs:SetText(text or "")
  fs:SetJustifyH("LEFT")
  return fs
end

-- Width of a text as if it had no limit (newer clients have GetUnboundedStringWidth).
local function textWidth(fs)
  if fs.GetUnboundedStringWidth then return fs:GetUnboundedStringWidth() or 0 end
  return fs:GetStringWidth() or 0
end

-- A button keeps its text inside: if a translation is too long, it switches to the small font.
local function fitText(b)
  local fs = b.GetFontString and b:GetFontString()
  if not (fs and fs.GetStringWidth) then return end
  local small = textWidth(fs) > (b:GetWidth() or 0) - 12
  if small == (b.smallFont or false) then return end
  b.smallFont = small
  b:SetNormalFontObject(small and "GameFontNormalSmall" or "GameFontNormal")
  b:SetHighlightFontObject(small and "GameFontHighlightSmall" or "GameFontHighlight")
  b:SetDisabledFontObject(small and "GameFontDisableSmall" or "GameFontDisable")
end
ns.FitText = fitText

local function setText(b, text)
  b:SetText(text or "")
  fitText(b)
end

local function button(parent, text, w, h, template)
  local b = CreateFrame("Button", nil, parent, template or "UIPanelButtonTemplate")
  b:SetSize(w or 100, h or 22)
  setText(b, text)
  return b
end

local function check(parent, text, get, set)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(24, 24)
  local t = label(c, text, "GameFontHighlightSmall")
  t:SetPoint("LEFT", c, "RIGHT", 2, 0)
  c.label = t
  c:SetScript("OnShow", function(self) self:SetChecked(get()) end)
  c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); ns.Refresh() end)
  return c
end

local function age(t)
  local s = math.floor(GetTime() - (t or GetTime()))
  if s < 60 then return s .. "s" end
  return math.floor(s / 60) .. "m"
end

-- ---------------------------------------------------------------- rider client
local function buildRider(p)
  local title = label(p, L.CHOOSE_DEST, "GameFontNormal")
  title:SetPoint("TOPLEFT", 16, -12)

  for i, key in ipairs(ns.ORDER) do
    local b = button(p, L["CITY_" .. key], 124, 26)
    b:SetPoint("TOPLEFT", 16 + (i - 1) * 132, -36)
    b:SetScript("OnClick", function()
      if ns.my then return end
      selectedDest = key
      ns.Refresh()
    end)
    destButtons[key] = b
  end

  local tipLabel = label(p, L.TIP_LABEL, "GameFontHighlightSmall")
  tipLabel:SetPoint("TOPLEFT", 16, -80)
  -- - [tip] + : 1 silver per click, 10 with Shift; the number can be typed too
  local minus = button(p, "-", 22, 20)
  minus:SetPoint("LEFT", tipLabel, "RIGHT", 10, 0)
  local tip = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
  tip:SetSize(44, 20)
  tip:SetPoint("LEFT", minus, "RIGHT", 8, 0)
  tip:SetAutoFocus(false)
  tip:SetNumeric(true)
  tip:SetMaxLetters(4)
  tip:SetJustifyH("CENTER")
  tip:SetScript("OnShow", function(self) self:SetText(tostring(ns.db.tip or 0)) end)
  tip:SetScript("OnTextChanged", function(self) ns.db.tip = tonumber(self:GetText()) or 0 end)
  tip:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  local plus = button(p, "+", 22, 20)
  plus:SetPoint("LEFT", tip, "RIGHT", 4, 0)
  local function step(d)
    ns.db.tip = math.max(0, math.min(9999, (ns.db.tip or 0) + d * (IsShiftKeyDown() and 10 or 1)))
    tip:SetText(tostring(ns.db.tip))
  end
  minus:SetScript("OnClick", function() step(-1) end)
  plus:SetScript("OnClick", function() step(1) end)
  p.tip = tip

  p.call = button(p, L.CALL, 200, 30)
  p.call:SetPoint("TOP", 0, -116)
  p.call:SetScript("OnClick", function()
    if ns.my then ns.CancelTaxi() return end
    if selectedDest then ns.CallTaxi(selectedDest, ns.db.tip) end
  end)

  p.status = label(p, "", "GameFontHighlight")
  p.status:SetPoint("TOPLEFT", 16, -162)
  p.status:SetPoint("RIGHT", -16, 0)
  p.status:SetJustifyH("CENTER")

  p.hint = label(p, L.PAY_FIRST, "GameFontDisableSmall")
  p.hint:SetPoint("TOPLEFT", 16, -210)
  p.hint:SetPoint("RIGHT", -16, 0)
  p.hint:SetJustifyH("CENTER")

  p.net = label(p, "", "GameFontNormalSmall")
  p.net:SetPoint("BOTTOMLEFT", 16, 62)
  p.net:SetPoint("BOTTOMRIGHT", -16, 62)
  p.net:SetJustifyH("CENTER")

  p.nearby = check(p, L.NEARBY_OPT, function() return ns.db.nearbyPopup end, function(v) ns.db.nearbyPopup = v end)
  p.nearby:SetPoint("BOTTOMLEFT", 12, 30)

  p.auto = check(p, L.AUTO_ACCEPT,
    function() return ns.db.autoAccept end, function(v) ns.db.autoAccept = v end)
  p.auto:SetPoint("BOTTOMLEFT", 12, 8)
end

local function refreshRider(p)
  for key, b in pairs(destButtons) do
    local active = (ns.my and ns.my.dest == key) or (not ns.my and selectedDest == key)
    if active then b:LockHighlight() else b:UnlockHighlight() end
    b:SetEnabled(not ns.my)
  end
  local m = ns.my
  setText(p.call, m and L.CANCEL or L.CALL)
  p.call:SetEnabled(m ~= nil or (selectedDest ~= nil and ns.CanCall()))
  if not m and not ns.CanCall() then p.status:SetText(L.PAUSED_INSTANCE)
  elseif not m then p.status:SetText(L.ST_IDLE)
  elseif m.status == "wait" then p.status:SetText(L.ST_WAIT .. "  (" .. age(m.t) .. ")")
  else p.status:SetText("|cff66ff66" .. L.ST_TAKEN:format(ns.Short(m.mage)) .. "|r") end

  local total, zone, myZone = 0, 0, GetZoneText()
  for _, mg in pairs(ns.mages) do
    total = total + 1
    if mg.zone == myZone then zone = zone + 1 end
  end
  p.net:SetText(total == 0 and L.NO_MAGES or L.NET_INFO:format(total, zone))
end

-- ---------------------------------------------------------------- mage client
-- the icon of a spell (portal, water)
local function spellIcon(id)
  if not id then return nil end
  local t = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or (GetSpellTexture and GetSpellTexture(id))
  if ns.IsSecret(t) then return nil end
  return t
end
-- the colour of a card: what is going on with that call
local STATE = {
  new = { 1, 0.82, 0 }, offer = { 0.7, 0.45, 1 }, invited = { 0.3, 0.6, 1 }, toPay = { 1, 0.5, 0 },
  paid = { 0.3, 0.9, 0.3 }, warned = { 0.9, 0.15, 0.15 },
}

local function buildMage(p)
  -- header: on duty (big, one click), the settings behind a button, then a status line
  p.dutyBtn = button(p, "", 180, 26)
  p.dutyBtn:SetPoint("TOPLEFT", 12, -4)
  p.dutyBtn:SetScript("OnClick", function() ns.SetDuty(not ns.db.onDuty) end)
  p.optBtn = button(p, L.SETTINGS_BTN, 100, 22)
  p.optBtn:SetPoint("LEFT", p.dutyBtn, "RIGHT", 6, 0)
  -- pause: off duty until "Resume" is clicked (the session goes on)
  p.pauseBtn = button(p, L.PAUSE_BTN, 110, 22)
  p.pauseBtn:SetPoint("LEFT", p.optBtn, "RIGHT", 6, 0)
  p.pauseBtn:SetScript("OnClick", function()
    if ns.IsPaused() then ns.ResumeDuty() elseif ns.db.onDuty then ns.PauseDuty() end
  end)
  p.pauseBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(ns.IsPaused() and L.RESUME_TIP or L.PAUSE_TIP, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  p.pauseBtn:SetScript("OnLeave", GameTooltip_Hide)
  p.status = label(p, "", "GameFontHighlightSmall")
  p.status:SetPoint("TOPLEFT", 16, -36)
  p.status:SetWidth(W - 220)
  p.status:SetWordWrap(false)

  -- the settings (were always on screen): a panel over the list, opened by the button
  local o = CreateFrame("Frame", nil, p, "BackdropTemplate")
  o:SetPoint("TOPLEFT", 8, -32)
  o:SetSize(W - 32, 238)
  o:SetFrameLevel(p:GetFrameLevel() + 30)
  o:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  o:SetBackdropColor(0, 0, 0, 0.97)
  o:SetBackdropBorderColor(0.61, 0.48, 1, 0.8)
  o:EnableMouse(true)
  o:Hide()
  p.opts = o
  p.optBtn:SetScript("OnClick", function() o:SetShown(not o:IsShown()) end)
  local optClose = CreateFrame("Button", nil, o, "UIPanelCloseButton")
  optClose:SetPoint("TOPRIGHT", 2, 2)
  local function flag(key) return function() return ns.db[key] ~= false end, function(v) ns.db[key] = v end end
  local opts = {
    { L.LUNA_BUTTON, function() return ns.db.lunaButton end, function(v) ns.db.lunaButton = v end },
    { L.PAUSE_INSTANCES, function() return ns.db.pauseInstances end, function(v) ns.db.pauseInstances = v end },
    { L.MUTE_AFTER_NO, function() return ns.db.muteAfterNo end, function(v) ns.db.muteAfterNo = v end },
    { L.SCAN_CHAT, function() return ns.db.scanChat end, function(v) ns.db.scanChat = v end },
    { L.AUTO_INVITE, function() return ns.db.autoInvite end, function(v) ns.db.autoInvite = v end },
    { L.OPT_GUARD, flag("guardPortal") },
    { L.OPT_KICK, flag("autoKick") },
    { L.OPT_ORDER, flag("autoOrder") },
    { L.OPT_QUEUE, flag("queueWhisper") },
    { L.OPT_LANG, flag("answerLang") },
    { L.OPT_SHARE, flag("shareReports") },
    { L.OPT_SAY, flag("sayPortal") },
    { L.OPT_RAID, flag("autoRaid") },
    { L.OPT_WAITPAY, flag("waitPayMsg") },
  }
  p.checks = {}
  for i, op in ipairs(opts) do
    local c = check(o, op[1], op[2], op[3])
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    c:SetPoint("TOPLEFT", 10 + col * 300, -8 - row * 24)
    c.label:SetWidth(262)
    c.label:SetWordWrap(false)
    p.checks[i] = c
  end

  -- size of Luna's floating button, next to its option
  p.sizeLabel = label(o, "", "GameFontHighlightSmall")
  p.sizeLabel:SetPoint("TOPLEFT", 312, -8 - 7 * 24 - 2)
  p.sizeMinus = button(o, "-", 22, 18)
  p.sizeMinus:SetPoint("LEFT", p.sizeLabel, "RIGHT", 6, 0)
  p.sizePlus = button(o, "+", 22, 18)
  p.sizePlus:SetPoint("LEFT", p.sizeMinus, "RIGHT", 2, 0)
  local function resize(d)
    ns.db.lunaSize = math.max(24, math.min(64, (ns.db.lunaSize or 32) + d))
    if ns.ApplyLunaSize then ns.ApplyLunaSize() end
    ns.Refresh()
  end
  -- water sale on/off (same as /taxi eau on | off)
  p.waterCheck = check(o, L.WATER_SALE, function() return ns.db.water end, function(v) ns.db.water = v end)
  p.waterCheck:SetPoint("TOPLEFT", 10, -8 - 7 * 24 - 6)

  p.sizeMinus:SetScript("OnClick", function() resize(-4) end)
  p.sizePlus:SetScript("OnClick", function() resize(4) end)

  p.mapBtn = button(p, L.MAP, 70, 20)
  p.mapBtn:SetPoint("TOPRIGHT", -12, -3)

  -- the Trade ad: one click posts it (a channel message needs a click), then a 10 minute wait
  p.adBtn = button(p, L.AD_BTN, 164, 20)
  p.adBtn:SetPoint("TOPRIGHT", -12, -25)
  p.adBtn:SetScript("OnClick", function() if ns.AdWait() == 0 or IsShiftKeyDown() then ns.PostAd() else ns.Print(L.AD_WAIT) end end)
  p.adBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(L.AD_BTN)
    GameTooltip:AddLine(ns.AdText(), 1, 1, 1, true)
    GameTooltip:AddLine(L.AD_TIP, 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  p.adBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p.mapBtn:SetScript("OnClick", function() ns.ShowOnMap(ns.current) end)

  -- "From: all / here": a portal seller standing in Orgrimmar sees only the riders of Orgrimmar
  p.fromBtn = button(p, L.FROM_ALL, 90, 20)
  p.fromBtn:SetPoint("RIGHT", p.mapBtn, "LEFT", -4, 0)
  p.fromBtn:SetScript("OnClick", function(self)
    ns.db.fromHere = not ns.db.fromHere
    ns.Refresh()
    if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
  end)
  p.fromBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(ns.db.fromHere and L.FROM_HERE or L.FROM_ALL)
    GameTooltip:AddLine(L.FROM_TIP, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  p.fromBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  p.empty = label(p, "", "GameFontDisable")
  p.empty:SetPoint("TOPLEFT", 24, -90)
  p.empty:SetPoint("RIGHT", -24, 0)
  p.empty:SetJustifyH("CENTER")

  for i = 1, ROWS do
    local r = CreateFrame("Frame", nil, p, "BackdropTemplate")
    r:SetSize(W - 32, 37)
    r:SetPoint("TOPLEFT", 14, -56 - (i - 1) * 39)
    r:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    r:SetBackdropColor(1, 1, 1, (i % 2 == 0) and 0.04 or 0.08)
    -- card: a coloured bar for the state, the portal icon of the city
    r.bar = r:CreateTexture(nil, "ARTWORK")
    r.bar:SetPoint("TOPLEFT", 0, 0)
    r.bar:SetPoint("BOTTOMLEFT", 0, 0)
    r.bar:SetWidth(4)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(28, 28)
    r.icon:SetPoint("LEFT", 10, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.l1 = label(r, "", "GameFontHighlight")
    r.l1:SetPoint("TOPLEFT", 46, -4)
    r.l1:SetWidth(228)
    r.l2 = label(r, "", "GameFontHighlightSmall")
    r.l2:SetPoint("TOPLEFT", 46, -21)
    r.l2:SetWidth(228)
    r.l1:SetWordWrap(false)
    r.l2:SetWordWrap(false)
    r.unpaid = button(r, L.UNPAID, 80, 20)
    r.cancel = button(r, L.CANCEL, 60, 20)
    r.cancel:SetScript("OnClick", function(self) ns.CancelRide(self:GetParent().id) end)
    r.done = button(r, L.DONE, 56, 20)
    r.no = button(r, L.NO, 40, 20)
    r.accept = button(r, L.ACCEPT, 70, 20)
    r.map = button(r, L.MAP, 54, 20)
    -- "Who?": guild, level, class before inviting (a /who: one click each)
    r.whoBtn = button(r, L.WHO_BTN, 44, 20)
    r.whoBtn:SetScript("OnClick", function(self)
      local q = ns.req[self:GetParent().id]
      if q then q.whoAsked = true; ns.WhoLookup(q.name) end
    end)
    -- Trade call that does not say its city: one click whispers "which city are you in?"
    r.where = button(r, L.ASK_WHERE, 54, 20)
    r.where:SetScript("OnClick", function(self)
      local q = ns.req[self:GetParent().id]
      if q and not q.askWhere then
        q.askWhere = true
        SendChatMessage(ns.Line("where"), "WHISPER", nil, q.name)
        ns.Refresh()
      end
    end)
    r.no:SetScript("OnClick", function(self) ns.ShowNoMenu(self:GetParent().id, self) end)
    r.accept:SetScript("OnClick", function(self)
      local id = self:GetParent().id
      if not id then return end
      if ns.req[id] then ns.req[id].manual = true end   -- accepted by hand: a mage is not removed
      ns.Accept(id)
    end)
    r.done:SetScript("OnClick", function(self) ns.Finish(self:GetParent().id, true) end)
    r.unpaid:SetScript("OnClick", function(self) ns.Finish(self:GetParent().id, false) end)
    r.map:SetScript("OnClick", function(self)
      local q = ns.req[self:GetParent().id]
      if q then ns.Waypoint(q); ns.ShowOnMap(q) end
    end)
    rows[i] = r
  end

  -- the portal button is secure: the cast always comes from your click
  local pb = CreateFrame("Button", "TaxiServiceLLPortalButton", p, "SecureActionButtonTemplate, UIPanelButtonTemplate")
  pb:SetSize(300, 34)
  pb:SetPoint("BOTTOM", 0, 44)
  pb.icon = pb:CreateTexture(nil, "OVERLAY")
  pb.icon:SetSize(24, 24)
  pb.icon:SetPoint("LEFT", 8, 0)
  pb.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  pb:RegisterForClicks("AnyUp", "AnyDown")
  pb:SetAttribute("type", "spell")
  p.portal = pb
  -- locked (unpaid riders): a left click says who
  pb:HookScript("OnClick", function(self, btn, down)
    if down or btn ~= "LeftButton" or not (self.unpaid and #self.unpaid > 0) then return end
    ns.Print("|cffff5555" .. L.PORTAL_GUARD_WHO:format(table.concat(self.unpaid, ", ")) .. "|r")
    -- and the group is told who it is waiting for
    if ns.AnnounceWaitPay and ns.UnpaidFor then ns.AnnounceWaitPay(ns.portalKey, ns.UnpaidFor(ns.portalKey), true) end
    ns.PlaySfx("unpaid")
  end)
  pb:HookScript("OnEnter", function(self)
    if not (self.unpaid and #self.unpaid > 0) then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L.PORTAL_GUARD_WHO:format(table.concat(self.unpaid, ", ")), 1, 0.4, 0.4, true)
    GameTooltip:AddLine(L.PORTAL_GUARD_TIP, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  pb:HookScript("OnLeave", function() GameTooltip:Hide() end)

  -- choose the portal by hand (calls from chat without a city, or a change of plan)
  p.destBtns = {}
  for i, key in ipairs(ns.ORDER) do
    local b = button(p, L["CITY_" .. key], 120, 20)
    b:SetPoint("BOTTOM", pb, "TOP", (i - 2) * 124, 4)
    b:SetScript("OnClick", function() ns.SetPortal(key, true) end)
    p.destBtns[key] = b
  end

  -- conjure water (secure: the cast comes from the click), with the stock on it
  local cw = CreateFrame("Button", "TaxiRideConjureButton", p, "SecureActionButtonTemplate, UIPanelButtonTemplate")
  cw:SetSize(140, 24)
  cw:SetPoint("BOTTOMRIGHT", -10, 48)
  cw:RegisterForClicks("AnyUp", "AnyDown")
  cw:SetAttribute("type", "spell")
  cw:SetAttribute("spell", ns.WATER_SPELL)
  p.conjure = cw

  p.stats = label(p, "", "GameFontNormalSmall")
  p.stats:SetPoint("BOTTOM", 0, 26)

  -- gold received this session, and per hour (right click: start again)
  p.session = label(p, "", "GameFontHighlightSmall")
  p.session:SetPoint("BOTTOM", 0, 10)
  local sb = CreateFrame("Button", nil, p)
  sb:SetAllPoints(p.session)
  sb:RegisterForClicks("RightButtonUp")
  sb:SetScript("OnClick", function() ns.SessionStart(true); ns.Print(L.SESSION_RESET); ns.Refresh() end)
  sb:SetScript("OnEnter", function(self)
    local c, rate, d = ns.SessionInfo()
    local today = ns.Day()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L.SESSION_TIP_HEAD)
    GameTooltip:AddDoubleLine(L.SESSION_TIP_TIME, d, 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.SESSION_TIP_GOT, ns.Money(c), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.SESSION_TIP_RATE, rate and ns.Money(rate) or "–", 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.SESSION_TIP_TAXI, ns.Money(today.copper), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddLine(L.SESSION_TIP_NOTE, 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  sb:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.ApplyPortalButton()
  local pb = magePanel and magePanel.portal
  if not pb then return end
  if InCombatLockdown() then ns.portalPending = true return end
  local key = ns.portalKey
  if key and ns.CanPortal(key) then
    pb:SetAttribute("spell", ns.PortalID(key))
    pb.icon:SetTexture(spellIcon(ns.PortalID(key)))
    pb.icon:Show()
    -- someone in the group has not paid: the left click does nothing, the right click casts anyway
    local unpaid = (ns.db.guardPortal ~= false and ns.UnpaidInGroup) and ns.UnpaidInGroup() or {}
    pb.unpaid = unpaid
    if #unpaid > 0 then
      pb:SetAttribute("type", nil)
      pb:SetAttribute("type2", "spell")
      setText(pb, "|cffff5555" .. L.PORTAL_GUARD:format(#unpaid) .. "|r")
    else
      pb:SetAttribute("type", "spell")
      pb:SetAttribute("type2", nil)
      setText(pb, ns.PortalName(key))
    end
    pb:Enable()
  else
    pb:SetAttribute("type", "spell")
    pb:SetAttribute("type2", nil)
    pb.unpaid = nil
    pb.icon:Hide()
    pb:SetAttribute("spell", nil)
    setText(pb, L.PORTAL_BTN_NONE)
    pb:Disable()
  end
end

-- Today's portals and gold, and the gold per hour: shown in every case (paused in a dungeon,
-- off duty, no portal yet), the early returns below must not leave them blank.
local function refreshMageFooter(p)
  local d = ns.Day()
  local water = ""
  if ns.db.water and ns.WaterStock then
    water = "  ·  " .. L.WATER_STATS:format(d.water or 0, ns.WaterStock())
    if (d.waterCopper or 0) > 0 then water = water .. " (" .. ns.Money(d.waterCopper) .. ")" end
  end
  p.stats:SetText(L.STATS:format(d.trips, ns.Money(d.copper)) .. water)
  p.session:SetText(ns.SessionText())
end

local function refreshMage(p)
  p.waterCheck:SetChecked(ns.db.water and true or false)   -- follows /taxi eau on | off too
  refreshMageFooter(p)
  -- header
  local left = ns.IsPaused()
  if ns.db.onDuty then setText(p.dutyBtn, "|cff66ff66" .. L.HEAD_ON .. "|r")
  elseif left then setText(p.dutyBtn, "|cffffd100" .. L.HEAD_PAUSED .. "|r")
  else setText(p.dutyBtn, "|cffff5555" .. L.HEAD_OFF .. "|r") end
  if left then
    setText(p.pauseBtn, L.RESUME_BTN)
    p.pauseBtn:Enable()
  else
    setText(p.pauseBtn, L.PAUSE_BTN)
    if ns.db.onDuty then p.pauseBtn:Enable() else p.pauseBtn:Disable() end
  end
  local st = {}
  local city = ns.MyCity and ns.MyCity()
  local zone = GetZoneText() or ""
  st[#st + 1] = (city and ns.TagEN(city) or zone) .. ((ns.db.spot and ns.db.spotZone == zone) and (" · " .. ns.db.spot) or "")
  if ns.db.water and ns.WaterStock and ns.CanSellWater and (ns.Known(ns.WATER_SPELL) or ns.WaterStock() > 0) then
    local stock = ns.WaterStock()
    st[#st + 1] = (stock < (ns.db.waterLow or 240) and "|cffff8800" or "|cff66ccff") .. L.HEAD_WATER:format(stock) .. "|r"
  end
  local unpaid = ns.UnpaidInGroup and #ns.UnpaidInGroup() or 0
  if unpaid > 0 then st[#st + 1] = "|cffff5555" .. L.CB_TO_PAY:format(unpaid) .. "|r" end
  p.status:SetText(table.concat(st, "   ·   "))
  -- conjure water: shown when water is sold and the spell is known (not in combat: secure button)
  if not InCombatLockdown() then
    local canConjure = ns.db.water and ns.Known(ns.WATER_SPELL)
    p.conjure:SetShown(canConjure and true or false)
  end
  if p.conjure:IsShown() then setText(p.conjure, L.CONJURE_BTN:format(ns.WaterStock and ns.WaterStock() or 0)) end
  if ns.InPausedInstance() and ns.AnyPortal() then
    p.empty:SetText(L.PAUSED_INSTANCE)
    for _, r in ipairs(rows) do r:Hide() end
    return
  end
  local can = ns.AnyPortal()
  for _, c in ipairs(p.checks) do c:SetEnabled(can) end
  p.fromBtn:SetEnabled(can)
  p.sizeLabel:SetText(L.LUNA_SIZE .. " " .. (ns.db.lunaSize or 32))
  p.sizeMinus:SetEnabled(can and ns.db.lunaButton)
  p.sizePlus:SetEnabled(can and ns.db.lunaButton)
  if not can then
    p.empty:SetText(ns.IsMage() and L.NEED_PORTALS or L.MAGES_ONLY)
    for _, r in ipairs(rows) do r:Hide() end
    p.portal:Hide()
    for _, b in pairs(p.destBtns) do b:Hide() end
    return
  end
  p.portal:Show()
  for key, b in pairs(p.destBtns) do
    b:SetShown(ns.CanPortal(key))
    if ns.portalKey == key then b:LockHighlight() else b:UnlockHighlight() end
  end
  setText(p.fromBtn, ns.db.fromHere and L.FROM_HERE or L.FROM_ALL)
  local wait = ns.AdWait and ns.AdWait() or 0
  setText(p.adBtn, wait > 0 and L.AD_BTN_WAIT:format(math.ceil(wait / 60)) or ("|cff66ff66" .. L.AD_BTN .. "|r"))
  if ns.db.fromHere then p.fromBtn:LockHighlight() else p.fromBtn:UnlockHighlight() end
  local list = ns.SortedRequests()
  local hidden = ns.PendingCount(true) - ns.PendingCount()
  p.empty:SetText(#list > 0 and "" or (hidden > 0 and L.NO_REQUESTS_HERE:format(hidden)) or L.NO_REQUESTS)
  local myZone = GetZoneText()
  for i, r in ipairs(rows) do
    local q = list[i]
    if q then
      r.id = q.id
      local flags = ""
      local n = ns.ReportCount(q.name)
      if n >= 3 then flags = "  |TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14|t|cffff5555 " .. L.WARN_REPORTS:format(n) .. "|r"
      elseif n > 0 then flags = "  |cffff8800" .. L.WARN_REPORTS:format(n) .. "|r" end
      local warned = ns.WarnCount(ns.Key(q.name))
      if warned > 0 then flags = flags .. "  |cffff8800" .. L.WARN_TAG:format(warned) .. "|r" end
      if ns.IsMageName(q.name) then flags = flags .. "  |cff69ccf0(" .. L.MAGE_TAG .. ")|r" end
      if q.source == "chat" then flags = flags .. "  |cff999999(" .. L.FROM_CHAT .. ")|r" end
      -- the route, as sellers write it in Trade: "Org » TB" when the rider is in a capital
      local from = ns.Origin(q)
      local route
      if from then route = ns.TAG[from] .. " » " .. (q.dest and ns.TAG[q.dest] or L.ASK_DEST)
      elseif q.chan == "wide" then route = "? » " .. (q.dest and ns.TAG[q.dest] or L.ASK_DEST)
      else route = "» " .. ns.DestName(q.dest) end
      local loyal = ns.LoyalCount and ns.LoyalCount(q.name) or 0
      local star = loyal > 0 and ("  |cffffd100" .. L.LOYAL_TAG:format(loyal) .. "|r") or ""
      -- the name in the colour of his class (when the chat told it)
      local cls = ns.classOf and ns.classOf[ns.Key(q.name)]
      local cc = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
      local nameText = ns.Base(q.name)
      if cc and cc.colorStr then nameText = "|c" .. cc.colorStr .. nameText .. "|r" end
      local guild = ns.GuildOf(q.name)
      local lvl = ns.levelOf and ns.levelOf[ns.Key(q.name)]
      local who = ""
      if lvl then who = who .. "  |cff888888" .. L.LEVEL_SHORT:format(lvl) .. "|r" end
      if guild then
        who = who .. (ns.IsFreeGuild(guild) and ("  |cff66ff66<" .. guild .. "> " .. L.FREE_TAG .. "|r") or ("  |cffaaaaaa<" .. guild .. ">|r"))
      end
      r.l1:SetText(nameText .. who .. star .. "  |cff9d7bff" .. route .. "|r" .. flags)
      -- card: state colour and portal icon
      local e = ns.LedgerFind and ns.LedgerFind(q.name)
      local paid = (q.paid or 0) > 0 or (e and ((e.paid or 0) > 0 or e.ok))
      local state = (not q.taken and (q.offer and "offer" or "new")) or (not ns.InGroup(q.name) and "invited")
        or (paid and "paid") or ((warned > 0) and "warned") or "toPay"
      local c = STATE[state]
      r.bar:SetColorTexture(c[1], c[2], c[3], 0.95)
      local icon = q.dest and spellIcon(ns.PortalID(q.dest) or (ns.DEST[q.dest] and ns.DEST[q.dest].portal))
      r.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      local zone = (q.zone == myZone) and ("|cff66ff66" .. L.YOUR_ZONE .. "|r") or (q.zone or "?")
      if q.chan == "wide" then zone = L.CHAN_WIDE end
      local parts = { zone }
      if q.offer and not q.paid then
        -- price proposed: it comes right after the zone, so it is never cut
        parts[#parts + 1] = "|cffffd100" .. L.OFFER_SENT:format(ns.Money(q.offer * 100)) .. "|r"
        parts[#parts + 1] = age(q.first)
      elseif q.paid then
        -- paid: what matters is the amount, it comes right after the zone
        parts[#parts + 1] = "|cff66ff66" .. L.PAID_TAG:format(ns.Money(q.paid)) .. "|r"
        parts[#parts + 1] = age(q.first)
      else
        if q.sub and q.sub ~= "" then parts[#parts + 1] = q.sub end
        parts[#parts + 1] = age(q.first)
        if (q.tip or 0) > 0 then parts[#parts + 1] = ns.Money(q.tip * 100) end
      end
      r.l2:SetText(table.concat(parts, "  ·  "))
      for _, b in ipairs({ r.unpaid, r.done, r.cancel, r.no, r.accept, r.map, r.where, r.whoBtn }) do b:ClearAllPoints(); b:Hide() end
      -- invite sent but the rider is not in the group yet: "Cancel" withdraws it
      local short = ns.Short(q.name)
      local pending = q.taken and not ns.InGroup(q.name)
      -- the texts stop where the buttons begin
      local w = ((pending and 196) or (q.taken and 258) or 182) + (W - 440) - 40
      r.l1:SetWidth(w)
      r.l2:SetWidth(w)
      if q.taken then
        r.unpaid:SetPoint("RIGHT", -4, 0); r.unpaid:Show()
        r.done:SetPoint("RIGHT", r.unpaid, "LEFT", -2, 0); r.done:Show()
        if pending then r.cancel:SetPoint("RIGHT", r.done, "LEFT", -2, 0); r.cancel:Show() end
      else
        r.no:SetPoint("RIGHT", -4, 0); r.no:Show()
        r.accept:SetPoint("RIGHT", r.no, "LEFT", -2, 0); r.accept:Show()
        r.whoBtn:SetPoint("RIGHT", r.accept, "LEFT", -2, 0); r.whoBtn:Show()
        r.whoBtn:SetEnabled(not q.whoAsked)
        r.map:SetPoint("RIGHT", r.whoBtn, "LEFT", -2, 0); r.map:SetShown(q.mapID ~= nil)
        if q.chan == "wide" and not q.from then
          r.where:SetPoint("RIGHT", r.whoBtn, "LEFT", -2, 0)
          setText(r.where, q.askWhere and L.ASKED_WHERE or L.ASK_WHERE)
          r.where:SetEnabled(not q.askWhere)
          r.where:Show()
        end
      end
      r:Show()
    else
      r.id = nil
      r:Hide()
    end
  end
end

-- ---------------------------------------------------------------- the city menu (right click on a mage)
-- Lists the portals that mage knows; one click asks him for a ride there.
function ns.ShowAskMenu(mageName)
  local mg = ns.mages[ns.Short(mageName)]
  if not mg then return end
  local m = ns.askMenu
  if not m then
    m = CreateFrame("Frame", "TaxiRideAskMenu", UIParent, "BackdropTemplate")
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    m:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    m:SetClampedToScreen(true)
    m.title = label(m, "", "GameFontNormal")
    m.title:SetPoint("TOPLEFT", 10, -9)
    m.title:SetWidth(172)
    -- the tip is shown and can be changed before asking (the city click is the confirmation)
    m.tipLabel = label(m, L.TIP_SHORT, "GameFontHighlightSmall")
    m.minus = button(m, "-", 22, 20)
    m.tipValue = label(m, "", "GameFontHighlight")
    m.plus = button(m, "+", 22, 20)
    local function step(d)
      ns.db.tip = math.max(0, math.min(9999, (ns.db.tip or 0) + d * (IsShiftKeyDown() and 10 or 1)))
      m.tipValue:SetText(ns.Money((ns.db.tip or 0) * 100))
      if riderPanel and riderPanel.tip then riderPanel.tip:SetText(tostring(ns.db.tip)) end
    end
    m.minus:SetScript("OnClick", function() step(-1) end)
    m.plus:SetScript("OnClick", function() step(1) end)
    m.buttons = {}
    for i = 1, 3 do
      local b = button(m, "", 180, 22)
      b:SetScript("OnClick", function(self)
        m:Hide()
        if ns.AskMage(m.mage, self.dest) then ns.OpenTab("rider") end
      end)
      m.buttons[i] = b
    end
    m.close = CreateFrame("Button", nil, m, "UIPanelCloseButton")
    m.close:SetPoint("TOPRIGHT", 2, 2)
    m.close:SetScript("OnClick", function() m:Hide() end)
    tinsert(UISpecialFrames, "TaxiRideAskMenu")
    ns.askMenu = m
  end
  m.mage = mg.full
  m.title:SetText(L.ASK_MENU:format(mg.name))
  local top = 14 + math.ceil(m.title:GetStringHeight() or 12)
  m.tipLabel:ClearAllPoints(); m.tipLabel:SetPoint("TOPLEFT", 10, -top - 4)
  m.minus:ClearAllPoints(); m.minus:SetPoint("LEFT", m.tipLabel, "RIGHT", 8, 0)
  m.tipValue:ClearAllPoints(); m.tipValue:SetPoint("LEFT", m.minus, "RIGHT", 8, 0)
  m.tipValue:SetWidth(60); m.tipValue:SetJustifyH("CENTER")
  m.plus:ClearAllPoints(); m.plus:SetPoint("LEFT", m.tipValue, "RIGHT", 8, 0)
  m.tipValue:SetText(ns.Money((ns.db.tip or 0) * 100))
  top = top + 28
  local n = 0
  for i, b in ipairs(m.buttons) do
    local k = mg.portals[i]
    b.dest = k
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 10, -top - (i - 1) * 25)
    if k then
      n = n + 1
      setText(b, "|T" .. ns.PortalIcon(k) .. ":16:16|t " .. ns.DestName(k))
      b:Show()
    else b:Hide() end
    b:SetEnabled(k ~= nil and ns.my == nil and ns.CanCall())
  end
  m:SetSize(206, top + 8 + n * 25)
  m:SetScale(ns.db.winScale or 1)
  local x, y = GetCursorPosition()
  local sc = m:GetEffectiveScale()
  m:ClearAllPoints()
  m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x or 0) / sc, (y or 0) / sc)
  m:Show()
end

-- ---------------------------------------------------------------- Taxi map: where the mages on duty are
local DRIVER_ROWS = 9

local function buildMap(p)
  local title = label(p, L.MAP_TITLE, "GameFontNormal")
  title:SetPoint("TOPLEFT", 16, -12)
  p.hint = label(p, L.MAP_HINT, "GameFontHighlightSmall")
  p.hint:SetPoint("TOPLEFT", 16, -32)
  p.hint:SetPoint("RIGHT", -16, 0)
  p.empty = label(p, "", "GameFontDisable")
  p.empty:SetPoint("TOPLEFT", 16, -70)
  p.empty:SetPoint("RIGHT", -16, 0)
  p.empty:SetJustifyH("CENTER")
  for i = 1, DRIVER_ROWS do
    local r = CreateFrame("Button", nil, p, "BackdropTemplate")
    r:SetSize(W - 32, 38)
    r:SetPoint("TOPLEFT", 14, -62 - (i - 1) * 41)
    r:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    r:SetBackdropColor(1, 1, 1, (i % 2 == 0) and 0.04 or 0.08)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.l1 = label(r, "", "GameFontHighlight")
    r.l1:SetPoint("TOPLEFT", 6, -3)
    r.l1:SetWidth(262)
    r.l2 = label(r, "", "GameFontHighlightSmall")
    r.l2:SetPoint("TOPLEFT", 6, -21)
    r.l2:SetWidth(262)
    r.l1:SetWordWrap(false)
    r.l2:SetWordWrap(false)
    r.ask = button(r, L.ASK, 70, 22)
    r.ask:SetPoint("RIGHT", -4, 0)
    r.map = button(r, L.MAP, 54, 22)
    r.map:SetPoint("RIGHT", r.ask, "LEFT", -2, 0)
    r.ask:SetScript("OnClick", function(self) ns.ShowAskMenu(self:GetParent().mage) end)
    r:SetScript("OnClick", function(self, btn) if btn == "RightButton" then ns.ShowAskMenu(self.mage) end end)
    r:SetScript("OnEnter", function(self)
      local mg = ns.mages[ns.Short(self.mage or "")]
      if not mg then return end
      local cities = {}
      for _, k in ipairs(mg.portals or {}) do cities[#cities + 1] = ns.DestName(k) end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("|cff9d7bffTaxi Ride|r  " .. mg.name)
      GameTooltip:AddLine(L.PORTALS_OF:format(table.concat(cities, ", ")), 1, 0.82, 0, true)
      GameTooltip:AddLine(L.PIN_HINT, 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.map:SetScript("OnClick", function(self)
      local mg = ns.mages[ns.Short(self:GetParent().mage or "")]
      if mg then ns.ShowOnMap(mg) end
    end)
    driverRows[i] = r
  end
  p.showAll = button(p, L.MAP_ALL, 240, 24)
  p.showAll:SetPoint("BOTTOM", 0, 34)
  p.showAll:SetScript("OnClick", function() ns.ShowOnMap(nil) end)
  p.pins = check(p, L.SHOW_DRIVERS, function() return ns.db.showDrivers end, function(v) ns.db.showDrivers = v end)
  p.pins:SetPoint("BOTTOMLEFT", 12, 8)
end

local function refreshMap(p)
  local list = ns.SortedDrivers()
  p.empty:SetText(#list == 0 and L.NO_MAGES or "")
  for i, r in ipairs(driverRows) do
    local mg = list[i]
    if mg then
      r.mage = mg.full
      r.l1:SetText("|cffffd100" .. mg.name .. "|r  |cff9d7bff" .. (mg.zone or "?") .. "|r")
      local where
      if mg.dist then where = L.ON_FOOT:format(math.max(1, math.floor(mg.dist / 7 + 0.5)))
      else where = L.FAR end
      -- portals as the game's own icons, then the names if they fit
      local icons, names = {}, {}
      for _, k in ipairs(mg.portals or {}) do
        icons[#icons + 1] = "|T" .. ns.PortalIcon(k) .. ":14:14|t"
        names[#names + 1] = ns.DestName(k)
      end
      local full = where .. "  ·  " .. table.concat(icons, "") .. " " .. table.concat(names, ", ")
      r.l2:SetText(full)
      if textWidth(r.l2) > 262 then r.l2:SetText(where .. "  ·  " .. table.concat(icons, " ")) end
      r.ask:SetEnabled(ns.my == nil and ns.CanCall() and #names > 0)
      r.map:SetShown(mg.mapID ~= nil)
      r:Show()
    else
      r.mage = nil
      r:Hide()
    end
  end
end


-- ---------------------------------------------------------------- prices and messages
local priceBoxes = {}
local function editBox(parent, w, maxLetters)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 20)
  e:SetAutoFocus(false)
  e:SetMaxLetters(maxLetters or 255)
  e:SetFontObject("ChatFontNormal")
  e:SetScript("OnEscapePressed", function(self) self.reset(self); self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEditFocusLost", function(self) self.save(self); ns.Refresh() end)
  priceBoxes[#priceBoxes + 1] = e
  return e
end

local SAMPLE_CITY = { Horde = "TB", Alliance = "IF" }
local function sample(key)
  local dest = ns.ORDER[#ns.ORDER] or "UC"
  if key == "water" then
    return { prix = ns.PriceText(ns.db.waterPrice or 100), lieu = ns.WhereText(), preview = true,
      priceEN = ns.PriceEN(ns.db.waterPrice or 100), placeEN = ns.WhereEN() }
  elseif key == "pickup" then
    return { ville = ns.DestName(SAMPLE_CITY[ns.faction] or ns.ORDER[1]), prix = ns.PriceText(ns.db.pickupPrice or 100) }
  end
  if key == "ad" then
    return { ville = ns.CitiesEN(), lieu = ns.WhereEN(), prix = ns.PriceEN(ns.db.portalPrice or 50),
      eau = ns.PriceEN(ns.db.waterPrice or 100) }
  end
  return { ville = ns.DestName(dest), lieu = ns.WhereText(), prix = ns.PriceText(ns.db.portalPrice or 50), preview = true,
    priceEN = ns.PriceEN(ns.db.portalPrice or 50), cityEN = ns.CityEN(dest), tag = ns.TagEN(dest), placeEN = ns.WhereEN() }
end

local function buildPrices(p)
  local y = -6
  local head = label(p, L.PRICES_HEAD, "GameFontNormal")
  head:SetPoint("TOPLEFT", 14, y)

  -- two prices, in gold ("1", "1.5", "1po 50pa")
  local prices = {
    { L.PRICE_PORTAL, "portalPrice", 50 },
    { L.PRICE_WATER, "waterPrice" },
  }
  for i, pr in ipairs(prices) do
    y = y - 26
    local t = label(p, pr[1], "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", 16, y - 4)
    local e = editBox(p, 80, 16)
    e:SetPoint("TOPRIGHT", -20, y)
    e.reset = function(self) self:SetText(ns.PriceText(ns.db[pr[2]] or pr[3] or 100)) end
    e.save = function(self)
      local v = ns.ParseGold(self:GetText())
      if v and v > 0 then ns.db[pr[2]] = v end
      self.reset(self)
    end
  end

  -- guilds that ride (and drink) for free, separated by commas
  y = y - 26
  local fg = label(p, L.FREE_GUILDS, "GameFontHighlightSmall")
  fg:SetPoint("TOPLEFT", 16, y - 4)
  local fge = editBox(p, 230, 200)
  fge:SetPoint("TOPRIGHT", -20, y)
  fge.reset = function(self) self:SetText(ns.db.freeGuilds or "") end
  fge.save = function(self) ns.db.freeGuilds = self:GetText():match("^%s*(.-)%s*$") end

  -- the meeting spot (used while I am in the zone where it was set)
  y = y - 26
  local st = label(p, L.SPOT_LABEL, "GameFontHighlightSmall")
  st:SetPoint("TOPLEFT", 16, y - 4)
  local spot = editBox(p, 230, 120)
  spot:SetPoint("TOPRIGHT", -20, y)
  spot.reset = function(self) self:SetText(ns.db.spot or "") end
  spot.save = function(self)
    local v = self:GetText():match("^%s*(.-)%s*$")
    if v == "" then ns.db.spot, ns.db.spotZone = nil, nil
    elseif v ~= ns.db.spot then ns.db.spot, ns.db.spotZone = v, GetZoneText() end
  end
  p.spotZone = label(p, "", "GameFontDisableSmall")
  p.spotZone:SetPoint("TOPRIGHT", -22, y - 22)

  -- the whispers
  y = y - 48
  local mh = label(p, L.MSGS_HEAD, "GameFontNormal")
  mh:SetPoint("TOPLEFT", 14, y)
  local hint = label(p, L.MSGS_HINT, "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", 14, y - 16)
  hint:SetPoint("RIGHT", -14, 0)
  hint:SetWordWrap(true)
  y = y - 46

  p.previews = {}
  for _, key in ipairs({ "water", "accept", "ad" }) do
    local t = label(p, L["MSG_" .. key:upper()], "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", 16, y)
    local e = editBox(p, W - 50, 255)
    e:SetPoint("TOPLEFT", 20, y - 14)
    e.reset = function(self) self:SetText(ns.db.msgs[key] or "") end
    e.save = function(self)
      local v = self:GetText():match("^%s*(.-)%s*$")
      ns.db.msgs[key] = (v ~= "") and v or nil
    end
    local pv = label(p, "", "GameFontDisableSmall")
    pv:SetPoint("TOPLEFT", 18, y - 38)
    pv:SetPoint("RIGHT", -16, 0)
    pv:SetWordWrap(true)
    pv:SetJustifyV("TOP")
    pv:SetHeight(26)
    p.previews[key] = pv
    y = y - 74
  end

  local reset = button(p, L.MSGS_RESET, 200, 22)
  reset:SetPoint("BOTTOM", 0, 12)
  reset:SetScript("OnClick", function()
    ns.db.msgs = {}
    for _, e in ipairs(priceBoxes) do e:ClearFocus(); e.reset(e) end
    ns.Refresh()
  end)

  p:SetScript("OnShow", function() for _, e in ipairs(priceBoxes) do if not e:HasFocus() then e.reset(e) end end end)
end

local function refreshPrices(p)
  for key, pv in pairs(p.previews) do
    pv:SetText(L.MSG_PREVIEW .. " " .. ns.FormatMsg(key, sample(key)))
  end
  p.spotZone:SetText(ns.db.spot and ns.db.spotZone and L.SPOT_ZONE:format(ns.db.spotZone) or L.SPOT_EMPTY)
end

-- ---------------------------------------------------------------- hours of the day
local CHART_W, CHART_H = W - 32, 190
local METRICS = { "calls", "portals", "water", "copper", "rate" }
local function hourValue(h, metric)
  local st = ns.db.hourStats
  local t = st and st.h[h]
  if not t then return 0 end
  if metric == "calls" then return (t.calls or 0) + (t.waterCalls or 0) end
  if metric == "rate" then
    -- gold per hour on duty: only once 10 minutes on duty were seen at that hour
    return (t.duty or 0) >= 600 and math.floor((t.copper or 0) * 3600 / t.duty) or 0
  end
  return t[metric] or 0
end
local function fmtValue(v, metric)
  if metric == "copper" or metric == "rate" then return ns.Money(math.floor(v / 100) * 100) end
  return tostring(v)
end

local function buildStats(p)
  p.metric = "calls"
  p.head = label(p, "", "GameFontNormal")
  p.head:SetPoint("TOPLEFT", 14, -6)

  p.mbtn = {}
  for i, m in ipairs(METRICS) do
    local b = button(p, L["ST_" .. m:upper()], 80, 20)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 83, -26)
    b:SetScript("OnClick", function() p.metric = m; ns.Refresh() end)
    p.mbtn[m] = b
  end

  local chart = CreateFrame("Frame", nil, p, "BackdropTemplate")
  chart:SetSize(CHART_W, CHART_H)
  chart:SetPoint("TOPLEFT", 12, -60)
  chart:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
  chart:SetBackdropColor(1, 1, 1, 0.04)
  p.chart = chart
  p.maxLabel = label(chart, "", "GameFontDisableSmall")
  p.maxLabel:SetPoint("TOPLEFT", 3, -2)

  local slot = CHART_W / 24
  p.bars = {}
  for h = 0, 23 do
    local b = CreateFrame("Button", nil, chart)
    b:SetSize(slot, CHART_H)
    b:SetPoint("BOTTOMLEFT", h * slot, 0)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetPoint("BOTTOMLEFT", 2, 0)
    t:SetPoint("BOTTOMRIGHT", -2, 0)
    t:SetHeight(1)
    t:SetColorTexture(0.61, 0.48, 1, 0.9)
    b.bar = t
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnEnter", function(self)
      local st = ns.db.hourStats
      local x = (st and st.h[h]) or {}
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(L.ST_HOUR:format(h, (h + 1) % 24))
      local function line(k, v) GameTooltip:AddDoubleLine(k, v, 1, 1, 1, 1, 1, 1) end
      line(L.ST_CALLS, (x.calls or 0) .. "  (" .. L.ST_WATER_CALLS:format(x.waterCalls or 0) .. ")")
      line(L.ST_PORTALS, x.portals or 0)
      line(L.ST_WATER, x.water or 0)
      line(L.ST_COPPER, ns.Money(x.copper or 0))
      line(L.ST_DUTY, ns.DurText(x.duty or 0))
      line(L.ST_RATE, (x.duty or 0) >= 600 and ns.Money(math.floor((x.copper or 0) * 3600 / x.duty / 100) * 100) or "–")
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if h % 3 == 0 then
      local hl2 = label(chart, h .. "h", "GameFontDisableSmall")
      hl2:SetPoint("TOP", b, "BOTTOM", 0, -2)
      b.hourLabel = hl2
    end
    p.bars[h] = b
  end

  -- the last 14 days (gold received per day, portals and water in the tooltip)
  local db_ = button(p, L.ST_DAYS, 80, 20)
  db_:SetPoint("TOPLEFT", 12 + #METRICS * 83, -26)
  db_:SetScript("OnClick", function() p.metric = "days"; ns.Refresh() end)
  p.mbtn.days = db_
  local dslot = CHART_W / 14
  p.dayBars = {}
  for i = 1, 14 do
    local b = CreateFrame("Button", nil, chart)
    b:SetSize(dslot, CHART_H)
    b:SetPoint("BOTTOMLEFT", (i - 1) * dslot, 0)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetPoint("BOTTOMLEFT", 4, 0)
    t:SetPoint("BOTTOMRIGHT", -4, 0)
    t:SetHeight(1)
    b.bar = t
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b.dayLabel = label(chart, "", "GameFontDisableSmall")
    b.dayLabel:SetPoint("TOP", b, "BOTTOM", 0, -2)
    b:SetScript("OnEnter", function(self)
      local v = self.v
      if not v then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(date("%d/%m/%Y", v.t))
      local function line(a, c) GameTooltip:AddDoubleLine(a, c, 1, 1, 1, 1, 1, 1) end
      line(L.ST_COPPER, ns.Money(v.copper))
      line(L.ST_PORTALS, v.trips)
      line(L.ST_WATER, v.water)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    p.dayBars[i] = b
  end

  p.best = label(p, "", "GameFontHighlightSmall")
  p.best:SetPoint("TOPLEFT", 14, -252)
  p.best:SetPoint("RIGHT", -14, 0)
  p.best:SetWordWrap(true)
  p.total = label(p, "", "GameFontDisableSmall")
  p.total:SetPoint("TOPLEFT", 14, -292)
  p.total:SetPoint("RIGHT", -14, 0)
  p.total:SetWordWrap(true)
  p.note = label(p, L.ST_NOTE, "GameFontDisableSmall")
  p.note:SetPoint("TOPLEFT", 14, -340)
  p.note:SetPoint("RIGHT", -14, 0)
  p.note:SetWordWrap(true)

  local reset = button(p, L.ST_RESET, 200, 22)
  reset:SetPoint("BOTTOM", 0, 12)
  reset:SetScript("OnClick", function()
    if not IsShiftKeyDown() then ns.Print(L.ST_RESET_SHIFT) return end
    ns.db.hourStats = { since = date("%Y-%m-%d"), h = {} }
    ns.Print(L.ST_RESET_DONE)
    ns.Refresh()
  end)
end

local function refreshDays(p)
  for h = 0, 23 do p.bars[h]:Hide(); if p.bars[h].hourLabel then p.bars[h].hourLabel:Hide() end end
  local vals, max = {}, 0
  local now = time()
  for i = 1, 14 do
    local t = now - (14 - i) * 86400
    local d = ns.db.stats[date("%Y-%m-%d", t)]
    vals[i] = { t = t, copper = d and d.copper or 0, trips = d and d.trips or 0, water = d and d.water or 0 }
    if vals[i].copper > max then max = vals[i].copper end
  end
  local order = {}
  for i = 1, 14 do if vals[i].copper > 0 then order[#order + 1] = i end end
  table.sort(order, function(a, b) return vals[a].copper > vals[b].copper end)
  local top = {}
  for i = 1, math.min(3, #order) do top[order[i]] = true end
  for i, b in ipairs(p.dayBars) do
    local v = vals[i]
    b.v = v
    b.bar:SetHeight(max > 0 and v.copper > 0 and math.max(2, (CHART_H - 16) * v.copper / max) or 1)
    if top[i] then b.bar:SetColorTexture(1, 0.82, 0, 0.95)
    elseif v.copper > 0 then b.bar:SetColorTexture(0.61, 0.48, 1, 0.9)
    else b.bar:SetColorTexture(1, 1, 1, 0.15) end
    b.dayLabel:SetText((i % 2 == 0 or i == 14) and date("%d/%m", v.t) or "")
    if i == 14 then b.dayLabel:SetTextColor(0.4, 1, 0.4) else b.dayLabel:SetTextColor(0.6, 0.6, 0.6) end
    b:Show(); b.dayLabel:Show()
  end
  p.maxLabel:SetText(max > 0 and ("max " .. ns.Money(math.floor(max / 100) * 100)) or "")
  if #order == 0 then
    p.best:SetText(L.ST_EMPTY)
  else
    local t = {}
    for i = 1, math.min(3, #order) do
      local v = vals[order[i]]
      t[#t + 1] = date("%d/%m", v.t) .. " (" .. ns.Money(math.floor(v.copper / 100) * 100) .. ")"
    end
    p.best:SetText(L.ST_BEST_DAYS:format(table.concat(t, ",  ")))
  end
  local function sum(from)
    local c, n = 0, 0
    for i = from, 14 do c = c + vals[i].copper; n = n + vals[i].trips end
    return ns.Money(math.floor(c / 100) * 100), n
  end
  local c7, n7 = sum(8)
  local c14, n14 = sum(1)
  p.total:SetText(L.ST_DAYS_TOTAL:format(c7, n7, c14, n14))
end

local function refreshStats(p)
  local st = ns.db.hourStats
  p.head:SetText(L.ST_HEAD:format(st and st.since or date("%Y-%m-%d")))
  for m, b in pairs(p.mbtn) do if m == p.metric then b:LockHighlight() else b:UnlockHighlight() end end
  if p.metric == "days" then return refreshDays(p) end
  for _, b in ipairs(p.dayBars) do b:Hide(); b.dayLabel:Hide() end
  for h = 0, 23 do p.bars[h]:Show(); if p.bars[h].hourLabel then p.bars[h].hourLabel:Show() end end
  local vals, max = {}, 0
  for h = 0, 23 do vals[h] = hourValue(h, p.metric); if vals[h] > max then max = vals[h] end end
  -- the three best hours
  local order = {}
  for h = 0, 23 do if vals[h] > 0 then order[#order + 1] = h end end
  table.sort(order, function(a, b) return vals[a] > vals[b] end)
  local top = {}
  for i = 1, math.min(3, #order) do top[order[i]] = true end
  local now = tonumber(date("%H")) or -1
  for h = 0, 23 do
    local b = p.bars[h]
    local v = vals[h]
    b.bar:SetHeight(max > 0 and v > 0 and math.max(2, (CHART_H - 16) * v / max) or 1)
    if top[h] then b.bar:SetColorTexture(1, 0.82, 0, 0.95)
    elseif v > 0 then b.bar:SetColorTexture(0.61, 0.48, 1, 0.9)
    else b.bar:SetColorTexture(1, 1, 1, 0.15) end
    if b.hourLabel then b.hourLabel:SetTextColor(h == now and 0.4 or 0.6, h == now and 1 or 0.6, h == now and 0.4 or 0.6) end
  end
  p.maxLabel:SetText(max > 0 and ("max " .. fmtValue(max, p.metric)) or "")
  if #order == 0 then
    p.best:SetText(L.ST_EMPTY)
  else
    local t = {}
    for i = 1, math.min(3, #order) do
      local h = order[i]
      t[#t + 1] = L.ST_HOUR:format(h, (h + 1) % 24) .. " (" .. fmtValue(vals[h], p.metric) .. ")"
    end
    p.best:SetText(L.ST_BEST:format(L["ST_" .. p.metric:upper()], table.concat(t, ",  ")))
  end
  local tot = { calls = 0, waterCalls = 0, portals = 0, water = 0, copper = 0, duty = 0 }
  for h = 0, 23 do
    local x = st and st.h[h]
    if x then for k in pairs(tot) do tot[k] = tot[k] + (x[k] or 0) end end
  end
  local rate = tot.duty >= 600 and ns.Money(math.floor(tot.copper * 3600 / tot.duty / 100) * 100) or "–"
  p.total:SetText(L.ST_TOTAL:format(tot.calls, tot.waterCalls, tot.portals, tot.water, ns.Money(tot.copper),
    ns.DurText(tot.duty), rate))
end

-- ---------------------------------------------------------------- history (who paid, who did not, ban list)
-- One line per ride; filters, a search on the name, pages; on each line: warn ("did not pay") and ban.
local HROWS, HROW_H = 24, 18
local FILTERS = { "all", "clients", "paid", "unpaid", "ban" }
-- "3 TP · 240 eaux" (~ = estimated from the price for the older water sales)
local function takenText(st)
  return L.HI_TAKEN:format(st.portals, (st.waterGuess and "~" or "") .. st.water)
end
local function isPaidE(e) return (e.paid or 0) > 0 or e.ok end
local function unpaidE(e) return not isPaidE(e) and not e.water and (e.unpaid or (e.portaled and e.left)) end
local function histStatus(e)
  if (e.paid or 0) > 0 then
    return "|cff66ff66" .. L.CB_PAID:format(ns.Money(e.paid)) .. (e.via == "mail" and (" " .. L.HI_BY_MAIL) or "") .. "|r"
  end
  if e.ok then return "|cff66ff66" .. L.CB_OK .. "|r" end
  if unpaidE(e) then return "|cffff5555" .. L.HI_NOT_PAID .. "|r" end
  if e.noShow then return "|cff888888" .. L.HI_NO_SHOW .. "|r" end
  if e.left then return "|cff888888" .. L.HI_LEFT_BEFORE .. "|r" end
  return "|cffffd100" .. L.HI_PENDING .. "|r"
end
local function nameCase(k)
  return (k:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end
-- name shown, with its marks: red = banned, orange "!" = warned
local function marked(name, k)
  local banned = ns.db.blacklist[k] ~= nil
  local w = ns.WarnCount(k)
  local t = (banned and "|cffff5555" or "") .. name .. (banned and "|r" or "")
  if w > 0 then t = t .. "  |cffff8800!" .. (w > 1 and w or "") .. "|r" end
  return t
end

local function buildHistory(p)
  p.filter, p.page, p.search = "all", 1, ""
  p.fbtn = {}
  for i, f in ipairs(FILTERS) do
    local b = button(p, L["HI_" .. f:upper()], 100, 20)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 104, -6)
    b:SetScript("OnClick", function() p.filter, p.page = f, 1; ns.Refresh() end)
    p.fbtn[f] = b
  end
  local exp = button(p, L.EXPORT_BTN, 80, 20)
  exp:SetPoint("TOPRIGHT", -12, -6)
  exp:SetScript("OnClick", function() ns.ExportHistory() end)

  -- search on the name (first name and/or last name, a part is enough)
  local sl = label(p, L.HI_SEARCH, "GameFontHighlightSmall")
  sl:SetPoint("TOPLEFT", 14, -36)
  local sb = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
  sb:SetSize(200, 20)
  sb:SetPoint("LEFT", sl, "RIGHT", 10, 0)
  sb:SetAutoFocus(false)
  sb:SetMaxLetters(40)
  sb:SetScript("OnTextChanged", function(self)
    p.search = (self:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    p.page = 1
    ns.Refresh()
  end)
  sb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  p.searchBox = sb
  local clear = button(p, "x", 22, 20)
  clear:SetPoint("LEFT", sb, "RIGHT", 4, 0)
  clear:SetScript("OnClick", function() sb:SetText(""); sb:ClearFocus() end)

  -- column titles, at the same x as the row columns
  p.heads = {}
  for i, x in ipairs({ 4, 90, 266, 422 }) do
    local h = label(p, "", "GameFontDisableSmall")
    h:SetPoint("TOPLEFT", 6 + x, -62)
    p.heads[i] = h
  end
  p.rows = {}
  for i = 1, HROWS do
    local r = CreateFrame("Frame", nil, p)
    r:SetSize(W - 20, HROW_H)
    r:SetPoint("TOPLEFT", 6, -76 - (i - 1) * HROW_H)
    local bg = r:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
    local function col(x, w)
      local t = label(r, "", "GameFontHighlightSmall")
      t:SetPoint("LEFT", x, 0)
      t:SetWidth(w)
      t:SetWordWrap(false)
      return t
    end
    r.c1, r.c2, r.c3, r.c4 = col(4, 80), col(90, 170), col(266, 150), col(422, 76)
    -- hover a line: everything that player took with me
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
      if not self.key then return end
      local st = ns.PlayerStats(self.key)
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:AddLine(self.who or self.key)
      local function line(a, b) GameTooltip:AddDoubleLine(a, b, 0.8, 0.8, 0.8, 1, 1, 1) end
      local g = ns.GuildOf(self.key) or st.guild
      if g then line(L.HI_T_GUILD, ns.IsFreeGuild(g) and ("|cff66ff66" .. g .. " (" .. L.FREE_TAG .. ")|r") or g) end
      line(L.HI_T_PORTALS, st.portals)
      line(L.HI_T_WATER, (st.waterGuess and "~" or "") .. st.water)
      line(L.HI_T_PAID, ns.Money(st.paid))
      if st.unpaid > 0 then GameTooltip:AddDoubleLine(L.HI_T_UNPAID, st.unpaid, 1, 0.4, 0.4, 1, 0.4, 0.4) end
      local w = ns.WarnCount(self.key)
      if w > 0 then GameTooltip:AddLine(L.HI_STATE_WARNED:format(w), 1, 0.55, 0) end
      if st.first then line(L.HI_T_FIRST, date("%d/%m/%Y", st.first)) end
      if st.last then line(L.HI_T_LAST, date("%d/%m %H:%M", st.last)) end
      if st.waterGuess then GameTooltip:AddLine(L.HI_T_GUESS, 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- ban / unban
    r.btn = button(r, "", 62, 16)
    r.btn:SetPoint("RIGHT", -2, 0)
    r.btn:SetScript("OnClick", function(self)
      local row = self:GetParent()
      if not row.key then return end
      if ns.db.blacklist[row.key] then
        ns.db.blacklist[row.key] = nil
        ns.Print(L.HI_UNBANNED:format(row.who))
      else
        ns.Block(row.full or row.who, ns.db.shareReports ~= false)
      end
      ns.Refresh()
    end)
    -- warning "did not pay" (no ban: he is still invited, with a red mark everywhere)
    r.wbtn = button(r, "", 62, 16)
    r.wbtn:SetPoint("RIGHT", r.btn, "LEFT", -2, 0)
    r.wbtn:SetScript("OnClick", function(self)
      local row = self:GetParent()
      if not row.key then return end
      -- not warned: warn + message · warned by itself, not told yet: message · told: remove the warning
      local w = ns.db.warned and ns.db.warned[row.key]
      if not w then
        ns.Warn(row.full or row.who, true)
        if ns.SendWarnWhisper then ns.SendWarnWhisper(row.full or row.who) end
      elseif not w.told then
        if ns.SendWarnWhisper then ns.SendWarnWhisper(row.full or row.who) end
      else
        ns.Warn(row.full or row.who, false)
      end
      ns.Refresh()
    end)
    r.wbtn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(L.HI_WARN_TIP, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    r.wbtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- remove the warning at once, without sending him the message (shown while "Tell him" is waiting)
    r.xbtn = button(r, "|cffff5555x|r", 18, 16)
    r.xbtn:SetPoint("RIGHT", r.wbtn, "LEFT", -2, 0)
    r.xbtn:SetScript("OnClick", function(self)
      local row = self:GetParent()
      if not row.key then return end
      ns.Warn(row.full or row.who, false)
      ns.Refresh()
    end)
    r.xbtn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(L.HI_UNWARN_TIP, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    r.xbtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.xbtn:Hide()
    p.rows[i] = r
  end

  -- pages
  p.prev = button(p, "<", 26, 20)
  p.prev:SetPoint("BOTTOMRIGHT", -112, 8)
  p.prev:SetScript("OnClick", function() p.page = math.max(1, p.page - 1); ns.Refresh() end)
  p.pageText = label(p, "", "GameFontHighlightSmall")
  p.pageText:SetPoint("LEFT", p.prev, "RIGHT", 4, 0)
  p.pageText:SetWidth(52)
  p.pageText:SetJustifyH("CENTER")
  p.next = button(p, ">", 26, 20)
  p.next:SetPoint("LEFT", p.pageText, "RIGHT", 4, 0)
  p.next:SetScript("OnClick", function() p.page = p.page + 1; ns.Refresh() end)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(self, delta)
    self.page = math.max(1, (self.page or 1) - delta)
    ns.Refresh()
  end)
  p.total = label(p, "", "GameFontHighlightSmall")
  p.total:SetPoint("BOTTOMLEFT", 12, 12)
  p.total:SetPoint("RIGHT", p.prev, "LEFT", -8, 0)
  p.total:SetWordWrap(false)
end

local function refreshHistory(p)
  for f, b in pairs(p.fbtn) do if f == p.filter then b:LockHighlight() else b:UnlockHighlight() end end
  local q = p.search or ""
  local function match(k) return q == "" or (k or ""):find(q, 1, true) ~= nil end
  local list = {}
  if p.filter == "ban" then
    -- banned and warned players
    local seen = {}
    for k, d in pairs(ns.db.blacklist or {}) do
      if match(k) then seen[k] = true; list[#list + 1] = { k = k, d = tostring(d) } end
    end
    for k, w in pairs(ns.db.warned or {}) do
      if not seen[k] and match(k) then list[#list + 1] = { k = k, d = tostring(w.d or "") } end
    end
    table.sort(list, function(a, b) return a.d > b.d end)
    p.heads[1]:SetText(L.HI_C_SINCE); p.heads[2]:SetText(L.HI_C_NAME); p.heads[3]:SetText(L.HI_C_STATE); p.heads[4]:SetText("")
  elseif p.filter == "clients" then
    -- one line per player: what he took, what he paid (the best customers first)
    for _, k in ipairs(ns.AllPlayers()) do
      if match(k) then
        local st = ns.PlayerStats(k)
        list[#list + 1] = { k = k, st = st }
      end
    end
    table.sort(list, function(a, b)
      if a.st.paid ~= b.st.paid then return a.st.paid > b.st.paid end
      return (a.st.last or 0) > (b.st.last or 0)
    end)
    p.heads[1]:SetText(L.HI_C_LAST); p.heads[2]:SetText(L.HI_C_NAME); p.heads[3]:SetText(L.HI_C_TAKEN); p.heads[4]:SetText(L.HI_C_PAIDTOT)
  else
    for _, e in ipairs(ns.db.ledger or {}) do
      if match(e.k) and (p.filter == "all" or (p.filter == "paid" and isPaidE(e)) or (p.filter == "unpaid" and unpaidE(e))) then
        list[#list + 1] = e
      end
    end
    p.heads[1]:SetText(L.HI_C_DATE); p.heads[2]:SetText(L.HI_C_NAME); p.heads[3]:SetText(L.HI_C_DEST); p.heads[4]:SetText(L.HI_C_STATUS)
  end
  local pages = math.max(1, math.ceil(#list / HROWS))
  if p.page > pages then p.page = pages end
  local first = (p.page - 1) * HROWS
  for i, r in ipairs(p.rows) do
    local x = list[first + i]
    r.key, r.who, r.full = nil, nil, nil
    if not x then
      r:Hide()
    else
      local k, name, full
      if p.filter == "clients" then
        local st = x.st
        k, name = x.k, st.n or nameCase(x.k)
        r.c1:SetText("|cff888888" .. (st.last and date("%d/%m %H:%M", st.last) or "") .. "|r")
        r.c3:SetText("|cff9d7bff" .. takenText(st) .. "|r" .. (st.unpaid > 0 and ("  |cffff5555" .. L.HI_UNPAID_N:format(st.unpaid) .. "|r") or ""))
        r.c4:SetText("|cff66ff66" .. ns.Money(st.paid) .. "|r")
      elseif p.filter == "ban" then
        k, name = x.k, nameCase(x.k)
        r.c1:SetText("|cff888888" .. x.d .. "|r")
        local st = {}
        if ns.db.blacklist[k] then st[#st + 1] = "|cffff5555" .. L.HI_STATE_BANNED .. "|r" end
        local w = ns.WarnCount(k)
        if w > 0 then st[#st + 1] = "|cffff8800" .. L.HI_STATE_WARNED:format(w) .. "|r" end
        local n = ns.ReportCount(k)
        if n > 0 then st[#st + 1] = "|cff888888" .. L.HI_REPORTS:format(n) .. "|r" end
        r.c3:SetText(table.concat(st, "  "))
        r.c4:SetText("")
      else
        local e = x
        k, name, full = e.k, e.n, e.full
        r.c1:SetText("|cff888888" .. date("%d/%m %H:%M", e.t) .. "|r")
        if e.water and e.dest then r.c3:SetText("|cff9d7bff" .. ns.DestName(e.dest) .. "|r + |cff66ccff" .. L.CB_WATER .. "|r")
        elseif e.water then r.c3:SetText("|cff66ccff" .. L.CB_WATER .. "|r")
        elseif e.dest then r.c3:SetText("|cff9d7bff" .. ns.DestName(e.dest) .. "|r")
        else r.c3:SetText("|cff888888?|r") end
        r.c4:SetText(histStatus(e))
      end
      r.key, r.who, r.full = k, name, full
      r.c2:SetText(marked(name, k))
      setText(r.btn, ns.db.blacklist[k] and L.HI_UNBAN or L.HI_BAN_BTN)
      local wk = ns.db.warned and ns.db.warned[k]
      setText(r.wbtn, (not wk and L.HI_WARN) or (not wk.told and ("|cffff8800" .. L.HI_WARN_SEND .. "|r")) or L.HI_UNWARN)
      local showX = wk and not wk.told
      r.xbtn:SetShown(showX and true or false)
      r.c4:SetWidth(showX and 50 or 76)
      r:Show()
    end
  end
  p.pageText:SetText(p.page .. " / " .. pages)
  p.prev:SetEnabled(p.page > 1)
  p.next:SetEnabled(p.page < pages)
  -- totals over the whole history
  local nPaid, cash, nUnpaid, nBan = 0, 0, 0, 0
  for _, e in ipairs(ns.db.ledger or {}) do
    if isPaidE(e) then nPaid = nPaid + 1; cash = cash + (e.paid or 0) elseif unpaidE(e) then nUnpaid = nUnpaid + 1 end
  end
  for _ in pairs(ns.db.blacklist or {}) do nBan = nBan + 1 end
  local t = L.HI_TOTAL:format(nPaid, ns.Money(cash), nUnpaid, nBan)
  if #list == 0 then t = (q ~= "" and L.HI_NO_MATCH or L.HI_EMPTY) .. "   " .. t end
  p.total:SetText(t)
end

-- ---------------------------------------------------------------- window
local pricesPanel, statsPanel, histPanel
local function showTab(which)
  ns.db.tab = which
  riderPanel:SetShown(which == "rider")
  magePanel:SetShown(which == "mage")
  mapPanel:SetShown(which == "map")
  pricesPanel:SetShown(which == "prices")
  statsPanel:SetShown(which == "stats")
  histPanel:SetShown(which == "hist")
  for k, t in pairs(tabs) do
    if k == which then t:LockHighlight() else t:UnlockHighlight() end
  end
  ns.Refresh()
end

function ns.BuildUI()
  if frame then return end
  frame = CreateFrame("Frame", "TaxiServiceLLFrame", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(W, H)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local a, _, b, x, y = self:GetPoint()
    ns.db.pos = { a, b, x, y }
  end)
  frame:SetClampedToScreen(true)
  frame:Hide()
  tinsert(UISpecialFrames, "TaxiServiceLLFrame")
  if ns.db.pos then
    frame:ClearAllPoints()
    frame:SetPoint(ns.db.pos[1], UIParent, ns.db.pos[2], ns.db.pos[3], ns.db.pos[4])
  end

  local horde = ns.faction == "Horde"
  local fname = horde and (FACTION_HORDE or "Horde") or (FACTION_ALLIANCE or "Alliance")
  local title = label(frame, L.TITLE .. "  " .. (horde and "|cffff4040" or "|cff3fa9f5") .. "(" .. fname .. ")|r", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)

  local sign = label(frame, "|cff9d7bff" .. ns.SIGN .. "|r", "GameFontDisableSmall")
  sign:SetPoint("BOTTOM", 0, 8)

  tabs.mage = button(frame, L.TAB_MAGE, 98, 24)
  tabs.mage:SetPoint("TOPLEFT", 12, -30)
  tabs.mage:SetScript("OnClick", function() showTab("mage") end)
  tabs.rider = button(frame, L.TAB_RIDER, 98, 24)
  tabs.rider:SetPoint("LEFT", tabs.mage, "RIGHT", 2, 0)
  tabs.rider:SetScript("OnClick", function() showTab("rider") end)
  tabs.map = button(frame, L.TAB_MAP, 98, 24)
  tabs.map:SetPoint("LEFT", tabs.rider, "RIGHT", 2, 0)
  tabs.map:SetScript("OnClick", function() showTab("map") end)
  tabs.prices = button(frame, L.TAB_PRICES, 98, 24)
  tabs.prices:SetPoint("LEFT", tabs.map, "RIGHT", 2, 0)
  tabs.prices:SetScript("OnClick", function() showTab("prices") end)
  tabs.stats = button(frame, L.TAB_STATS, 98, 24)
  tabs.stats:SetPoint("LEFT", tabs.prices, "RIGHT", 2, 0)
  tabs.stats:SetScript("OnClick", function() showTab("stats") end)
  tabs.hist = button(frame, L.TAB_HIST, 98, 24)
  tabs.hist:SetPoint("LEFT", tabs.stats, "RIGHT", 2, 0)
  tabs.hist:SetScript("OnClick", function() showTab("hist") end)

  riderPanel = CreateFrame("Frame", nil, frame)
  riderPanel:SetPoint("TOPLEFT", 4, -58)
  riderPanel:SetPoint("BOTTOMRIGHT", -4, 24)
  buildRider(riderPanel)

  magePanel = CreateFrame("Frame", nil, frame)
  magePanel:SetPoint("TOPLEFT", 4, -58)
  magePanel:SetPoint("BOTTOMRIGHT", -4, 24)
  buildMage(magePanel)

  mapPanel = CreateFrame("Frame", nil, frame)
  mapPanel:SetPoint("TOPLEFT", 4, -58)
  mapPanel:SetPoint("BOTTOMRIGHT", -4, 24)
  buildMap(mapPanel)

  pricesPanel = CreateFrame("Frame", nil, frame)
  pricesPanel:SetPoint("TOPLEFT", 4, -58)
  pricesPanel:SetPoint("BOTTOMRIGHT", -4, 24)
  pricesPanel:Hide()
  buildPrices(pricesPanel)

  statsPanel = CreateFrame("Frame", nil, frame)
  statsPanel:SetPoint("TOPLEFT", 4, -58)
  statsPanel:SetPoint("BOTTOMRIGHT", -4, 24)
  statsPanel:Hide()
  buildStats(statsPanel)

  histPanel = CreateFrame("Frame", nil, frame)
  histPanel:SetPoint("TOPLEFT", 4, -58)
  histPanel:SetPoint("BOTTOMRIGHT", -4, 24)
  histPanel:Hide()
  buildHistory(histPanel)

  -- settings: size and transparency of the window (gear at the top left)
  local gear = CreateFrame("Button", nil, frame)
  gear:SetSize(16, 16)
  gear:SetPoint("TOPLEFT", 7, -4)
  local gi = gear:CreateTexture(nil, "ARTWORK")
  gi:SetAllPoints()
  gi:SetTexture("Interface\\Icons\\Trade_Engineering")
  gi:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  gear:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  gear:SetScript("OnClick", function(self) ns.ToggleSettings(self) end)
  gear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(L.SETTINGS); GameTooltip:Show()
  end)
  gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- the background textures of the template, made transparent (the texts and buttons stay as they are)
  frame.bgs = {}
  local function collect(f)
    if type(f) ~= "table" or not f.GetRegions then return end
    for _, r in ipairs({ f:GetRegions() }) do
      if r.GetObjectType and r:GetObjectType() == "Texture" and r.GetDrawLayer and r:GetDrawLayer() == "BACKGROUND" then
        frame.bgs[#frame.bgs + 1] = r
      end
    end
  end
  collect(frame)
  collect(frame.Inset)
  for _, k in ipairs({ "Bg", "InsetBg", "TitleBg" }) do
    if type(frame[k]) == "table" then frame.bgs[#frame.bgs + 1] = frame[k] end
  end
  -- a plain black background under everything (the template's grey ones are hidden)
  frame.black = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
  frame.black:SetPoint("TOPLEFT", 2, -2)
  frame.black:SetPoint("BOTTOMRIGHT", -2, 2)
  frame.black:SetColorTexture(0, 0, 0, 1)

  frame:SetScript("OnShow", function() ns.ApplyWindow(); ns.Refresh() end)
  frame:HookScript("OnHide", function() if ns.RefreshMini then ns.RefreshMini() end end)
  ns.MainFrame = frame
  -- compact mode: the window becomes a small bar
  local mini = button(frame, "_", 22, 18)
  mini:SetPoint("TOPRIGHT", -26, -2)
  mini:SetScript("OnClick", function() ns.SetCompact(true) end)
  mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(L.MINI_BTN_TIP, 1, 1, 1, true); GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame:SetScript("OnUpdate", function(self, el)
    -- full background under the mouse, transparent otherwise
    local over = self:IsMouseOver() or (ns.settings and ns.settings:IsShown() and ns.settings:IsMouseOver())
    if over ~= self.over then self.over = over; ns.ApplyWindow() end
    self.acc = (self.acc or 0) + el
    if self.acc > 1 then self.acc = 0; ns.RefreshUI() end
  end)

  ns.ApplyPortalButton()
  ns.ApplyWindow()
  showTab(ns.db.tab or (ns.IsMage() and "mage" or "rider"))
  ns.BuildMinimap()
  ns.BuildLuna()
end

function ns.RefreshUI()
  if not frame or not frame:IsShown() then return end
  if riderPanel:IsShown() then refreshRider(riderPanel) end
  if magePanel:IsShown() then refreshMage(magePanel) end
  if mapPanel:IsShown() then refreshMap(mapPanel) end
  if pricesPanel:IsShown() then refreshPrices(pricesPanel) end
  if statsPanel:IsShown() then refreshStats(statsPanel) end
  if histPanel:IsShown() then refreshHistory(histPanel) end
end

function ns.ToggleUI()
  if not frame then return end
  frame:SetShown(not frame:IsShown())
end

function ns.OpenTab(which)
  if not frame then return end
  -- opened from the world map (a dot, the city menu): come in front of the map
  local overMap = WorldMapFrame and WorldMapFrame:IsShown()
  frame:SetFrameStrata(overMap and "FULLSCREEN_DIALOG" or "DIALOG")
  frame:Show()
  showTab(which)
end

-- secure attributes cannot change in combat: apply once combat ends
local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_ENABLED")
combat:SetScript("OnEvent", function()
  if ns.portalPending then ns.portalPending = nil; ns.ApplyPortalButton() end
end)

-- ---------------------------------------------------------------- minimap button
function ns.BuildMinimap()
  if ns.minimapButton or not Minimap then return end
  local b = CreateFrame("Button", "TaxiServiceLLMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b.glow = b:CreateTexture(nil, "BACKGROUND")
  b.glow:SetPoint("CENTER", 0, 1)
  b.glow:SetSize(46, 46)
  b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  b.glow:SetBlendMode("ADD")
  b.glow:SetVertexColor(1, 0.85, 0.2)
  b.glow:Hide()
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(22, 22)
  icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\LunaTaxi")
  b.icon = icon
  b.badge = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  b.badge:SetPoint("BOTTOMRIGHT", -2, 2)
  b.anim = b.glow:CreateAnimationGroup()
  b.anim:SetLooping("BOUNCE")
  local ga = b.anim:CreateAnimation("Alpha")
  ga:SetFromAlpha(1)
  ga:SetToAlpha(0.1)
  ga:SetDuration(0.5)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local function place()
    local a = math.rad(ns.db.minimap.angle or 210)
    b:ClearAllPoints()
    local radius = ((Minimap:GetWidth() or 140) / 2) + 10
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * radius, math.sin(a) * radius)
  end
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local s = Minimap:GetEffectiveScale()
      local cx, cy = GetCursorPosition()
      ns.db.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      place()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", function(_, btn)
    if btn == "RightButton" then
      if ns.AnyPortal() then ns.SetDuty(not ns.db.onDuty) else ns.ShowOnMap(ns.current) end
    elseif ns.PendingCount() > 0 then
      ns.OpenTab("mage")
    else
      ns.ToggleUI()
    end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(L.TITLE)
    if ns.AnyPortal() then
      if ns.InPausedInstance() then GameTooltip:AddLine(L.PAUSED_INSTANCE, 1, 0.6, 0.2, true)
      elseif ns.db.onDuty then GameTooltip:AddLine(L.LUNA_TIP_ON, 0.4, 1, 0.4)
      else GameTooltip:AddLine(L.LUNA_TIP_OFF, 1, 0.4, 0.4) end
      local n = ns.PendingCount()
      if n > 0 then GameTooltip:AddLine(L.LUNA_TIP_CALLS:format(n), 1, 0.82, 0) end
    end
    GameTooltip:AddLine(L.MINIMAP_HINT, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place()
  b:SetShown(not ns.db.minimap.hide)
  ns.minimapButton = b
end

-- ---------------------------------------------------------------- Luna's button (mage client)
-- A small Luna asking for a ride. It blinks when someone calls. Right click: on/off duty.
local LUNA_ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\LunaTaxi"

function ns.BuildLuna()
  if ns.luna then return end
  local b = CreateFrame("Button", "TaxiRideLunaButton", UIParent)
  b:SetSize(ns.db.lunaSize or 32, ns.db.lunaSize or 32)
  b:SetFrameStrata("MEDIUM")
  b:SetMovable(true)
  b:SetClampedToScreen(true)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  if ns.db.lunaPos then
    b:SetPoint(ns.db.lunaPos[1], UIParent, ns.db.lunaPos[2], ns.db.lunaPos[3], ns.db.lunaPos[4])
  else
    b:SetPoint("CENTER", UIParent, "CENTER", 260, 120)
  end

  b.glow = b:CreateTexture(nil, "BACKGROUND")
  b.glow:SetPoint("CENTER")
  b.glow:SetSize((ns.db.lunaSize or 32) * 1.8, (ns.db.lunaSize or 32) * 1.8)
  b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  b.glow:SetBlendMode("ADD")
  b.glow:SetVertexColor(1, 0.85, 0.2)
  b.glow:Hide()

  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexture(LUNA_ICON)

  b.badge = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
  b.badge:SetPoint("BOTTOMRIGHT", 2, -2)

  -- blink
  b.anim = b:CreateAnimationGroup()
  b.anim:SetLooping("BOUNCE")
  local a = b.anim:CreateAnimation("Alpha")
  a:SetFromAlpha(1)
  a:SetToAlpha(0.25)
  a:SetDuration(0.5)
  b.glowAnim = b.glow:CreateAnimationGroup()
  b.glowAnim:SetLooping("BOUNCE")
  local g = b.glowAnim:CreateAnimation("Alpha")
  g:SetFromAlpha(1)
  g:SetToAlpha(0.1)
  g:SetDuration(0.5)

  b:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p1, _, p2, x, y = self:GetPoint()
    ns.db.lunaPos = { p1, p2, x, y }
  end)
  b:SetScript("OnClick", function(_, btn)
    if btn == "RightButton" then ns.SetDuty(not ns.db.onDuty) else ns.OpenTab("mage") end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(L.TITLE)
    if ns.InPausedInstance() then GameTooltip:AddLine(L.PAUSED_INSTANCE, 1, 0.6, 0.2, true)
    elseif ns.db.onDuty then GameTooltip:AddLine(L.LUNA_TIP_ON, 0.4, 1, 0.4)
    else GameTooltip:AddLine(L.LUNA_TIP_OFF, 1, 0.4, 0.4) end
    local n = ns.PendingCount()
    if n > 0 then GameTooltip:AddLine(L.LUNA_TIP_CALLS:format(n), 1, 0.82, 0) end
    GameTooltip:AddLine(L.LUNA_TIP_HINT, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ns.luna = b
  ns.RefreshLuna()
end

function ns.ApplyLunaSize()
  local b = ns.luna
  if not b then return end
  local size = ns.db.lunaSize or 32
  b:SetSize(size, size)
  b.glow:SetSize(size * 1.8, size * 1.8)
end

-- The minimap button is the main signal: it blinks with the number of riders waiting.
function ns.RefreshMinimap()
  local m = ns.minimapButton
  if not m then return end
  local active = ns.DriverActive()
  local n = active and ns.PendingCount() or 0
  m.icon:SetDesaturated(ns.AnyPortal() and not active)
  m.badge:SetText(n > 0 and tostring(n) or "")
  if n > 0 then
    m.glow:Show()
    if not m.anim:IsPlaying() then m.anim:Play() end
  else
    m.glow:Hide()
    m.anim:Stop()
  end
end

function ns.RefreshLuna()
  ns.RefreshMinimap()
  local b = ns.luna
  if not b then return end
  if not (ns.db.lunaButton and ns.AnyPortal()) then
    b:Hide()
    return
  end
  b:Show()
  local active = ns.DriverActive()
  local n = active and ns.PendingCount() or 0
  b.icon:SetDesaturated(not active)
  b.icon:SetAlpha(active and 1 or 0.5)
  b.badge:SetText(n > 0 and tostring(n) or "")
  if n > 0 then
    b.glow:Show()
    if not b.anim:IsPlaying() then b.anim:Play() end
    if not b.glowAnim:IsPlaying() then b.glowAnim:Play() end
  else
    b.glow:Hide()
    b.anim:Stop()
    b.glowAnim:Stop()
    b:SetAlpha(1)
  end
end

-- ---------------------------------------------------------------- "taxi nearby" toast (rider side)
-- A small note when a mage on duty is about one minute away on foot. Off in the Rider client.
function ns.ShowNearby(mage, seconds)
  local t = ns.toast
  if not t then
    t = CreateFrame("Frame", "TaxiRideNearbyToast", UIParent, "BackdropTemplate")
    t:SetSize(330, 62)
    t:SetPoint("TOP", UIParent, "TOP", 0, -150)
    t:SetFrameStrata("DIALOG")
    t:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    t:SetBackdropColor(0.06, 0.05, 0.1, 0.92)
    t:SetBackdropBorderColor(0.62, 0.48, 1)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(40, 40)
    t.icon:SetPoint("LEFT", 10, 0)
    t.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\LunaTaxi")
    t.title = label(t, L.NEARBY_TITLE, "GameFontNormal")
    t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 10, -2)
    t.text = label(t, "", "GameFontHighlightSmall")
    t.text:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -4)
    t.text:SetWidth(166)
    t.call = button(t, L.NEARBY_CALL, 64, 22)
    t.call:SetPoint("RIGHT", -28, 0)
    t.call:SetScript("OnClick", function() t:Hide(); ns.OpenTab("rider") end)
    t.close = CreateFrame("Button", nil, t, "UIPanelCloseButton")
    t.close:SetPoint("TOPRIGHT", 2, 2)
    t.close:SetScript("OnClick", function() t:Hide() end)
    ns.toast = t
  end
  -- discreet: same size and transparency as the window, gone after 3 seconds
  t:SetScale(ns.db.winScale or 1)
  t:SetBackdropColor(0, 0, 0, math.max(0.3, ns.db.winAlpha or 1))
  t.text:SetText(L.NEARBY_TEXT:format(mage, seconds))
  t:Show()
  t.shownAt = GetTime()
  C_Timer.After(3, function() if ns.toast and GetTime() - (ns.toast.shownAt or 0) >= 2.9 then ns.toast:Hide() end end)
end

-- ---------------------------------------------------------------- window settings: size and transparency
function ns.ApplyWindow()
  if not frame then return end
  frame:SetScale(ns.db.winScale or 1)
  -- black, opaque by default; the transparency setting (gear) still applies when the mouse is away
  local a = frame.over and 1 or (ns.db.winAlpha or 1)
  for _, t in ipairs(frame.bgs or {}) do t:SetAlpha(0) end
  if frame.black then frame.black:SetAlpha(a) end
end

local function popup(name, w)
  local m = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  m:SetFrameStrata("FULLSCREEN_DIALOG")
  m:SetClampedToScreen(true)
  m:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  m:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
  m:SetWidth(w)
  m.close = CreateFrame("Button", nil, m, "UIPanelCloseButton")
  m.close:SetPoint("TOPRIGHT", 2, 2)
  m.close:SetScript("OnClick", function() m:Hide() end)
  tinsert(UISpecialFrames, name)
  m:Hide()
  return m
end

-- a line "Label  [-] value [+]"
local function stepper(parent, y, text)
  local row = {}
  row.label = label(parent, text, "GameFontHighlightSmall")
  row.label:SetPoint("TOPLEFT", 12, y)
  row.minus = button(parent, "-", 22, 20)
  row.minus:SetPoint("TOPLEFT", 110, y + 4)
  row.value = label(parent, "", "GameFontHighlight")
  row.value:SetPoint("LEFT", row.minus, "RIGHT", 4, 0)
  row.value:SetWidth(52)
  row.value:SetJustifyH("CENTER")
  row.plus = button(parent, "+", 22, 20)
  row.plus:SetPoint("LEFT", row.value, "RIGHT", 4, 0)
  return row
end

function ns.ToggleSettings(anchor)
  local m = ns.settings
  if not m then
    m = popup("TaxiRideSettings", 230)
    m:SetHeight(92)
    m.title = label(m, L.SETTINGS, "GameFontNormal")
    m.title:SetPoint("TOPLEFT", 12, -10)
    m.size = stepper(m, -36, L.WIN_SIZE)
    m.alpha = stepper(m, -62, L.WIN_ALPHA)
    local function upd()
      m.size.value:SetText(math.floor((ns.db.winScale or 1) * 100 + 0.5) .. "%")
      m.alpha.value:SetText(math.floor((1 - (ns.db.winAlpha or 1)) * 100 + 0.5) .. "%")
      ns.ApplyWindow()
    end
    m.size.minus:SetScript("OnClick", function() ns.db.winScale = math.max(0.7, (ns.db.winScale or 1) - 0.05); upd() end)
    m.size.plus:SetScript("OnClick", function() ns.db.winScale = math.min(1.3, (ns.db.winScale or 1) + 0.05); upd() end)
    m.alpha.minus:SetScript("OnClick", function() ns.db.winAlpha = math.min(1, (ns.db.winAlpha or 1) + 0.1); upd() end)
    m.alpha.plus:SetScript("OnClick", function() ns.db.winAlpha = math.max(0, (ns.db.winAlpha or 1) - 0.1); upd() end)
    m.upd = upd
    ns.settings = m
  end
  if m:IsShown() then m:Hide() return end
  m:ClearAllPoints()
  m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -4)
  m.upd()
  m:Show()
end

-- ---------------------------------------------------------------- "No" with a reason (mage client)
-- Busy / AFK: off duty 10 min. Tip too low: propose a price. No: that rider is muted 10 min.
function ns.ShowNoMenu(id, anchor)
  local q = ns.req[id]
  if not q then return end
  local m = ns.noMenu
  if not m then
    m = popup("TaxiRideNoMenu", 206)
    m.reasons = {}
    for i, k in ipairs({ "NO_BUSY", "NO_LOWTIP", "NO_PLAIN" }) do
      local b = button(m, L[k], 180, 22)
      b:SetPoint("TOPLEFT", 12, -10 - (i - 1) * 25)
      b.reason = k
      m.reasons[i] = b
    end
    m.price = stepper(m, -14, L.OFFER_PRICE)
    m.send = button(m, L.OFFER_SEND, 180, 22)
    m.send:SetPoint("TOPLEFT", 12, -40)
    local function upd() m.price.value:SetText(ns.Money((m.offer or 0) * 100)) end
    m.price.minus:SetScript("OnClick", function() m.offer = math.max(1, (m.offer or 1) - (IsShiftKeyDown() and 10 or 1)); upd() end)
    m.price.plus:SetScript("OnClick", function() m.offer = math.min(9999, (m.offer or 0) + (IsShiftKeyDown() and 10 or 1)); upd() end)
    m.send:SetScript("OnClick", function() m:Hide(); ns.Offer(m.id, m.offer) end)
    m.upd = upd
    m.setMode = function(priceMode)
      for _, b in ipairs(m.reasons) do b:SetShown(not priceMode) end
      for _, w in pairs({ m.price.label, m.price.minus, m.price.value, m.price.plus, m.send }) do w:SetShown(priceMode) end
      m:SetHeight(priceMode and 72 or 92)
    end
    for _, b in ipairs(m.reasons) do
      b:SetScript("OnClick", function(self)
        if self.reason == "NO_BUSY" then m:Hide(); ns.DeclineBusy(m.id)
        elseif self.reason == "NO_PLAIN" then m:Hide(); ns.Decline(m.id)
        else m.setMode(true); m.upd() end
      end)
    end
    ns.noMenu = m
  end
  m.id = id
  -- first price proposed: the double of the tip offered, at least 5 silver more (10 if nothing was offered)
  local tip = q.tip or 0
  m.offer = (tip > 0) and math.max(tip * 2, tip + 5) or 10
  m.setMode(false)
  m:SetScale(ns.db.winScale or 1)
  m:ClearAllPoints()
  m:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
  m:Show()
end

-- ---------------------------------------------------------------- prices proposed by mages (rider client)
function ns.ShowOffers()
  local m = ns.offerBox
  local list = {}
  for _, o in pairs(ns.offers or {}) do list[#list + 1] = o end
  table.sort(list, function(a, b) return a.price < b.price end)
  if #list == 0 or not ns.my then if m then m:Hide() end return end
  if not m then
    m = popup("TaxiRideOffers", 340)
    m:SetPoint("TOP", UIParent, "TOP", 0, -110)
    m.rows = {}
    for i = 1, 3 do
      local r = {}
      r.text = label(m, "", "GameFontHighlightSmall")
      r.text:SetPoint("TOPLEFT", 12, -12 - (i - 1) * 30)
      r.text:SetWidth(170)
      r.yes = button(m, L.OFFER_YES, 64, 22)
      r.yes:SetPoint("TOPRIGHT", -84, -8 - (i - 1) * 30)
      r.no = button(m, L.OFFER_NO, 64, 22)
      r.no:SetPoint("TOPRIGHT", -16, -8 - (i - 1) * 30)
      r.yes:SetScript("OnClick", function() if r.mage then ns.AcceptOffer(r.mage) end end)
      r.no:SetScript("OnClick", function() if r.mage then ns.RefuseOffer(r.mage) end end)
      m.rows[i] = r
    end
    m.close:Hide()     -- answer with Accept or Refuse; the offer expires by itself after a minute
    ns.offerBox = m
  end
  for i, r in ipairs(m.rows) do
    local o = list[i]
    r.mage = o and ns.Short(o.mage) or nil
    for _, w in pairs({ r.text, r.yes, r.no }) do w:SetShown(o ~= nil) end
    if o then r.text:SetText(L.OFFER_ASK:format(ns.Short(o.mage), ns.Money(o.price * 100), ns.DestName(ns.my.dest))) end
  end
  m:SetScale(ns.db.winScale or 1)
  m:SetHeight(16 + math.min(3, #list) * 30)
  m:Show()
end
