-- Pet Advisor: which hunter pet to use, where to tame one, and what your pet can learn.
--   /pets            open / close the window   (also /petadvisor)
--   /pets minimap    show / hide the minimap button
-- When your pet levels up it prints any ability ranks it can now learn.
local ADDON, ns = ...

local WIDTH, HEIGHT = 560, 580
local ROW_H = 20
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "
local GREY, GREEN, GOLD, WHITE = { 0.55, 0.55, 0.55 }, { 0.4, 1, 0.4 }, { 1, 0.82, 0 }, { 1, 1, 1 }
local PREFIX = "|cffffd200Pet Advisor:|r "
local HAPPY = { "|cffff4040Unhappy (75% damage)|r", "|cffffff00Content (100% damage)|r", "|cff40ff40Happy (125% damage)|r" }

local frame, scrollChild, summary
local tabs = {}
local rows, usedRows = {}, 0
local mbtn

---------------------------------------------------------------------------
-- Reading the game (every call guarded: Forever's API differs from other clients)
---------------------------------------------------------------------------
local function Pass(ok, ...)
  if ok then return ... end
end

local function Call(fn, ...)
  if type(fn) ~= "function" then return end
  return Pass(pcall(fn, ...))
end

local function IsHunter()
  local _, class = UnitClass("player")
  return class == "HUNTER"
end

local function PetFamily()
  if not UnitExists("pet") then return end
  local fam = Call(UnitCreatureFamily, "pet")
  if not fam then return end
  fam = ns.familyAlias[fam] or fam
  return fam, ns.families[fam]
end

-- highest rank of each ability in the pet's spellbook: known["Bite"] = 3
-- second result is false if the spellbook could not be read at all
-- one pet spellbook slot: name, rank text ("Rank 3"), and how it was read
local function PetBookSlot(i)
  local book = BOOKTYPE_PET or "pet"
  local name, sub = Call(GetSpellBookItemName, i, book)
  if name then return name, sub, "GetSpellBookItemName" end
  name, sub = Call(GetSpellName, i, book)
  if name then return name, sub, "GetSpellName" end
  local C = C_SpellBook
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
  if C and bank then
    local info = Call(C.GetSpellBookItemInfo, i, bank)
    if type(info) == "table" and info.name then return info.name, info.subName, "C_SpellBook.GetSpellBookItemInfo" end
    name, sub = Call(C.GetSpellBookItemName, i, bank)
    if name then return name, sub, "C_SpellBook.GetSpellBookItemName" end
  end
end

local function AddKnown(known, name, sub)
  name = ns.abilityAlias[name] or name
  local rank = tonumber(type(sub) == "string" and sub:match("(%d+)")) or 1
  if rank > (known[name] or 0) then known[name] = rank end
end

-- highest rank of each ability the pet has: known["Bite"] = 3
-- second result is false if nothing could be read, so we don't claim "learn now"
function ns.PetKnownRanks()
  local known, readAny = {}, false
  -- the count isn't trusted (some clients report 0), so walk the book until it ends
  for i = 1, 40 do
    local name, sub = PetBookSlot(i)
    if not name then break end
    readAny = true
    AddKnown(known, name, sub)
  end
  -- the pet action bar always works, but may not show ranks
  for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
    local name, a2 = Call(GetPetActionInfo, i)
    if name and not (_G[name]) then   -- skip tokens like PET_ACTION_ATTACK
      readAny = true
      -- older clients return the rank text second; newer ones a texture there
      local sub = type(a2) == "string" and not a2:find("[\\/]") and a2 or nil
      if not known[ns.abilityAlias[name] or name] then AddKnown(known, name, sub) end
    end
  end
  return known, readAny
end
local PetKnownRanks = ns.PetKnownRanks

-- abilities this family can have: its own first, then the shared ones, then Growl
local function FamilyAbilities(fam)
  local list = { fam.special }
  for _, a in ipairs(fam.learns) do list[#list + 1] = a end
  list[#list + 1] = "Growl"
  return list
end

-- for one ability: rank known, best rank learnable now, and the next rank with its pet level
local function AbilityStatus(name, petLevel, known)
  local ranks = ns.abilities[name].ranks
  local have = known[name] or 0
  local ready
  for r = #ranks, have + 1, -1 do
    if ranks[r] <= petLevel then ready = r; break end
  end
  local nextRank = (ready or have) + 1
  return have, ready, ranks[nextRank] and nextRank, ranks[nextRank], #ranks
end

local function Activity()
  local key = PetAdvisorDB.activity or "leveling"
  for _, a in ipairs(ns.activities) do
    if a.key == key then return a end
  end
  return ns.activities[1]
end

local function Icon(name)
  return "Interface\\Icons\\" .. (name or "INV_Misc_QuestionMark")
end

---------------------------------------------------------------------------
-- Where to tame: zones, and pins on the world map
---------------------------------------------------------------------------
-- "Thousand Needles 10.8, 8.7" -> "Thousand Needles", 10.8, 8.7
local function ParseZone(z)
  local name, x, y = z:match("^(.-)%s+([%d%.]+),%s*([%d%.]+)$")
  if name then return name, tonumber(x), tonumber(y) end
  return z
end

local function LevelText(t)
  return t.min == t.max and tostring(t.min) or (t.min .. "-" .. t.max)
end

-- the game's map ID for a zone name, found by searching the world's maps
local mapIDs = {}
local function MapID(zoneName)
  if mapIDs[zoneName] ~= nil then return mapIDs[zoneName] or nil end
  local found = false
  if C_Map and C_Map.GetMapChildrenInfo then
    for _, root in ipairs({ 947, 946, 1414, 1415 }) do   -- Azeroth, everything, Kalimdor, Eastern Kingdoms
      for _, m in ipairs(Call(C_Map.GetMapChildrenInfo, root, nil, true) or {}) do
        if m.name == zoneName then found = m.mapID; break end
      end
      if found then break end
    end
  end
  mapIDs[zoneName] = found
  return found or nil
end

-- put a pin on the world map at the tame's coordinates, if it has some and the game allows it
local function SetPin(t)
  local zone, x, y = ParseZone(t.zone)
  local id = x and MapID(zone)
  local pinned = false
  if id and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    pinned = pcall(function() C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(id, x / 100, y / 100)) end)
    if pinned and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
      pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
  end
  return pinned, x
end

-- print where a tame is, and pin it
local function PinTame(t)
  local msg = ("%s (%s, level %s): %s"):format(t.name, t.family, LevelText(t), t.zone)
  local pinned, x = SetPin(t)
  if pinned then msg = msg .. "  |cff40ff40- pinned on your map.|r"
  elseif not x then msg = msg .. "  (no exact spot listed - search the zone)" end
  print(PREFIX .. msg)
end

-- open the world map on the tame's zone, with a pin on its spot
local function ShowOnMap(t)
  local zone = ParseZone(t.zone)
  local id = MapID(zone)
  if not id then
    print(PREFIX .. "couldn't find " .. zone .. " on the world map. " .. t.name .. " is in " .. t.zone .. ".")
    return
  end
  SetPin(t)
  local ok = false
  if OpenWorldMap then ok = pcall(OpenWorldMap, id) end
  if not ok and WorldMapFrame then
    ok = pcall(function()
      if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
      WorldMapFrame:SetMapID(id)
    end)
  end
  if not ok then print(PREFIX .. "couldn't open the map. " .. t.name .. " is in " .. t.zone .. ".") end
end

-- the best listed place to tame a family: highest-level one you can tame, else the next one up
local function TameFor(family)
  local level = UnitLevel("player") or 1
  local best, soonest
  for _, t in ipairs(ns.tames) do
    if t.family == family then
      if t.min <= level then
        if not best or t.min > best.min then best = t end
      elseif not soonest or t.min < soonest.min then
        soonest = t
      end
    end
  end
  return best or soonest
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function RowOnEnter(self)
  if not self.tip then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(self.tip[1])
  for i = 2, #self.tip do GameTooltip:AddLine(self.tip[i], 1, 1, 1, true) end
  GameTooltip:Show()
end

local function GetRow()
  usedRows = usedRows + 1
  local r = rows[usedRows]
  if not r then
    r = CreateFrame("Button", nil, scrollChild)
    r:SetHeight(ROW_H)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ROW_H - 4, ROW_H - 4)
    r.icon:SetPoint("LEFT", 8, 0)
    r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.right:SetPoint("RIGHT", -4, 0)
    r.right:SetJustifyH("RIGHT")
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetJustifyH("LEFT")
    if r.text.SetWordWrap then r.text:SetWordWrap(false) end
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r:SetScript("OnEnter", RowOnEnter)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
      if button == "RightButton" then
        if self.onRightClick then self.onRightClick() end
      elseif self.onClick then
        self.onClick()
      end
    end)
    rows[usedRows] = r
  end
  r:ClearAllPoints()
  r:Show()
  return r
