-- luacheck: globals SlashCmdList SLASH_FIELDGUIDE1 SLASH_FIELDGUIDE2 HuntersFieldGuideOpened
-- The slash globals Hunter's Field Guide sets.
SLASH_FIELDGUIDE1 = "/fieldguide"
SLASH_FIELDGUIDE2 = "/fg"
HuntersFieldGuideOpened = 0
SlashCmdList["FIELDGUIDE"] = function()
	HuntersFieldGuideOpened = HuntersFieldGuideOpened + 1
end
