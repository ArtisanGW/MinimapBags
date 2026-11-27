-- Minimap Bags
-- A vanilla addon: it uses only the game, never another addon. Its own event
-- frame, slash command (/mbag) and saved variables (MinimapBagsDB):
--   bagNames[bag]          the name typed for a bag (none: "Bag 1")
--   side                   the side of the map the bags line up on (Placement.SIDES)
--   bagAngles[bag]         a dragged bag's angle around the map (none: in line)
--   buttonBags[button]     the bag an addon's button is in (0 or none: the map)
-- Scan.lua finds the buttons, Members.lua moves them, Bag.lua draws the bags,
-- Placement.lua puts them around the map.
local ADDON, addon = ...

addon.BAG_COUNT = #addon.Bag.ICONS
addon.DEFAULT_SIDE = 3    -- Bottom
local SECONDS_FOR_LATE_BUTTONS = 3    -- some addons make their button a moment after login
addon.bags = {}

function addon.Settings() return MinimapBagsDB end

local function loadSettings()
    MinimapBagsDB = MinimapBagsDB or {}
    MinimapBagsDB.bagNames = MinimapBagsDB.bagNames or {}
    MinimapBagsDB.side = MinimapBagsDB.side or addon.DEFAULT_SIDE
    MinimapBagsDB.bagAngles = MinimapBagsDB.bagAngles or {}
    MinimapBagsDB.buttonBags = MinimapBagsDB.buttonBags or {}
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

-- Puts each button found where its setting says, then lays out every bag.
function addon.Apply()
    for buttonName, button in pairs(addon.Scan.found) do
        local bag = addon.bags[MinimapBagsDB.buttonBags[buttonName] or 0]
        if bag then addon.Members.PutInBag(button, bag) else addon.Members.PutBack(button) end
    end
    for _, bag in ipairs(addon.bags) do bag:Layout() end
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
        for bagIndex = 1, addon.BAG_COUNT do addon.bags[bagIndex] = addon.Bag.Create(bagIndex) end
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
