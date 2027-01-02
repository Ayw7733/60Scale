-- 60 Scale: core.
-- Data.lua holds what the updater last downloaded from SixtySim. Nothing reaches Pawn until
-- the player presses "Add New Pawn Scales": the applied set is kept in SavedVariables
-- (SixtySimPawnDB.applied) and re-added to Pawn at every login, so scales change only on request.
--
-- Stat weights: SixtySim (sixtysim.com), free to use with credit.

local ADDON, ns = ...
SixtySimPawn = ns

ns.PROVIDER = "SixtySim"
ns.PREFIX = "|cff66ccff60 Scale:|r "

ns.ClassIDs = {
	Warrior = 1, Paladin = 2, Hunter = 3, Rogue = 4, Priest = 5,
	Shaman = 7, Mage = 8, Warlock = 9, Druid = 11,
}
ns.ClassByID = {}
for name, id in pairs(ns.ClassIDs) do ns.ClassByID[id] = name end

-- Default build for each class's talent tree with the most points (tree 1, 2, 3).
ns.TreeBuilds = {
	Mage = { "arcane", "fire", "frost" },
	Warlock = { "affliction", "demonology", "destruction" },
	Priest = { "disc_priest", "priest_healer", "shadow" },
	Druid = { "balance", "feral", "resto_druid" },
	Shaman = { "elemental", "enhancement", "resto_shaman" },
	Paladin = { "holy", "prot_paladin", "retribution" },
	Warrior = { "arms", "fury", "prot_warrior" },
	Rogue = { "mutilate", "combat_swords", "subtlety" },
	Hunter = { "beast_mastery", "marksmanship", "survival_melee" },
}

---------------------------------------------------------------------------------------------
-- SixtySim stat -> Pawn stat
---------------------------------------------------------------------------------------------

-- Point stats, as SixtySim's own "Copy Pawn string" maps them. Ranged AP counts for Ap and Rap.
local PointStats = {
	StatStrength = "Strength", StatAgility = "Agility", StatStamina = "Stamina", StatIntellect = "Intellect",
	StatSpirit = "Spirit", StatMP5 = "Mp5", StatAttackPower = "Ap", StatRangedAttackPower = { "Ap", "Rap" },
	StatFeralAttackPower = "FeralAp", StatExpertiseRating = "ExpertiseRating", StatMana = "Mana",
	StatArmor = "Armor", StatBonusArmor = "Armor2", StatDodgeRating = "DodgeRating", StatParryRating = "ParryRating",
	StatHealth = "Health", StatSpellDamage = "SpellDamage", StatArcaneDamage = "ArcaneSpellDamage",
	StatFireDamage = "FireSpellDamage", StatFrostDamage = "FrostSpellDamage", StatHolyDamage = "HolySpellDamage",
	StatNatureDamage = "NatureSpellDamage", StatShadowDamage = "ShadowSpellDamage", StatHealingPower = "Healing",
	StatSpellPiercing = "SpellPenetration", StatHitRating = "HitRating", StatCritRating = "CritRating",
	StatHasteRating = "HasteRating", PseudoStatMainHandDps = "MeleeDps", PseudoStatRangedDps = "RangedDps",
}

