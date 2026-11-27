-- Taxi Ride - LindaLuna : the world map
--  * riders see every mage on duty of their faction as a small purple dot
--  * mages on duty see the riders who call, with the icon of the portal they want
-- Pins live on the map canvas and keep the same size on screen when you zoom.
local ADDON, ns = ...
local L = ns.L

local DOT = "Interface\\AddOns\\" .. ADDON .. "\\Media\\TaxiDot"
local DOT_SIZE, DOT_HOVER = 12, 17      -- on screen, like the game's party dots
local CALL_SIZE = 22                    -- caller icons (mage client)
local pins, driverPins = {}, {}

local function canvas()
  return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
end

-- The canvas is scaled when the map zooms: divide by its scale so a pin stays the same size on screen.
-- The map's own pin scale (small or maximized map) is applied too, like Blizzard's pins.
local function canvasScale(c)
  local s
  if WorldMapFrame and WorldMapFrame.GetCanvasScale then
    local ok, v = pcall(WorldMapFrame.GetCanvasScale, WorldMapFrame); if ok then s = v end
  end
  if type(s) ~= "number" or s <= 0 then s = c and c.GetScale and c:GetScale() end
  if type(s) ~= "number" or s <= 0 then s = 1 end
  if WorldMapFrame and WorldMapFrame.GetGlobalPinScale then
    local ok, g = pcall(WorldMapFrame.GetGlobalPinScale, WorldMapFrame)
    if ok and type(g) == "number" and g > 0 then s = s / g end
  end
  return s
end

-- Position of a call or a mage on the map being shown (zone or continent), or nil.
local function project(r, shownMap)
  if not (r.mapID and r.x and r.y and shownMap) then return end
  if r.mapID == shownMap then return r.x, r.y end
  if not (C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
  local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, r.mapID, CreateVector2D(r.x, r.y))
  if not ok or not cont or not world then return end
  local ok2, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, world, shownMap)
  if not ok2 or not pos then return end
  local x, y = pos:GetXY()
  if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

-- Icon of a destination's portal, from the game itself (falls back to a question mark).
function ns.PortalIcon(key)
  local d = key and ns.DEST[key]
  local tex
  if d then
    local id = (ns.PortalID and ns.PortalID(key)) or d.portal
    if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(id)
    elseif GetSpellTexture then tex = GetSpellTexture(id) end
  end
  return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function place(p, c, x, y, w, h, size)
  p:SetSize(size, size)
  p:ClearAllPoints()
  p:SetPoint("CENTER", c, "TOPLEFT", x * w, -y * h)
  p:SetFrameLevel((c:GetFrameLevel() or 0) + 100)
  p:Show()
end

