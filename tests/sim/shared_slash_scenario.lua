-- luacheck: read globals scenario
-- Another addon's slash aliases can outrank ours in the client's command hash. Only the clashing words are given
-- up, /fgf stays ours, and the account is told once.
local NOTICE = "Another addon also uses %s. Open Field Guide Forever with /fgf."

local function owners(G, word)
	local found = {}
	for key in pairs(G.SlashCmdList) do
		if type(key) == "string" then
			local n = 1
			while true do
				local alias = G["SLASH_" .. key .. n]
				if alias == nil then
					break
				end
				if type(alias) == "string" and alias:lower() == word then
					found[#found + 1] = key
					break
				end
				n = n + 1
			end
		end
	end
	table.sort(found)
	return found
end

local function notices(sim)
	local found = {}
	for _, line in ipairs(sim.chat) do
		if line:find("Another addon also uses", 1, true) then
			found[#found + 1] = line
		end
	end
	return found
end

local function installFixture(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim:addon("tests/sim/HuntersFieldGuide", "HuntersFieldGuide")
	sim:login()
end

local function scriptedKill(sim, ns)
	local species = { id = 1201, name = "Snow Leopard", minLevel = 7, maxLevel = 8, family = "Beast" }
	local zone = { id = 1, name = "Dun Morogh", species = { species } }
	ns.Zones = { zone }
	ns.BuildCatalogue()
	ns.catalogueStatus = "ok"
	sim.impl.GetZoneText = function()
		return zone.name
	end
	local target = {
		name = species.name,
		guid = "Creature-0-1-0-1-1201-0000000001",
		level = species.minLevel,
		creatureType = "Beast",
		health = 100,
		healthMax = 100,
		canAttack = true,
		hostile = true,
	}
	sim.world.units.target = target
	sim.events.fire("PLAYER_TARGET_CHANGED")
	target.health = 0
	target.dead = true
	sim.events.fire("UNIT_HEALTH", "target")
	sim.events.fire("UNIT_HEALTH", "target")
	sim:advance(0.1)
	local entry = ns.Model.Specimen(ns.GetCharacterState(false), species.id)
	assert(entry and entry.kills == 1, "the target kill is recorded once")
end

scenario("shared slash words yield to another addon", function(sim)
	installFixture(sim)
	local G = sim.G
	local ns = sim.loader.addons.FieldGuideForever.ns

	local fg, guide = owners(G, "/fg"), owners(G, "/fieldguide")
	assert(#fg == 1 and fg[1] == "FIELDGUIDE", "/fg belongs only to the other addon")
	assert(#guide == 1 and guide[1] == "FIELDGUIDE", "/fieldguide belongs only to the other addon")
	assert(G.SLASH_FIELDGUIDEFOREVER1 == "/fgf", "our kept word compacts to slot 1")
	assert(G.SLASH_FIELDGUIDEFOREVER2 == nil and G.SLASH_FIELDGUIDEFOREVER3 == nil, "our given-up slots are nil")
	assert(G.SLASH_FIELDGUIDE1 == "/fieldguide" and G.SLASH_FIELDGUIDE2 == "/fg", "the other addon's globals stay put")

	sim:slash("/fg")
	sim:slash("/fieldguide")
	assert(G.HuntersFieldGuideOpened == 2, "/fg and /fieldguide open the other addon")
	assert(not (G.FieldGuideForeverFrame and G.FieldGuideForeverFrame:IsShown()), "our journal stays closed for them")
	sim:slash("/fgf")
	local frame = assert(G.FieldGuideForeverFrame, "the journal frame exists")
	assert(frame:IsShown(), "/fgf opens our journal")

	local printed = notices(sim)
	assert(#printed == 1, "the shared slash notice prints once")
	assert(printed[1] == NOTICE:format("/fieldguide, /fg"), "the notice names the given-up words")

	scriptedKill(sim, ns)

	local reloaded = sim:reload()
	assert(#notices(reloaded) == 0, "the shared slash notice does not print again after reload")
	local reloadedNs = reloaded.loader.addons.FieldGuideForever.ns
	assert(reloadedNs.db.slashConflictNotified == true, "the printed flag is saved at the top level")
	local rfg, rguide = owners(reloaded.G, "/fg"), owners(reloaded.G, "/fieldguide")
	assert(#rfg == 1 and rfg[1] == "FIELDGUIDE", "/fg stays with the other addon after reload")
	assert(#rguide == 1 and rguide[1] == "FIELDGUIDE", "/fieldguide stays with the other addon after reload")
end)

scenario("slash words stay ours without another addon", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim:login()
	local G = sim.G
	for _, word in ipairs({ "/fg", "/fieldguide", "/fgf" }) do
		local found = owners(G, word)
		assert(#found == 1 and found[1] == "FIELDGUIDEFOREVER", word .. " stays ours")
	end
	assert(G.SLASH_FIELDGUIDEFOREVER1 == "/fieldguide", "slot 1 stays /fieldguide")
	assert(G.SLASH_FIELDGUIDEFOREVER2 == "/fg", "slot 2 stays /fg")
	assert(G.SLASH_FIELDGUIDEFOREVER3 == "/fgf", "slot 3 stays /fgf")
	assert(#sim.chat == 0, "nothing prints without a clash")
	sim:slash("/fg")
	local frame = assert(G.FieldGuideForeverFrame, "the journal frame exists")
	assert(frame:IsShown(), "/fg opens our journal")
	sim:slash("/fieldguide")
	assert(not frame:IsShown(), "/fieldguide closes our journal")
	sim:slash("/fgf")
	assert(frame:IsShown(), "/fgf opens our journal")
	assert(#sim.chat == 0, "nothing prints from our slash words")
end)
