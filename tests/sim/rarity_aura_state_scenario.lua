-- luacheck: read globals scenario ADDON
-- The client changes a nameplate's aura visibility with SetShown in Blizzard_NamePlateAuras.lua. This walks the real
-- pinned mixin: OnShow and OnHide are the only signals Field Guide uses, its state stays off the client's frames,
-- and the marker follows the row through a CVar-style visibility flip, plate recycling and a replaced UnitFrame.

local function frame(G, parent, width, height, x, y, kind)
	local result = G.CreateFrame(kind or "Frame", nil, parent)
	result:SetSize(width, height)
	result:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
	return result
end

local function unitFrame(G, parent, width, height, x, y)
	local result = frame(G, parent, width, height, x, y)
	result.healthBar = frame(G, result, width, height, 0, 0, "StatusBar")
	result.healthBar:SetStatusBarTexture("Interface\\RaidFrame\\Raid-Bar-Hp-Fill")
	result.name = result:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	return result
end

local function guidFor(ns, tier)
	for index = 1, 100000 do
		local guid = string.format("Creature-0-1-0-1-1001-%010X", index)
		if ns.Model.SpawnTier(guid) == tier then
			return guid
		end
	end
	error("no fixture GUID for " .. tier)
end

-- The marker's anchor is addon-owned state on its own texture; the visibility frames stay Blizzard's.
local function markerFor(plate)
	for _, region in ipairs({ plate:GetRegions() }) do
		if region.fgfAnchor ~= nil then
			return region
		end
	end
end

local function anchoredTo(marker, anchor)
	return marker.fgfAnchor == anchor
end

