-- Measure the real login timers, including setup and publication, without relying on machine speed.
local here = debug.getinfo(1, "S").source:sub(2):match("^(.*)[/\\]") or "."
local Mock = dofile(here .. "/wow_mock.lua")
local jit = require("jit")
jit.off()

local harness = Mock.Harness()
local env, ns = harness.env, harness.ns
local outdoors = {}
for id, zone in pairs(ns.ClientData.zones) do
	if zone.continent == 0 or zone.continent == 1 then
		outdoors[#outdoors + 1] = id
	end
end
table.sort(outdoors)
local ids, answers = {}, {}
for index = 1, 4300 do
	local id = 70000 + index
	-- Give the first zone 300 extra species on top of the usual 20.
	local slot = index > 4000 and 0 or (index - 1) % 200
	local area = outdoors[slot + 1]
	local spawns = { [area] = {} }
	-- Areas 1977 and 3377 both belong to map 309. Area 209 belongs to map 33.
	if index % 50 == 0 then
		spawns[1977], spawns[3377], spawns[209] = {}, {}, {}
	end
	ids[index] = id
	answers[id] = { "Fixture " .. index, 10, 11, 0, "", area, spawns }
end
env.LibQuestieDB = {
	Npc = {
		GetAllIds = function()
			return ids
		end,
		GetAll = function(id)
			return answers[id]
		end,
	},
}
env.C_Map.GetAreaInfo = function(id)
	return ns.ClientData.zones[id].name
end

-- With traces disabled the count hook sees Lua instructions in the build coroutine too.
-- Advance the mock clock in 100-instruction steps, with 2,000 instructions per millisecond.
-- A busy zone alone exceeds this budget, regardless of where its slice starts.
local instructions, timed = 0
local function Tick()
	instructions = instructions + 100
end
env.debugprofilestop = function()
	timed = true
	return instructions / 2000
end
harness:Fire("ADDON_LOADED", "FieldGuideForever")
harness:Fire("PLAYER_LOGIN")

local original = {}
for _, key in ipairs({ "Zones", "Instances", "SpeciesById", "ZoneByName", "SpeciesZone", "SpeciesByZoneName" }) do
	original[key] = assert(ns[key])
end
local slices, maximum = {}, 0
while #Mock.timers > 0 do
	local timer = table.remove(Mock.timers, 1)
	instructions, timed = 0, false
	debug.sethook(Tick, "", 100)
	timer()
	debug.sethook()
	-- Window refresh timers share the queue but do not start a slice clock.
	if timed then
		slices[#slices + 1] = instructions
		maximum = math.max(maximum, instructions)
	end
	if ns.QuestieDB.State() ~= "ok" then
		for key, value in pairs(original) do
			assert(ns[key] == value, key .. " published before the build finished")
		end
	end
end
assert(ns.QuestieDB.State() == "ok" and #slices > 1)
print(("login: %d slices, first %d, last %d, max %d instructions"):format(#slices, slices[1], slices[#slices], maximum))
-- Allow 10% over the 2 ms budget to finish one NPC, zone or instance and schedule the next timer.
assert(maximum <= 4400, "a login slice exceeded 4,400 instructions")

assert(#ns.Zones == 200)
for index, zone in ipairs(ns.Zones) do
	assert(#zone.species == (index == 1 and 320 or 20))
	local previous = 0
	for _, species in ipairs(zone.species) do
		assert(species.id > previous and ns.SpeciesById[species.id] == species)
		assert(ns.SpeciesZone[species.id] == zone and ns.FindSpecies(species.name, zone) == species)
		previous = species.id
	end
end
assert(#ns.Instances == 2 and ns.Instances[1].id == 33 and ns.Instances[2].id == 309)
for _, instance in ipairs(ns.Instances) do
	assert(#instance.species == 86)
	for index, species in ipairs(instance.species) do
		assert(species.id == 70000 + index * 50, "each NPC appears once per instance in ID order")
	end
end
