-- The options page: two headings (Journal, Announcements), the rows under them in order, and Defaults.
local here = debug.getinfo(1, "S").source:sub(2):match("^(.*)[/\\]") or "."
local Mock = dofile(here .. "/wow_mock.lua")

local harness = Mock.Harness()
harness:Fire("ADDON_LOADED", "FieldGuideForever")
harness:Fire("PLAYER_LOGIN")
local panel = harness.ns.Settings.panel
assert(panel, "the settings page was not registered")

local headings = 0
for _, row in ipairs(panel.settingsRows) do
	if row.header then
		headings = headings + 1
	end
end
assert(headings == 2, "expected two headings, got " .. headings)
assert(panel.settingsRows[1].header, "the page opens on a heading")
assert(harness.ns.L["Journal"] == "Journal" and harness.ns.L["Announcements"] == "Announcements", "heading phrases")

-- Clicking Defaults restores every Journal and Announcements checkbox to true without touching the shared Attach row.
local defaultsButton = panel.foreverDefaultsButton
assert(defaultsButton, "the Defaults button was not created")
assert(defaultsButton:GetText() == "Defaults", "the Defaults button uses the client's label")
local attach = panel.foreverAttach
assert(attach, "the shared Attach tick box was not added")

local checks = {}
for _, row in ipairs(panel.settingsRows) do
	local widget = row.widget
	if widget and widget.template == "InterfaceOptionsCheckButtonTemplate" and widget ~= attach then
		checks[#checks + 1] = widget
	end
end
assert(#checks == 5, "expected five Journal and Announcements checkboxes, got " .. #checks)

for _, check in ipairs(checks) do
	assert(check:GetChecked() == true, "checkbox starts checked")
	check:SetChecked(false)
	check:GetScript("OnClick")(check)
	assert(check:GetChecked() == false, "checkbox turned off")
end

local options = harness.ns.db.options
local keys = {
	"showUndiscovered",
	"showSightingLog",
	"creatureTooltips",
	"discoveryText",
	"milestoneToasts",
}
for _, key in ipairs(keys) do
	assert(options[key] == false, key .. " was saved as false")
end

attach:SetChecked(false)
attach:GetScript("OnClick")(attach)
assert(attach:GetChecked() == false, "Attach tick box turned off")
assert(harness.env.ForeverCore.TrackerHost.GetSettings().attached == false, "Attach saved as false")

defaultsButton:GetScript("OnClick")(defaultsButton)

for _, key in ipairs(keys) do
	assert(options[key] == true, key .. " was not restored to true by Defaults")
end
for index, check in ipairs(checks) do
	assert(check:GetChecked() == true, "checkbox " .. index .. " was not re-ticked by Defaults")
end
assert(attach:GetChecked() == false, "Defaults must not touch the Attach tick box")
assert(harness.env.ForeverCore.TrackerHost.GetSettings().attached == false, "Defaults must not touch Attach setting")

-- An older SettingsPage (minor < 2) receives no defaults and creates no Defaults button.
for _, oldMinor in ipairs({ 1, false }) do
	local older = Mock.Harness()
	local page = older.env.ForeverCore.SettingsPage
	page.minor = oldMinor or nil
	local passedDefaults = 0
	local addCheck = page.AddCheck
	page.AddCheck = function(target, label, get, set, tooltip, default)
		if default ~= nil then
			passedDefaults = passedDefaults + 1
		end
		return addCheck(target, label, get, set, tooltip, default)
	end
	older:Fire("ADDON_LOADED", "FieldGuideForever")
	older:Fire("PLAYER_LOGIN")
	local olderPanel = older.ns.Settings.panel
	assert(olderPanel, "older core settings panel registered")
	assert(#older.ns.core.CaughtErrors() == 0, "older SettingsPage must build without errors")
	assert(#olderPanel.settingsRows == #panel.settingsRows, "older SettingsPage must still build every row")
	assert(passedDefaults == 0, "older SettingsPage must not receive defaults")
	assert(olderPanel.foreverDefaultsButton == nil, "older SettingsPage must not build a Defaults button")
end

print("settings_spec: ok")
