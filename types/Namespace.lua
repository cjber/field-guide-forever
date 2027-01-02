---@meta

-- The addon namespace every TOC file receives as its second vararg, and the catalogue, saved-state and UI records that
-- pass between those files. These declarations never load in the client.

-- A creature in the catalogue, built from QuestieDB rows by Integrations/QuestieDB.lua. API.lua's copies carry only
-- the identity, level and zone fields, so the rest are optional.
---@class FGSpecies
---@field id integer NPC ID
---@field name string
---@field minLevel integer 0 when unknown
---@field maxLevel integer 0 when unknown
---@field family string creature type name, "Unknown" when the client has none
---@field rare boolean QuestieDB rank 2
---@field familyID? integer CreatureFamily ID
---@field creatureTypeID? integer
---@field rank? integer QuestieDB rank: 0 normal, 1 elite, 2 rare, 3 boss
---@field boss? boolean QuestieDB rank 3
---@field zoneID? integer QuestieDB's AreaTable ID
---@field spawns? table<integer, number[][]> AreaTable ID -> { x, y } points on a 0 to 100 scale, read on demand
---@field zone? string the name of the zone the species is listed under
---@field lore? string

-- An open-world zone and the species listed in it.
---@class FGZone
---@field id integer AreaTable ID
---@field name string
---@field continent string
---@field species FGSpecies[]

-- A dungeon or raid map and the species whose spawns are inside it.
---@class FGInstance
---@field id integer Map ID
---@field name string
---@field instanceType integer Map.InstanceType: 1 dungeon, 2 raid
---@field species FGSpecies[]
---@field speciesById? table<integer, FGSpecies> only while Integrations/QuestieDB.lua is building the list

-- One species' saved progress for a character. The firsts are time() stamps and the zone where each happened.
---@class FGSpeciesState
---@field count integer specimens toward mastery, capped at Model.MASTERED_AT
---@field kills integer
---@field killsEstimated? boolean the kills came from a save that counted only specimens
---@field bronze integer bronze spawns found
---@field silver integer silver spawns found
---@field gold integer gold spawns found
---@field shiny integer shiny spawns found
---@field lastKill? number
---@field lastKillZone? string
---@field firstKill? number
---@field firstKillZone? string
---@field firstSighting? number
---@field firstSightingZone? string
---@field firstBronze? number
---@field firstBronzeZone? string
---@field firstSilver? number
---@field firstSilverZone? string
---@field firstGold? number
---@field firstGoldZone? string
---@field firstShiny? number
---@field firstShinyZone? string
---@field sharedKillsBaseline? integer kills already counted before this addon observed them, subtracted by Model.ObservedKills

-- One boss encounter's saved record. Difficulty tables are keyed by the difficulty ID as a string.
---@class FGEncounterState
---@field id integer encounter ID
---@field name string
---@field instance string
---@field kills? integer
---@field sightings? integer
---@field difficulties? table<string, integer> difficulty ID -> kills
---@field difficultyNames? table<string, string> difficulty ID -> the client's name for it
---@field firstSighting? number
---@field firstSightingDifficulty? integer
---@field firstSightingDifficultyName? string
---@field firstKill? number
---@field firstDifficulty? integer
---@field firstDifficultyName? string

-- A character's saved state: species keyed by NPC ID, encounters keyed by encounter ID as a string.
---@class FGState
---@field species table<integer, FGSpeciesState>
---@field encounters table<string, FGEncounterState>
---@field tracked? integer the NPC ID the journal tracks
---@field unseen? table<integer, true> species recorded since the journal last showed them, tagged New in the list

---@class FGOptions
---@field showUndiscovered? boolean
---@field showSightingLog? boolean
---@field creatureTooltips? boolean show journal progress on creature unit tooltips
---@field microButton? nil removed setting, cleared at load
---@field minimapButtonAngle? nil removed setting, cleared at load
---@field minimapButtonHidden? nil removed setting, cleared at load
---@field discoveryText? boolean announce a first kill in the explored-area line
---@field toastPoint? {[1]: string, [2]: string, [3]: number, [4]: number}
---@field milestoneToasts? boolean show the achievement toast for silver, gold, shiny, mastery and zone milestones

-- FieldGuideForeverDB after Migrate.
---@class FGDB
---@field version integer
---@field recoverMoved? boolean waiting for a catalogue to check displaced records
---@field chars table<string, FGState> keyed by "Name-Realm"
---@field options FGOptions
---@field trackerHost? ForeverTrackerLegacySettings Field Guide's old tracker table, copied once by ForeverCore
---@field slashConflictNotified? boolean the one-time line naming the slash words another addon took has printed
---@field errors? ForeverCaughtError[] the shared error journal: earlier sessions' errors, for the report
---@field log? ForeverDebugLogStore the shared debug log ring: recent lines, for the report