-- WoW Forever gear has no ratings: "+1% crit" and "+1% attack and casting speed" reach Pawn as
-- CritRating = 1 and HasteRating = 1. So in Forever mode those Pawn stats take SixtySim's
-- "per 1 %" weights instead of its per-rating-point ones. When several SixtySim stats feed one
-- Pawn stat (a hunter's melee and ranged crit), the largest weight is used, not the sum.
-- Forever gear has one hit, one crit and one haste for melee and spells alike, and Pawn folds its
-- Spell* stats into them, but only at login. So they are never sent: until the next /reload,
-- hit and crit gear would score 0 for casters.
local RatingStats = { StatHitRating = true, StatCritRating = true, StatHasteRating = true }
local PercentStats = {
	CritRating = { "PseudoStatMeleeCritPercent", "PseudoStatRangedCritPercent", "PseudoStatSpellCritPercent" },
	HitRating = { "PseudoStatMeleeHitPercent", "PseudoStatRangedHitPercent", "PseudoStatSpellHitPercent" },
	HasteRating = { "PseudoStatMeleeHastePercent", "PseudoStatSpellHastePercent" },
}
local MergedStats = { SpellCritRating = "CritRating", SpellHitRating = "HitRating", SpellHasteRating = "HasteRating" }

-- What 1% hit is worth below the hit cap, in points of the build's reference stat. SixtySim weighs hit
-- on gear that is already at the cap, so it gives little or none. Measured 2027-01-02 on the simulator at
-- sixtysim.com, 1 boss 3 min, Phase 1 set: the damage (tanks: threat) lost with 6% less hit, per 1%,
-- divided by what 1 point of the reference stat adds; 2500 fights a run. Pawn can't lower a weight at
-- the cap, so the Gearing Analyzer says when hit is capped. Builds not listed keep SixtySim's weight:
-- healers, and the tank sets that are not about threat alone.
ns.HitBelowCap = {
	balance = 11.3, feral = 7.8, feral_bear = 25.8,
	beast_mastery = 11.4, marksmanship_lone_wolf = 13, marksmanship = 15.3, survival_weave = 13, survival_melee = 15.8,
	fire = 17.8, frost = 15.2, arcane = 18.1, frostfire = 17.4,
	retribution = 31.5, retribution_classic = 24.9, shockadin = 30.6, prot_paladin = 51.3,
	shadow = 12.8, smite = 8.6,
	combat_swords = 20.7, mutilate = 25.3, subtlety = 26.6,
	elemental = 16.6, enhancement = 73.5,
	affliction = 7.1, demonology = 13.9, destruction_succubus = 12.6, destruction = 13.7, ds_ruin = 11.7,
	fury = 21.1, fury_2h = 21.8, arms = 23, prot_warrior = 20, prot_warrior_furyprot = 16.6,
}

-- A copy of a build's weights with hit at its below-cap value, unless SixtySim's is higher.
local function WithHit(key, class, ref, raw)
	local hit = ns.HitBelowCap[key]
	if not hit then return raw end
	local out = {}
	for stat, w in pairs(raw) do out[stat] = w end
	local stats = ref == "Spell damage" and { "Spell" } or class == "Hunter" and { "Melee", "Ranged" }
		or (class == "Paladin" or class == "Shaman") and { "Melee", "Spell" } or { "Melee" }
	for _, k in ipairs(stats) do
		k = "PseudoStat" .. k .. "HitPercent"
		out[k] = max(out[k] or 0, hit)
	end
	return out
end

ns.Modes = {
	{ id = "forever", label = "Fixed for Forever (use this)", tip = "Forever gear says \"+1% crit\". This values that 1% the way SixtySim measured it, so crit, hit and haste items score right." },
	{ id = "sixtysim", label = "Copy of the website", tip = "Exactly the site's \"Copy Pawn string\". It counts \"+1% crit\" as 1 rating point, so crit, hit and haste gear scores far too low." },
}

-- raw: { SixtySimStat = weight }. Returns { PawnStat = weight }.
function ns.ToPawnValues(raw, mode)
	local v = {}
	for stat, w in pairs(raw) do
		if math.abs(w) > 0.0005 and not (mode == "forever" and RatingStats[stat]) then
			local p = PointStats[stat]
			if type(p) == "string" then p = { p } end
			if p then
				for _, name in ipairs(p) do v[name] = (v[name] or 0) + w end
			end
		end
	end
	if mode == "forever" then
		for pawnStat, sources in pairs(PercentStats) do
			local best
			for _, s in ipairs(sources) do
				local w = raw[s]
				if w and math.abs(w) > 0.0005 and (not best or w > best) then best = w end
			end
			if best then v[pawnStat] = best end
		end
	end
	for k, w in pairs(v) do v[k] = floor(w * 1000 + 0.5) / 1000 end
	return v
end

---------------------------------------------------------------------------------------------
-- Downloaded data
---------------------------------------------------------------------------------------------

function ns.Data() return SixtySimPawn_Data end

function ns.FightLabel(id)
	local d = ns.Data()
	if d and d.fights then
		for _, f in ipairs(d.fights) do if f.id == id then return f.label end end
	end
	return id
end

function ns.StatInfo(stat)
	local d, a = ns.Data(), SixtySimPawnDB and SixtySimPawnDB.applied
	local s = (d and d.stats and d.stats[stat]) or (a and a.stats and a.stats[stat])
	if s then return s[1], s[2] end
	return stat, "point"
end

-- Builds the set of scales the current options describe, from the downloaded data.
function ns.BuildSnapshot(opts)
	local d = ns.Data()
	if not (d and d.builds) then return nil end
	local snap = {
		generated = d.generated, game_build = d.game_build, engine_commit = d.engine_commit,
		gear_set = d.gear_set, fight = opts.fight, faction = opts.faction, mode = opts.mode,
		stats = d.stats, builds = {},
	}
	for _, b in ipairs(d.builds) do
		local byFaction = b.w and b.w[opts.fight]
		if byFaction then
			local fac = opts.faction
			if fac == "auto" or not byFaction[fac] then fac = (b.first and b.first[opts.fight]) or "alliance" end
			local set = byFaction[fac] or byFaction.alliance or byFaction.horde
			if set then
				local raw = opts.mode == "forever" and WithHit(b.key, b.class, b.ref, set.s) or set.s
				local values = ns.ToPawnValues(raw, opts.mode)
				if next(values) then
					snap.builds[#snap.builds + 1] = {
						key = b.key, name = b.name, class = b.class, ref = b.ref, url = b.url,
						faction = fac, race = set.race, raw = raw, values = values,
					}
				end
			end
		end
	end
	return snap
end

---------------------------------------------------------------------------------------------
-- Pawn
---------------------------------------------------------------------------------------------

function ns.ScaleName(key) return PawnGetProviderScaleName(ns.PROVIDER, key) end

local function ClassColor(className)
	local c = className and RAID_CLASS_COLORS and RAID_CLASS_COLORS[strupper(className)]
	if c and c.colorStr then return strsub(c.colorStr, 3) end
	return "66ccff"
end
ns.ClassColor = ClassColor

local function PushToPawn(snap)
	if not (snap and PawnCommon and PawnScaleProviders and PawnScaleProviders[ns.PROVIDER]) then return end
	for _, b in ipairs(snap.builds) do
		local values = {}
		for k, v in pairs(b.values) do -- a copy: Pawn keeps and edits this table
			k = MergedStats[k] or k -- sets saved by 1.0.3 and older still hold the Spell* stats
			if not values[k] or v > values[k] then values[k] = v end
		end
		PawnAddPluginScale(ns.PROVIDER, b.key, "SixtySim: " .. b.name, ClassColor(b.class), values)
		local scale = PawnCommon.Scales[ns.ScaleName(b.key)]
		if scale then scale.ClassID = ns.ClassIDs[b.class] end
	end
end

-- Pawn calls this at login, once it is ready for provider scales.
local function ProviderInit()
	if SixtySimPawnDB and SixtySimPawnDB.applied then PushToPawn(SixtySimPawnDB.applied) end
end

function ns.Refresh()
	if PawnResetTooltips then PawnResetTooltips() end
	if PawnResetBags then PawnResetBags() end
	if PawnUIFrame_ScaleSelector_Refresh and PawnUIFrame and PawnUIFrame:IsShown() then PawnUIFrame_ScaleSelector_Refresh() end
end

function ns.Apply(opts)
	local snap = ns.BuildSnapshot(opts)
	if not snap then return false, "No downloaded data. Run Updater\\Update.cmd, then /reload." end
	snap.applied_at = date("%Y-%m-%d %H:%M")
	local db = SixtySimPawnDB
	if db.applied then db.previous = db.applied end
	db.applied = snap
	PushToPawn(snap)
	ns.Refresh()
	return true, format("Applied %d SixtySim scales (data of %s, %s, %s).", #snap.builds, snap.generated or "?",
		ns.FightLabel(snap.fight), snap.mode == "forever" and "Forever %" or "SixtySim string")
end

function ns.Revert()
	local db = SixtySimPawnDB
	if not db.previous then return false, "There is no earlier set to go back to." end
	db.applied, db.previous = db.previous, db.applied
	PushToPawn(db.applied)
	ns.Refresh()
	return true, format("Back to the scales of %s (applied %s).", db.applied.generated or "?", db.applied.applied_at or "?")
end

function ns.AppliedBuild(key)
	local a = SixtySimPawnDB and SixtySimPawnDB.applied
	if not a then return nil end
	for _, b in ipairs(a.builds) do if b.key == key then return b end end
end

-- SixtySim's enchants for a build, per slot as its gear page names them ("Head", "Finger 1",
-- "Main hand"...), each a list of names with the first the most used. nil if not downloaded.
function ns.BisEnchants(key)
	local d = ns.Data()
	if not (d and d.builds) then return nil end
	for _, b in ipairs(d.builds) do
		if b.key == key then return b.enchants end
	end
