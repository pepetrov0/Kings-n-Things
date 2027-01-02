--[[ Kings-n-Things - buff bar for raid buffs and consumables (WotLK 3.3.5)
     A bar of icons for the buffs you should have: grayed out while you
     lack one, in colour with a cooldown sweep and the time left while you
     have it. A buff is shown when the class that casts it is in the
     group: all four blessings with a paladin, both shouts with a warrior;
     or all of them, if you choose so.
     /knt          information and help
     Shift-drag to move (snaps to the screen centre lines), right-click for
     options.

     File layout: Logging > Data > Helpers > Bar keys > Bar > Events > Slash.
]]

local _, MY_CLASS = UnitClass("player") -- never changes, so looked up once
local db

---------------------------------------------------------------------------
-- Logging
---------------------------------------------------------------------------
local TAG = "|cff33ff99Kings-n-Things|r"
local ADDON_VERSION = GetAddOnMetadata("KingsNThings", "Version") or "?"
local function Log(msg) DEFAULT_CHAT_FRAME:AddMessage(TAG .. " " .. msg) end
local function LogLoad(hint) Log("v" .. ADDON_VERSION .. " loaded." .. (hint and (" " .. hint) or "")) end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
-- spell ids as listed by Sentinel's spelldb. Auras are matched by the ids' names,
-- so one id covers every rank; the first one also gives the icon and tooltip
local BUFFS = {
	KINGS  = { label = "Kings",  ids = { 25898, 20217, 72586 } }, -- Greater, single, Forgotten Kings (drums)
	MIGHT  = { label = "Might",  ids = { 25782, 19740 } },
	WISDOM = { label = "Wisdom", ids = { 25894, 19742 } },
	SANC   = { label = "Sanct",  ids = { 25899, 20911 } },
	FORT   = { label = "Fort",   ids = { 21562, 1243 } },
	SPIRIT = { label = "Spirit", ids = { 27681, 14752 } },
	SHADOW = { label = "ShadP",  ids = { 27683, 976 } },
	MARK   = { label = "Wild",   ids = { 21849, 1126 } },
	THORNS = { label = "Thorns", ids = { 467 } },
	AI     = { label = "Int",    ids = { 23028, 1459 } },
	BSHOUT = { label = "BShout", ids = { 6673 } },
	CSHOUT = { label = "CShout", ids = { 469 } },
	HORN   = { label = "Horn",   ids = { 57330 } },
}
for _, buff in pairs(BUFFS) do
	buff.auras = {}
	for _, id in ipairs(buff.ids) do buff.auras[GetSpellInfo(id)] = true end
end

local BAR_ORDER = { "KINGS", "MIGHT", "WISDOM", "SANC", "FORT", "SPIRIT", "SHADOW", "MARK", "THORNS", "AI", "BSHOUT", "CSHOUT", "HORN" }
local BAR_CASTER = {
	KINGS = "PALADIN", MIGHT = "PALADIN", WISDOM = "PALADIN", SANC = "PALADIN",
	BSHOUT = "WARRIOR", CSHOUT = "WARRIOR",
	FORT = "PRIEST", SPIRIT = "PRIEST", SHADOW = "PRIEST", MARK = "DRUID", THORNS = "DRUID", AI = "MAGE", HORN = "DEATHKNIGHT" }
local THORNS_MAX = 10 -- Thorns is only cast in groups this small

local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local ICON_CROP = { 0.07, 0.93, 0.07, 0.93 } -- for the ElvUI look
local ICON_GAPS = { 0, 2, 4, 6, 8, 12, 16 }
local ICON_SIZES = { 20, 24, 28, 32, 40, 48 }
local TEXT_SIZES = { 10, 12, 14, 16, 20, 24 }
local GRID_COLS = { 2, 3, 4, 5, 6, 8, 9 } -- the rows follow from the number of icons

-- where the timer goes; anchor: its point, the icon's point, x, y
local TEXT_POSITIONS = {
	{ key = "INSIDE", label = "Inside",       anchor = { "CENTER", "CENTER", 0, 0 } },
	{ key = "TOP",    label = "On top",       anchor = { "BOTTOM", "TOP", 0, 3 } },
	{ key = "BOTTOM", label = "On bottom",    anchor = { "TOP", "BOTTOM", 0, -3 } },
	{ key = "LEFT",   label = "On the left",  anchor = { "RIGHT", "LEFT", -6, 0 } },
	{ key = "RIGHT",  label = "On the right", anchor = { "LEFT", "RIGHT", 6, 0 } },
	{ key = "NONE",   label = "Hidden" },
}
-- the same side in the other direction, for a choice the layout has no room for
local TEXT_SWAP = { TOP = "LEFT", LEFT = "TOP", BOTTOM = "RIGHT", RIGHT = "BOTTOM" }