-- How many spawns of one coat this character has found, one entry for each rung of the ladder.
---@class FGVariant
---@field known boolean
---@field count integer
---@field target integer

-- One line of the session's sighting log.
---@class FGSighting
---@field time number
---@field zone string
---@field species string
---@field kind string "kill", "silver", "gold", "shiny", "sighting", "boss-first", "boss-kill" or "boss-sighting"

-- A record the public API's spawn queries return: one QuestieDB spawn point resolved to a uiMapID.
---@class FGSpawn
---@field speciesID integer
---@field name string
---@field rare boolean
---@field catalogued boolean
---@field minLevel integer 0 when unknown
---@field maxLevel integer 0 when unknown
---@field map integer uiMapID
---@field x number 0 to 1
---@field y number 0 to 1

-- Core/API.lua's spawn index, built once the catalogue is ready.
---@class FGSpawnCache
---@field species table<integer, FGSpawn[]> NPC ID -> spawns
---@field zones table<integer, FGSpawn[]> AreaTable ID -> spawns

-- Model.Sightings: the session log, newest first, with the Model functions that change it.
---@class FGSightingLog
---@field [integer] FGSighting
local FGSightingLog = {}

---@param entry FGSighting
---@return FGSighting
function FGSightingLog.Add(entry) end

---@param entry FGSighting
---@return FGSighting
function FGSightingLog.Push(entry) end

function FGSightingLog.Clear() end

---@return FGSightingLog
function FGSightingLog.List() end

-- A row of the creature list (UI/List.lua) and the widgets it is drawn with.
---@class FGListRow : Button
---@field Background Texture
---@field Selected Texture
---@field Hover Texture
---@field Icon Texture
---@field Name FontString
---@field Sub FontString
---@field Mark Texture the best variant's quality mark, or hidden for an undiscovered species
---@field Border Texture
---@field New FontString
---@field index? integer
---@field iconSpecies? integer
---@field species? FGSpecies
---@field entry? FGListEntry

-- The journal window (UI/Window.lua): the client's portrait frame and native chrome.
---@class FGWindowFrame : PortraitFrameTemplate, BackdropTemplate

-- A side tab of the journal window.
---@class FGTabButton : LargeSideTabButtonTemplate
---@field tooltipText string
---@field key string
---@field GetTooltipTextSetupFunction fun(): fun(tooltip: GameTooltip): boolean

-- A button UI/Window.lua makes, with its label font string.
---@class FGButton : SharedButtonSmallTemplate
---@field Label FontString

-- A row of the creature list: the species, its saved progress and the zone it is listed under.
---@class FGListEntry
---@field species FGSpecies
---@field state? FGSpeciesState
---@field zone? FGZone

-- Data/Client.lua: client tables generated from wago.tools.
---@class FGClientData
---@field build string
---@field continents table<integer, string> continent Map ID -> name
---@field zones table<integer, {name: string, continent: integer}> AreaTable ID -> name and the Map ID it is on
---@field maps table<integer, {name: string, instanceType: integer}> Map ID -> name and Map.InstanceType
---@field families table<integer, string> CreatureFamily ID -> name
---@field portraits table<integer, integer> CreatureDisplayInfo ID -> portrait texture file ID
---@field mapOverlays table<integer, table[]> uiMap ID -> { offsetX, offsetY, width, height, { tile file IDs } }

-- Data/CreatureIcons.lua: per-NPC creature type, family, model icon and display ID, packed into one number each.
---@class FGCreatureInfo
---@field icons table<integer, string> icon index -> icon path
---@field types table<integer, string> creature type ID -> name
---@field entries table<integer, integer> NPC ID -> packed display ID, icon index, type ID and family ID
local FGCreatureInfo = {}

-- The creature type ID, family ID, model icon path and client display ID for an NPC, or nil for an NPC the table
-- does not list.
---@param npcID number?
---@return integer? typeID
---@return integer? familyID
---@return string? icon
---@return integer? displayID
function FGCreatureInfo.Get(npcID) end

-- Where Integrations/QuestieDB.lua has got with the catalogue.
---@alias FGCatalogueStatus "missing"|"loading"|"ok"|"unsupported"

-- Integrations/QuestieDB.lua: reads, places and reports the catalogue.
---@class FGQuestieDBModule
---@field State fun(): FGCatalogueStatus
---@field AreaMaps fun(): table<integer, integer>?, table<integer, integer>?
---@field Spawns fun(species: FGSpecies?): table<integer, number[][]>? the species' spawn points, read on demand
---@field Start fun(onReady: fun())
---@field Prompt fun(): boolean

-- What Model.Record reports about one kill.
---@class FGRecordResult
---@field count integer
---@field kills integer
---@field rank integer
---@field previousRank integer
---@field tier string the spawn's rung: bronze, silver, gold or shiny
---@field bestTier? string
---@field newlyDiscovered boolean
---@field firstKill boolean
---@field firstTier boolean
---@field firstBronze boolean
---@field firstSilver boolean
---@field firstGold boolean
---@field firstShiny boolean

