local here = debug.getinfo(1, "S").source:sub(2):match("^(.*)[/\\]") or "."
local Mock = dofile(here .. "/wow_mock.lua")
local wetlands, barrens, loch = "Wetlands", "The Barrens", "Loch Modan"
local shared = false
local areas = { [1008] = 11, [1010] = 11, [2952] = 17, [3268] = 17 }
local npc = {
	GetAllIds = function()
		return { 1008, 1010, 2952, 3268 }
	end,
	GetAll = function(id)
		local spawns = { [areas[id]] = {} }
		if id == 1010 or (shared and id == 3268) then
			spawns[38] = {}
		end
		return { "Fixture " .. id, 10, 11, 0, "", areas[id], spawns }
	end,
}

local function Copy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in pairs(value) do
		copy[key] = Copy(item)
	end
	return copy
end

local function Equal(actual, expected, path)
	if type(expected) ~= "table" then
		assert(actual == expected, path)
		return
	end
	assert(type(actual) == "table", path)
	for key, value in pairs(expected) do
		Equal(actual[key], value, path .. "." .. key)
	end
	for key in pairs(actual) do
		assert(expected[key] ~= nil, path .. "." .. key)
	end
end

local function Login(db, missing)
	local harness = Mock.Harness()
	local env, ns = harness.env, harness.ns
	env.FieldGuideForeverDB = db
	if missing then
		env.GetLibQuestieDB = nil
	else
		env.LibQuestieDB = { Npc = npc }
	end
	harness:Fire("ADDON_LOADED", "FieldGuideForever")
	local before = Copy(db.chars)
	local original = db.chars.Main and db.chars.Main.species[3268]
	harness:Fire("PLAYER_LOGIN")
	harness:RunTimers()
	assert(ns.QuestieDB.State() == (missing and "missing" or "ok"))
	return ns, before, original
end

local function Kills(zone)
	return { count = 2, kills = 2, firstKill = 10, firstKillZone = zone, lastKill = 20, lastKillZone = zone }
end

local function Save(version, moved, existing)
	return {
		version = version,
		chars = {
			Main = { species = { [3268] = moved, [1010] = existing }, unseen = { [3268] = true }, tracked = 3268 },
		},
	}
end

-- Force a frame boundary at each recovery yield, including any inside the character walk.
local function LoginBetweenSlices()
	local harness = Mock.Harness()
	local env, ns = harness.env, harness.ns
	local save = Save(5, Kills(wetlands))
	env.FieldGuideForeverDB = save
	env.LibQuestieDB = { Npc = npc }
	local recover = ns.RecoverMoved
	ns.RecoverMoved = function(zones, yield)
		recover(zones, function()
			Mock.clock = Mock.clock + 3
			yield()
		end)
	end
	harness:Fire("ADDON_LOADED", "FieldGuideForever")
	harness:Fire("PLAYER_LOGIN")
	harness:RunTimers()
	assert(ns.QuestieDB.State() == "loading" and save.recoverMoved)
	save.chars.Late = Copy(save.chars.Main)
	while #Mock.timers > 0 do
		harness:RunTimers()
		if save.recoverMoved then
			assert(save.chars.Main.species[3268] and save.chars.Late.species[3268], "partial recovery between frames")
		end
	end
	assert(ns.QuestieDB.State() == "ok" and save.recoverMoved == nil)
	for _, state in ipairs({ save.chars.Main, save.chars.Late }) do
		assert(state.species[1010].kills == 2 and not state.species[3268])
	end
end
LoginBetweenSlices()

local db = Save(5, Kills(wetlands))
db.chars.Alt = { species = { [3268] = { firstSighting = 10, firstSightingZone = wetlands } } }
local ns, before, original = Login(db)
local main = db.chars.Main
assert(main.species[1010] == original, "the moved record returns intact")
assert(not main.species[3268] and not main.unseen[3268] and main.tracked == 3268)
Equal(db.chars.Alt.species, { [1010] = before.Alt.species[3268] }, "sighting")
assert(db.version == 6 and db.recoverMoved == nil)

