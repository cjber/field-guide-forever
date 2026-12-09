---@meta

-- The parts of QuestieDB (GetLibQuestieDB, contract 6, github.com/Questie/QuestieDB) and Questie
-- (github.com/Questie/Questie) that Integrations/QuestieDB.lua reads. Both are optional dependencies,
-- so every read checks the type at runtime first.

-- An entity reader: the library's Npc.
---@class FGQuestieEntity
---@field GetAllIds fun(): integer[]
---@field GetAll fun(id: integer, keys: string[]): table? the fields in `keys` order; nil for an unknown ID
---@field Get fun(id: integer, key: string): any one field, or nil for an unknown ID

---@class FGQuestieSupport
---@field Get fun(moduleName: string): table? Get("ZoneDB").private holds the zone tables as Lua source

---@class FGLibQuestieDB
---@field Npc FGQuestieEntity
---@field Support FGQuestieSupport

---@param contract integer
---@param addonName string
---@return FGLibQuestieDB? library nil when QuestieDB refuses the contract
---@return string? message
function GetLibQuestieDB(contract, addonName) end

---@class FGQuestieAPI
---@field RegisterOnReady fun(callback: fun())

---@class FGQuestie
---@field API? FGQuestieAPI

---@type FGQuestie?
Questie = nil