-- consumables on the bar: matched by aura name, the icon is the one of the
-- aura found (a flask or elixir shows whichever one you drank)
-- WotLK elixir auras mostly drop the "Elixir of" part, so those are matched by
-- spell id, with "Elixir" in the name as a catch-all
local ELIXIR_IDS = {
	[60347] = true, [60343] = true, [28497] = true, [53748] = true, -- Mighty Thoughts, Defense, Agility, Strength
	[60346] = true, [60340] = true, [60345] = true, -- Lightning Speed, Accuracy, Armor Piercing
	[60341] = true, [60344] = true, -- Deadly Strikes, Expertise
}
local WELL_FED = GetSpellInfo(19705)
local function IsFlask(name) return name:find("Flask") end
local function IsElixir(name, id) return ELIXIR_IDS[id] or (name:find("Elixir") and not name:find("Flask")) end
local function IsWellFed(name) return name == WELL_FED end
-- nth: the nth matching aura (two elixirs can be active, one slot each)
local CONSUMABLES = {
	FOOD    = { unit = "player", match = IsWellFed, icon = "Interface\\Icons\\Spell_Misc_Food" },
	FLASK   = { unit = "player", match = IsFlask, spell = 53760 }, -- Flask of Endless Rage, for the empty icon
	ELIXIR1 = { unit = "player", match = IsElixir, nth = 1, spell = 53748 }, -- Mighty Strength, for the empty icon
	ELIXIR2 = { unit = "player", match = IsElixir, nth = 2, spell = 53747 }, -- Elixir of Spirit
	ELIXIR3 = { unit = "player", match = IsElixir, nth = 3, spell = 53747 },
	PETFOOD = { unit = "pet", match = IsWellFed, spell = 6991, ownIcon = true }, -- read from the pet; always the Feed Pet icon
}

local EXTRA_ELIXIRS = { "ELIXIR2", "ELIXIR3" } -- shown only while active

local CONSUMABLE_LABELS = { FOOD = "Well Fed", FLASK = "Flask", ELIXIR1 = "Elixir", ELIXIR2 = "Elixir", ELIXIR3 = "Elixir", PETFOOD = "Pet's Well Fed" }

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function Size(obj, w, h)
	obj:SetWidth(w)
	obj:SetHeight(h)
end

local function SetShown(obj, shown)
	if shown then obj:Show() else obj:Hide() end
end

local function BuffIcon(key)
	local buff = BUFFS[key]
	if not buff.icon then
		buff.icon = select(3, GetSpellInfo(buff.ids[1]))
	end
	return buff.icon or FALLBACK_ICON
end

-- format and value for SetFormattedText, so the ticking timers build no Lua strings
local function FormatLeft(t)
	if t >= 3600 then return "%dh", math.floor(t / 3600 + 0.5) end
	if t >= 60 then return "%dm", math.floor(t / 60 + 0.5) end
	return "%ds", math.floor(t)
end

local function IconSize() return db.icon or 28 end
local function TextSize() return db.text or 14 end
local function Gap() return db.gap or 2 end
local function GridCols() return db.cols or 4 end

-- rows and horizontal bars have room above and below the icons, a column beside them
local function TextFits(pos)
	if pos == "INSIDE" or pos == "NONE" then return true end
	local row = (db.horiz or db.grid) and true or false
	return (pos == "TOP" or pos == "BOTTOM") == row
end

local function TextPos()
	local pos = db.textPos or (db.flip and "BOTTOM" or "TOP") -- flip: the setting up to 1.2.0
	return TextFits(pos) and pos or TEXT_SWAP[pos]
end

-- grid rows leave room for the timer, unless it is inside the icon or hidden
local function RowGap()
	local pos = TextPos()
	return (pos == "INSIDE" or pos == "NONE") and Gap() or Gap() + TextSize() + 4
end

