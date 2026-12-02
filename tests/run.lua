-- Minimap Bags with stand-ins for the game. From the repo root: luajit tests/run.lua
local failures = 0
local function check(condition, message)
    if condition then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end

-- Frames: parents and children, shown and visible (OnShow/OnHide fire when a
-- frame or a parent shows or hides), anchors, scripts and hooks.
local eventFrames = {}
local function isVisible(frame)
    while frame do
        if not frame.shown then return false end
        frame = frame.parent
    end
    return true
end

local function runScript(frame, scriptName)
    if frame.scripts[scriptName] then frame.scripts[scriptName](frame) end
    for _, hook in ipairs(frame.hooks[scriptName] or {}) do hook(frame) end
end

local function fireVisibility(frame, scriptName)
    runScript(frame, scriptName)
    for _, child in ipairs(frame.children) do
        if child.shown then fireVisibility(child, scriptName) end
    end
end

local function fontString()
    local text = { value = "" }
    function text:SetText(value) self.value = value or "" end
    function text:GetText() return self.value end
    function text:GetStringWidth() return #self.value * 6 end
    function text:GetStringHeight() return 12 end
    function text:SetTexture(path) self.texture = path end
    for _, name in ipairs({ "SetPoint", "SetWidth", "SetJustifyH", "SetSize" }) do text[name] = function() end end
    return text
end

local function frame(objectType, name, parent)
    local fake = { objectType = objectType, name = name, shown = true, children = {}, points = {},
        scripts = {}, hooks = {}, events = {}, width = 0, height = 0, strata = "MEDIUM", level = 1,
        protected = false, mouseOver = false }
    function fake:GetName() return self.name end
    function fake:GetObjectType() return self.objectType end
    function fake:IsObjectType(wanted) return self.objectType == wanted end
    function fake:IsForbidden() return false end
    function fake:IsProtected() return self.protected end
    function fake:SetParent(newParent)
        if self.parent then
            for index, child in ipairs(self.parent.children) do
                if child == self then table.remove(self.parent.children, index) break end
            end
        end
        self.parent = newParent
        if newParent then table.insert(newParent.children, self) end
    end
    function fake:GetParent() return self.parent end
    function fake:GetChildren() return unpack(self.children) end
    function fake:Show()
        local wasVisible = isVisible(self)
        self.shown = true
        if not wasVisible and isVisible(self) then fireVisibility(self, "OnShow") end
    end
    function fake:Hide()
        local wasVisible = isVisible(self)
        self.shown = false
        if wasVisible then fireVisibility(self, "OnHide") end
    end
    function fake:SetShown(shown) if shown then self:Show() else self:Hide() end end
    function fake:IsShown() return self.shown end
    function fake:SetScript(scriptName, handler) self.scripts[scriptName] = handler end
    function fake:GetScript(scriptName) return self.scripts[scriptName] end
    function fake:HasScript() return self.objectType == "Button" end
    function fake:HookScript(scriptName, hook)
        self.hooks[scriptName] = self.hooks[scriptName] or {}
        table.insert(self.hooks[scriptName], hook)
    end
    function fake:ClearAllPoints() self.points = {} end
    function fake:SetPoint(point, relativeTo, relativePoint, offsetX, offsetY)
        table.insert(self.points, { point, relativeTo, relativePoint, offsetX, offsetY })
    end
    function fake:GetNumPoints() return #self.points end
    function fake:GetPoint(index) return unpack(self.points[index]) end
    function fake:SetSize(width, height) self.width, self.height = width, height end
    function fake:SetWidth(width) self.width = width end
    function fake:SetHeight(height) self.height = height end
    function fake:GetWidth() return self.width end
    function fake:GetHeight() return self.height end
    -- Centered on what it's anchored to, plus the offset.
    function fake:GetCenter()
        if self.centerX then return self.centerX, self.centerY end
        local point = self.points[1]
        if not point then return nil end
        local relativeX, relativeY = point[2]:GetCenter()
        return relativeX + (point[4] or 0), relativeY + (point[5] or 0)
    end
    function fake:GetEffectiveScale() return 1 end
    -- A fixed strata or level is modeled as one SetFrameStrata/SetFrameLevel can't change.
    function fake:SetFrameStrata(strata) if not self.fixedStrata then self.strata = strata end end
    function fake:GetFrameStrata() return self.strata end
    function fake:SetFrameLevel(level) if not self.fixedLevel then self.level = level end end
    function fake:SetFixedFrameStrata(fixed) self.fixedStrata = fixed end
    function fake:HasFixedFrameStrata() return self.fixedStrata == true end
    function fake:SetFixedFrameLevel(fixed) self.fixedLevel = fixed end
    function fake:HasFixedFrameLevel() return self.fixedLevel == true end
    function fake:GetFrameLevel() return self.level end
    function fake:IsMouseOver() return self.mouseOver end
    function fake:RegisterEvent(event) self.events[event] = true; eventFrames[self] = true end
    function fake:UnregisterEvent(event) self.events[event] = nil end
    function fake:CreateTexture() return fontString() end
    function fake:CreateFontString() return fontString() end
    function fake:Click() if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
    local text = ""
    function fake:SetText(value) text = value or "" end
    function fake:GetText() return text end
    for _, method in ipairs({ "RegisterForClicks", "RegisterForDrag", "SetHighlightTexture", "EnableMouse",
        "SetToplevel", "SetAllPoints", "SetAutoFocus", "SetFocus", "ClearFocus" }) do
        fake[method] = function() end
    end
    if parent then fake:SetParent(parent) end
    if name then _G[name] = fake end
    return fake
