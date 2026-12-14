-- Moves a button into a bag and back; PutBack restores its saved place. In a
-- bag strata/level are unfixed (else it stays under the panel). Method hooks
-- re-home it and relayout (OnShow/OnHide don't fire while the panel is closed).
local _, addon = ...
local Members = {}
addon.Members = Members

local bagOfButton = {}       -- button -> the bag it's in
local originalState = {}     -- button -> where it was on the map
local hookedButtons = {}
local placing = false        -- our own SetPoint/SetParent, not the addon's

local function rememberOriginalState(button)
    local points = {}
    for index = 1, button:GetNumPoints() do points[index] = { button:GetPoint(index) } end
    originalState[button] = {
        parent = button:GetParent(),
        points = points,
        strata = button:GetFrameStrata(),
        level = button:GetFrameLevel(),
        fixedStrata = button:HasFixedFrameStrata(),
        fixedLevel = button:HasFixedFrameLevel(),
    }
end

local function layOutItsBag(button)
    if placing then return end
    local bag = bagOfButton[button]
    if bag then bag:Layout() end
end

local function hookOnce(button)
    if hookedButtons[button] then return end
    hookedButtons[button] = true
    local methods = { "SetPoint", "SetParent", "SetFrameStrata", "SetFrameLevel", "Show", "Hide", "SetShown" }
    for _, method in ipairs(methods) do
        hooksecurefunc(button, method, layOutItsBag)
    end
end

-- The buttons in a bag, in no order.
function Members.InBag(bag)
    local buttons = {}
    for button, owner in pairs(bagOfButton) do
        if owner == bag then buttons[#buttons + 1] = button end
    end
    return buttons
end

function Members.PutInBag(button, bag)
    if bagOfButton[button] == bag then return end
    if not originalState[button] then rememberOriginalState(button) end
    hookOnce(button)
    bagOfButton[button] = bag
end

-- Puts the button on its spot in the bag's panel: centerX, centerY from the
-- panel's top left corner.
function Members.Place(button, panel, centerX, centerY)
    placing = true
    button:SetParent(panel)
    button:ClearAllPoints()
    button:SetPoint("CENTER", panel, "TOPLEFT", centerX, -centerY)
    button:SetFixedFrameStrata(false)
    button:SetFixedFrameLevel(false)
    button:SetFrameStrata(panel:GetFrameStrata())
    button:SetFrameLevel(panel:GetFrameLevel() + 2)
    placing = false
end

function Members.PutBack(button)
    local original = originalState[button]
    if not original then return end
    bagOfButton[button] = nil
    originalState[button] = nil
    placing = true
    button:SetParent(original.parent)
    button:ClearAllPoints()
    for _, point in ipairs(original.points) do button:SetPoint(unpack(point)) end
    button:SetFrameStrata(original.strata)
    button:SetFrameLevel(original.level)
    button:SetFixedFrameStrata(original.fixedStrata)
    button:SetFixedFrameLevel(original.fixedLevel)
    placing = false
end