-- time left on my aura: nil when absent, 0 when it has no timer; with the
-- aura index and, for the sweeper, its start and duration
local function AuraLeft(buff)
	for i = 1, 40 do
		local name, _, _, _, _, duration, expires = UnitBuff("player", i)
		if not name then return nil end
		if buff.auras[name] then
			if expires and expires > 0 and duration and duration > 0 then
				return math.max(expires - GetTime(), 0), i, expires - duration, duration
			end
			return 0, i
		end
	end
end

-- time left on the matching aura (0 = no timer, nil = absent), its icon,
-- index and, for the sweeper, its start and duration
local function ConsumableInfo(key)
	local c = CONSUMABLES[key]
	local found = 0
	for i = 1, 40 do
		local name, _, tex, _, _, duration, expires, _, _, _, id = UnitBuff(c.unit, i)
		if not name then break end
		if c.match(name, id) then
			found = found + 1
			if found == (c.nth or 1) then
				if c.ownIcon then tex = select(3, GetSpellInfo(c.spell)) end
				if expires and expires > 0 and duration and duration > 0 then
					return math.max(expires - GetTime(), 0), tex, i, expires - duration, duration
				end
				return 0, tex, i
			end
		end
	end
	return nil, c.icon or (c.spell and select(3, GetSpellInfo(c.spell))) or FALLBACK_ICON
end

---------------------------------------------------------------------------
-- Bar keys
---------------------------------------------------------------------------
-- unit ids, and the tables BarKeys refills on every tick instead of allocating
local RAID_UNITS, PARTY_UNITS = {}, {}
for i = 1, MAX_RAID_MEMBERS do RAID_UNITS[i] = "raid" .. i end
for i = 1, MAX_PARTY_MEMBERS do PARTY_UNITS[i] = "party" .. i end
local present, keys = {}, {}

local function AddClass(unit)
	local _, class = UnitClass(unit)
	if class then present[class] = true end
end

-- fills present with the classes in the group and returns the group's size
local function ScanGroup()
	wipe(present)
	local n = GetNumRaidMembers()
	if n > 0 then
		for i = 1, n do AddClass(RAID_UNITS[i]) end
		return n
	end
	AddClass("player")
	n = GetNumPartyMembers()
	for i = 1, n do AddClass(PARTY_UNITS[i]) end
	return n + 1
end