end

function ns.BuildsOfClass(className, snap)
	snap = snap or (SixtySimPawnDB and SixtySimPawnDB.applied)
	local list = {}
	if snap then
		for _, b in ipairs(snap.builds) do
			if not className or b.class == className then list[#list + 1] = b end
		end
	end
	return list
end

function ns.PlayerClass()
	local _, _, classID = UnitClass("player")
	return ns.ClassByID[classID]
end

-- WoW Forever talents: one spec per class, one trait tree, and inside it one "group" per
-- classic tree. The group with the most points spent is the player's tree. Group IDs as
-- LibSpecialization (shipped with DBM) knows them.
local ForeverGroups = {
	[11582] = "arcane", [11594] = "fire", [11601] = "frost",
	[11328] = "balance", [11347] = "feral", [11340] = "resto_druid",
	[11372] = "beast_mastery", [11371] = "marksmanship", [11370] = "survival_melee",
	[11486] = "holy", [11541] = "prot_paladin", [11559] = "retribution",
	[11608] = "disc_priest", [11615] = "priest_healer", [11622] = "shadow",
	[11580] = "mutilate", [11573] = "combat_swords", [11572] = "subtlety",
	[11326] = "elemental", [11363] = "enhancement", [11362] = "resto_shaman",
	[11629] = "affliction", [11636] = "demonology", [11637] = "destruction",
	[11650] = "arms", [11657] = "fury", [11670] = "prot_warrior",
}

-- Feral: 3 points in Shredding Attacks (node 104945, spell 16966) is a cat; otherwise a bear.
local function FeralIsCat(configID)
	local node = C_Traits.GetNodeInfo(configID, 104945)
	return type(node) == "table" and node.ranksPurchased == 3
end

local function DetectForever()
	if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo
		and C_Traits.GetGroupDisplayInfoByTreeID and C_Traits.GetGroupCurrencyInfo) then return nil end
	local configID = C_ClassTalents.GetActiveConfigID()
	if not configID then return nil end
	local config = C_Traits.GetConfigInfo(configID)
	local treeID = type(config) == "table" and type(config.treeIDs) == "table" and config.treeIDs[1]
	if type(treeID) ~= "number" then return nil end
	local groups = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
	if type(groups) ~= "table" then return nil end
	local ids = {}
	for _, g in ipairs(groups) do
		if type(g) == "table" and ForeverGroups[g.groupID] then ids[#ids + 1] = g.groupID end
	end
	if #ids == 0 then return nil end
	local spentInfo = C_Traits.GetGroupCurrencyInfo(configID, ids)
	if type(spentInfo) ~= "table" then return nil end
	local bestID, bestSpent = nil, 0
	for _, info in ipairs(spentInfo) do
		local c = type(info) == "table" and type(info.currencyInfos) == "table" and info.currencyInfos[1]
		local spent = type(c) == "table" and c.spent
		if type(spent) == "number" and spent > bestSpent then bestID, bestSpent = info.traitNodeGroupID, spent end
	end
	if not bestID then return nil, 0 end
	local key = ForeverGroups[bestID]
	if key == "feral" and not FeralIsCat(configID) then key = "feral_bear" end
	return key, bestSpent
end

-- The build that matches the player's talents, or nil when it can't be told (no points spent).
function ns.DetectBuild()
	local ok, key = pcall(DetectForever)
	if ok and key then return key end
	-- Older talent API (classic clients): the tab with the most points.
	local class = ns.PlayerClass()
	local trees = class and ns.TreeBuilds[class]
	if not (trees and GetNumTalentTabs and GetTalentTabInfo) then return nil end
	local best, bestPoints = nil, 0
	for i = 1, min(GetNumTalentTabs() or 0, 3) do
		local r = { pcall(GetTalentTabInfo, i) }
		local points = (type(r[6]) == "number" and r[6]) or (type(r[4]) == "number" and r[4]) or 0
		if points > bestPoints then best, bestPoints = i, points end
	end
	return best and trees[best] or nil
end

function ns.SetClassScalesVisible(visible)
	local n = 0
	for _, b in ipairs(ns.BuildsOfClass(ns.PlayerClass())) do
		local name = ns.ScaleName(b.key)
		if PawnCommon.Scales[name] and PawnSetScaleVisible(name, visible) then n = n + 1 end
	end
	return n
end

-- Pawn's "Show scale in tooltips" checkboxes: turn on exactly this class's applied scales and
-- turn every other scale off, for this character. The old choice is saved for UndoOnlyMine.
function ns.UseOnlyMine()
	if not ns.PawnReady() then return false, "Pawn is not ready yet." end
	local mine = {}
	for _, b in ipairs(ns.BuildsOfClass(ns.PlayerClass())) do
		if PawnCommon.Scales[ns.ScaleName(b.key)] then mine[ns.ScaleName(b.key)] = true end
	end
	if not next(mine) then return false, "No new scales for your class in Pawn yet: press Add New Pawn Scales first." end
	-- Keep the oldest snapshot: pressing this twice must not lose the original checkboxes.
	if SixtySimPawnCharDB.visibleBefore then
		for name in pairs(PawnCommon.Scales) do
			if mine[name] then PawnSetScaleVisible(name, true) elseif PawnIsScaleVisible(name) then PawnSetScaleVisible(name, false) end
		end
		ns.Refresh()
		return true, "Pawn tooltips show only your class's new scales."
	end
	local before, shown, hidden = {}, 0, 0
	for name in pairs(PawnCommon.Scales) do
		local was = PawnIsScaleVisible(name) and true or false
		before[name] = was
		local want = mine[name] or false
		if want ~= was then PawnSetScaleVisible(name, want) end
		if want then shown = shown + 1 elseif was then hidden = hidden + 1 end
	end
	SixtySimPawnCharDB.visibleBefore = before
	ns.Refresh()
	return true, format("Pawn tooltips now show your %d class scales; %d other scale(s) turned off.", shown, hidden)
end

function ns.UndoOnlyMine()
	local before = SixtySimPawnCharDB.visibleBefore
	if not before then return false, "Nothing to restore." end
	for name, was in pairs(before) do
		if PawnCommon.Scales[name] and (PawnIsScaleVisible(name) and true or false) ~= was then PawnSetScaleVisible(name, was) end
	end
	SixtySimPawnCharDB.visibleBefore = nil
	ns.Refresh()
	return true, "Pawn's tooltip checkboxes are back to how they were."
end

-- Back to Pawn as it was before this add-on: tooltip checkboxes as they were, and every
-- scale this add-on added taken out of Pawn. The player's own scales are never touched.
-- They stay out (also after /reload) until "Add New Pawn Scales" is pressed again.
function ns.RestoreOriginal()
	if not ns.PawnReady() then return false, "Pawn is not ready yet." end
	if SixtySimPawnCharDB.visibleBefore then ns.UndoOnlyMine() end
	local removed = 0
	for name, scale in pairs(PawnCommon.Scales) do
		if scale.Provider == ns.PROVIDER then
			PawnCommon.Scales[name] = nil
			if PawnRecalculateScaleTotal then pcall(PawnRecalculateScaleTotal, name) end
			removed = removed + 1
		end
	end
	local db = SixtySimPawnDB
	if db.applied then db.previous = db.applied end
	db.applied = nil
	db.restored = true
	SixtySimPawnCharDB.shownOnce = nil
	ns.Refresh()
	return true, format("Pawn is back to its original scales: removed %d SixtySim scale(s), tooltip checkboxes restored. Your own scales were not touched.", removed)
end

-- The button "Add New Pawn Scales": every class's scales, Forever % mapping, the default fight.
function ns.AddNew()
	if not ns.PawnReady() then return false, "Pawn is not ready yet." end
	local ok, msg = ns.Apply(ns.DEFAULT_OPTS)
	if not ok then return ok, msg end
	SixtySimPawnDB.restored = nil
	if not SixtySimPawnCharDB.shownOnce then
		ns.SetClassScalesVisible(true)
		SixtySimPawnCharDB.shownOnce = true
	end
	return true, msg
end

function ns.PawnReady()
	return PawnCommon and PawnCommon.Scales and PawnIsReady and PawnIsReady() and true or false
end

function ns.Print(msg) DEFAULT_CHAT_FRAME:AddMessage(ns.PREFIX .. msg) end

---------------------------------------------------------------------------------------------
-- Start-up
---------------------------------------------------------------------------------------------

if not PawnAddPluginScaleProvider then
	DEFAULT_CHAT_FRAME:AddMessage(ns.PREFIX .. "Pawn is missing or too old; no scales were added.")
	return
end
PawnAddPluginScaleProvider(ns.PROVIDER, "SixtySim", ProviderInit)

-- Fixed settings: the site's default fight, SixtySim's race for each build, Forever % mapping.
local DEFAULT_OPTS = { fight = "bench3", faction = "auto", mode = "forever" }
ns.DEFAULT_OPTS = DEFAULT_OPTS

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		SixtySimPawnDB = SixtySimPawnDB or {}
		SixtySimPawnCharDB = SixtySimPawnCharDB or {}
		local db = SixtySimPawnDB
		-- The options are gone from the window: always use the fixed settings.
		db.opts = {}
		for k, v in pairs(DEFAULT_OPTS) do db.opts[k] = v end
	elseif event == "PLAYER_LOGIN" then
		local tries = 0
		local function WhenPawnReady()
			if not ns.PawnReady() then
				tries = tries + 1
				if tries < 60 then C_Timer.After(1, WhenPawnReady) end
				return
			end
			local db, char = SixtySimPawnDB, SixtySimPawnCharDB
			-- First run: add the downloaded scales once, so Pawn is not left empty.
			-- Not after "Restore Original": the player asked for Pawn without them.
			if not db.applied and not db.restored and ns.Data() then
				local okCall, ok, msg = pcall(ns.Apply, db.opts)
				if not okCall then
					ns.Print("|cffff5050Could not add the scales:|r " .. tostring(ok) .. " Press Add New Pawn Scales in /ssscale to retry.")
				elseif msg then
					ns.Print(msg)
				end
			end
			if db.applied and not char.shownOnce then
				local n = ns.SetClassScalesVisible(true)
				char.shownOnce = true
				if n > 0 then ns.Print(format("Showing your class's %d SixtySim scales in Pawn. /ssscale opens the window.", n)) end
			end
			local d = ns.Data()
			if d and db.applied and d.generated and d.generated ~= db.applied.generated and db.seenDownload ~= d.generated then
				db.seenDownload = d.generated
				ns.Print(format("New SixtySim data downloaded (%s). Open /ssscale and press Add New Pawn Scales to use it.", d.generated))
			end
		end
		C_Timer.After(1, WhenPawnReady)
	end
end)

