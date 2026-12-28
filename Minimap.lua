-- 60 Scale: the minimap button.
-- Icon: the game's own "Balance of Power" scale. Left-click opens the window, drag moves it
-- around the minimap, "/ssscale minimap" hides or shows it.

local ADDON, ns = ...

ns.MINIMAP_ICON = "Interface\\Icons\\Ability_Druid_BalanceofPower"

local button

local function Settings()
	SixtySimPawnDB.minimap = SixtySimPawnDB.minimap or { angle = 200 }
	return SixtySimPawnDB.minimap
end

local function Place()
	local angle = math.rad(Settings().angle or 200)
	local radius = (Minimap:GetWidth() / 2) + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function CursorAngle()
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	px, py = px / scale, py / scale
	local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
	return math.deg(atan2(py - my, px - mx))
end

local function Create()
	button = CreateFrame("Button", "SixtySimPawnMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(24, 24)
	bg:SetPoint("CENTER")

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ns.MINIMAP_ICON)
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER")
	icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	-- Round the square icon like other minimap buttons.
	if icon.AddMaskTexture and button.CreateMaskTexture then
		local mask = button:CreateMaskTexture()
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(icon)
		icon:AddMaskTexture(mask)
	end
	button.icon = icon

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(50, 50)
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" then
			if PawnUIShow then PawnUIShow() end
		else
			ns.Toggle()
		end
	end)
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			Settings().angle = CursorAngle()
			Place()
		end)
	end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("60 Scale", 1, 1, 1)
		GameTooltip:AddLine("Left-click: open or close the window", nil, nil, nil, true)
		GameTooltip:AddLine("Right-click: open Pawn", nil, nil, nil, true)
		GameTooltip:AddLine("Drag: move this button", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)

	Place()
	button:SetShown(not Settings().hide)
end

function ns.ToggleMinimapButton()
	local s = Settings()
	s.hide = not s.hide
	if button then button:SetShown(not s.hide) end
	return not s.hide
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
	if not Minimap or not SixtySimPawnDB then return end
	local ok, err = pcall(Create)
	if not ok and ns.Print then ns.Print("|cffff5050Minimap button failed:|r " .. tostring(err)) end
end)