-- buff keys worth showing: the class that casts it is in the group.
-- The returned table is reused by the next call
local function BarKeys()
	local size = ScanGroup()
	-- consumables lead: food, then a flask or else two elixirs, then the pet's food
	wipe(keys)
	keys[1] = "FOOD"
	if ConsumableInfo("FLASK") then
		keys[#keys + 1] = "FLASK"
	else -- one icon per active elixir, a single gray one when there is none
		keys[#keys + 1] = "ELIXIR1"
		for _, key in ipairs(EXTRA_ELIXIRS) do
			if ConsumableInfo(key) then keys[#keys + 1] = key end
		end
	end
	if (MY_CLASS == "HUNTER" or MY_CLASS == "WARLOCK") and UnitExists("pet") then keys[#keys + 1] = "PETFOOD" end
	for _, key in ipairs(BAR_ORDER) do
		local caster = BAR_CASTER[key]
		-- a buff I actually have is always shown
		local skip = key == "THORNS" and size > THORNS_MAX
		if db.all or ((present[caster] or AuraLeft(BUFFS[key])) and not skip) then keys[#keys + 1] = key end
	end
	return keys
end

---------------------------------------------------------------------------
-- Bar
---------------------------------------------------------------------------
local bar, barIcons = nil, {}
local UpdateBar -- Relayout calls it before its definition

-- after an option change: every icon is placed again on the next update
local function Relayout()
	for _, f in ipairs(barIcons) do f.placed = nil end
	UpdateBar()
end

local SNAP = 12 -- pixels from the screen centre line where the bar snaps to it
local guideV, guideH

local function BarGuides()
	if guideV then return end
	guideV = UIParent:CreateTexture(nil, "OVERLAY")
	guideV:SetTexture(0, 0.8, 1)
	guideV:SetWidth(1)
	guideV:SetPoint("TOP", UIParent, "TOP")
	guideV:SetPoint("BOTTOM", UIParent, "BOTTOM")
	guideH = UIParent:CreateTexture(nil, "OVERLAY")
	guideH:SetTexture(0, 0.8, 1)
	guideH:SetHeight(1)
	guideH:SetPoint("LEFT", UIParent, "LEFT")
	guideH:SetPoint("RIGHT", UIParent, "RIGHT")
	guideV:Hide()
	guideH:Hide()
end

-- the bar's offset from the screen centre, pulled to 0 on an axis within SNAP
local function BarOffset()
	local cx, cy = bar:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local ox, oy = cx - ux, cy - uy
	return ox, oy, math.abs(ox) < SNAP, math.abs(oy) < SNAP
end

local function SizeMenu(label, sizes, field, default)
	local list = {}
	for _, size in ipairs(sizes) do
		list[#list + 1] = { text = tostring(size), checked = (db[field] or default) == size,
			func = function() db[field] = size; CloseDropDownMenus(); Relayout() end }
	end
	return { text = label, hasArrow = true, notCheckable = true, menuList = list }
end

local function LayoutMenu()
	local list = {}
	local function Add(text, horiz, grid)
		list[#list + 1] = { text = text, checked = db.horiz == horiz and db.grid == grid,
			func = function() db.horiz, db.grid = horiz, grid; CloseDropDownMenus(); Relayout() end }
	end
	-- nil rather than false, so the checks match saved settings
	Add("Vertical", nil, nil)
	Add("Horizontal", true, nil)
	Add("Grid", nil, true)
	return { text = "Layout", hasArrow = true, notCheckable = true, menuList = list }
end

local function TextMenu()
	local list = {}
	for _, pos in ipairs(TEXT_POSITIONS) do
		list[#list + 1] = { text = pos.label, checked = TextPos() == pos.key, disabled = not TextFits(pos.key),
			func = function() db.textPos = pos.key; CloseDropDownMenus(); Relayout() end }
	end
	return { text = "Text", hasArrow = true, notCheckable = true, menuList = list }
end

local SPACER = { text = "", disabled = true, notCheckable = true }

local function BarMenu()
	local cols = SizeMenu("Grid columns", GRID_COLS, "cols", 4)
	-- no arrow either, so the submenu can't be opened while greyed out
	cols.disabled, cols.hasArrow = not db.grid, db.grid
	return {
		{ text = "Kings-n-Things", isTitle = true, notCheckable = true },
		{ text = "Always show all buffs", checked = db.all, keepShownOnClick = true,
			func = function() db.all = not db.all; Relayout() end },
		LayoutMenu(),
		cols,
		SPACER,
		SizeMenu("Icon size", ICON_SIZES, "icon", 28),
		SizeMenu("Icon spacing", ICON_GAPS, "gap", 2),
		SPACER,
		TextMenu(),
		SizeMenu("Text size", TEXT_SIZES, "text", 14),
	}
end

-- icons look like the UI's own auras: Blizzard's untouched, or with ElvUI
-- cropped inside its thin border; never breaks the addon
local function Skin(f)
	if not (ElvUI and f.SetTemplate and pcall(f.SetTemplate, f, "Default")) then return end
	f.tex:SetTexCoord(unpack(ICON_CROP))
	for _, region in ipairs({ f.tex, f.cd }) do
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", 1, -1)
		region:SetPoint("BOTTOMRIGHT", -1, 1)
	end
end

-- 3.3.5 can leave children beneath their parent: take the leader's strata and level (one up
-- if it is the parent) and restack them all. leader == frame restacks in place.
local function Follow(frame, leader)
	local function Place(f, strata, level)
		local old, children, offsets = f:GetFrameLevel(), { f:GetChildren() }, {}
		for i, child in ipairs(children) do -- read before moving anything
			offsets[i] = child:GetFrameLevel() - old
			-- backdrops (ElvUI's, or marked .below) belong underneath
			if child ~= f.backdrop and not child.below then offsets[i] = math.max(offsets[i], 1) end
		end
		f:SetFrameStrata(strata)
		f:SetFrameLevel(level)
		for i, child in ipairs(children) do Place(child, strata, math.max(level + offsets[i], 0)) end
	end
	local strata, level = leader:GetFrameStrata(), leader:GetFrameLevel()
	if leader ~= frame then -- above everything in the leader's window, not only its panel
		local function Top(f)
			for _, child in ipairs({ f:GetChildren() }) do
				if child ~= frame and child:IsShown() and child:GetFrameStrata() == strata then
					level = math.max(level, child:GetFrameLevel())
					Top(child)
				end
			end
		end
		Top(leader)
		level = level + 1
	end
	Place(frame, strata, level)
end

local function BuildBar()
	bar = CreateFrame("Frame", "KingsNThingsBar", UIParent)
	Size(bar, IconSize(), IconSize())
	bar:SetPoint("CENTER", UIParent, "CENTER", 450, 0)
	bar:SetMovable(true)
	-- the icons call these: the bar has no background, so it takes no mouse itself
	bar:SetScript("OnDragStart", function(self)
		if not IsShiftKeyDown() then return end
		BarGuides()
		self:StartMoving()
		self:SetScript("OnUpdate", function()
			local _, _, snapX, snapY = BarOffset()
			guideV:SetAlpha(snapX and 1 or 0.3); guideH:SetAlpha(snapY and 1 or 0.3)
			guideV:Show(); guideH:Show()
		end)
	end)
	bar:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetScript("OnUpdate", nil)
		if guideV then guideV:Hide(); guideH:Hide() end
		local ox, oy, snapX, snapY = BarOffset()
		if snapX then ox = 0 end
		if snapY then oy = 0 end
		self:ClearAllPoints()
		self:SetPoint("CENTER", UIParent, "CENTER", ox, oy)
		db.pos = { "CENTER", "CENTER", ox, oy }
	end)
	bar:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then
			if not KingsNThingsMenu then CreateFrame("Frame", "KingsNThingsMenu", UIParent, "UIDropDownMenuTemplate") end
			EasyMenu(BarMenu(), KingsNThingsMenu, "cursor", 0, 0, "MENU")
		end
	end)
	if db.pos then
		bar:ClearAllPoints()
		bar:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
	end
	bar:Hide()
	bar:HookScript("OnShow", function(self) Follow(self, ElvUI_Bar1 or MainMenuBar) end)
end

-- dead centre of the screen
local function ResetPosition()
	db.pos = { "CENTER", "CENTER", 0, 0 }
	bar:ClearAllPoints()
	bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

local function GetBarIcon(i)
	if barIcons[i] then return barIcons[i] end
	local f = CreateFrame("Frame", nil, bar)
	Size(f, IconSize(), IconSize())
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetAllPoints()
	-- Blizzard's cooldown swipe, over the icon while the aura ticks down;
	-- reversed so a fresh buff is bright and darkens as it runs out, and
	-- opted out of OmniCC / ElvUI cooldown text (the bar has its own timer)
	f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	f.cd:SetAllPoints()
	f.cd:SetReverse(true)
	f.cd.noCooldownCount, f.cd.noOCC = true, true
	Skin(f)
	-- on the icon, not the swipe: the swipe hides itself when it is cleared
	-- or runs out, and would take the text with it; on a frame above the
	-- swipe, so inside text isn't darkened by it
	local overlay = CreateFrame("Frame", nil, f)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(f.cd:GetFrameLevel() + 1)
	f.time = overlay:CreateFontString(nil, "OVERLAY")
	-- the icon shows the buff tooltip; drags and the options menu still reach the bar
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function() bar:GetScript("OnDragStart")(bar) end)
	f:SetScript("OnDragStop", function() bar:GetScript("OnDragStop")(bar) end)
	f:SetScript("OnMouseUp", function(_, button) bar:GetScript("OnMouseUp")(bar, button) end)
	f:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.auraIndex then
			GameTooltip:SetUnitBuff(self.unit, self.auraIndex)
		elseif self.spellId then
			GameTooltip:SetHyperlink("spell:" .. self.spellId)
		else
			GameTooltip:SetText(self.label or "")
		end
		GameTooltip:AddLine("Right-click: options, shift-drag: move", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	barIcons[i] = f
	Follow(bar, bar)
	return f
end

-- place icon i and its timer for the chosen direction and text position
local function PlaceBarIcon(f, i)
	local horiz = db.horiz
	local step = (i - 1) * (IconSize() + Gap())
	Size(f, IconSize(), IconSize())
	-- Blizzard's default combat text font (the CombatTextFont object), at our size
	f.time:SetFont((CombatTextFont and CombatTextFont:GetFont()) or DAMAGE_TEXT_FONT or STANDARD_TEXT_FONT, TextSize(), "OUTLINE")
	f:ClearAllPoints()
	f.time:ClearAllPoints()
	if horiz or db.grid then
		if db.grid then
			local col, row = (i - 1) % GridCols(), math.floor((i - 1) / GridCols())
			f:SetPoint("TOPLEFT", bar, "TOPLEFT", col * (IconSize() + Gap()), -row * (IconSize() + RowGap()))
		else
			f:SetPoint("LEFT", bar, "LEFT", step, 0)
		end
	else
		f:SetPoint("TOP", bar, "TOP", 0, -step)
	end
	local textPos = TextPos()
	SetShown(f.time, textPos ~= "NONE")
	for _, pos in ipairs(TEXT_POSITIONS) do
		if pos.key == textPos and pos.anchor then
			local point, iconPoint, x, y = unpack(pos.anchor)
			f.time:SetPoint(point, f, iconPoint, x, y)
		end
	end
end

function UpdateBar()
	if not bar then return end
	if db.off then bar:Hide() return end
	local keys = BarKeys()
	for i, key in ipairs(keys) do
		local f = GetBarIcon(i)
		local left, icon, index, start, duration
		if CONSUMABLES[key] then
			left, icon, index, start, duration = ConsumableInfo(key)
			f.unit, f.spellId, f.label = CONSUMABLES[key].unit, nil, CONSUMABLE_LABELS[key]
		else
			left, index, start, duration = AuraLeft(BUFFS[key])
			icon = BuffIcon(key)
			f.unit, f.spellId, f.label = "player", BUFFS[key].ids[1], BUFFS[key].label
		end
		f.auraIndex = left and index or nil
		-- size, font and anchors only change with the options, not on every tick
		if not f.placed then
			PlaceBarIcon(f, i)
			f.placed = true
		end
		f.tex:SetTexture(icon)
		f.tex:SetDesaturated(not left)
		f.tex:SetAlpha(key == "HORN" and not left and 0.5 or 1) -- its icon is already gray, so fade it instead
		f.tex:SetVertexColor(left and 1 or 0.6, left and 1 or 0.6, left and 1 or 0.6)
		-- the sweep is restarted only when the aura's timer changes, not on
		-- every tick, otherwise it would visibly jump back to full
		if duration and duration > 0 then
			if f.cdStart ~= start or f.cdDuration ~= duration then
				f.cdStart, f.cdDuration = start, duration
				CooldownFrame_SetTimer(f.cd, start, duration, 1)
			end
		elseif f.cdStart then
			f.cdStart, f.cdDuration = nil, nil
			CooldownFrame_SetTimer(f.cd, 0, 0, 0) -- clears the sweep
		end
		if left and left > 0 then
			f.time:SetFormattedText(FormatLeft(left))
			if left < 60 then f.time:SetTextColor(1, 0.15, 0.15) else f.time:SetTextColor(1, 1, 1) end
		else
			f.time:SetText("")
		end
		f:Show()
	end
	for i = #keys + 1, #barIcons do barIcons[i]:Hide() end
	local icon = IconSize()
	local length = math.max(#keys, 1) * (icon + Gap()) - Gap()
	if db.grid then
		local cols, rows = math.max(math.min(#keys, GridCols()), 1), math.max(math.ceil(#keys / GridCols()), 1)
		Size(bar, cols * (icon + Gap()) - Gap(), rows * (icon + RowGap()) - RowGap())
	elseif db.horiz then Size(bar, length, icon) else Size(bar, icon, length) end
	SetShown(bar, #keys > 0)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local driver = CreateFrame("Frame")
local tick = 0

driver:SetScript("OnUpdate", function(_, elapsed)
	tick = tick + elapsed
	if tick > 1 then tick = 0; UpdateBar() end
end)

driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent", function()
	KingsNThingsDB = KingsNThingsDB or {}
	db = KingsNThingsDB
	BuildBar()
	UpdateBar()
	LogLoad("/knt for help.")
end)

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------
SLASH_KINGSNTHINGS1 = "/knt"
SLASH_KINGSNTHINGS2 = "/kingsnthings"
SlashCmdList["KINGSNTHINGS"] = function(msg)
	msg = strlower(strtrim(msg or ""))
	if msg == "on" or msg == "off" or msg == "toggle" then
		if msg == "toggle" then db.off = not db.off or nil else db.off = msg == "off" or nil end
		UpdateBar()
		Log("buff bar " .. (db.off and "off" or "on"))
	elseif msg == "reset" then
		ResetPosition()
		Log("bar moved to the screen centre")
	else
		Log("v" .. ADDON_VERSION .. " - buff bar for raid buffs and consumables. The bar is " .. (db.off and "off." or "on."))
		Log("/knt on|off - show or hide the bar")
		Log("/knt toggle - switch between the two")
		Log("/knt reset - move the bar to the screen centre")
		Log("Shift-drag the bar to move it, right-click it for layout, text position and sizes.")
	end
end