-- The section FGF hands ForeverCore's tracker column: Blizzard's ObjectiveTrackerModuleTemplate with UI/Tracker.lua's
-- layout.
---@class FGTrackerModule : Frame, ObjectiveTrackerModuleTemplate, ForeverTrackerModule
---@field uiOrder? number
---@field parentContainer? Frame
---@field headerText? string
---@field GetBlock fun(self: FGTrackerModule, id: number): FGTrackerBlock
---@field LayoutBlock fun(self: FGTrackerModule, block: FGTrackerBlock): boolean
---@field LayoutContents fun(self: FGTrackerModule)
---@field MarkDirty fun(self: FGTrackerModule)

-- One species' block in that section: a header line and its objective lines.
---@class FGTrackerBlock
---@field SetHeader fun(self: FGTrackerBlock, text: string)
---@field AddObjective fun(self: FGTrackerBlock, key: number, text: string)

---@class FGNamespace
---@field Credits ForeverCreditsData the player credits Data/Credits.lua generates for the shared Thanks page
---@field L table<string, string> English phrases are the keys; an untranslated key reads as itself
---@field ClientData FGClientData
---@field CreatureInfo FGCreatureInfo
---@field ready boolean true once the saved variables are migrated
---@field db? FGDB
---@field SCHEMA integer
---@field catalogueStatus? FGCatalogueStatus
---@field Zones FGZone[]
---@field Instances FGInstance[]
---@field ZoneByName table<string, FGZone> lower-case name -> zone
---@field SpeciesById table<integer, FGSpecies>
---@field SpeciesByZoneName table<FGZone, table<string, FGSpecies>> lower-case name -> species, built with the catalogue
---@field SpeciesZone table<integer, FGZone> NPC ID -> the zone the species is listed under
---@field Model FGModel
---@field API FGPublicAPI
---@field Stats FGStatsModule
---@field QuestieDB FGQuestieDBModule
---@field Settings FGSettingsModule
---@field Art FGArt
---@field Rarity FGRarity
---@field Tooltip FGTooltipModule
---@field List FGList
---@field Detail FGDetail
---@field InstancesView FGInstancesView
---@field Window FGWindow
---@field Tracker FGTracker the section UI/Tracker.lua puts in ForeverCore's tracker column
---@field Discovery FGDiscovery
---@field core ForeverCoreAddon the addon's own ForeverCore services: journal, log, report and map canvas
---@field broken? boolean set when an installed ForeverCore is too old, so the addon's files stop
---@field ForeverRequire fun(ready: boolean): boolean the shared out-of-date warning, from Core/ForeverRequire.lua
---@field Slash { key: string, [integer]: string } the slash words Core/Core.lua registers and their SlashCmdList key (Core/Require.lua)
---@field AfterEvents fun(callback: fun(), ...: string) calls back once the named loading events have fired, waiting only for those still to come (Core/ForeverRequire.lua)
---@field icon string the client icon every in-game identity surface draws, read from ## X-Forever-Icon
---@field ReportTitle string the localized title shown by the shared report window
---@field ReportLines fun(): string[] this addon's own lines in the report
---@field RecoverMoved fun(zones: FGZone[], yield: fun())
---@field BuildCatalogue fun(zones?: FGZone[], instances?: FGInstance[], yield?: fun())
---@field FindZone fun(name: string?): FGZone?
---@field CurrentZone fun(): FGZone?
---@field FindSpecies fun(name: string?, zone: FGZone?): FGSpecies?
---@field UnitTier fun(unit: string): string? the spawn tier of a unit token, nil when it has none
---@field NotifyAPIChange fun(name: "sighting"|"tier"|"zone"|"specimen"|"tracked")
---@field CharacterKey fun(): string?
---@field Migrate fun(db: any): FGDB, boolean?
---@field GetCharacterState fun(create?: boolean): FGState?
---@field Initialize fun()
---@field OnProgress fun(fn: fun())
---@field OnRecord fun(fn: fun(species: FGSpecies, zone: FGZone, result: FGRecordResult))
---@field FireProgress fun()
---@field NpcId fun(guid: string?): integer?
---@field RecordKill fun(name: string?, npcId: integer?, guid: string?): table?
---@field RecordSighting fun(unit: string): boolean
---@field On fun(event: string, fn: function, filter?: fun(...): boolean): boolean
---@field Readable fun(value: any): any the value, or nil when the client keeps it secret
---@field Usable fun(frame: Frame?): boolean false for nil or a forbidden frame
---@field RarityPreviewActive fun(): boolean true while /fg preview marks every creature
---@field OpenGuide fun()

---@class FGGlobal
---@field API FGPublicAPI

---@type FGGlobal
FieldGuideForever = nil

---@type table?
FieldGuideForeverDB = nil
