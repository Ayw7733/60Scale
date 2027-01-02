-- 60 Scale: the window (Update, Visualizer and Character tabs).

local ADDON, ns = ...
if not ns.ScaleName then return end -- Core.lua stopped early (no Pawn)

local W, H = 800, 690
local frame, tabs, pages = nil, {}, {}
local current = 1

---------------------------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------------------------

local function Text(parent, font, text, w)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	fs:SetJustifyH("LEFT")
	fs:SetJustifyV("TOP")
	if w then fs:SetWidth(w) end
	fs:SetText(text or "")
	return fs
end

---------------------------------------------------------------------------------------------
-- Classic / Modern look
---------------------------------------------------------------------------------------------

local allButtons = {}
local function IsModern() return SixtySimPawnDB and SixtySimPawnDB.style == "modern" end

local function SkinButton(b)
	local modern = IsModern()
	if not b.ssFlat then
		b.ssEdge = b:CreateTexture(nil, "BACKGROUND", nil, -1)
		b.ssEdge:SetPoint("TOPLEFT", -1, 1)
		b.ssEdge:SetPoint("BOTTOMRIGHT", 1, -1)
		b.ssFlat = b:CreateTexture(nil, "BACKGROUND", nil, 0)
		b.ssFlat:SetAllPoints()
		b.ssHL = b:CreateTexture(nil, "HIGHLIGHT")
		b.ssHL:SetAllPoints()
		b.ssHL:SetColorTexture(1, 1, 1, 0.10)
	end
	for _, k in ipairs({ "Left", "Middle", "Right" }) do
		if b[k] then b[k]:SetShown(not modern) end
	end
	for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
		local t = b[get] and b[get](b)
		if t then t:SetAlpha(modern and 0 or 1) end
	end
	b.ssEdge:SetShown(modern); b.ssFlat:SetShown(modern); b.ssHL:SetShown(modern)
	if b.ssSelected then
		b.ssEdge:SetColorTexture(0.40, 0.80, 1, 0.9)
		b.ssFlat:SetColorTexture(0.10, 0.28, 0.40, 1)
	else
		b.ssEdge:SetColorTexture(0.30, 0.30, 0.34, 1)
		b.ssFlat:SetColorTexture(0.13, 0.13, 0.15, 1)
	end
end

-- Scroll bars: in Modern, Blizzard's art and arrow buttons are hidden and a thin flat
-- track and thumb are drawn instead. Classic puts everything back.
local allScrolls = {}

local function ScrollBarOf(sf)
	if sf.ScrollBar then return sf.ScrollBar end
	for _, c in ipairs({ sf:GetChildren() }) do
		if c.GetObjectType and c:GetObjectType() == "Slider" then return c end
	end
end

