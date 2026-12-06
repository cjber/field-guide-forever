-- luacheck: read globals scenario
-- Core flows: /fg opens the journal, a recorded kill lists its creature, picking the creature reads its entry with
-- the research rank its kills earned, and tracking it from the entry shows it as tracked. Each runs with the gamepad
-- interface off and on.
for _, gamepad in ipairs({ false, true }) do
	scenario(
		"the journal lists a killed creature and reads its entry (gamepad " .. (gamepad and "on" or "off") .. ")",
		function(sim)
			dofile("tests/sim/forever_core.lua").install(sim)
			sim:login()
			sim:setGamepad(gamepad)
			local G = sim.G
			local ns = sim.loader.addons.FieldGuideForever.ns

			local species = { id = 1201, name = "Snow Leopard", minLevel = 7, maxLevel = 8, family = "Beast" }
			local zone = { id = 1, name = "Dun Morogh", species = { species } }
			ns.Zones = { zone }
			ns.BuildCatalogue()
			-- The sim has no QuestieDB; the fixture catalogue stands in for a loaded one.
			ns.catalogueStatus = "ok"
			sim.impl.GetZoneText = function()
				return zone.name
			end

			sim:slash("/fg")
			local frame = assert(G.FieldGuideForeverFrame, "the journal frame exists")
			assert(frame:IsShown(), "/fg opens the journal")

			for index = 1, 3 do
				local guid = string.format("Creature-0-1-0-1-1201-%010X", index)
				assert(ns.RecordKill(species.name, species.id, guid), "the kill is recorded")
			end
			sim:advance(1)

			local row
			for _, candidate in ipairs(ns.List.rows) do
				if candidate:IsShown() and candidate.species and candidate.species.id == species.id then
					row = candidate
				end
			end
			assert(row, "the killed creature is listed in the journal")
			assert(row.Name:GetText() == species.name, "the row names the creature")

			sim:click(row, "LeftButton")
			assert(ns.Detail.name:GetText() == species.name, "the entry names the creature")
			assert(ns.Detail.rank:GetText() == "Observed", "three kills read as Observed")

			sim:click(ns.Window.trackButton, "LeftButton")
			assert(ns.Tracker.IsTracked(species.id), "Track Species tracks the creature")
			assert(ns.Window.trackButton.Label:GetText() == "Tracking", "the button reads Tracking")

			sim:slash("/fg")
			assert(not frame:IsShown(), "/fg again closes the journal")
			sim:expectNoErrors()
		end
	)
end