SLASH_SIXTYSIMPAWN1 = "/ssscale"
SLASH_SIXTYSIMPAWN2 = "/60scale"
SlashCmdList.SIXTYSIMPAWN = function(msg)
	local cmd = strlower(strtrim(msg or ""))
	if cmd == "" then
		ns.Toggle()
	elseif cmd == "update" or cmd == "scales" or cmd == "visual" or cmd == "char" or cmd == "analyze" then
		ns.Show(cmd == "update" and 1 or (cmd == "scales" or cmd == "visual") and 2 or 3)
	elseif cmd == "add" or cmd == "apply" then
		local _, m = ns.AddNew(); ns.Print(m)
	elseif cmd == "only" then
		local _, m = ns.UseOnlyMine(); ns.Print(m)
	elseif cmd == "restore" then
		local _, m = ns.RestoreOriginal(); ns.Print(m)
	elseif cmd == "minimap" then
		if ns.ToggleMinimapButton then ns.Print(ns.ToggleMinimapButton() and "Minimap button shown." or "Minimap button hidden. /ssscale minimap brings it back.") end
	elseif cmd == "show" then
		ns.Print(format("Showing %d scale(s) for your class.", ns.SetClassScalesVisible(true)))
	elseif cmd == "hide" then
		ns.Print(format("Hid %d scale(s) for your class.", ns.SetClassScalesVisible(false)))
	elseif cmd == "status" then
		local a, d = SixtySimPawnDB.applied, ns.Data()
		ns.Print("Downloaded: " .. (d and format("%s (got %s)", d.generated or "?", d.downloaded_at or "?") or "nothing yet"))
		ns.Print("In Pawn: " .. (a and format("%s, %s, %s, applied %s", a.generated or "?", ns.FightLabel(a.fight), a.mode, a.applied_at or "?") or "nothing applied"))
	else
		ns.Print("/ssscale  open or close the window")
		ns.Print("/ssscale update | scales | char  open on the Scale Updater, Stat Visualizer or Character tab")
		ns.Print("/ssscale add  add new Pawn scales for every class (never changes your own scales)")
		ns.Print("/ssscale only  Pawn tooltips show only your class's new scales (all others off)")
		ns.Print("/ssscale restore  Pawn back to original: SixtySim scales removed, tooltip checkboxes restored")
		ns.Print("/ssscale show | hide  show or hide your class's SixtySim scales in tooltips")
		ns.Print("/ssscale status  what is downloaded and what is in Pawn")
		ns.Print("/ssscale minimap  hide or show the minimap button")
	end
end

function SixtySimPawn_Compartment() ns.Toggle() end