local function SkinScroll(sf)
	local sb = ScrollBarOf(sf)
	if not sb then return end
	local modern = IsModern()
	local thumb = sb.GetThumbTexture and sb:GetThumbTexture()
	if not sb.ssTrack then
		sb.ssTrack = sb:CreateTexture(nil, "BACKGROUND", nil, 7)
		sb.ssTrack:SetPoint("TOP", sb, "TOP", 0, 14)
		sb.ssTrack:SetPoint("BOTTOM", sb, "BOTTOM", 0, -14)
		sb.ssTrack:SetWidth(6)
		sb.ssTrack:SetColorTexture(1, 1, 1, 0.06)
		if thumb then
			sb.ssThumb = sb:CreateTexture(nil, "OVERLAY")
			sb.ssThumb:SetPoint("TOP", thumb, "TOP", 0, -2)
			sb.ssThumb:SetPoint("BOTTOM", thumb, "BOTTOM", 0, 2)
			sb.ssThumb:SetWidth(6)
			sb.ssThumb:SetColorTexture(0.40, 0.80, 1, 0.75)
		end
		sb.ssArt = {}
		for _, r in ipairs({ sb:GetRegions() }) do
			if r ~= thumb and r ~= sb.ssTrack and r ~= sb.ssThumb then sb.ssArt[#sb.ssArt + 1] = r end
		end
		sb.ssButtons = {}
		for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton", "Back", "Forward" }) do
			if sb[k] then sb.ssButtons[#sb.ssButtons + 1] = sb[k] end
		end
		for _, c in ipairs({ sb:GetChildren() }) do
			if c.GetObjectType and c:GetObjectType() == "Button" then
				local dup
				for _, x in ipairs(sb.ssButtons) do if x == c then dup = true end end
				if not dup then sb.ssButtons[#sb.ssButtons + 1] = c end
			end
		end
	end
	for _, r in ipairs(sb.ssArt) do r:SetAlpha(modern and 0 or 1) end
	for _, btn in ipairs(sb.ssButtons) do btn:SetAlpha(modern and 0 or 1); btn:EnableMouse(not modern) end
	if thumb then thumb:SetAlpha(modern and 0 or 1) end
	sb.ssTrack:SetShown(modern)
	if sb.ssThumb then sb.ssThumb:SetShown(modern) end
end

local function NewScrollFrame(parent)
	local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	allScrolls[#allScrolls + 1] = sf
	pcall(SkinScroll, sf)
	return sf
end

local function Button(parent, text, w, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w or 120, 22)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	allButtons[#allButtons + 1] = b
	return b
end

-- Tooltip for gear you are wearing. Without this, "always compare items" shows the same item twice.
-- Call after SetOwner; the game clears the flag when the tooltip hides.
local function ShowWornItem(slot)
	if GameTooltip_SuppressAutomaticCompareItem then GameTooltip_SuppressAutomaticCompareItem(GameTooltip) end
	GameTooltip:SetInventoryItem("player", slot)
end

local function Tip(widget, title, body)
	widget:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		if body then GameTooltip:AddLine(body, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A dropdown: click the button, pick from the list that opens under it.
-- One list frame is shared by every dropdown; clicking anywhere else closes it.
local menu, catcher
local function CloseMenu()
	if menu then menu:Hide() end
	if catcher then catcher:Hide() end
end

local function OpenMenu(owner, list, cur, onPick)
	if not menu then
		catcher = CreateFrame("Button", nil, UIParent)
		catcher:SetAllPoints(UIParent)
		catcher:SetFrameStrata("FULLSCREEN_DIALOG")
		catcher:RegisterForClicks("AnyUp")
		catcher:SetScript("OnClick", CloseMenu)
		menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
		menu:SetFrameStrata("FULLSCREEN_DIALOG")
		menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
		menu:SetClampedToScreen(true)
		if menu.SetBackdrop then
			menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
			menu:SetBackdropColor(0.08, 0.08, 0.10, 0.97)
			menu:SetBackdropBorderColor(0.40, 0.40, 0.45, 1)
		end
		menu:EnableMouse(true)
		menu.rows = {}
		menu:SetScript("OnHide", function() if catcher then catcher:Hide() end end)
	end
	local rowH, w = 20, owner:GetWidth()
	for i, c in ipairs(list) do
		local r = menu.rows[i]
		if not r then
			r = CreateFrame("Button", nil, menu)
			r:SetHeight(rowH)
			r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.12)
			r.sel = r:CreateTexture(nil, "BACKGROUND"); r.sel:SetAllPoints(); r.sel:SetColorTexture(0.10, 0.28, 0.40, 1)
			r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			r.text:SetPoint("LEFT", 8, 0); r.text:SetPoint("RIGHT", -8, 0); r.text:SetJustifyH("LEFT")
			menu.rows[i] = r
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 1, -1 - (i - 1) * rowH)
		r:SetPoint("TOPRIGHT", -1, -1 - (i - 1) * rowH)
		r.text:SetText(c.label)
		r.sel:SetShown(c.id == cur)
		r:SetScript("OnClick", function() CloseMenu(); onPick(c.id) end)
		r:Show()
	end
	for i = #list + 1, #menu.rows do menu.rows[i]:Hide() end
	menu:SetSize(w, #list * rowH + 2)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
	catcher:Show()
	menu:Show()
end

local function Cycler(parent, label, w, choices, get, set)
	local b = Button(parent, "", w)
	local arrow = b:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
	arrow:SetSize(18, 18)
	arrow:SetPoint("RIGHT", -3, 0)
	function b:Update()
		local list, cur = choices(), get()
		local text = "?"
		for _, c in ipairs(list) do if c.id == cur then text = c.short or c.label end end
		self:SetText(label .. ": " .. text)
	end
	b:SetScript("OnClick", function(self)
		if menu and menu:IsShown() and menu.owner == self then CloseMenu() return end
		local list = choices()
		if #list == 0 then return end
		OpenMenu(self, list, get(), function(id) set(id); self:Update() end)
		menu.owner = self
	end)
	b:HookScript("OnHide", function(self) if menu and menu.owner == self then CloseMenu() end end)
	return b
end

local function ScrollBox(parent, w, h)
	local sf = NewScrollFrame(parent)
	sf:SetSize(w, h)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(w, 1)
	sf:SetScrollChild(child)
	sf.child = child
	local bg = sf:CreateTexture(nil, "BACKGROUND")
	bg:SetPoint("TOPLEFT", -4, 4)
	bg:SetPoint("BOTTOMRIGHT", 24, -4)
	bg:SetColorTexture(0, 0, 0, 0.35)
	return sf
end

-- A scroll box that holds one long text.
local function TextBox(parent, w, h)
	local sf = ScrollBox(parent, w, h)
	local fs = Text(sf.child, "GameFontHighlightSmall", "", w - 8)
	fs:SetPoint("TOPLEFT", 4, -4)
	fs:SetSpacing(2)
	function sf:SetText(t)
		fs:SetText(t)
		sf.child:SetHeight(fs:GetStringHeight() + 12)
		sf:SetVerticalScroll(0)
	end
	return sf
end

local function Pool(create)
	local p = { items = {}, used = 0 }
	function p:Reset() for _, it in ipairs(self.items) do it:Hide() end self.used = 0 end
	function p:Get()
		self.used = self.used + 1
		local it = self.items[self.used]
		if not it then it = create(); self.items[self.used] = it end
		it:Show()
		return it
	end
	return p
end

-- Summary cards: a numbered badge, a short title, one plain sentence, and a row of item icons.
local SEV = {
	red = { 1, 0.31, 0.31 }, orange = { 1, 0.6, 0.19 }, green = { 0.25, 0.9, 0.25 }, blue = { 0.4, 0.8, 1 },
}
local SLOT_TOKENS = {
	[1] = "HeadSlot", [2] = "NeckSlot", [3] = "ShoulderSlot", [5] = "ChestSlot", [6] = "WaistSlot", [7] = "LegsSlot",
	[8] = "FeetSlot", [9] = "WristSlot", [10] = "HandsSlot", [11] = "Finger0Slot", [12] = "Finger1Slot",
	[13] = "Trinket0Slot", [14] = "Trinket1Slot", [15] = "BackSlot", [16] = "MainHandSlot",
	[17] = "SecondaryHandSlot", [18] = "RangedSlot",
}

-- Icon of what is in a slot, or the empty-slot picture.
local function SlotIcon(id)
	local tex = GetInventoryItemTexture and GetInventoryItemTexture("player", id)
	if tex then return tex end
	local tok = SLOT_TOKENS[id]
	if tok and GetInventorySlotInfo then
		local ok, _, empty = pcall(GetInventorySlotInfo, tok)
		if ok and empty then return empty end
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function SlotQualityColor(id)
	local q = GetInventoryItemQuality and GetInventoryItemQuality("player", id)
	if q then
		if C_Item and C_Item.GetItemQualityColor then
			local r, g, b = C_Item.GetItemQualityColor(q)
			if r then return { r, g, b } end
		end
		local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
		if c then return { c.r, c.g, c.b } end
	end
	return { 0.3, 0.3, 0.3 }
end

local function CardBox(parent, w, h)
	local sf = NewScrollFrame(parent)
	sf:SetSize(w, h)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(w, 1)
	sf:SetScrollChild(child)
	local cw = w - 6
	local TILE_W, TILE_H = 72, 62
	local perRow = max(1, floor((cw - 46) / TILE_W))

	local cards = Pool(function()
		local c = CreateFrame("Frame", nil, child)
		c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints(); c.bg:SetColorTexture(1, 1, 1, 0.05)
		c.stripe = c:CreateTexture(nil, "BORDER"); c.stripe:SetPoint("TOPLEFT"); c.stripe:SetPoint("BOTTOMLEFT"); c.stripe:SetWidth(3)
		c.badge = c:CreateTexture(nil, "ARTWORK"); c.badge:SetSize(24, 24); c.badge:SetPoint("TOPLEFT", 10, -8)
		c.num = c:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); c.num:SetPoint("CENTER", c.badge, "CENTER", 0, 0)
		c.title = c:CreateFontString(nil, "OVERLAY", "GameFontNormal"); c.title:SetPoint("TOPLEFT", 44, -8)
		c.title:SetJustifyH("LEFT"); c.title:SetWidth(cw - 54)
		c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -4)
		c.text:SetJustifyH("LEFT"); c.text:SetWidth(cw - 54); c.text:SetSpacing(2)
		return c
	end)
	local tiles = Pool(function()
		local t = CreateFrame("Button", nil, child)
		t:SetSize(TILE_W - 4, TILE_H - 2)
		t.border = t:CreateTexture(nil, "BACKGROUND"); t.border:SetSize(34, 34); t.border:SetPoint("TOP", 0, 0)
		t.icon = t:CreateTexture(nil, "ARTWORK"); t.icon:SetSize(32, 32); t.icon:SetPoint("CENTER", t.border)
		t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		t.label = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); t.label:SetPoint("TOP", t.border, "BOTTOM", 0, -2)
		t.label:SetWidth(TILE_W - 2); t.label:SetWordWrap(false)
		t.value = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); t.value:SetPoint("TOP", t.label, "BOTTOM", 0, -1)
		t.value:SetWidth(TILE_W - 2); t.value:SetWordWrap(false)
		t:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if self.slot and GetInventoryItemLink("player", self.slot) then
				ShowWornItem(self.slot)
			else
				GameTooltip:SetText(self.label:GetText() or "", 1, 1, 1)
				GameTooltip:AddLine("Nothing equipped here.", nil, nil, nil, true)
			end
			GameTooltip:Show()
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return t
	end)

	-- One line per item: icon, then text (for "slot: best enchant").
	local ROW_H = 30
	local rowsPool = Pool(function()
		local r = CreateFrame("Button", nil, child)
		r:SetHeight(ROW_H - 2)
		r.border = r:CreateTexture(nil, "BACKGROUND"); r.border:SetSize(26, 26); r.border:SetPoint("LEFT", 0, 0)
		r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(24, 24); r.icon:SetPoint("CENTER", r.border)
		r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); r.text:SetPoint("LEFT", r.border, "RIGHT", 8, 0)
		r.text:SetPoint("RIGHT", r, "RIGHT", -4, 0); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
		r:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if self.slot and GetInventoryItemLink("player", self.slot) then ShowWornItem(self.slot)
			else GameTooltip:SetText(self.text:GetText() or "", 1, 1, 1) end
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return r
	end)

	-- list: { { sev=, title=, text=, items = { { slot=, label=, value= } }, rows = { { slot=, text= } } } }
	function sf:SetCards(list)
		cards:Reset(); tiles:Reset(); rowsPool:Reset()
		local y = -2
		for i, d in ipairs(list) do
			local c = cards:Get()
			local col = SEV[d.sev] or SEV.blue
			c:ClearAllPoints(); c:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y); c:SetWidth(cw)
			c.stripe:SetColorTexture(col[1], col[2], col[3], 1)
			c.badge:SetColorTexture(col[1] * 0.45, col[2] * 0.45, col[3] * 0.45, 1)
			c.num:SetText(i); c.num:SetTextColor(1, 1, 1)
			c.title:SetText(d.title); c.title:SetTextColor(col[1], col[2], col[3])
			c.text:SetText(d.text or "")
			local hgt = 8 + c.title:GetStringHeight()
			if d.text and d.text ~= "" then hgt = hgt + 4 + c.text:GetStringHeight() end
			hgt = max(hgt, 32)
			if d.items and #d.items > 0 then
				local top = hgt + 8
				for k, it in ipairs(d.items) do
					local t = tiles:Get()
					t:SetFrameLevel(c:GetFrameLevel() + 2)
					local row, colI = floor((k - 1) / perRow), (k - 1) % perRow
					t:ClearAllPoints()
					t:SetPoint("TOPLEFT", c, "TOPLEFT", 44 + colI * TILE_W, -(top + row * TILE_H))
					local filled = GetInventoryItemLink("player", it.slot) ~= nil
					t.icon:SetTexture(SlotIcon(it.slot))
					t.icon:SetDesaturated(not filled); t.icon:SetAlpha(filled and 1 or 0.6)
					local q = SlotQualityColor(it.slot)
					t.border:SetColorTexture(q[1], q[2], q[3], filled and 1 or 0.4)
					t.label:SetText(it.label or "")
					t.value:SetText(it.value or "")
					t.slot = it.slot
				end
				hgt = top + ceil(#d.items / perRow) * TILE_H
			end
			if d.rows and #d.rows > 0 then
				local top = hgt + 6
				for k, it in ipairs(d.rows) do
					local r = rowsPool:Get()
					r:SetFrameLevel(c:GetFrameLevel() + 2)
					r:ClearAllPoints()
					r:SetPoint("TOPLEFT", c, "TOPLEFT", 44, -(top + (k - 1) * ROW_H))
					r:SetPoint("RIGHT", c, "RIGHT", -6, 0)
					local filled = GetInventoryItemLink("player", it.slot) ~= nil
					r.icon:SetTexture(SlotIcon(it.slot))
					r.icon:SetDesaturated(not filled)
					local q = SlotQualityColor(it.slot)
					r.border:SetColorTexture(q[1], q[2], q[3], filled and 1 or 0.4)
					r.text:SetText(it.text or "")
					r.slot = it.slot
				end
				hgt = top + #d.rows * ROW_H
			end
			hgt = hgt + 8
			c:SetHeight(hgt)
			y = y - hgt - 6
		end
		child:SetHeight(-y + 4)
		sf:SetVerticalScroll(0)
	end
	return sf
end

local function Num(v)
	if not v then return "-" end
	if math.abs(v) >= 10 then return format("%.1f", v) end
	return format("%.2f", v)
end

local function Colored(hex, s) return "|cff" .. hex .. s .. "|r" end
local GOLD, GREY, GREEN, RED, ORANGE, BLUE = "ffd100", "999999", "40ff40", "ff5050", "ff9930", "66ccff"

local function ClassText(class, s) return Colored(ns.ClassColor(class), s or class) end

local function SecretSafe(v)
	if v == nil then return nil end
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function Call(f, ...)
	if type(f) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(f, ...)
	if ok then return SecretSafe(a), SecretSafe(b), SecretSafe(c), SecretSafe(d) end
end

---------------------------------------------------------------------------------------------
-- Tab 1: Update
---------------------------------------------------------------------------------------------

local function BuildUpdatePage(page)
	local db = SixtySimPawnDB
	local W2 = 740

	local h1 = Text(page, "GameFontNormal", "Downloaded from SixtySim")
	h1:SetPoint("TOPLEFT", 16, -8)
	local dl = Text(page, nil, "", W2)
	dl:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -4)

	local h2 = Text(page, "GameFontNormal", "In Pawn now")
	h2:SetPoint("TOPLEFT", dl, "BOTTOMLEFT", 0, -14)
	local ap = Text(page, nil, "", W2)
	ap:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -4)

	local h4 = Text(page, "GameFontNormal", "Getting new data")
	h4:SetPoint("TOPLEFT", ap, "BOTTOMLEFT", 0, -14)
	local how = Text(page, nil, "Add-ons can't go online, so downloading happens outside the game. Double-click "
		.. Colored(GOLD, "Update.cmd") .. " in Interface\\AddOns\\60Scale\\Updater, then " .. Colored(GOLD, "/reload")
		.. " and press " .. Colored(GOLD, "Add New Pawn Scales") .. ". Until you press it, Pawn keeps the scales it has.", W2)
	how:SetPoint("TOPLEFT", h4, "BOTTOMLEFT", 0, -4)

	local function Report(ok, msg)
		ns.Print((ok and "" or "|cffff5050") .. msg .. (ok and "" or "|r"))
		page:Refresh()
	end

	StaticPopupDialogs["SSSCALE_ADD_NEW"] = {
		text = "Add new Pawn scales for every class from SixtySim?\n\nThis only ADDS SixtySim scales and UPDATES the ones this add-on added before. "
			.. "It never overrides, changes or deletes your own Pawn scales or any other scale.",
		button1 = "Add", button2 = CANCEL or "Cancel",
		OnAccept = function() Report(ns.AddNew()) end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	StaticPopupDialogs["SSSCALE_RESTORE"] = {
		text = "Restore Pawn to its original scales?\n\nThis removes every scale this add-on added and puts Pawn's tooltip checkboxes back the way they were. "
			.. "Your own Pawn scales are not touched. Add New Pawn Scales brings them back.",
		button1 = "Restore", button2 = CANCEL or "Cancel",
		OnAccept = function() Report(ns.RestoreOriginal()) end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}

	-- The button group, side by side at the bottom of the tab.
	local addNew = Button(page, "Add New Pawn Scales (all classes)", 240, function() StaticPopup_Show("SSSCALE_ADD_NEW") end)
	addNew:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 14, 10)
	Tip(addNew, "Add New Pawn Scales", "Adds SixtySim's scales for every class to Pawn and updates the ones added before. Your own Pawn scales are never touched.")

	local onlyNew = Button(page, "Use only New Scales in Tooltip", 220, function() Report(ns.UseOnlyMine()) end)
	onlyNew:SetPoint("LEFT", addNew, "RIGHT", 8, 0)
	Tip(onlyNew, "Use only New Scales in Tooltip", "Pawn tooltips show your class's new scales and nothing else: every other scale's checkbox is turned off, for this character.")

	local restore = Button(page, "Restore Original", 140, function() StaticPopup_Show("SSSCALE_RESTORE") end)
	restore:SetPoint("LEFT", onlyNew, "RIGHT", 8, 0)
	Tip(restore, "Restore Original", "Pawn back to how it was: the scales this add-on added are removed and the tooltip checkboxes are put back.")

	local openPawn = Button(page, "Open Pawn", 100, function() if PawnUIShow then PawnUIShow() end end)
	openPawn:SetPoint("LEFT", restore, "RIGHT", 8, 0)

	function page:Refresh()
		local d, a = ns.Data(), db.applied
		if d then
			dl:SetText(format("Data of %s, game build %s, engine %s. Downloaded %s.\n%s",
				Colored(GOLD, d.generated or "?"), d.game_build or "?", d.engine_commit or "?", d.downloaded_at or "?",
				d.tuning and Colored(GREY, d.tuning) or ""))
		else
			dl:SetText(Colored(RED, "Nothing downloaded yet: run Updater\\Update.cmd, then /reload."))
		end
		if a then
			local newer = d and d.generated and a.generated ~= d.generated
			local old = a.mode ~= "forever"
			ap:SetText(format("%d SixtySim scales, data of %s, added %s.%s%s", #a.builds, Colored(GOLD, a.generated or "?"),
				a.applied_at or "?",
				newer and Colored(ORANGE, "\nNewer data is downloaded: press Add New Pawn Scales to use it.") or "",
				old and Colored(ORANGE, "\nThese were added with the old \"copy of the website\" setting, which scores crit, hit and haste far too low: press Add New Pawn Scales to fix them.") or ""))
		elseif db.restored then
			ap:SetText(Colored(GREY, "Pawn has its original scales only (you pressed Restore Original)."))
		else
			ap:SetText(Colored(GREY, "No SixtySim scales in Pawn yet: press Add New Pawn Scales."))
		end
		onlyNew:SetEnabled(a ~= nil)
	end
