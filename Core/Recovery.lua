---@type string, FGNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Original ID to misplaced ID for unambiguous moves between creatures with separate habitats.
local MOVES = {
	[1010] = 3268,
	[1012] = 3273,
	[1013] = 6375,
	[1014] = 3461,
	[1015] = 3256,
	[1016] = 3252,
	[1017] = 3240,
	[1018] = 3248,
	[1019] = 5865,
	[1020] = 3398,
	[1103] = 3100,
	[1104] = 3124,
	[1105] = 3125,
	[1106] = 3101,
	[1108] = 3122,
	[1110] = 3121,
	[1112] = 3118,
	[1115] = 3128,
	[1116] = 3129,
	[1117] = 5937,
	[1118] = 5823,
	[1205] = 2970,
	[1206] = 2962,
	[1207] = 2963,
	[1210] = 2949,
	[1211] = 2950,
	[1212] = 2951,
	[1213] = 10617,
	[1214] = 2961,
	[1217] = 5807,
	[1218] = 3068,
	[1301] = 2031,
	[1303] = 2034,
	[1304] = 1995,
	[1305] = 1996,
	[1307] = 1986,
	[1308] = 1999,
	[1309] = 1998,
	[1310] = 1988,
	[1311] = 1989,
	[1312] = 2008,
	[1313] = 2009,
	[1314] = 7235,
	[1315] = 2012,
	[1316] = 2039,
	[1317] = 2038,
	[1402] = 69,
	[1404] = 6,
	[1405] = 257,
	[1407] = 38,
	[1411] = 123,
	[1412] = 124,
	[1413] = 46,
	[1414] = 578,
	[1415] = 545,
	[1416] = 327,
	[1417] = 471,
	[1418] = 472,
	[1501] = 157,
	[1502] = 454,
	[1504] = 154,
	[1505] = 114,
	[1508] = 122,
	[1509] = 504,
	[1511] = 636,
	[1513] = 517,
	[1514] = 834,
	[1515] = 126,
	[1516] = 572,
	[1518] = 519,
	[1519] = 1424,
	[1701] = 475,
	[1702] = 476,
	[1703] = 1161,
	[1719] = 14273,
	[1804] = 1525,
	[1805] = 10497,
	[1806] = 1549,
	[1812] = 4281,
	[1813] = 1543,
	[1815] = 507,
	[1816] = 99,
	[1901] = 2529,
	[1907] = 1675,
	[1912] = 2271,
	[1913] = 2272,
	[1915] = 5352,
	[1916] = 534,
}

-- Every saved zone must list the original creature and exclude the other one.
-- The last kill zone rules out a later kill mixed into the moved record.
---@param entry FGSpeciesState
---@param home table<string, boolean>
---@param foreign? table<string, boolean>
---@return boolean
local function Matches(entry, home, foreign)
	for field in pairs(ns.Model.SPECIMEN_ZONES) do
		local name = entry[field]
		if name and (name == "" or not home[name] or (foreign and foreign[name])) then
			return false
		end
	end
	if entry.kills > 0 or entry.count > 0 then
		return entry.firstKillZone ~= nil and (not foreign or entry.lastKillZone ~= nil)
	end
	return not foreign or entry.firstSightingZone ~= nil
end

---@param zones FGZone[]
---@param yield fun()
function ns.RecoverMoved(zones, yield)
	local db = ns.db
	if not db or not db.recoverMoved then
		return
	end

	local names = {}
	for source, destination in pairs(MOVES) do
		names[source], names[destination] = {}, {}
	end
	for _, zone in ipairs(zones) do
		for _, species in ipairs(zone.species) do
			local listed = names[species.id]
			if listed then
				listed[zone.name] = true
			end
			yield()
		end
	end

	-- Do not yield here: character adoption can add a key to db.chars between frames.
	for _, state in pairs(db.chars) do
		local records = state.species
		for source, destination in pairs(MOVES) do
			local moved, current = records[destination], records[source]
			if
				moved
				and Matches(moved, names[source], names[destination])
				and (not current or Matches(current, names[source]))
			then
				records[source] = current and ns.Model.MergeEntries(current, moved) or moved
				records[destination] = nil
				if state.unseen then
					state.unseen[destination] = nil
				end
			end
		end
	end
	db.recoverMoved = nil
end