end

local function fireEvent(event, ...)
    for eventFrame in pairs(eventFrames) do
        if eventFrame.events[event] then eventFrame.scripts.OnEvent(eventFrame, event, ...) end
    end
end

-- The game's frames and functions Minimap Bags uses.
local secureNames = {}
issecurevariable = function(name) return secureNames[name] == true end
UIParent = frame("Frame", "UIParent"); UIParent.centerX, UIParent.centerY = 960, 540
MinimapCluster = frame("Frame", "MinimapCluster", UIParent)
Minimap = frame("Frame", "Minimap", MinimapCluster); Minimap:SetSize(198, 198)
Minimap.centerX, Minimap.centerY = 1700, 900
MinimapBackdrop = frame("Frame", "MinimapBackdrop", Minimap)
secureNames.MinimapCluster, secureNames.Minimap, secureNames.MinimapBackdrop = true, true, true
CreateFrame = function(objectType, name, parent) return frame(objectType, name, parent) end
hooksecurefunc = function(target, methodName, hook)
    local original = target[methodName]
    target[methodName] = function(...) original(...); hook(...) end
end
local cursorX, cursorY = 0, 0
GetCursorPosition = function() return cursorX, cursorY end
local addonTitles = { StoryMode = "|cff33ff99Story Mode|r" }
C_AddOns = {
    DoesAddOnExist = function(name) return addonTitles[name] ~= nil end,
    GetAddOnInfo = function(name) return name, addonTitles[name] end,
}
local timers = {}
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
date = os.date
strtrim = function(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end
GameTooltip = frame("Frame", "GameTooltip", UIParent)
GameTooltip.SetOwner, GameTooltip.AddLine = function() end, function() end
GRAY_FONT_COLOR = { GetRGB = function() return 0.5, 0.5, 0.5 end }
CANCEL = "Cancel"
InCombatLockdown = function() return false end
-- The game's secure wrap: its snippet runs before the button's own click, in a
-- fight too (the popup's buttons are protected); owner:ClearBindings() lets the
-- header's override bindings go (clearWrapOwnerBindings, set by the controller test).
local clearWrapOwnerBindings = function() end
SecureHandlerWrapScript = function(button, script, _, preBody)
    local ownScript = button.scripts[script]
    button.scripts[script] = function(self, ...)
        local snippet = assert(loadstring(preBody))
        setfenv(snippet, { owner = { ClearBindings = function() clearWrapOwnerBindings() end } })
        snippet()
        ownScript(self, ...)
    end
end
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
print = print

local settingsLayout, sliderOptions, valueCallbacks, notified, openedCategory = nil, {}, {}, {}, nil
local repairs = 0
-- An initializer: shown unless one of its predicates says no.
local function initializer(data)
    local made = { data = data, predicates = {} }
    function made:AddShownPredicate(predicate) table.insert(self.predicates, predicate) end
    function made:ShouldShow()
        for _, predicate in ipairs(self.predicates) do if not predicate() then return false end end
        return true
    end
    return made
end
-- The rows the page shows, in order.
local function shownRows()
    local rows = {}
    for _, row in ipairs(settingsLayout.initializers) do if row:ShouldShow() then rows[#rows + 1] = row end end
    return rows
end
SettingsInbound = { RepairDisplay = function() repairs = repairs + 1 end }
SettingsPanel = frame("Frame", "SettingsPanel", UIParent)
function SettingsPanel:SetCurrentLayout(layout) self.currentLayout = layout end
function SettingsPanel:GetCurrentLayout() return self.currentLayout end
-- The game calls it when a setting changes on the open page, then refreshes the page.
function SettingsPanel:CheckApplyButton() end
local registeredSettings = {}
MinimalSliderWithSteppersMixin = { Label = { Right = "Right" } }
Settings = {
    VarType = { Number = "number" },
    RegisterVerticalLayoutCategory = function(name)
        settingsLayout = { name = name, initializers = {} }
        function settingsLayout:AddInitializer(row) table.insert(self.initializers, row) return row end
        function settingsLayout:GetInitializers() return self.initializers end
        return { GetID = function() return 42 end }, settingsLayout
    end,
    RegisterAddOnSetting = function(_, variable, key, settingsTable, _, name, default)
        local setting = { variable = variable, name = name, default = default }
        if settingsTable[key] == nil then settingsTable[key] = default end    -- as the game does
        function setting:SetValue(value)
            settingsTable[key] = value
            if valueCallbacks[variable] then valueCallbacks[variable](setting, value) end
        end
        registeredSettings[variable] = setting
        return setting
    end,
    SetOnValueChangedCallback = function(variable, callback) valueCallbacks[variable] = callback end,
    CreateSliderOptions = function(minimum, maximum, step)
        local options = { minValue = minimum, maxValue = maximum, steps = (maximum - minimum) / step }
        function options:SetLabelFormatter(_, formatter) self.formatter = formatter end
        return options
    end,
    CreateSliderInitializer = function(setting, options)
        sliderOptions[setting.variable] = options
        return initializer({ setting = setting, options = options })
    end,
    CreateSlider = function(_, setting, options)
        local row = Settings.CreateSliderInitializer(setting, options)
        settingsLayout:AddInitializer(row)
        return row
    end,
    -- SettingsGroup.lua: the page goes under its system's row
    RegisterVerticalLayoutSubcategory = function(row, name)
        local category, layout = Settings.RegisterVerticalLayoutCategory(name)
        category.row = row
        return category, layout
    end,
    RegisterInitializer = function() end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function(categoryID) openedCategory = categoryID end,
    NotifyUpdate = function(variable) notified[variable] = true end,
}
CreateSettingsListSectionHeaderInitializer = function(name) return initializer({ name = name, header = true }) end
CreateSettingsButtonInitializer = function(name, buttonText, buttonClick)
    return initializer({ name = name, buttonText = buttonText, buttonClick = buttonClick })
end

-- Buttons on the map: the game's own, and addons' (one a map pin).
local function addonButton(name, parent, width)
    local button = frame("Button", name, parent or Minimap)
    button:SetSize(width or 31, width or 31)
    button:SetScript("OnClick", function() end)
    button:SetScript("OnDragStart", function() end)
    button:SetPoint("CENTER", Minimap, "CENTER", -70, -70)
    button:SetFrameLevel(8)
    return button
end
local bugSack = addonButton("Lib10_BugSack")
bugSack:SetFixedFrameStrata(true); bugSack:SetFixedFrameLevel(true)
local storyMode = addonButton("StoryModeMinimapButton", Minimap, 42)
local goldGoal = addonButton("GoldGoalMinimapButton", MinimapBackdrop)
local gameButton = addonButton("GameTimeFrame", MinimapCluster); secureNames.GameTimeFrame = true
local unnamed = addonButton(nil)
local mapPin = addonButton("SomePin12"); mapPin:SetScript("OnDragStart", nil)
local secureButton = addonButton("SecureAddonButton"); secureButton.protected = true

local addon = {}
for line in io.lines("MinimapBags.toc") do
    line = line:gsub("\r", ""):gsub("\\", "/")
    -- Debug.lua is never in the release (do-not-package): only the shipped files.
    if line:match("%.lua$") and line ~= "Code/Debug.lua" then assert(loadfile(line))("MinimapBags", addon) end
end
fireEvent("ADDON_LOADED", "MinimapBags")
fireEvent("PLAYER_ENTERING_WORLD")
local Scan, bags = addon.Scan, addon.bags

-- Finding the buttons
check(Scan.found.Lib10_BugSack == bugSack and Scan.found.StoryModeMinimapButton == storyMode,
    "addon buttons on Minimap are found")
check(Scan.found.GoldGoalMinimapButton == goldGoal, "and on MinimapBackdrop")
check(not Scan.IsAddonButton(gameButton), "the game's own buttons (secure names) stay")
check(not Scan.IsAddonButton(unnamed), "unnamed buttons stay")
check(not Scan.IsAddonButton(mapPin), "map pins (no drag) stay")
check(not Scan.IsAddonButton(secureButton), "protected buttons stay")
check(not Scan.IsAddonButton(bags[1].button), "our own bags aren't picked")
check(Scan.Label("Lib10_BugSack") == "BugSack", "label: library prefix dropped")
check(Scan.Label("StoryModeMinimapButton") == "Story Mode", "label: the addon's title, colors dropped")
check(Scan.Label("GoldGoalMinimapButton") == "GoldGoal", "label: MinimapButton dropped")

-- Late buttons, then the options page
local lateButton = addonButton("LateAddonButton")
check(settingsLayout == nil, "options wait for late buttons")
for _, timer in ipairs(timers) do timer() end
check(Scan.found.LateAddonButton == lateButton, "a button made after login is found")
check(MinimapBagsDB.bagCount == 1, "one bag by default")
local rows = shownRows()
check(#rows == 1 + 2 + 2 + 1 + 2 + 4, "options: Bags, Side, bag 1's Rename and Look, All to bag and map, a row per button")
check(rows[7].data.name == "All to bag" and rows[8].data.name == "All to map", "one bag: All to bag, then All to map")
check(rows[4].data.name == "Bag 1" and rows[4].data.buttonText == "Rename", "bag rows: named Bag 1, a Rename button")
check(rows[5].data.setting.name == "Look" and rows[6].data.header, "then its Look, then the buttons")
local bugSackSetting = registeredSettings.MinimapBags_Lib10_BugSack
check(bugSackSetting and bugSackSetting.name == "BugSack" and bugSackSetting.default == 0, "button rows: its label, on the map by default")
local options = sliderOptions.MinimapBags_Lib10_BugSack
check(options.minValue == addon.HIDDEN and options.maxValue == 1, "slider from Hidden to the last bag")
check(options.formatter(-1) == "Hidden" and options.formatter(0) == "Map" and options.formatter(1) == "Bag 1",
    "slider labels: Hidden, Map, then bag names")

-- Adding a bag: its rows join the page just before the game refreshes it
SettingsPanel:SetCurrentLayout(settingsLayout)
local rowsBefore = #settingsLayout.initializers
registeredSettings.MinimapBags_bagCount:SetValue(2)
check(#settingsLayout.initializers == rowsBefore and repairs == 0, "a new count: the page isn't redrawn by us")
SettingsPanel:CheckApplyButton()
rows = shownRows()
check(#rows == 1 + 2 + 4 + 1 + 2 + 4 and rows[6].data.name == "Bag 2", "before the game's refresh: bag 2's rows after bag 1's")
check(rows[9].data.name == "All to Bag 1", "two bags: All to names bag 1")
check(rows[11].data.options.maxValue == 2 and rows[11].data.options.steps == 3, "the button sliders reach bag 2")
SettingsPanel:CheckApplyButton()
check(#shownRows() == #rows, "another setting changed: no rows twice")
SettingsPanel:SetCurrentLayout({})
registeredSettings.MinimapBags_bagCount:SetValue(3)
SettingsPanel:CheckApplyButton()
check(#shownRows() == #rows, "another page on screen: ours waits")
SettingsPanel:SetCurrentLayout(settingsLayout)
check(#shownRows() == #rows + 2, "our page drawn again: bag 3's rows")
registeredSettings.MinimapBags_bagCount:SetValue(2)
SettingsPanel:SetCurrentLayout(settingsLayout)
rows = shownRows()
check(#rows == 1 + 2 + 4 + 1 + 2 + 4, "back to two bags")
for _, row in ipairs(settingsLayout.initializers) do
    check(#row.predicates == 0, "no row shown by a condition of ours (it would taint the page)")
end
options = sliderOptions.MinimapBags_Lib10_BugSack

-- Looks
check(MinimapBagsDB.bagLooks[1] == 1 and MinimapBagsDB.bagLooks[2] == 2, "each bag starts with its own look")
check(bags[2].button.icon.texture == addon.Bag.LOOKS[2].icon, "the bag shows its look")
registeredSettings.MinimapBags_look2:SetValue(5)
check(bags[2].button.icon.texture == addon.Bag.LOOKS[5].icon, "a new look shows right away")
check(sliderOptions.MinimapBags_look2.formatter(5) == "|T" .. addon.Bag.LOOKS[5].icon .. ":16|t Red sack",
    "look labels: its icon and name")

-- Defaults change nothing
check(bugSack.parent == Minimap and goldGoal.parent == MinimapBackdrop, "by default every button stays on the map")
for index, bag in ipairs(bags) do check(not bag.button.shown, "bag " .. index .. " hidden while empty") end

-- Into a bag
local bag1 = bags[1]
bugSackSetting:SetValue(1)
check(bugSack.parent == bag1.panel, "in bag 1: inside its panel")
check(bugSack.strata == bag1.panel.strata and bugSack.level == bag1.panel.level + 2, "above the panel, though its strata and level were fixed")
check(bag1.button.shown, "bag 1 shows with a button in it")
check(bag1.panel.title:GetText() == "Bag 1", "the panel's title is the bag's name")
registeredSettings.MinimapBags_StoryModeMinimapButton:SetValue(1)
registeredSettings.MinimapBags_GoldGoalMinimapButton:SetValue(1)
registeredSettings.MinimapBags_LateAddonButton:SetValue(1)
-- Name order: BugSack, GoldGoal, LateAddon, Story Mode; cells as big as the largest (42) plus 2.
local cell = 44
check(bugSack.points[1][4] == 8 + cell / 2 and goldGoal.points[1][4] == 8 + 1.5 * cell, "a row in name order")
check(storyMode.points[1][4] == 8 + 3.5 * cell and storyMode.points[1][5] == -(8 + 18 + cell / 2), "four per row")
check(bag1.panel.width == 4 * cell + 16 and bag1.panel.height == 8 + 18 + cell + 8, "the panel fits them")

-- The addon moving its button
bugSack:SetPoint("CENTER", Minimap, "CENTER", 10, 10)
check(bugSack.parent == bag1.panel and #bugSack.points == 1 and bugSack.points[1][2] == bag1.panel,
    "the addon moving it: back in its bag")
bugSack:SetParent(Minimap)
check(bugSack.parent == bag1.panel, "the addon reparenting it: back in its bag")
bugSack:SetFrameStrata("MEDIUM")
check(bugSack.strata == bag1.panel.strata, "the addon setting its strata: above the panel again")

-- Opening and closing
bag1.button:Click()
check(bag1.panel.shown, "click the bag: its panel opens")
check(bag1.panel.points[1][1] == "TOPRIGHT" and bag1.panel.points[1][3] == "BOTTOMLEFT",
    "a bag at the top right opens below and left")
bag1.panel.scripts.OnEvent(bag1.panel, "GLOBAL_MOUSE_DOWN")
check(not bag1.panel.shown, "a click elsewhere closes it")
bag1.button:Click()
registeredSettings.MinimapBags_LateAddonButton:SetValue(2)
local bag2 = bags[2]
bag2.button:Click()
check(bag2.panel.shown and not bag1.panel.shown, "one panel open at a time")
bag2.button:Click()
check(not bag2.panel.shown, "click the bag again: it closes")
bag1.button:Click(); bag1.panel:Hide()
check(bugSack.parent == bag1.panel and bugSack.shown, "the panel closing leaves its buttons in place")

-- An addon hiding its button
goldGoal:Hide()
check(bag1.panel.width == 2 * cell + 16, "a hidden button leaves the grid")
goldGoal:Show()
check(goldGoal.parent == bag1.panel and bag1.panel.width == 3 * cell + 16, "shown again: back in the grid")
lateButton:Hide()
check(not bag2.button.shown, "a bag with no shown button hides")

-- Back on the map, as it was
bugSackSetting:SetValue(0)
check(bugSack.parent == Minimap and #bugSack.points == 1, "back to Map: on the map again")
check(bugSack.points[1][2] == Minimap and bugSack.points[1][4] == -70 and bugSack.points[1][5] == -70,
    "where it was")
check(bugSack.strata == "MEDIUM" and bugSack.level == 8, "its own strata and level")
check(bugSack.fixedStrata and bugSack.fixedLevel, "fixed again, as it was")
bugSack:SetPoint("CENTER", Minimap, "CENTER", 5, 5)
check(bugSack.parent == Minimap and bugSack.points[2][4] == 5, "on the map, the addon moves it freely")

-- Renaming
local bagRow = shownRows()[4]
local row = { data = bagRow.data, Text = fontString() }
bagRow.data.buttonClick({ GetParent = function() return row end })
check(MinimapBagsPopup.shown and MinimapBagsPopup.editBox:GetText() == "Bag 1", "Rename: a popup with its name typed in")
MinimapBagsPopup.editBox:SetText("  Auction  ")
MinimapBagsPopupButton1:Click()
check(not MinimapBagsPopup.shown, "Save closes the popup")
check(MinimapBagsDB.bagNames[1] == "Auction" and addon.BagName(1) == "Auction", "the name is saved, trimmed")
check(bagRow.data.name == "Auction" and row.Text:GetText() == "Auction", "the bag's row shows it")
check(options.formatter(1) == "Auction" and notified.MinimapBags_Lib10_BugSack, "the sliders show it")
check(bag1.panel.title:GetText() == "Auction", "the panel's title shows it")
bagRow.data.buttonClick({ GetParent = function() return row end })
MinimapBagsPopup.editBox:SetText("")
MinimapBagsPopup.editBox.scripts.OnEnterPressed(MinimapBagsPopup.editBox)
check(MinimapBagsDB.bagNames[1] == nil and addon.BagName(1) == "Bag 1", "Enter with no name: back to Bag 1")

-- The popup on the controller UI: A and B click its buttons while it's open,
-- and go back to the game once it closes, after the fight if it closed in one.
local boundKeys = {}
InputUtil = { IsGamepadUIEnabled = function() return true end }
SetOverrideBindingClick = function(_, _, key, buttonName) boundKeys[key] = buttonName end
ClearOverrideBindings = function() boundKeys = {} end
clearWrapOwnerBindings = function() boundKeys = {} end
local saved = 0
local function showPopup()
    addon.Popup.Show({ text = "Name", input = true,
        buttons = { { text = "Save", onClick = function() saved = saved + 1 end }, { text = "Cancel" } } })
end
showPopup()
check(boundKeys.PAD1 == "MinimapBagsPopupButton1" and boundKeys.PAD2 == "MinimapBagsPopupButton2",
    "controller UI: A and B click the popup's buttons")
local inCombat = true
InCombatLockdown = function() return inCombat end
MinimapBagsPopupButton2:Click()   -- B, pressed in the fight
check(next(boundKeys) == nil, "B in a fight: A and B are the game's again at once")
check(MinimapBagsPopup.shown, "the popup (protected) stays until the fight ends")
MinimapBagsPopupButton1:Click()   -- the mouse on the popup still on screen
check(saved == 0, "closed in a fight: the closed popup saves nothing")
inCombat = false
fireEvent("PLAYER_REGEN_ENABLED")
check(not MinimapBagsPopup.shown, "the fight over: it closes")
inCombat = true
showPopup()
check(not MinimapBagsPopup.shown, "asked for in a fight: not shown yet")
inCombat = false
fireEvent("PLAYER_REGEN_ENABLED")
check(MinimapBagsPopup.shown, "the fight over: it opens")
MinimapBagsPopupButton2:Click()
InputUtil = nil

-- Moving a bag around the map
check(not MinimapBagsDB.bagAngles[1], "a bag not dragged keeps no angle")
check(MinimapBagsDB.side == 3, "bags line up at the bottom by default")
check(bag1.button.points[1][2] == Minimap and math.abs(bag1.button.points[1][4]) < 1e-9
    and math.abs(bag1.button.points[1][5] + 104) < 1e-9, "one bag: centered below the map, 5 past its edge")
local squareRow = addon.Placement.Offsets(2, addon.Placement.SIDES[3], true, 198, 198)
check(squareRow[1][1] == -16.5 and squareRow[2][1] == 16.5 and squareRow[1][2] == -116.5,
    "square map: a straight row just past the bottom edge, bag 1 on the left")
cursorX, cursorY = 1700, 1000
bag1.button.scripts.OnDragStart(bag1.button)
bag1.button.scripts.OnUpdate(bag1.button)
bag1.button.scripts.OnDragStop(bag1.button)
check(MinimapBagsDB.bagAngles[1] == 90 and bag1.button.points[1][5] == 104, "dragged above the map: saved at 90 degrees")
check(bag1.button.scripts.OnUpdate == nil, "the drag ends")

-- Hiding a button
registeredSettings.MinimapBags_GoldGoalMinimapButton:SetValue(addon.HIDDEN)
check(goldGoal.shown and goldGoal.parent and not isVisible(goldGoal) and goldGoal.parent.parent == nil,
    "Hidden: under a frame that never shows, not hidden itself")
goldGoal:SetPoint("CENTER", Minimap, "CENTER", 1, 1)
goldGoal:Show()
check(not isVisible(goldGoal) and goldGoal.points[1][2] == goldGoal.parent, "the addon moving or showing it: still hidden")
registeredSettings.MinimapBags_GoldGoalMinimapButton:SetValue(0)
check(goldGoal.parent == MinimapBackdrop and isVisible(goldGoal), "back to Map: where it was")

-- All to bag 1, All to map
local function rowNamed(name)
    for _, row in ipairs(shownRows()) do if row.data.name == name then return row end end
end
registeredSettings.MinimapBags_GoldGoalMinimapButton:SetValue(addon.HIDDEN)
rowNamed("All to Bag 1").data.buttonClick()
local allInBag = true
for name in pairs(addon.Scan.found) do
    if name ~= "GoldGoalMinimapButton" and MinimapBagsDB.buttonBags[name] ~= 1 then allInBag = false end
end
check(allInBag and MinimapBagsDB.buttonBags.GoldGoalMinimapButton == addon.HIDDEN and not isVisible(goldGoal),
    "All to bag 1: every button in bag 1, the hidden one stays hidden")
check(storyMode.parent == bags[1].panel, "All to bag 1: moved, not only saved")
rowNamed("All to map").data.buttonClick()
check(MinimapBagsDB.buttonBags.StoryModeMinimapButton == 0 and storyMode.parent == Minimap and not isVisible(goldGoal),
    "All to map: back on the map, the hidden one stays hidden")
SettingsPanel:SetCurrentLayout(settingsLayout)
check(rowNamed("All to map") ~= nil, "page drawn again after a move: its rows made anew")
registeredSettings.MinimapBags_GoldGoalMinimapButton:SetValue(0)

-- Taking a bag away
lateButton:Show()
registeredSettings.MinimapBags_LateAddonButton:SetValue(2)
check(lateButton.parent == bags[2].panel, "a button in bag 2")
registeredSettings.MinimapBags_bagCount:SetValue(1)
check(MinimapBagsDB.buttonBags.LateAddonButton == 0 and lateButton.parent == Minimap and isVisible(lateButton),
    "one bag again: bag 2's button shows on the map")
check(not bags[2].button.shown, "bag 2 is gone")
SettingsPanel:SetCurrentLayout(settingsLayout)
rows = shownRows()
check(#rows == 1 + 2 + 2 + 1 + 2 + 4 and rows[4].data.name == "Bag 1", "page drawn again: the last bag's rows are gone")
check(rows[9].data.options.maxValue == 1, "the button sliders end at bag 1")

-- The command
SlashCmdList.MINIMAPBAGS("")
check(openedCategory == 42, "/mbag opens the options")

-- Saved data from before the bag count: as many bags as were in use
MinimapBagsDB = { buttonBags = { Lib10_BugSack = 3, StoryModeMinimapButton = -1 }, bagNames = { [2] = "Old" } }
local createFrame, newFrames = CreateFrame, {}
CreateFrame = function(...) local made = createFrame(...); newFrames[#newFrames + 1] = made; return made end
local secondLoad = {}
for line in io.lines("MinimapBags.toc") do
    line = line:gsub("\r", ""):gsub("\\", "/")
    if line:match("%.lua$") and line ~= "Code/Debug.lua" then assert(loadfile(line))("MinimapBags", secondLoad) end
end
CreateFrame = createFrame
for _, made in ipairs(newFrames) do
    if made.events.ADDON_LOADED then made.scripts.OnEvent(made, "ADDON_LOADED", "MinimapBags") end
end
check(MinimapBagsDB.bagCount == 3, "old saved data: bags up to the last one used")

if failures > 0 then
    print(failures .. " failed")
    os.exit(1)
end
print("all passed")