scenario("rarity nameplate state stays addon-owned across aura visibility and replacement", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	-- The real component and aura mixins from the pinned build, without the nameplate driver the simulator omits.
	sim:loadBlizzard("Blizzard_NamePlates:Blizzard_NamePlateComponent.lua|Blizzard_NamePlateAuras.lua")
	sim:login()
	local G = sim.G
	local ns = sim.loader.addons.FieldGuideForever.ns
	assert(G.NamePlateAurasMixin, "the pinned nameplate aura mixin is loaded")

	local species = { id = 1001, name = "Aura state fixture", minLevel = 1, maxLevel = 1 }
	local zone = { id = 1454, name = "Orgrimmar", species = { species } }
	ns.Zones = { zone }
	ns.BuildCatalogue()
	sim.impl.GetZoneText = function()
		return zone.name
	end
	local rare = { name = species.name, guid = guidFor(ns, "silver"), level = 1 }

	local plate = frame(G, G.UIParent, 160, 40, 0, 0)
	local blizzard = unitFrame(G, plate, 110, 12, 0, 0)
	plate.UnitFrame = blizzard
	blizzard.RaidTargetFrame = frame(G, blizzard, 22, 22, 0, 0)
	blizzard.RaidTargetFrame:ClearAllPoints()
	blizzard.RaidTargetFrame:SetPoint("RIGHT", blizzard.healthBar, "LEFT")
	blizzard.ClassificationFrame = frame(G, blizzard, 20, 20, 0, 0)
	blizzard.ClassificationFrame:ClearAllPoints()
	blizzard.ClassificationFrame:SetPoint("RIGHT", blizzard.RaidTargetFrame, "LEFT")
	local auras = frame(G, blizzard, 50, 25, -100, 0)
	blizzard.AurasFrame = auras
	local buffs = frame(G, auras, 50, 25, 0, 0)
	buffs:ClearAllPoints()
	buffs:SetPoint("RIGHT", blizzard.ClassificationFrame, "LEFT", -5, 0)
	auras.BuffListFrame = buffs
	auras.DebuffListFrame = frame(G, auras, 50, 25, 0, 0)
	auras.CrowdControlListFrame = frame(G, auras, 50, 25, 0, 0)
	auras.LossOfControlFrame = frame(G, auras, 30, 30, 0, 0)
	G.Mixin(auras, G.NamePlateComponentMixin, G.NamePlateAurasMixin)
	auras.isActive = true
	auras.isPlayer = false
	auras.isFriend = false
	local updateShownState = auras.UpdateShownState
	local refreshAuras = auras.RefreshAuras

	local active
	G.C_NamePlate = {
		GetNamePlateForUnit = function(unit)
			return active == unit and plate or nil
		end,
	}
	local function fire(event, unit)
		sim.events.fire(event, unit)
		sim:tick(0.1)
	end
	local function native(fn)
		assert(sim.run(fn), "the native nameplate call failed")
	end

	active = "nameplate1"
	sim.world.units[active] = rare
	auras.unitToken = active
	native(function()
		auras:UpdateEnemyNpcAuraFrames()
	end)
	assert(buffs:IsShown(), "the native enemy branch shows the buff row")
	fire("NAME_PLATE_UNIT_ADDED", active)
	local marker = assert(markerFor(plate), "missing marker")
	assert(marker:IsShown(), "a rare plate shows its marker")
	assert(anchoredTo(marker, buffs), "the marker starts on the shown buff row")
	assert(auras.UpdateShownState == updateShownState, "Field Guide leaves UpdateShownState in place")
	assert(auras.RefreshAuras == refreshAuras, "Field Guide leaves RefreshAuras in place")

	-- A CVar change reaches the real branch method, which hides the row with SetShown. The marker falls back to the
	-- classification frame one frame later, then returns when the native branch shows the row again.
	native(function()
		auras:UpdateFriendNpcAuraFrames()
	end)
	assert(not buffs:IsShown(), "the native friend branch hides the buff row")
	sim:tick(0.1)
	assert(anchoredTo(marker, blizzard.ClassificationFrame), "a hidden row falls back without a method hook")
	native(function()
		auras:UpdateEnemyNpcAuraFrames()
	end)
	assert(buffs:IsShown(), "the native enemy branch shows the row again")
	sim:tick(0.1)
	assert(anchoredTo(marker, buffs), "the marker returns to the row on its own left edge")

	-- UpdateShownState hides and shows AurasFrame itself with SetShown, through the same allowed OnShow/OnHide path.
	native(function()
		auras:SetIsSimplified(true)
	end)
	assert(not auras:IsShown(), "the real simplified state hides the aura frame")
	sim:tick(0.1)
	assert(anchoredTo(marker, blizzard.ClassificationFrame), "a hidden aura frame falls back to the badge")
	native(function()
		auras:SetIsSimplified(false)
	end)
	assert(auras:IsShown(), "the real simplified state shows the aura frame")
	sim:tick(0.1)
	assert(anchoredTo(marker, buffs), "the shown aura frame restores the row anchor")

	-- Recycle the plate while its row is hidden. The reused unit must inherit the row's current state, not the state
	-- from before the removal.
	active = nil
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	assert(not marker:IsShown(), "the detached plate hides its marker")
	native(function()
		auras:UpdateFriendNpcAuraFrames()
	end)
	sim:tick(0.1)
	active = "nameplate2"
	sim.world.units[active] = rare
	auras.unitToken = active
	fire("NAME_PLATE_UNIT_ADDED", active)
	assert(markerFor(plate) == marker, "the recycled plate keeps its one marker")
	assert(marker:IsShown(), "the reused rare unit shows the marker")
	assert(
		anchoredTo(marker, blizzard.ClassificationFrame),
		"the recycled plate follows the row's current hidden state"
	)

	-- Replace the whole UnitFrame and its aura frames, as an alternate skin does. The next event reads the plate's
	-- current UnitFrame, watches the new frames and moves the same marker onto them.
	local replacement = unitFrame(G, plate, 110, 12, 0, 0)
	replacement.RaidTargetFrame = frame(G, replacement, 22, 22, 0, 0)
	replacement.RaidTargetFrame:ClearAllPoints()
	replacement.RaidTargetFrame:SetPoint("RIGHT", replacement.healthBar, "LEFT")
	replacement.ClassificationFrame = frame(G, replacement, 20, 20, 0, 0)
	replacement.ClassificationFrame:ClearAllPoints()
	replacement.ClassificationFrame:SetPoint("RIGHT", replacement.RaidTargetFrame, "LEFT")
	local newAuras = frame(G, replacement, 50, 25, -100, 0)
	replacement.AurasFrame = newAuras
	local newBuffs = frame(G, newAuras, 50, 25, 0, 0)
	newBuffs:ClearAllPoints()
	newBuffs:SetPoint("RIGHT", replacement.ClassificationFrame, "LEFT", -5, 0)
	newAuras.BuffListFrame = newBuffs
	newAuras.DebuffListFrame = frame(G, newAuras, 50, 25, 0, 0)
	newAuras.CrowdControlListFrame = frame(G, newAuras, 50, 25, 0, 0)
	newAuras.LossOfControlFrame = frame(G, newAuras, 30, 30, 0, 0)
	G.Mixin(newAuras, G.NamePlateComponentMixin, G.NamePlateAurasMixin)
	newAuras.isActive = true
	newAuras.isPlayer = false
	newAuras.isFriend = false
	newAuras.unitToken = active
	native(function()
		newAuras:UpdateEnemyNpcAuraFrames()
	end)
	assert(newBuffs:IsShown(), "the replacement's native enemy branch shows its buff row")
	plate.UnitFrame = replacement
	fire("NAME_PLATE_UNIT_ADDED", active)
	assert(markerFor(plate) == marker, "a replaced UnitFrame keeps the plate marker")
	assert(anchoredTo(marker, newBuffs), "the marker follows the replacement's buff row")

	native(function()
		newAuras:UpdateFriendNpcAuraFrames()
	end)
	assert(not newBuffs:IsShown(), "the replacement's native friend branch hides its buff row")
	sim:tick(0.1)
	assert(
		anchoredTo(marker, replacement.ClassificationFrame),
		"the replacement's hidden row falls back to its own badge"
	)
	native(function()
		newAuras:UpdateEnemyNpcAuraFrames()
	end)
	sim:tick(0.1)
	assert(anchoredTo(marker, newBuffs), "the replacement's shown row takes the marker again")

	-- The whole run wrote only addon-owned tables: the client's plate, unit frame, aura frames and badges carry no
	-- field from Field Guide. HookScript installs a supported script, never a field or a replaced method.
	for label, foreign in pairs({
		plate = plate,
		blizzard = blizzard,
		classification = blizzard.ClassificationFrame,
		auras = auras,
		buffs = buffs,
		replacement = replacement,
		replacementClassification = replacement.ClassificationFrame,
		newAuras = newAuras,
		newBuffs = newBuffs,
	}) do
		for key, info in pairs(sim.taint.slots[foreign] or {}) do
			assert(not info or info.addon ~= ADDON, label .. ": Field Guide wrote the client's field " .. tostring(key))
		end
	end
	sim:expectNoErrors(ADDON)
	-- The journal also hooks its addon-owned detail table, which has no widget provenance.
	for _, hook in ipairs(sim:objectHooks(ADDON)) do
		assert(hook.status ~= "violation", "Field Guide hooked a Blizzard widget method: " .. hook.method)
	end
end)