main.species[3268] = Kills(wetlands)
assert(ns.RecordKill("Fixture 3268", 3268))
local again, snapshot = Login(db)
Equal(db.chars, snapshot, "second login")
assert(again.RecordKill("Fixture 3268", 3268).kills == 2)
local _, third = Login(db)
Equal(db.chars, third, "fresh kills")

local function Unchanged(save, reason)
	local _, migrated = Login(save)
	Equal(save.chars, migrated, reason)
	assert(save.recoverMoved == nil)
end

for _, version in ipairs({ 0, 1, 6 }) do
	Unchanged(Save(version, Kills(wetlands)), "schema " .. version)
end
Unchanged(Save(5, Kills(barrens)), "genuine")
shared = true
Unchanged(Save(5, Kills(loch)), "both creatures listed")
shared = false
local mixed = Kills(wetlands)
mixed.lastKillZone = barrens
Unchanged(Save(5, mixed), "mixed kills")
mixed = Kills(wetlands)
mixed.firstShinyZone = barrens
Unchanged(Save(5, mixed), "mixed tier")
mixed = Kills(wetlands)
mixed.lastKillZone = nil
Unchanged(Save(5, mixed), "missing last zone")
mixed = Kills(wetlands)
mixed.firstKillZone = nil
Unchanged(Save(5, mixed), "missing first zone")
Unchanged(Save(5, Kills(wetlands), mixed), "missing existing first zone")
Unchanged(Save(5, Kills("")), "empty")
Unchanged(Save(5, Kills("Unknown")), "unknown")
Unchanged(Save(5, {}), "no sighting")
Unchanged(Save(5, Kills(wetlands), Kills(barrens)), "foreign existing zone")
Unchanged({ version = 5, chars = { Main = { species = { [2952] = Kills(wetlands) } } } }, "unpaired")

local moved, existing = Kills(wetlands), Kills(loch)
moved.count, moved.kills, moved.killsEstimated, moved.sharedKillsBaseline = 8, 8, true, 3
moved.bronze, moved.silver, moved.gold, moved.shiny = 4, 2, 1, 1
existing.count, existing.kills, existing.sharedKillsBaseline = 5, 5, 1
existing.bronze, existing.silver, existing.gold, existing.shiny = 1, 1, 2, 1
existing.firstKill, existing.lastKill = 30, 40
moved.firstSighting, moved.firstSightingZone = 9, wetlands
existing.firstSighting, existing.firstSightingZone = 8, loch
moved.firstBronze, moved.firstBronzeZone = 10, wetlands
existing.firstSilver, existing.firstSilverZone = 30, loch
moved.firstGold, moved.firstGoldZone = 12, wetlands
existing.firstGold, existing.firstGoldZone = 35, loch
moved.firstShiny, moved.firstShinyZone = 15, wetlands
db = Save(4, moved, existing)
Login(db)
Equal(db.chars.Main.species, {
	[1010] = {
		count = ns.Model.MASTERED_AT,
		kills = 13,
		killsEstimated = true,
		sharedKillsBaseline = 4,
		bronze = 5,
		silver = 3,
		gold = 3,
		shiny = 2,
		firstKill = 10,
		firstKillZone = wetlands,
		lastKill = 40,
		lastKillZone = loch,
		firstSighting = 8,
		firstSightingZone = loch,
		firstBronze = 10,
		firstBronzeZone = wetlands,
		firstSilver = 30,
		firstSilverZone = loch,
		firstGold = 12,
		firstGoldZone = wetlands,
		firstShiny = 15,
		firstShinyZone = wetlands,
	},
}, "merge")

db = Save(3, Kills(wetlands), Kills(loch))
db.chars.Main.species[3268].lastKill = 50
Login(db)
local merged = db.chars.Main.species[1010]
assert(merged.lastKill == 50 and merged.lastKillZone == wetlands and merged.sharedKillsBaseline == nil)

db = Save(2, Kills(wetlands))
for _ = 1, 2 do
	local _, migrated = Login(db, true)
	assert(db.version == 6 and db.recoverMoved == true)
	Equal(db.chars, migrated, "waiting")
end
Login(db)
assert(db.recoverMoved == nil and db.chars.Main.species[1010] and not db.chars.Main.species[3268])
print("recovery: ok")
