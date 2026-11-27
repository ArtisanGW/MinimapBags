-- Lines up the shown bags on one side of the minimap (Options: Side), bag 1
-- first, centered on that side. On a round map they follow its ring, where the
-- addon buttons sit; on a square map they stand in a straight row just past
-- its edge. A dragged bag leaves the line: it keeps its angle around the map,
-- on the ring or on the square's edge, and the others close up.
local _, addon = ...
local Placement = {
    BAG_GAP = 2,          -- between two bags
    RING_GAP = 5,         -- round map: past its edge, as the addon buttons sit
    EDGE_GAP = 2,         -- square map: between its edge and the bags
    -- For each side: the way out of the map (outX, outY), the way bag 1 to the
    -- last go along it (alongX, alongY: left to right, top to bottom), and on
    -- a round map the side's angle and which way the angle turns from bag to
    -- bag (-1: clockwise).
    SIDES = {
        { name = "Top", outX = 0, outY = 1, alongX = 1, alongY = 0, ringAngle = 90, ringTurn = -1 },
        { name = "Right", outX = 1, outY = 0, alongX = 0, alongY = -1, ringAngle = 0, ringTurn = -1 },
        { name = "Bottom", outX = 0, outY = -1, alongX = 1, alongY = 0, ringAngle = 270, ringTurn = 1 },
        { name = "Left", outX = -1, outY = 0, alongX = 0, alongY = -1, ringAngle = 180, ringTurn = 1 },
    },
}
addon.Placement = Placement

-- The game's minimap is round. An addon that makes it square says so the way
-- addons agree on: a global GetMinimapShape() that returns "SQUARE".
function Placement.IsSquare()
    return type(GetMinimapShape) == "function" and GetMinimapShape() == "SQUARE"
end

-- How far out the bags sit: the ring's radius (round), or half the width
-- and height of the row's frame around the map (square).
local function ringRadius(mapWidth) return mapWidth / 2 + Placement.RING_GAP end
local function squareHalfSize(mapSize) return mapSize / 2 + Placement.EDGE_GAP + addon.Bag.BUTTON_SIZE / 2 end

-- The center of a bag at angleDegrees around the map (0 = right, 90 = top),
-- from the map's center: on the ring, or where that direction meets the frame
-- just past a square map's edge.
function Placement.PointAtAngle(angleDegrees, isSquare, mapWidth, mapHeight)
    local angle = math.rad(angleDegrees)
    local directionX, directionY = math.cos(angle), math.sin(angle)
    if not isSquare then
        local radius = ringRadius(mapWidth)
        return directionX * radius, directionY * radius
    end
    local reachX = math.abs(directionX) > 0 and squareHalfSize(mapWidth) / math.abs(directionX) or math.huge
    local reachY = math.abs(directionY) > 0 and squareHalfSize(mapHeight) / math.abs(directionY) or math.huge
    local reach = math.min(reachX, reachY)
    return directionX * reach, directionY * reach
end

-- The angle (0 to 360) of the mouse cursor around the map's center.
function Placement.CursorAngle()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local centerX, centerY = Minimap:GetCenter()
    return math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)) % 360
end

-- The centers of count bags in line from the map's center, as { x, y } pairs.
function Placement.Offsets(count, side, isSquare, mapWidth, mapHeight)
    local step = addon.Bag.BUTTON_SIZE + Placement.BAG_GAP
    local offsets = {}
    for position = 1, count do
        local along = (position - (count + 1) / 2) * step
        if isSquare then
            local out = squareHalfSize(side.outX ~= 0 and mapWidth or mapHeight)
            offsets[position] = { side.outX * out + side.alongX * along, side.outY * out + side.alongY * along }
        else
            local radius = ringRadius(mapWidth)
            local angle = math.rad(side.ringAngle) + side.ringTurn * along / radius
            offsets[position] = { math.cos(angle) * radius, math.sin(angle) * radius }
        end
    end
    return offsets
end

function Placement.Arrange()
    local isSquare, mapWidth, mapHeight = Placement.IsSquare(), Minimap:GetWidth(), Minimap:GetHeight()
    local bagsInLine = {}
    for _, bag in ipairs(addon.bags) do
        local draggedAngle = addon.BagAngle(bag.index)
        if draggedAngle then
            bag:MoveTo(Placement.PointAtAngle(draggedAngle, isSquare, mapWidth, mapHeight))
        elseif bag.button:IsShown() then
            bagsInLine[#bagsInLine + 1] = bag
        end
    end
    local side = Placement.SIDES[addon.Settings().side]
    local offsets = Placement.Offsets(#bagsInLine, side, isSquare, mapWidth, mapHeight)
    for position, bag in ipairs(bagsInLine) do bag:MoveTo(offsets[position][1], offsets[position][2]) end
end
