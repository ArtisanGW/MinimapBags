-- Minimap Bags
-- A vanilla addon: it uses only the game, never another addon. Its own event
-- frame, slash command (/mbag) and saved variables (MinimapBagsDB):
--   bagCount               how many bags there are (1 to MAX_BAGS)
--   bagNames[bag]          the name typed for a bag (none: "Bag 1")
--   bagLooks[bag]          the bag's look, an index in Bag.LOOKS
--   side                   the side of the map the bags line up on (Placement.SIDES)
--   bagAngles[bag]         a dragged bag's angle around the map (none: in line)
--   buttonBags[button]     the bag an addon's button is in (0 or none: the map,
--                          HIDDEN: hidden)
-- Scan.lua finds the buttons, Members.lua moves them, Bag.lua draws the bags,
-- Placement.lua puts them around the map.
--
-- Files, one job each (in the .toc's load order):
--   Scan.lua          finds the addon buttons around the minimap
--   Members.lua       moves a button into a bag and back
--   Bag.lua           one bag: its button on the minimap's edge and its panel
--   Placement.lua     lines up the bags on one side of the minimap
--   Popup.lua         a popup in the game's style
--   SettingsPage.lua  the options page
--   MinimapBags.lua   saved settings, events, /mbag
--   Debug.lua         development builds only: lists the minimap's frames
local ADDON, addon = ...

addon.MAX_BAGS = 10
addon.HIDDEN = -1
addon.DEFAULT_SIDE = 3    -- Bottom
local SECONDS_FOR_LATE_BUTTONS = 3    -- some addons make their button a moment after login
addon.bags = {}

function addon.Settings() return MinimapBagsDB end

local function loadSettings()
    MinimapBagsDB = MinimapBagsDB or {}
    MinimapBagsDB.bagNames = MinimapBagsDB.bagNames or {}
    MinimapBagsDB.bagLooks = MinimapBagsDB.bagLooks or {}
    MinimapBagsDB.side = MinimapBagsDB.side or addon.DEFAULT_SIDE
    MinimapBagsDB.bagAngles = MinimapBagsDB.bagAngles or {}
    MinimapBagsDB.buttonBags = MinimapBagsDB.buttonBags or {}
    -- Before bagCount there were always 4 bags: keep the ones in use.
    if not MinimapBagsDB.bagCount then
        local count = 1
        for _, bagIndex in pairs(MinimapBagsDB.buttonBags) do count = math.max(count, bagIndex) end
        for bagIndex in pairs(MinimapBagsDB.bagNames) do count = math.max(count, bagIndex) end
        MinimapBagsDB.bagCount = math.min(count, addon.MAX_BAGS)
    end
end

function addon.BagCount() return MinimapBagsDB.bagCount end

-- Buttons in a bag taken away go back on the map.
function addon.BagCountChanged()
    for buttonName, bagIndex in pairs(MinimapBagsDB.buttonBags) do
        if bagIndex > MinimapBagsDB.bagCount then MinimapBagsDB.buttonBags[buttonName] = 0 end
    end
    addon.Apply()
end

-- Every button that isn't hidden goes in the bag (0: back on the map).
function addon.MoveAll(bagIndex)
    for buttonName in pairs(addon.Scan.found) do
        if MinimapBagsDB.buttonBags[buttonName] ~= addon.HIDDEN then MinimapBagsDB.buttonBags[buttonName] = bagIndex end
    end
    addon.Apply()
end

function addon.BagLook(bagIndex)
    return MinimapBagsDB.bagLooks[bagIndex] or ((bagIndex - 1) % #addon.Bag.LOOKS + 1)
end

function addon.BagName(bagIndex) return MinimapBagsDB.bagNames[bagIndex] or ("Bag " .. bagIndex) end

-- An empty name gives the bag its default name back.
function addon.SetBagName(bagIndex, typed)
    local name = strtrim(typed or "")
    MinimapBagsDB.bagNames[bagIndex] = name ~= "" and name or nil
    addon.bags[bagIndex]:Layout()
end

function addon.BagAngle(bagIndex) return MinimapBagsDB.bagAngles[bagIndex] end

function addon.SetBagAngle(bagIndex, angleDegrees) MinimapBagsDB.bagAngles[bagIndex] = angleDegrees end

-- Every bag back in line, dragged ones too (a new Side in Options).
function addon.LineUpBags()
    MinimapBagsDB.bagAngles = {}
    addon.Placement.Arrange()
end

-- Hidden buttons sit under a frame that never shows: their addon keeps
-- running, only the icon is gone. Laid out like a bag, so the hooks in
-- Members.lua keep them there.
local hiddenFrame = CreateFrame("Frame")
hiddenFrame:Hide()
addon.hiddenPlace = {}
function addon.hiddenPlace:Layout()
    for _, button in ipairs(addon.Members.InBag(self)) do addon.Members.Place(button, hiddenFrame, 0, 0) end
end

local function placeOf(buttonName)
    local bagIndex = MinimapBagsDB.buttonBags[buttonName] or 0
    if bagIndex == addon.HIDDEN then return addon.hiddenPlace end
    if bagIndex <= MinimapBagsDB.bagCount then return addon.bags[bagIndex] end
end

-- Puts each button found where its setting says, then lays out every bag.
function addon.Apply()
    for buttonName, button in pairs(addon.Scan.found) do
        local place = placeOf(buttonName)
        if place then addon.Members.PutInBag(button, place) else addon.Members.PutBack(button) end
    end
    for _, bag in ipairs(addon.bags) do bag:Layout() end
    addon.hiddenPlace:Layout()
end

local function findLateButtons()
    addon.Scan.Update()
    addon.Apply()
    addon.SettingsPage.Register(addon.Scan.found)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        loadSettings()
        for bagIndex = 1, addon.MAX_BAGS do addon.bags[bagIndex] = addon.Bag.Create(bagIndex) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Every addon has made its button by now (they do it at login).
        events:UnregisterEvent("PLAYER_ENTERING_WORLD")
        addon.Scan.Update()
        addon.Apply()
        C_Timer.After(SECONDS_FOR_LATE_BUTTONS, findLateButtons)
    end
end)

SLASH_MINIMAPBAGS1 = "/mbag"
SLASH_MINIMAPBAGS2 = "/minimapbags"
SlashCmdList.MINIMAPBAGS = function(message)
    if message == "debug" and addon.Debug then
        addon.Debug.Print()
        return
    end
    addon.SettingsPage.Open()
end