end

---------------------------------------------------------------------------------------------
-- Tab 2: Visualizer
---------------------------------------------------------------------------------------------

local GROUPS = {
	{ per = "point", title = "Per point" },
	{ per = "1 %", title = "Per 1 %" },
	{ per = "1 weapon DPS", title = "Per 1 weapon DPS" },
}

local function BuildVisualPage(page)
	local filter = "class"   -- class | all | other
	local view = "sixtysim"  -- sixtysim | pawn
	local selected            -- { kind = "sixtysim", build = b } or { kind = "pawn", name = scaleName }
	local base                -- stat chosen as 1

	local filterBtn = Cycler(page, "List", 230, function()
		return { { id = "class", label = "Your class" }, { id = "all", label = "All spec scales from sixtysim.com", short = "All specs (sixtysim.com)" }, { id = "other", label = "Your other Pawn scales" } }
	end, function() return filter end, function(v) filter = v; selected = nil; page:Refresh() end)
	filterBtn:SetPoint("TOPLEFT", 12, -4)

	local list = ScrollBox(page, 206, 440)
	list:SetPoint("TOPLEFT", filterBtn, "BOTTOMLEFT", 4, -10)

	local listPool = Pool(function()
		local b = CreateFrame("Button", nil, list.child)
		b:SetSize(204, 18)
		b.text = Text(b, "GameFontHighlightSmall", "", 200)
		b.text:SetPoint("LEFT", 4, 0)
		b.text:SetWordWrap(false)
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.12)
		b.sel = b:CreateTexture(nil, "BACKGROUND")
		b.sel:SetAllPoints()
		b.sel:SetColorTexture(0.4, 0.8, 1, 0.25)
		return b
	end)

	local title = Text(page, "GameFontNormalLarge", "", 520)
	title:SetPoint("TOPLEFT", 250, -6)
	local sub = Text(page, nil, "", 520)
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

	local viewBtn = Cycler(page, "Show", 230, function()
		if selected and selected.kind == "sixtysim" then
			return { { id = "sixtysim", label = "SixtySim's stats" }, { id = "pawn", label = "Values in Pawn" } }
		end
		return { { id = "pawn", label = "Values in Pawn" } }
	end, function() return (selected and selected.kind == "sixtysim") and view or "pawn" end,
		function(v) view = v; base = nil; page:Draw() end)
	viewBtn:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -6)

	local hint = Text(page, nil, Colored(GREY, "Click a stat to make it the base (= 1)."), 280)
	hint:SetPoint("LEFT", viewBtn, "RIGHT", 10, 0)

	local bars = ScrollBox(page, 500, 372)
	bars:SetPoint("TOPLEFT", viewBtn, "BOTTOMLEFT", 2, -10)

	local headPool = Pool(function()
		local fs = Text(bars.child, "GameFontNormal", "")
		return fs
	end)
	local rowPool = Pool(function()
		local r = CreateFrame("Button", nil, bars.child)
		r:SetSize(496, 18)
		r.name = Text(r, "GameFontHighlightSmall", "", 140)
		r.name:SetPoint("LEFT", 2, 0)
		r.name:SetWordWrap(false)
		r.barBg = r:CreateTexture(nil, "BACKGROUND")
		r.barBg:SetPoint("LEFT", 146, 0)
		r.barBg:SetSize(250, 12)
		r.barBg:SetColorTexture(1, 1, 1, 0.06)
		r.bar = r:CreateTexture(nil, "ARTWORK")
		r.bar:SetPoint("LEFT", r.barBg, "LEFT", 0, 0)
		r.bar:SetHeight(12)
		r.val = Text(r, "GameFontHighlightSmall", "", 90)
		r.val:SetPoint("LEFT", r.barBg, "RIGHT", 6, 0)
		local hl = r:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.08)
		r:SetScript("OnClick", function(self) base = self.stat; page:Draw() end)
		r:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.label, 1, 1, 1)
			GameTooltip:AddLine(format("Weight %s (%s)", Num(self.raw), self.per or "point"), nil, nil, nil, true)
			if self.pawn then GameTooltip:AddLine("Pawn stat: " .. self.pawn, 0.6, 0.6, 0.6) end
			GameTooltip:AddLine("Click: make this the base.", 0.4, 0.8, 1)
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return r
	end)

	-- Rows to draw: { stat, label, weight, per, pawn }
	local function Entries()
		local out = {}
		if not selected then return out end
		if selected.kind == "sixtysim" and view == "sixtysim" then
			for stat, w in pairs(selected.build.raw) do
				local name, per = ns.StatInfo(stat)
				if selected.build.hitPast and stat:find("HitPercent$") then name = name .. ", below cap" end
				out[#out + 1] = { stat = stat, label = name, w = w, per = per }
			end
			if selected.build.hitPast then out[#out + 1] = { stat = "hitPast", label = "Hit, past cap", w = selected.build.hitPast, per = "1 %", hit = true } end
		else
			local values
			if selected.kind == "sixtysim" then
				values = selected.build.values
			else
				local s = PawnCommon.Scales[selected.name]
				values = s and s.Values or {}
			end
			for stat, w in pairs(values) do
				local two = stat == "HitRating" and selected.kind == "sixtysim" and selected.build.hitPast
				out[#out + 1] = { stat = stat, label = two and "HitRating, below cap" or stat, w = w, per = "point", pawn = stat }
				if two then out[#out + 1] = { stat = "hitPast", label = "HitRating, past cap", w = two, per = "point", pawn = stat, hit = true } end
			end
		end
		return out
	end

	local function DefaultBase(entries)
		if selected.kind == "sixtysim" and view == "sixtysim" then
			for _, e in ipairs(entries) do if e.label == selected.build.ref then return e.stat end end
		end
		local best, bestW
		for _, e in ipairs(entries) do
			if e.per == "point" and e.w == 1 and not e.hit then return e.stat end
			if e.per == "point" and not e.hit and (not bestW or e.w > bestW) then best, bestW = e.stat, e.w end
		end
		return best
	end

	function page:Draw()
		headPool:Reset(); rowPool:Reset()
		viewBtn:Update()
		if not selected then
			title:SetText(Colored(GREY, "Pick a scale on the left"))
			sub:SetText("")
			bars.child:SetHeight(1)
			return
		end
		local entries = Entries()
		local byStat = {}
		for _, e in ipairs(entries) do byStat[e.stat] = e end
		if not base or not byStat[base] then base = DefaultBase(entries) end
		local baseE = byStat[base]
		local baseW = baseE and baseE.w ~= 0 and baseE.w or 1

		if selected.kind == "sixtysim" then
			local b, a = selected.build, SixtySimPawnDB.applied
			title:SetText(ClassText(b.class, b.name))
			sub:SetText(format("%s, %s (%s), data of %s.  Base: %s = 1",
				ns.FightLabel(a.fight), b.race or "?", b.faction or "?", a.generated or "?",
				Colored(GOLD, baseE and baseE.label or "?")))
		else
			local s = PawnCommon.Scales[selected.name]
			title:SetText((s and s.LocalizedName) or selected.name)
			sub:SetText("Base: " .. Colored(GOLD, baseE and baseE.label or "?") .. " = 1")
		end

		local y = -4
		for _, g in ipairs(GROUPS) do
			local rows = {}
			for _, e in ipairs(entries) do
				local per = e.per
				if per ~= "1 %" and per ~= "1 weapon DPS" then per = "point" end
				if per == g.per then rows[#rows + 1] = e end
			end
			if #rows > 0 then
				table.sort(rows, function(x, z) return x.w > z.w end)
				local maxAbs = 0
				for _, e in ipairs(rows) do maxAbs = max(maxAbs, math.abs(e.w / baseW)) end
				if maxAbs == 0 then maxAbs = 1 end
				local h = headPool:Get()
				h:ClearAllPoints()
				h:SetPoint("TOPLEFT", 2, y)
				h:SetText(g.title .. (g.per ~= "point" and Colored(GREY, "   (how many base points one of these is worth)") or ""))
				y = y - 18
				for _, e in ipairs(rows) do
					local r = rowPool:Get()
					r:ClearAllPoints()
					r:SetPoint("TOPLEFT", 0, y)
					local rel = e.w / baseW
					r.stat, r.label, r.raw, r.per, r.pawn = e.stat, e.label, e.w, e.per, e.pawn
					r.name:SetText(e.stat == base and Colored(GOLD, e.label) or e.label)
					local len = max(1, 250 * math.abs(rel) / maxAbs)
					r.bar:SetWidth(len)
					if e.stat == base then r.bar:SetColorTexture(1, 0.82, 0, 0.9)
					elseif rel < 0 then r.bar:SetColorTexture(1, 0.3, 0.3, 0.85)
					else r.bar:SetColorTexture(0.4, 0.8, 1, 0.85) end
					r.val:SetText(e.stat == base and Colored(GOLD, "1  (base)") or ("x " .. Num(rel)))
					y = y - 19
				end
				y = y - 8
			end
		end
		bars.child:SetHeight(-y + 10)
	end

	function page:Refresh()
		filterBtn:Update()
		listPool:Reset()
		local items = {}
		if filter == "other" then
			if PawnCommon and PawnCommon.Scales then
				for name, s in pairs(PawnCommon.Scales) do
					if s.Provider ~= ns.PROVIDER and s.Values and next(s.Values) then
						items[#items + 1] = { kind = "pawn", name = name, label = (s.Header and (s.Header .. ": ") or "") .. (s.LocalizedName or name) }
					end
				end
			end
			table.sort(items, function(x, z) return x.label < z.label end)
		else
			for _, b in ipairs(ns.BuildsOfClass(filter == "class" and ns.PlayerClass() or nil)) do
				items[#items + 1] = { kind = "sixtysim", build = b, label = ClassText(b.class, b.name) }
			end
			-- After an Apply the selected build object is stale: point it at the new one.
			if selected and selected.kind == "sixtysim" then
				local fresh = ns.AppliedBuild(selected.build.key)
				if fresh then selected.build = fresh else selected = nil end
			end
		end
		local y = -2
		for _, it in ipairs(items) do
			local btn = listPool:Get()
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", 0, y)
			btn.text:SetText(it.label)
			local isSel = selected and selected.kind == it.kind and
				((it.kind == "sixtysim" and selected.build.key == it.build.key) or (it.kind == "pawn" and selected.name == it.name))
			btn.sel:SetShown(isSel and true or false)
			btn:SetScript("OnClick", function()
				selected = it; base = nil
				if it.kind == "pawn" then view = "pawn" end
				page:Refresh()
			end)
			y = y - 18
		end
		list.child:SetHeight(-y + 4)
		if not selected and items[1] then
			local detect = ns.DetectBuild()
			for _, it in ipairs(items) do if it.build and it.build.key == detect then selected = it end end
			selected = selected or items[1]
			return page:Refresh()
		end
		if #items == 0 then
			title:SetText(Colored(GREY, filter == "other" and "You have no other Pawn scales with values." or "No SixtySim scales in Pawn yet (Scale Updater tab: Add New Pawn Scales)."))
			sub:SetText("")
		end
		page:Draw()
	end
end

---------------------------------------------------------------------------------------------
-- Tab 3: Character
---------------------------------------------------------------------------------------------

-- What one point of a stat costs an item, next to one point of a main stat (classic item
-- budget). Used to rank "On new gear, look for" by what an item actually gives you.
local BUDGET_COST = {
	StatStrength = 1, StatAgility = 1, StatStamina = 1, StatIntellect = 1, StatSpirit = 1,
	StatMP5 = 2.5, StatAttackPower = 0.5, StatRangedAttackPower = 0.4, StatFeralAttackPower = 0.25,
	StatSpellDamage = 0.86, StatHealingPower = 0.45, StatSpellPiercing = 0.8,
	StatArcaneDamage = 0.7, StatFireDamage = 0.7, StatFrostDamage = 0.7, StatNatureDamage = 0.7,
	StatShadowDamage = 0.7, StatHolyDamage = 0.7, StatDefenseRating = 1.2, StatBonusArmor = 0.07,
}

local SLOTS = {
	{ 1, "Head", 1 }, { 2, "Neck", 0.5625 }, { 3, "Shoulder", 0.75 }, { 15, "Back", 0.5625 }, { 5, "Chest", 1 },
	{ 9, "Wrist", 0.5625 }, { 10, "Hands", 0.75 }, { 6, "Waist", 0.75 }, { 7, "Legs", 1 }, { 8, "Feet", 0.75 },
	{ 11, "Ring 1", 0.5625 }, { 12, "Ring 2", 0.5625 }, { 13, "Trinket 1", 0.7 }, { 14, "Trinket 2", 0.7 },
	{ 16, "Main hand", 1 }, { 17, "Off hand", 0.45 }, { 18, "Ranged", 0.32 },
}
local ENCHANTABLE = { [1] = true, [2] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true }
-- Slot names on SixtySim's gear pages, where they differ from ours.
local PAGE_SLOT = { [11] = "Finger 1", [12] = "Finger 2" }

-- From SixtySim's list for a slot: the enchant that fits the item worn (2H or one-hand weapon,
-- shield or not), and one alternative if there is one. A two-hander takes 2H enchants first, then
-- plain "Enchant Weapon" ones (SixtySim's own two-hand builds use those).
local function PickEnchant(list, loc)
	if type(list) ~= "table" or #list ==0 then return nil end
	local fits, plain = {}, {}
	for _, name in ipairs(list) do
		local twoHand, shield = name:find("2H") ~= nil, name:find("Shield") ~= nil
		local ok = true
		if loc and loc ~= "INVTYPE_2HWEAPON" and twoHand then ok = false end
		if loc == "INVTYPE_SHIELD" and name:find("Weapon") then ok = false end
		if loc and loc ~= "INVTYPE_SHIELD" and shield then ok = false end
		if ok then
			local t = (loc == "INVTYPE_2HWEAPON" and not twoHand) and plain or fits
			t[#t + 1] = name
		end
	end
	for _, name in ipairs(plain) do fits[#fits + 1] = name end
	if #fits == 0 then return nil end
	return fits[1], fits[2]
end

local function ShortEnchant(name) return (name:gsub("^Enchant ", "")) end

local function Role(b)
	local k = b.key
	if b.ref == "Healing power" or k:find("healer") or k:find("^resto") or k:find("^holy") or k:find("disc_") then return "healer" end
	if k:find("prot") or k:find("bear") then return "tank" end
	if b.ref == "Spell damage" then return "caster" end
	return "physical"
end

local function BestSchool(f)
	local best = 0
	for i = 2, 7 do
		local v = Call(f, i)
		if v and v > best then best = v end
	end
	return best
end

local function PlayerStats()
	local s = {}
	s.sp = GetSpellBonusDamage and BestSchool(GetSpellBonusDamage) or nil
	s.heal = Call(GetSpellBonusHealing)
	s.scrit = GetSpellCritChance and BestSchool(GetSpellCritChance) or nil
	s.shit = ns.SheetHit(true) -- nil when the game hides it: then no hit card, instead of a false "0%"
	s.shaste = Call(UnitSpellHaste, "player")
	local base, pos, neg = Call(UnitAttackPower, "player")
	s.ap = base and (base + (pos or 0) + (neg or 0)) or nil
	local rb, rp, rn = Call(UnitRangedAttackPower, "player")
	s.rap = rb and (rb + (rp or 0) + (rn or 0)) or nil
	s.crit = Call(GetCritChance)
	s.rcrit = Call(GetRangedCritChance)
	s.hit = ns.SheetHit(false)
	s.haste = Call(GetMeleeHaste)
	for i, key in ipairs({ "str", "agi", "sta", "int", "spi" }) do s[key] = select(2, Call(UnitStat, "player", i)) end
	s.armor = select(2, Call(UnitArmor, "player"))
	s.dodge = Call(GetDodgeChance)
	s.parry = Call(GetParryChance)
	s.block = Call(GetBlockChance)
	local regen = Call(GetManaRegen)
	s.mp5 = regen and floor(regen * 5) or nil
	return s
end

local function Bar(have, cap)
	local n = 20
	local filled = min(n, floor(n * have / cap + 0.5))
	return Colored(have >= cap and GREEN or ORANGE, strrep("=", filled)) .. Colored(GREY, strrep("-", n - filled))
end

local function BuildCharPage(page)
	local buildKey

	local buildBtn = Cycler(page, "Build", 360, function()
		local list = {}
		for _, b in ipairs(ns.BuildsOfClass(ns.PlayerClass())) do list[#list + 1] = { id = b.key, label = b.name } end
		return list
	end, function() return buildKey end, function(v)
		buildKey = v
		SixtySimPawnCharDB.build = v
		SixtySimPawnCharDB.buildDetected = ns.DetectBuild()
		ns.UpdateHit()
		page:Draw()
	end)
	buildBtn:SetPoint("TOPLEFT", 16, -4)

	local detected = Text(page, nil, "", 300)
	detected:SetPoint("LEFT", buildBtn, "RIGHT", 10, 0)

	local refresh = Button(page, "Refresh", 80, function() page:Draw() end)
	refresh:SetPoint("TOPRIGHT", page, "TOPRIGHT", -16, -4)

	-- Gear Issue on the left, Enchant Issue on the right, as tall as the page allows.
	local COL_W, TALL, SHORT = 350, 512, 352
	local h2 = Text(page, "GameFontNormal", "Gear Issue")
	h2:SetPoint("TOPLEFT", 16, -38)
	local gearIssue = CardBox(page, COL_W, TALL)
	gearIssue:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -6)

	local h3 = Text(page, "GameFontNormal", "Enchant Issue")
	h3:SetPoint("TOPLEFT", 400, -38)
	local enchantIssue = CardBox(page, COL_W, TALL)
	enchantIssue:SetPoint("TOPLEFT", h3, "BOTTOMLEFT", 0, -6)

	-- "Your stats": hidden until the button is pressed, then a summary along the bottom.
	local statsPanel = CreateFrame("Frame", nil, page)
	statsPanel:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 16, 38)
	statsPanel:SetSize(756, 150)
	local spBg = statsPanel:CreateTexture(nil, "BACKGROUND"); spBg:SetAllPoints(); spBg:SetColorTexture(0, 0, 0, 0.35)
	local statCols = {}
	for i = 1, 4 do
		local fs = Text(statsPanel, "GameFontHighlightSmall", "", 178)
		fs:SetPoint("TOPLEFT", 10 + (i - 1) * 186, -8)
		fs:SetSpacing(2)
		statCols[i] = fs
	end
	local stats = {}
	function stats:SetText(t)
		local lines = {}
		for line in (t .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
		-- Hit cap lines (from the first blank line on) go in the last column.
		local split = #lines + 1
		for i, line in ipairs(lines) do if line == "" then split = i break end end
		local per = max(1, ceil((split - 1) / 3))
		local cols = { {}, {}, {}, {} }
		for i = 1, split - 1 do local c = cols[min(3, ceil(i / per))]; c[#c + 1] = lines[i] end
		for i = split + 1, #lines do cols[4][#cols[4] + 1] = lines[i] end
		for i = 1, 4 do statCols[i]:SetText(table.concat(cols[i], "\n")) end
	end

	local statsBtn
	local function ShowStats(show)
		SixtySimPawnCharDB.showStats = show and true or nil
		statsPanel:SetShown(show)
		gearIssue:SetHeight(show and SHORT or TALL)
		enchantIssue:SetHeight(show and SHORT or TALL)
		statsBtn:SetText(show and "Hide my stats" or "Show my stats")
	end
	statsBtn = Button(page, "Show my stats", 140, function() ShowStats(not statsPanel:IsShown()) end)
	statsBtn:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 16, 8)
	Tip(statsBtn, "Your stats", "A summary of your current stats and hit cap, along the bottom.")
	page:HookScript("OnShow", function() ShowStats(SixtySimPawnCharDB.showStats) end)
	ShowStats(SixtySimPawnCharDB and SixtySimPawnCharDB.showStats)

	local function Count(cards)
		local n = 0
		for _, c in ipairs(cards) do n = n + (c.fix or 0) end
		return n
	end
	local function Heading(fs, name, n)
		fs:SetText(name .. "  " .. (n > 0 and Colored(ORANGE, format("%d to fix", n)) or Colored(GREEN, "all good")))
	end

	function page:Draw()
		buildBtn:Update()
		local b = buildKey and ns.AppliedBuild(buildKey)
		if not b then
			stats:SetText(""); enchantIssue:SetCards({})
			h2:SetText("Gear Issue"); h3:SetText("Enchant Issue")
			gearIssue:SetCards({ { sev = "orange", title = "No scales yet",
				text = "Press Add New Pawn Scales on the Scale Updater tab." } })
			return
		end
		local role = Role(b)
		local s = PlayerStats()
		local ref = strlower(b.ref or "base stat")

		-- Left: stats
		local L = {}
		local function Add(label, v, fmt) if v then L[#L + 1] = format("%-s  " .. Colored(GOLD, fmt or "%d"), label, v) end end
		if role == "caster" or role == "healer" then
			Add("Spell damage", s.sp)
			Add("Healing power", s.heal)
			Add("Spell crit", s.scrit, "%.2f%%")
			Add("Spell hit", s.shit, "%.2f%%")
			Add("Spell haste", s.shaste, "%.2f%%")
			Add("Intellect", s.int); Add("Spirit", s.spi); Add("Mana per 5 s", s.mp5)
		end
		if role == "physical" or role == "tank" then
			Add("Attack power", s.ap)
			if b.class == "Hunter" then Add("Ranged attack power", s.rap); Add("Ranged crit", s.rcrit, "%.2f%%") end
			Add("Crit", s.crit, "%.2f%%")
			Add("Hit", s.hit, "%.2f%%")
			Add("Attack speed", s.haste, "%.2f%%")
			Add("Strength", s.str); Add("Agility", s.agi)
		end
		Add("Stamina", s.sta)
		if role == "tank" then
			Add("Armor", s.armor); Add("Dodge", s.dodge, "%.2f%%"); Add("Parry", s.parry, "%.2f%%"); Add("Block", s.block, "%.2f%%")
		end
		local hitHave, hitCap, onGear
		if role ~= "healer" then hitHave, hitCap, onGear = ns.HitHave(b) end
		local hitBelow, _, hitIsPast = b.values.HitRating, ns.HitNow(b)
		if hitHave then
			L[#L + 1] = "\n" .. Colored(GOLD, "Hit cap") .. format("  %.1f%% of %d%%%s", hitHave, hitCap, onGear and " from gear" or "")
			L[#L + 1] = Bar(hitHave, hitCap)
			if b.hitPast and hitBelow then
				L[#L + 1] = format("+1%% below the cap: %s", Num(hitBelow)) .. (hitIsPast and "" or Colored(GREEN, "  (in Pawn now)"))
				L[#L + 1] = format("+1%% past the cap: %s", Num(b.hitPast)) .. (hitIsPast and Colored(GREEN, "  (in Pawn now)") or "")
			end
			L[#L + 1] = Colored(GREY, onGear and "17% for spells on a raid boss, less your hit talent."
				or "Raid boss (level 63): melee 8%, spell 17%.")
		end
		stats:SetText(table.concat(L, "\n"))

		-- Best stats of this build, for "look for" lines. Ranked by value per item-budget point, not
		-- per stat point: an item gives far more healing (or spell damage) than MP5 or Spirit.
		local points, pct = {}, {}
		for stat, w in pairs(b.raw) do
			local name, per = ns.StatInfo(stat)
			if w > 0.0005 then
				if per == "1 %" then pct[#pct + 1] = { name, w }
				elseif per == "point" and BUDGET_COST[stat] then points[#points + 1] = { name, w / BUDGET_COST[stat] } end
			end
		end
		table.sort(points, function(x, z) return x[2] > z[2] end)
		table.sort(pct, function(x, z) return x[2] > z[2] end)
		local hitCapped = hitHave and hitHave >= hitCap - 0.05

		-- Walk the equipped gear once.
		local scaleName = ns.ScaleName(b.key)
		local canScore = PawnGetItemData and PawnGetSingleValueFromItem and PawnCommon and PawnCommon.Scales[scaleName]
		local infoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
		local scored, empty, enchantRows, missing = {}, {}, {}, 0
		local bis = ns.BisEnchants(b.key)
		for _, slot in ipairs(SLOTS) do
			local id, slotName, budget = slot[1], slot[2], slot[3]
			if not (id == 18 and b.class ~= "Hunter") then
				local link = GetInventoryItemLink("player", id)
				if link then
					local value
					if canScore then
						local item = PawnGetItemData(link)
						if item then value = PawnGetSingleValueFromItem(item, scaleName) end
					end
					if value then scored[#scored + 1] = { id = id, slotName = slotName, score = value / budget, value = value, link = link } end
					local enchant = link:match("item:%d+:(%d*)")
					local hasEnchant = enchant and enchant ~= "" and enchant ~= "0"
					local loc = infoInstant and select(4, infoInstant(link))
					local enchantable = ENCHANTABLE[id]
					if id == 17 then
						enchantable = (loc == "INVTYPE_SHIELD" or loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND")
					end
					-- With SixtySim's enchant list, a slot counts only when SixtySim enchants it.
					local best, alt
					if bis then
						best, alt = PickEnchant(bis[PAGE_SLOT[id] or slotName], loc)
						-- A one-hander when SixtySim lists only 2H enchants: still say it is bare.
						enchantable = best ~= nil or (id == 16 and bis[slotName] ~= nil and #bis[slotName] > 0)
					end
					if enchantable then
						enchantRows[#enchantRows + 1] = { id = id, slotName = slotName, link = link, ok = hasEnchant, best = best, alt = alt }
						if not hasEnchant then missing = missing + 1 end
					end
				elseif id ~= 17 then
					empty[#empty + 1] = { slot = id, label = slotName }
				end
			end
		end
		table.sort(scored, function(x, z) return x.score < z.score end)

		-- Best stats in plain words (top 3), and what 1% of a % stat is worth.
		local bestNames = {}
		for i = 1, min(3, #points) do bestNames[#bestNames + 1] = points[i][1] end
		local function Worth(word)
			for _, p in ipairs(pct) do
				if strlower(p[1]):find(word) then return p[2] end
			end
		end

		-- Gear Issue: most urgent first. Red = fix now, orange = fix soon, green = fine, blue = tip.
		local G = {}
		if hitHave and not hitCapped then
			G[#G + 1] = { sev = "red", fix = 1, title = format("Hit too low: %.1f%% of %d%%%s", hitHave, hitCap, onGear and " from gear" or ""),
				text = format("Get %.1f%% more.", hitCap - hitHave) .. (b.hitPast and hitBelow
					and format(" +1%% is worth %s %s below the cap, %s past it.", Num(hitBelow), ref, Num(b.hitPast)) or "") }
		end
		if #empty > 0 then
			G[#G + 1] = { sev = "red", fix = #empty, title = format("%d empty slot%s", #empty, #empty > 1 and "s" or ""),
				text = "Put anything here: any item is an upgrade.", items = empty }
		end
		-- Flag a piece only when it is clearly behind the rest of your gear: its score for its slot
		-- is under 60% of your typical (median) piece. Even gear gets no card at all.
		if #scored >= 4 then
			local mid = #scored / 2
			local median = (#scored % 2 == 1) and scored[ceil(mid)].score or (scored[mid].score + scored[mid + 1].score) / 2
			local items = {}
			for i = 1, #scored do
				if #items < 3 and median > 0 and scored[i].score < median * 0.6 then
					items[#items + 1] = { slot = scored[i].id, label = scored[i].slotName, value = format("%.1f", scored[i].value) }
				end
			end
			if #items > 0 then
				G[#G + 1] = { sev = "orange", fix = #items, title = "Replace these first",
					text = "Much weaker than the rest of your gear (Pawn score below each).", items = items }
			end
		end
		if #bestNames > 0 then
			local crit = Worth("crit")
			G[#G + 1] = { sev = "blue", title = "On new gear, look for",
				text = table.concat(bestNames, "  >  ")
					.. (crit and format("\n+1%% crit on an item is worth %s %s.", Num(crit), ref) or "") }
		end
		if hitHave and hitCapped then
			G[#G + 1] = { sev = "green", title = format("Hit is capped (%.1f%%)", hitHave),
				text = (b.hitPast and b.hitPast >= 1 and hitBelow
					and format("More hit still helps, but less: +1%% is worth %s %s, not %s.", Num(b.hitPast), ref, Num(hitBelow))
					or "More hit does nothing: skip it on new gear.")
					.. (b.hitPast and not hitIsPast and "\nPawn keeps the full value until you can lose any one piece and stay capped." or "") }
		end
		if #G == 0 then G[1] = { sev = "green", title = "No gear issues", text = "Nothing to fix right now." } end
		Heading(h2, "Gear Issue", Count(G))
		gearIssue:SetCards(G)

		-- Enchant Issue
		local E = {}
		local missingItems, doneItems = {}, {}
		for _, r in ipairs(enchantRows) do
			local t = { slot = r.id, label = r.slotName }
			if r.best then
				t.text = Colored(GREY, r.slotName .. ":  ") .. Colored(r.ok and "ffffff" or GOLD, ShortEnchant(r.best))
					.. (r.alt and Colored(GREY, "  or " .. ShortEnchant(r.alt)) or "")
			else
				t.text = Colored(GREY, r.slotName .. ":  SixtySim lists only two-hander enchants")
			end
			if r.ok then doneItems[#doneItems + 1] = t else missingItems[#missingItems + 1] = t end
		end
		if #missingItems > 0 then
			local card = { sev = "red", fix = #missingItems, title = format("%d item%s not enchanted", #missingItems, #missingItems > 1 and "s" or "") }
			if bis then
				card.text = "Best enchant for each, from SixtySim:"
				card.rows = missingItems
			else
				card.text = #bestNames > 0 and ("Pick enchants with " .. table.concat(bestNames, ", ") .. ".") or "Enchant these."
				card.items = missingItems
			end
			E[#E + 1] = card
		end
		if #doneItems > 0 then
			local card = { sev = "green", title = format("%d item%s enchanted", #doneItems, #doneItems > 1 and "s" or "") }
			if bis then
				card.text = "If yours is not this one, it can be better:"
				card.rows = doneItems
			else
				card.text = "Nothing to do here."
				card.items = doneItems
			end
			E[#E + 1] = card
		end
		if #E == 0 then E[1] = { sev = "green", title = "Nothing to enchant", text = "No equipped item can take an enchant." } end
		Heading(h3, "Enchant Issue", Count(E))
		enchantIssue:SetCards(E)
	end

	function page:Refresh()
		local detect
		buildKey, detect = ns.CurrentBuild()
		if not (buildKey and ns.AppliedBuild(buildKey)) then
			local mine = ns.BuildsOfClass(ns.PlayerClass())
			buildKey = mine[1] and mine[1].key
		end
		local db = detect and ns.AppliedBuild(detect)
		detected:SetText(Colored(GREY, "Your talents point to: ") .. (db and db.name or Colored(ORANGE, "unknown (no talent points found)")))
		page:Draw()
	end
end

---------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------

local function ApplyStyle()
	local modern = IsModern()
	-- Blizzard's frame art (collected when the frame was made) goes away in Modern.
	for _, r in ipairs(frame.ssTemplateRegions) do r:SetShown(not modern) end
	for _, c in ipairs(frame.ssTemplateChildren) do c:SetShown(not modern) end
	for _, t in ipairs(frame.ssModern) do t:SetShown(modern) end
	for _, b in ipairs(allButtons) do SkinButton(b) end
	for _, sf in ipairs(allScrolls) do pcall(SkinScroll, sf) end
	frame.styleBtn:SetText(modern and "Style: Modern" or "Style: Classic")
end

local function Select(i)
	current = i
	for n, p in ipairs(pages) do p:SetShown(n == i) end
	for n, t in ipairs(tabs) do
		t.ssSelected = (n == i)
		if n == i then t:LockHighlight() else t:UnlockHighlight() end
		SkinButton(t)
	end
	pages[i]:Refresh()
end

local function Create()
	frame = CreateFrame("Frame", "SixtySimPawnFrame", UIParent, "BasicFrameTemplateWithInset")
	-- Remember what the template drew, so Modern can hide it.
	frame.ssTemplateRegions, frame.ssTemplateChildren = {}, {}
	for _, r in ipairs({ frame:GetRegions() }) do
		if r:GetObjectType() == "Texture" then tinsert(frame.ssTemplateRegions, r) end
	end
	for _, c in ipairs({ frame:GetChildren() }) do
		if c ~= frame.CloseButton and not (c.GetObjectType and c:GetObjectType() == "Button") then tinsert(frame.ssTemplateChildren, c) end
	end
	-- Modern: flat dark panel, thin border, title strip.
	frame.ssModern = {}
	local function Flat(layer, sub, r, g, b, a)
		local t = frame:CreateTexture(nil, layer, nil, sub)
		t:SetColorTexture(r, g, b, a)
		tinsert(frame.ssModern, t)
		return t
	end
	local edge = Flat("BACKGROUND", -2, 0.28, 0.28, 0.32, 1)
	edge:SetAllPoints()
	local bg = Flat("BACKGROUND", -1, 0.055, 0.055, 0.065, 0.97)
	bg:SetPoint("TOPLEFT", 1, -1)
	bg:SetPoint("BOTTOMRIGHT", -1, 1)
	local bar = Flat("BACKGROUND", 0, 0.11, 0.11, 0.13, 1)
	bar:SetPoint("TOPLEFT", 1, -1)
	bar:SetPoint("TOPRIGHT", -1, -1)
	bar:SetHeight(23)
	local accent = Flat("BACKGROUND", 1, 0.40, 0.80, 1, 0.9)
	accent:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
	accent:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
	accent:SetHeight(1)

	frame:SetSize(W, H)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetClampedToScreen(true)
	tinsert(UISpecialFrames, "SixtySimPawnFrame")

	local title = Text(frame, "GameFontHighlight", "60 Scale")
	title:SetPoint("TOP", 0, -5)
	local credit = Text(frame, "GameFontDisableSmall", "Stat weights: SixtySim (sixtysim.com)")
	credit:SetPoint("BOTTOMRIGHT", -12, 8)

	-- One switch for the look: Classic (Blizzard frames) or Modern (flat).
	local styleBtn = Button(frame, "Style: Classic", 112, function()
		SixtySimPawnDB.style = IsModern() and "classic" or "modern"
		ApplyStyle()
	end)
	styleBtn:SetHeight(18)
	styleBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -30, -3)
	Tip(styleBtn, "Window style", "Switch between Classic (Blizzard's frames) and Modern (flat, dark).")
	frame.styleBtn = styleBtn

	local names = { { "Scale Updater", 140 }, { "Stat Visualizer", 140 }, { "Character Gearing Analyzer", 210 } }
	local x = 12
	for i, n in ipairs(names) do
		local t = Button(frame, n[1], n[2], function() Select(i) end)
		t:SetPoint("TOPLEFT", x, -28)
		x = x + n[2] + 4
		tabs[i] = t
		local p = CreateFrame("Frame", nil, frame)
		p:SetPoint("TOPLEFT", 4, -56)
		p:SetPoint("BOTTOMRIGHT", -4, 24)
		p:Hide()
		pages[i] = p
	end
	BuildUpdatePage(pages[1])
	BuildVisualPage(pages[2])
	BuildCharPage(pages[3])

	-- Keep the Character tab current while it is open.
	local ev = CreateFrame("Frame", nil, frame)
	ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
	ev:RegisterUnitEvent("UNIT_STATS", "player")
	pcall(ev.RegisterEvent, ev, "CHARACTER_POINTS_CHANGED")
	local pending
	ev:SetScript("OnEvent", function()
		if pending or not (frame:IsShown() and current == 3) then return end
		pending = true
		C_Timer.After(0.5, function() pending = nil; if frame:IsShown() and current == 3 then pages[3]:Draw() end end)
	end)
	frame:SetScript("OnShow", function() Select(current) end)
	ApplyStyle()
end

function ns.Show(tab)
	if not frame then Create() end
	if tab then current = tab end
	frame:Show()
	Select(current)
end

function ns.Toggle()
	if frame and frame:IsShown() then frame:Hide() else ns.Show() end
end