end

local function Header(y, text, right)
  local r = GetRow()
  r:SetPoint("TOPLEFT", 0, y)
  r:SetPoint("RIGHT", scrollChild, "RIGHT")
  r.tip, r.onClick, r.onRightClick = nil, nil, nil
  r:EnableMouse(false)
  r.icon:Hide()
  r.text:SetFontObject(GameFontNormal)
  r.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  r.text:ClearAllPoints()
  r.text:SetPoint("LEFT", 2, 0)
  r.text:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
  r.text:SetText(text)
  r.right:SetText(right or "")
  return y - ROW_H - 2
end

local function Line(y, icon, color, text, right, tip, onClick, onRightClick)
  local r = GetRow()
  r:SetPoint("TOPLEFT", 0, y)
  r:SetPoint("RIGHT", scrollChild, "RIGHT")
  r.tip, r.onClick, r.onRightClick = tip, onClick, onRightClick
  r:EnableMouse(tip ~= nil)
  r.text:ClearAllPoints()
  if icon then
    r.icon:SetTexture(Icon(icon))
    r.icon:SetDesaturated(color == GREY)
    r.icon:Show()
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
  else
    r.icon:Hide()
    r.text:SetPoint("LEFT", 8, 0)
  end
  r.text:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
  r.text:SetFontObject(GameFontHighlight)
  r.text:SetTextColor(color[1], color[2], color[3])
  r.text:SetText(text)
  r.right:SetText(right or "")
  return y - ROW_H
