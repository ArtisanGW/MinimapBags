-- Addon buttons: named (insecure global name: the game's are secure), clickable
-- and draggable children of Minimap/MinimapBackdrop/MinimapCluster. Map pins
-- can't be dragged; unnamed buttons can't be told from the game's: both stay.
local _, addon = ...
local Scan = { found = {} }
addon.Scan = Scan

local PARENT_NAMES = { "Minimap", "MinimapBackdrop", "MinimapCluster" }

function Scan.IsAddonButton(frame)
    if frame:IsForbidden() or frame.isMinimapBag then return false end
    local name = frame:GetName()
    if not name or issecurevariable(name) then return false end
    if not frame:IsObjectType("Button") or frame:IsProtected() then return false end
    return frame:GetScript("OnClick") ~= nil and frame:GetScript("OnDragStart") ~= nil
end

-- Adds the buttons not seen yet to Scan.found (name -> button) and returns
-- true when there was a new one. A button already in a bag isn't on the map
-- any more, but stays in Scan.found.
function Scan.Update()
    local foundNew = false
    for _, parentName in ipairs(PARENT_NAMES) do
        local parent = _G[parentName]
        if parent then
            for _, child in ipairs({ parent:GetChildren() }) do
                if Scan.IsAddonButton(child) and not Scan.found[child:GetName()] then
                    Scan.found[child:GetName()] = child
                    foundNew = true
                end
            end
        end
    end
    return foundNew
end

local function stripColors(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- A readable name for a button, from its frame name: "Lib10_BugSack" gives
-- BugSack, "StoryModeMinimapButton" gives StoryMode. When an addon has that
-- folder name, its title from the AddOns list is used ("Story Mode").
function Scan.Label(buttonName)
    -- Library prefix ("Lib10_") off the front, "MinimapButton" etc. off the end
    local shortName = buttonName:gsub("^%a+%d+_", "")
    shortName = shortName:gsub("_?[Mm]ini[Mm]ap[Bb]utton$", ""):gsub("_?[Mm]ini[Mm]ap$", ""):gsub("_?[Bb]utton$", "")
    if shortName == "" then shortName = buttonName end
    if not C_AddOns.DoesAddOnExist(shortName) then return shortName end
    local _, title = C_AddOns.GetAddOnInfo(shortName)
    if title == "" then return shortName end
    return stripColors(title)
end
