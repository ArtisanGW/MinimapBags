-- Moves an addon's button into a bag and back onto the map. Before the first
-- move it keeps where the button was (parent, anchors, strata, level, and
-- whether those two are fixed), so PutBack restores exactly that. In a bag,
-- strata and level aren't fixed: a fixed one stayed under the panel. While the button is in a bag, its addon may
-- still move it (a drag, a profile change): post-hooks on SetPoint,
-- SetParent, SetFrameStrata and SetFrameLevel put it back in its bag, and on Show, Hide and SetShown lay the bag
-- out again (hooks on the methods: OnShow and OnHide don't fire while the
-- panel is closed). The hooks stay after PutBack and then do nothing.
local _, addon = ...
local Members = {}
addon.Members = Members

local bagOfButton = {}       -- button -> the bag it's in
local originalState = {}     -- button -> where it was on the map
local hookedButtons = {}
local placing = false        -- our own SetPoint/SetParent calls, not the addon's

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