-- ---------------------------------------------------------------- callers (mage client)
local function newPin(parent)
  local p = CreateFrame("Button", nil, parent)
  -- a gold frame around the portal icon, so callers stand out from the map
  p.frame = p:CreateTexture(nil, "BACKGROUND")
  p.frame:SetAllPoints()
  p.frame:SetColorTexture(1, 0.82, 0, 0.9)
  p.back = p:CreateTexture(nil, "BORDER")
  p.back:SetPoint("TOPLEFT", 1, -1)
  p.back:SetPoint("BOTTOMRIGHT", -1, 1)
  p.back:SetColorTexture(0, 0, 0, 1)
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetPoint("TOPLEFT", 2, -2)
  p.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p:SetScript("OnEnter", function(self)
    local r = self.r
    if not r then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("|cff9d7bffTaxi Ride|r  " .. ns.Short(r.name))
    GameTooltip:AddLine("» " .. ns.DestName(r.dest), 1, 1, 1)
    if r.sub and r.sub ~= "" then GameTooltip:AddLine(r.sub, 0.8, 0.8, 0.8) end
    if (r.tip or 0) > 0 then GameTooltip:AddLine(ns.Money(r.tip * 100), 1, 0.82, 0) end
    local n = ns.ReportCount(r.name)
    if n >= 3 then GameTooltip:AddLine(L.WARN_REPORTS:format(n), 1, 0.3, 0.3) end
    GameTooltip:AddLine(r.taken and L.TAKEN_BY_YOU or ("<" .. L.ACCEPT .. ">"), 0.5, 1, 0.5)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p:SetScript("OnClick", function(self)
    local r = self.r
    if not r then return end
    if r.taken then ns.Waypoint(r) else ns.Accept(r.id) end
  end)
  return p
end

-- ---------------------------------------------------------------- mages on duty (rider client)
local function newDriverPin(parent)
  local p = CreateFrame("Button", nil, parent)
  p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetAllPoints()
  p.icon:SetTexture(DOT)
  p:SetScript("OnEnter", function(self)
    local mg = self.mg
    if not mg then return end
    self:SetSize(self.big, self.big)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("|cff9d7bffTaxi Ride|r  " .. (mg.name or "?"))
    GameTooltip:AddLine(L.LUNA_TIP_ON, 0.4, 1, 0.4)
    if mg.dist then GameTooltip:AddLine(L.ON_FOOT:format(math.max(1, math.floor(mg.dist / 7 + 0.5))), 1, 1, 1) end
    local cities = {}
    for _, k in ipairs(mg.portals or {}) do cities[#cities + 1] = ns.DestName(k) end
    GameTooltip:AddLine(L.PORTALS_OF:format(table.concat(cities, ", ")), 1, 0.82, 0, true)
    GameTooltip:AddLine(L.PIN_HINT, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function(self)
    if self.small then self:SetSize(self.small, self.small) end
    GameTooltip:Hide()
  end)
  p:SetScript("OnClick", function(self, btn)
    if not self.mg then return end
    if btn == "RightButton" then ns.ShowAskMenu(self.mg.full) else ns.OpenTab("map") end
  end)
  return p
end

local function refreshDrivers(c, shown, w, h, scale)
  if ns.DriverActive() or not (ns.db and ns.db.showDrivers) then return end
  local i = 0
  for _, mg in pairs(ns.mages) do
    local x, y = project(mg, shown)
    if x then
      i = i + 1
      local p = driverPins[i] or newDriverPin(c)
      driverPins[i] = p
      p.mg = mg
      p.small, p.big = DOT_SIZE / scale, DOT_HOVER / scale
      place(p, c, x, y, w, h, p.small)
    end
  end
end

function ns.RefreshPins()
  for _, p in ipairs(pins) do p:Hide() end
  for _, p in ipairs(driverPins) do p:Hide() end
  local c = canvas()
  if not c or not WorldMapFrame:IsShown() then return end
  local shown = WorldMapFrame:GetMapID()
  local w, h = c:GetSize()
  if not w or w == 0 then return end
  local scale = canvasScale(c)
  ns.pinState = { map = shown, scale = scale }
  refreshDrivers(c, shown, w, h, scale)
  if not ns.DriverActive() then return end
  local i = 0
  for _, r in pairs(ns.req) do
    local x, y
    if ns.Shown(r) then x, y = project(r, shown) end
    if x then
      i = i + 1
      local p = pins[i] or newPin(c)
      pins[i] = p
      p.r = r
      p.icon:SetTexture(ns.PortalIcon(r.dest))
      p.icon:SetDesaturated(r.taken and true or false)
      place(p, c, x, y, w, h, CALL_SIZE / scale)
      -- 1 px gold frame and 1 px black line on screen, whatever the zoom
      local one = 1 / scale
      p.back:ClearAllPoints()
      p.back:SetPoint("TOPLEFT", one, -one)
      p.back:SetPoint("BOTTOMRIGHT", -one, one)
      p.icon:ClearAllPoints()
      p.icon:SetPoint("TOPLEFT", 2 * one, -2 * one)
      p.icon:SetPoint("BOTTOMRIGHT", -2 * one, 2 * one)
    end
  end
end

-- Keep the pins right when the map opens, changes zone or zooms.
local function hook()
  if not WorldMapFrame or ns.mapHooked then return end
  ns.mapHooked = true
  WorldMapFrame:HookScript("OnShow", function() C_Timer.After(0, ns.RefreshPins) end)
  local watch = CreateFrame("Frame", nil, WorldMapFrame)
  watch:SetScript("OnUpdate", function(self, el)
    self.t = (self.t or 0) + el
    if self.t < 0.15 then return end
    self.t = 0
    local c, st = canvas(), ns.pinState
    if not c then return end
    if not st or st.map ~= WorldMapFrame:GetMapID() or math.abs(st.scale - canvasScale(c)) > 0.001 then
      ns.RefreshPins()
    end
  end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function() hook() end)
