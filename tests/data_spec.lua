local here = debug.getinfo(1, "S").source:sub(2):match("^(.*)[/\\]") or "."
local Mock = dofile(here .. "/wow_mock.lua")
local harness = Mock.Harness()
local ns = harness.ns
-- No QuestieDB installed: it defines no GetLibQuestieDB.
harness.env.GetLibQuestieDB = nil
ns.QuestieDB.Start(function()
	error("missing QuestieDB cannot become ready")
end)
assert(ns.QuestieDB.State() == "missing", "missing shared data is an explicit state")
local barrens, shadowfang, hinterlands
for id, zone in pairs(ns.ClientData.zones) do
	if zone.name == "The Barrens" then
		barrens = id
	elseif zone.name == "Shadowfang Keep" and zone.continent == 33 then
		shadowfang = id
	elseif zone.name == "The Hinterlands" and zone.continent == 0 then
		hinterlands = id
	end
end
assert(barrens, "pinned client constants contain the Barrens")
assert(shadowfang and ns.ClientData.zones[shadowfang].continent == 33, "instance area data points to its client map")
assert(
	hinterlands and ns.ClientData.zones[hinterlands].continent ~= 47,
	"outdoor area IDs do not equal instance map IDs"
)
ns.db = { version = ns.SCHEMA, chars = { ["Player-Realm"] = { species = { [1007] = { count = 4 } } } } }
local fixture = {
	[1007] = {
		name = "Mosshide Gnoll",
		minLevel = 4,
		maxLevel = 5,
		rank = 0,
		subName = "",
		zoneID = barrens,
		spawns = { [barrens] = {} },
	},
	[50001] = {
		name = "Fixture Beast",
		minLevel = 4,
		maxLevel = 5,
		rank = 0,
		subName = "Beast",
		zoneID = barrens,
		spawns = { [barrens] = {} },
	},
	[50002] = {
		name = "Fixture Boss",
		minLevel = 60,
		maxLevel = 60,
		rank = 3,
		subName = "Boss",
		zoneID = 0,
		spawns = { [shadowfang] = {} },
	},
	[50003] = {
		name = "Hinterlands Boss",
		minLevel = 60,
		maxLevel = 60,
		rank = 3,
		subName = "Dragon",
		zoneID = hinterlands,
		spawns = { [hinterlands] = {} },
	},
}
harness.env.LibQuestieDB = {
	Npc = {
		GetAllIds = function()
			return { 1007, 50001, 50002, 50003 }
		end,
		GetAll = function(id, fields)
			local row, values = fixture[id], {}
			for _, field in ipairs(fields) do
				values[#values + 1] = row[field]
			end
			return values
		end,
	},
}
local ready = 0
ns.QuestieDB.Start(function()
	ready = ready + 1
end)
harness:RunTimers()
assert(ready == 1 and ns.QuestieDB.State() == "ok", "populated shared data becomes ready")
assert(ns.SpeciesById[1007].id == 1007, "the game NPC id is the stable species identity")
assert(ns.SpeciesById[50001].family == "Unknown", "an NPC title is not treated as its creature type")
assert(ns.SpeciesById[50001].zone == "The Barrens", "outdoor NPCs group under their client zone")
local progress = ns.db.chars["Player-Realm"].species[1007]
assert(progress and progress.count == 4, "catalogue build must preserve progress on NPC 1007")
local bossMap
for _, map in ipairs(ns.Instances) do
	if map.id == 33 then
		bossMap = map
	end
end
assert(bossMap and bossMap.species[1].id == 50002 and bossMap.species[1].boss, "instance bosses group under their map")
assert(bossMap.name == "Shadowfang Keep", "instance grouping resolves area IDs through their parent map")
for _, map in ipairs(ns.Instances) do
	assert(map.id ~= 47, "an outdoor area ID is not mistaken for the Razorfen Kraul map")
end
assert(ns.SpeciesById[50003] and ns.SpeciesById[50003].zone == "The Hinterlands", "outdoor NPCs stay in their zone")
local generator = assert(io.open(here .. "/../tools/gen_zones.py"))
local pinned = generator:read("*a"):match('\nBUILD = "([%d.]+)"')
generator:close()
assert(pinned and ns.ClientData.build == pinned, "generated constants retain the build tools/gen_zones.py pins")
print("data: ok")