end

local function FamilyTip(name, fam, extra)
  local tip = { name .. " (" .. fam.special .. ")", ns.abilities[fam.special].what,
    "Can also learn: " .. table.concat(fam.learns, ", "), "Eats: " .. fam.diet }
  if extra then tip[#tip + 1] = extra end
  return tip
end

---------------------------------------------------------------------------
-- Sections
---------------------------------------------------------------------------
local function DrawPet(y, famName, fam)
  local petLevel = UnitLevel("pet") or 1
  local known, readable = PetKnownRanks()
  y = Header(y, ("Your pet: level %d %s"):format(petLevel, famName), "hover for details")
  if not readable then
    y = Line(y, nil, GREY, "Couldn't read your pet's spells - showing the pet level for each rank.")
  end

  for _, name in ipairs(FamilyAbilities(fam)) do
    local info = ns.abilities[name]
    local have, ready, nextRank, nextLevel, max = AbilityStatus(name, petLevel, known)
    local color, text, right = WHITE, name, ""
    if not readable then
      text = name .. "  |cff999999(ranks at pet level " .. table.concat(info.ranks, ", ") .. ")|r"
    elseif ready then
      color = GREEN
      text = ("%s  rank %d - learn now"):format(name, ready)
      if have > 0 then text = text .. ("  |cff999999(knows rank %d)|r"):format(have) end
    elseif have >= max then
      color, text = GREY, CHECK .. ("%s  rank %d (max)"):format(name, have)
    elseif have > 0 then
      text = CHECK .. ("%s  rank %d"):format(name, have)
    else
      text = name .. "  |cff999999(not learned)|r"
    end
    if readable and nextRank then right = ("rank %d at pet level %d"):format(nextRank, nextLevel) end

    local tip = { name, info.what, "Ranks at pet level: " .. table.concat(info.ranks, ", ") }
    if name == fam.special then tip[#tip + 1] = famName .. " ability; it learns this itself as it levels."
    elseif info.how then tip[#tip + 1] = info.how end
    if ready then tip[#tip + 1] = "|cff40ff40Teach it with Beast Training (needs training points).|r" end
    y = Line(y, nil, color, text, right, tip)
  end

  local happiness = Call(GetPetHappiness)
  local loyalty = Call(GetPetLoyalty)
  local total, spent = Call(GetPetTrainingPoints)
  local bits = {}
  if happiness and HAPPY[happiness] then bits[#bits + 1] = HAPPY[happiness] end
  if type(loyalty) == "string" then bits[#bits + 1] = loyalty:match("%((.-)%)") or loyalty end
  if total then bits[#bits + 1] = (total - (spent or 0)) .. " training points free" end
  if #bits > 0 then y = Line(y, nil, WHITE, table.concat(bits, "   ")) end
  if petLevel < (UnitLevel("player") or 1) then
    y = Line(y, nil, GREY, "Pets only gain XP from mobs that give you XP, up to your level.")
  end
  return y - 6
end

local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:14|t"
local ELITE_TAG = "|cffff8040ELITE|r"
local RARE_TIP = "|cff9fd8ffRare:|r a single named beast with a long respawn (often hours). Others may be camping it, so tame it the moment it appears. Rares usually have a special look or faster attacks."
local ELITE_TIP = "|cffff8040Elite:|r hits much harder than its level. Freezing Trap it before you start Tame Beast, since getting hit can break the tame."

local function DrawPicks(y, famName)
  local act = Activity()
  y = Header(y, "Best pets for " .. act.label, "where to tame one")
  for _, p in ipairs(act.picks) do
    local fam = ns.families[p.family]
    local yours = (p.family == famName)
    local text = p.family .. (yours and "  |cff40ff40(your pet)|r" or "")
    local t = TameFor(p.family)
    local extra, right, click, rclick
    if t then
      extra = ("Tame one: %s%s%s, level %s, %s"):format(t.rare and (STAR .. " ") or "", t.name,
        t.elite and ("  " .. ELITE_TAG) or "", LevelText(t), t.zone)
      if t.note then extra = extra .. "\n" .. t.note end
      if t.min > (UnitLevel("player") or 1) then extra = extra .. "\n|cffff8040You need level " .. t.min .. " to tame it.|r" end
      extra = extra .. "\n|cff40ff40Click to pin it on your map. Right-click to open the map there.|r"
      right = ParseZone(t.zone)
      click = function() PinTame(t) end
      rclick = function() ShowOnMap(t) end
    end
    y = Line(y, fam.icon, yours and GREEN or WHITE, text .. "  |cffbbbbbb- " .. p.why .. "|r", right, FamilyTip(p.family, fam, extra), click, rclick)
  end
  return y - 6
end

local function TameLine(y, t, color)
  local fam = ns.families[t.family]
  local tags = t.family
  if t.speed then tags = tags .. ", " .. t.speed .. "s" end
  local text = ("%s%s  |cffbbbbbb(%s)|r"):format(t.rare and (STAR .. " ") or "", t.name, tags)
  if t.elite then text = text .. "  " .. ELITE_TAG end
  local extra = "Where: " .. t.zone
  if t.rare then extra = extra .. "\n" .. RARE_TIP end
  if t.elite then extra = extra .. "\n" .. ELITE_TIP end
  if t.speed then extra = extra .. "\nAttack speed " .. t.speed .. "s (normal is 2.0). Players report speed barely changes damage now; it matters most in PvP." end
  if t.note then extra = extra .. "\n" .. t.note end
  extra = extra .. "\n|cff40ff40Click to pin it on your map. Right-click to open the map there.|r"
  local right = ("%s  |cffffd200lvl %s|r"):format(ParseZone(t.zone), LevelText(t))
  return Line(y, fam.icon, color, text, right, FamilyTip(t.name, fam, extra),
    function() PinTame(t) end, function() ShowOnMap(t) end)
end

local function DrawTames(y)
  local level = UnitLevel("player") or 1
  local picked = {}
  for _, p in ipairs(Activity().picks) do picked[p.family] = true end

  local now, soon = {}, {}
  for _, t in ipairs(ns.tames) do
    if t.min <= level and t.max >= level - 12 then now[#now + 1] = t
    elseif t.min > level and t.min <= level + 10 then soon[#soon + 1] = t end
  end
  table.sort(now, function(a, b) return a.min > b.min end)

  y = Header(y, "Tames you can get now", "green = good for " .. Activity().label:lower())
  if #now == 0 then y = Line(y, nil, GREY, "None listed near your level.") end
  for _, t in ipairs(now) do y = TameLine(y, t, picked[t.family] and GREEN or WHITE) end
  y = y - 6

  if #soon > 0 then
    y = Header(y, "Coming up")
    for _, t in ipairs(soon) do y = TameLine(y, t, GREY) end
    y = y - 6
  end

  y = Line(y, nil, GREY, "To tame: dismiss your pet, keep a stable slot free, beast at or below your level.")
  y = Line(y, nil, GREY, STAR .. "|cff8c8c8c = rare: one named spawn, long respawn.  |r" .. ELITE_TAG .. "|cff8c8c8c = hits hard, trap it first.|r",
    nil, { "Rare and elite tames", RARE_TIP, ELITE_TIP })
  return y
end

function ns.Refresh()
  if not frame or not frame:IsShown() then return end
  for i = 1, usedRows do rows[i]:Hide() end
  usedRows = 0
  for _, b in ipairs(tabs) do
    if b.key == Activity().key then b:LockHighlight() else b:UnlockHighlight() end
  end

  local y = -2
  if not IsHunter() then
    summary:SetText("Pet Advisor is for hunters.")
    y = Header(y, "Log in on a hunter to use this.")
    scrollChild:SetHeight(math.max(-y, 1))
    return
  end

  local famName, fam = PetFamily()
  if fam then
    summary:SetText(("Level %d hunter  -  pet: level %d %s"):format(UnitLevel("player") or 1, UnitLevel("pet") or 1, famName))
    y = DrawPet(y, famName, fam)
  elseif UnitExists("pet") then
    summary:SetText("Your pet's family isn't in Pet Advisor's list.")
  else
    summary:SetText(("Level %d hunter  -  no pet out"):format(UnitLevel("player") or 1))
  end
  y = DrawPicks(y, famName)
  y = DrawTames(y)
  scrollChild:SetHeight(math.max(-y, 1))
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function MakeWindow()
  for _, template in ipairs({ "BasicFrameTemplateWithInset", "ButtonFrameTemplate" }) do
    local ok, f = pcall(CreateFrame, "Frame", "PetAdvisorFrame", UIParent, template)
    if ok and f then return f end
  end
  local f = CreateFrame("Frame", "PetAdvisorFrame", UIParent)
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.9)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  return f
end

local function CreateUI()
  local f = MakeWindow()
  frame = f
  f:SetSize(WIDTH, HEIGHT)
  f:SetPoint("CENTER")
  f:SetFrameStrata("MEDIUM")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetScript("OnShow", ns.Refresh)
  table.insert(UISpecialFrames, "PetAdvisorFrame")   -- Escape closes it

  local title = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
  if not title then
    title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -6)
  end
  title:SetText("Pet Advisor")

  summary = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  summary:SetPoint("TOPLEFT", 14, -32)
  summary:SetPoint("TOPRIGHT", -14, -32)
  summary:SetJustifyH("LEFT")

  local tabW = math.floor((WIDTH - 28 - 3 * 4) / #ns.activities)
  for i, a in ipairs(ns.activities) do
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(tabW, 22)
    b:SetPoint("TOPLEFT", 14 + (i - 1) * (tabW + 4), -50)
    b:SetText(a.label)
    b.key = a.key
    b:SetScript("OnClick", function()
      PetAdvisorDB.activity = a.key
      ns.Refresh()
    end)
    tabs[i] = b
  end

  local scrollFrame = CreateFrame("ScrollFrame", "PetAdvisorScroll", f, "UIPanelScrollFrameTemplate")
  scrollFrame:SetPoint("TOPLEFT", 12, -80)
  scrollFrame:SetPoint("BOTTOMRIGHT", -32, 30)
  scrollChild = CreateFrame("Frame", nil, scrollFrame)
  scrollChild:SetSize(WIDTH - 44, 1)
  scrollFrame:SetScrollChild(scrollChild)

  local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMLEFT", 14, 12)
  hint:SetText("Click a pet to pin it, right-click to see it on the map. Hover for details.")

  f:Hide()
end

function ns.Toggle()
  if not frame then CreateUI() end
  frame:SetShown(not frame:IsShown())
end

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------
local function PlaceButton(angle)
  local r = (Minimap:GetWidth() / 2) + 5
  local a = math.rad(angle)
  mbtn:ClearAllPoints()
  mbtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function CreateMinimapButton()
  if mbtn or not Minimap then return end
  mbtn = CreateFrame("Button", "PetAdvisorMinimapButton", Minimap)
  mbtn:SetSize(31, 31)
  mbtn:SetFrameStrata("MEDIUM")
  mbtn:SetFrameLevel(8)
  mbtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mbtn:RegisterForDrag("LeftButton")
  mbtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bg = mbtn:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("TOPLEFT", 7, -5)
  local icon = mbtn:CreateTexture(nil, "ARTWORK")
  icon:SetSize(17, 17)
  icon:SetTexture("Interface\\Icons\\Ability_Hunter_BeastTaming")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  icon:SetPoint("TOPLEFT", 7, -6)
  local border = mbtn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  mbtn:SetScript("OnClick", function() GameTooltip:Hide(); ns.Toggle() end)
  mbtn:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      local angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      PetAdvisorDB.angle = angle
      PlaceButton(angle)
    end)
  end)
  mbtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mbtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Pet Advisor")
    GameTooltip:AddLine("Click to open. Drag to move.", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  mbtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  PlaceButton(PetAdvisorDB.angle or 230)
  mbtn:SetShown(not PetAdvisorDB.hideMinimap)
end

---------------------------------------------------------------------------
-- Chat: what the pet can learn
---------------------------------------------------------------------------
-- onlyLevel: only mention ranks that unlock exactly at that pet level
local function AnnounceLearnable(onlyLevel)
  if not IsHunter() then return end
  local famName, fam = PetFamily()
  if not fam then return end
  local petLevel = UnitLevel("pet") or 1
  local known, readable = PetKnownRanks()
  if not readable then return end
  local list = {}
  for _, name in ipairs(FamilyAbilities(fam)) do
    local _, ready = AbilityStatus(name, petLevel, known)
    if ready and (not onlyLevel or ns.abilities[name].ranks[ready] == onlyLevel) then
      list[#list + 1] = name .. " rank " .. ready
    end
  end
  if #list > 0 then
    print(PREFIX .. "your " .. famName .. " can learn " .. table.concat(list, ", ") .. ". Type /pets for details.")
  end
end

---------------------------------------------------------------------------
-- Events and slash command
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
-- guarded so an event this client doesn't have is skipped instead of erroring
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "UNIT_PET", "UNIT_LEVEL",
  "PET_BAR_UPDATE", "UNIT_HAPPINESS", "PET_UI_UPDATE", "SPELLS_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end

local refreshQueued = false
local function QueueRefresh()
  if refreshQueued then return end
  refreshQueued = true
  C_Timer.After(0.3, function() refreshQueued = false; ns.Refresh() end)
end

ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON then PetAdvisorDB = PetAdvisorDB or {} end
  elseif event == "PLAYER_LOGIN" then
    CreateMinimapButton()
    C_Timer.After(6, function() AnnounceLearnable() end)
  elseif event == "UNIT_LEVEL" then
    if arg1 == "pet" then
      C_Timer.After(1, function() AnnounceLearnable(UnitLevel("pet")) end)
      QueueRefresh()
    end
  elseif event == "UNIT_PET" or event == "UNIT_HAPPINESS" then
    if arg1 == "player" or arg1 == "pet" then QueueRefresh() end
  else
    QueueRefresh()
  end
end)

SLASH_PETADVISOR1 = "/pets"
SLASH_PETADVISOR2 = "/petadvisor"
SlashCmdList.PETADVISOR = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "minimap" then
    PetAdvisorDB.hideMinimap = not PetAdvisorDB.hideMinimap
    if mbtn then mbtn:SetShown(not PetAdvisorDB.hideMinimap) end
    print(PREFIX .. "minimap button " .. (PetAdvisorDB.hideMinimap and "hidden" or "shown") .. ".")
  elseif msg == "debug" then
    -- what the game returns for the pet's spells, to fix detection
    print(PREFIX .. "pet family: " .. tostring(Call(UnitCreatureFamily, "pet")) .. ", HasPetSpells: " .. tostring(Call(HasPetSpells)))
    for i = 1, 40 do
      local name, sub, how = PetBookSlot(i)
      if not name then
        if i == 1 then print(PREFIX .. "spellbook: nothing read") end
        break
      end
      print(("  book %d: %s / %s  (%s)"):format(i, tostring(name), tostring(sub), how))
    end
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
      local a1, a2, a3 = Call(GetPetActionInfo, i)
      if a1 then print(("  bar %d: %s / %s / %s"):format(i, tostring(a1), tostring(a2), tostring(a3))) end
    end
    local known, readable = PetKnownRanks()
    local list = {}
    for k, v in pairs(known) do list[#list + 1] = k .. " " .. v end
    print(PREFIX .. "known: " .. (#list > 0 and table.concat(list, ", ") or "none") .. (readable and "" or "  (unreadable)"))
  else
    ns.Toggle()
  end
end
