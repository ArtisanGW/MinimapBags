-- One bag: a button on the minimap's edge, styled like the addon buttons
-- there, and the panel it opens with the addon buttons put in it (Members).
-- Click the bag to open or close its panel; a click anywhere else closes it,
-- and only one panel is open at a time. Drag the bag to move it around the
-- map. It shows only while one of its buttons is shown.
local _, addon = ...
local Bag = {
    BUTTON_SIZE = 31,
    RING_GAP = 5,          -- past the map's edge, as the addon buttons sit
    COLUMNS = 4,
    CELL_SPACING = 2,
    PADDING = 8,
    TITLE_HEIGHT = 18,
    ICONS = {
        "Interface\\Icons\\INV_Misc_Bag_08",
        "Interface\\Icons\\INV_Misc_Bag_07",
        "Interface\\Icons\\INV_Misc_Bag_09",
        "Interface\\Icons\\INV_Misc_Bag_10",
    },
}
addon.Bag = Bag
local BagMixin = {}

local openBag

-- The center of a button at angleDegrees on the ring around the map, from the
-- map's center (0 = right, 90 = top).
function Bag.RingOffset(angleDegrees)
    local angle = math.rad(angleDegrees)
    local radius = Minimap:GetWidth() / 2 + Bag.RING_GAP
    return math.cos(angle) * radius, math.sin(angle) * radius
end

-- The ring angle (0 to 360) of the mouse cursor around the map's center.
function Bag.CursorAngle()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local centerX, centerY = Minimap:GetCenter()
    return math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)) % 360
end

local function addTexture(button, layer, path, size, offsetX, offsetY)
    local texture = button:CreateTexture(nil, layer)
    texture:SetTexture(path)
    texture:SetSize(size, size)
    texture:SetPoint("TOPLEFT", offsetX, offsetY)
    return texture
end

-- The look of the addon buttons around the map: dark round background, the
-- icon, the round tracking border, the zoom buttons' highlight.
local function createRingButton(bag)
    local button = CreateFrame("Button", "MinimapBagsBag" .. bag.index, Minimap)
    button.isMinimapBag = true
    button:SetSize(Bag.BUTTON_SIZE, Bag.BUTTON_SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    addTexture(button, "BACKGROUND", "Interface\\Minimap\\UI-Minimap-Background", 20, 7, -5)
    button.icon = addTexture(button, "ARTWORK", Bag.ICONS[bag.index], 17, 7, -6)
    addTexture(button, "OVERLAY", "Interface\\Minimap\\MiniMap-TrackingBorder", 53, 0, 0)
    button:Hide()

    button:SetScript("OnClick", function() bag:Toggle() end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(addon.BagName(bag.index))
        GameTooltip:AddLine("Drag to move", GRAY_FONT_COLOR:GetRGB())
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local angle = Bag.CursorAngle()
            addon.SetBagAngle(bag.index, angle)
            bag:MoveTo(angle)
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    return button
end

local function createPanel(bag)
    local panel = CreateFrame("Frame", nil, bag.button, "TooltipBackdropTemplate")
    panel:SetFrameStrata("HIGH")
    panel:EnableMouse(true)
    panel:Hide()
    panel.title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", Bag.PADDING, -Bag.PADDING)
    panel:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    panel:SetScript("OnHide", function(self)
        self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        if openBag == bag then openBag = nil end
    end)
    panel:SetScript("OnEvent", function(self)
        if not (self:IsMouseOver() or bag.button:IsMouseOver()) then self:Hide() end
    end)
    return panel
end

function Bag.Create(index)
    local bag = setmetatable({ index = index }, { __index = BagMixin })
    bag.button = createRingButton(bag)
    bag.panel = createPanel(bag)
    bag:MoveTo(addon.BagAngle(index))
    return bag
end

function BagMixin:MoveTo(angleDegrees)
    local offsetX, offsetY = Bag.RingOffset(angleDegrees)
    self.button:ClearAllPoints()
    self.button:SetPoint("CENTER", Minimap, "CENTER", offsetX, offsetY)
    if self.panel:IsShown() then self:AnchorPanel() end
end

-- The panel opens toward the middle of the screen: below and left of a bag
-- in the top right corner.
function BagMixin:AnchorPanel()
    local bagX, bagY = self.button:GetCenter()
    local bagScale = self.button:GetEffectiveScale()
    local screenX, screenY = UIParent:GetCenter()
    local screenScale = UIParent:GetEffectiveScale()
    local onTop = bagY * bagScale > screenY * screenScale
    local onRight = bagX * bagScale > screenX * screenScale
    local panelPoint = (onTop and "TOP" or "BOTTOM") .. (onRight and "RIGHT" or "LEFT")
    local bagPoint = (onTop and "BOTTOM" or "TOP") .. (onRight and "LEFT" or "RIGHT")
    self.panel:ClearAllPoints()
    self.panel:SetPoint(panelPoint, self.button, bagPoint)
end

local function byLabel(first, second)
    return addon.Scan.Label(first:GetName()) < addon.Scan.Label(second:GetName())
end

-- Puts the shown buttons in a grid, in name order, sizes the panel to fit,
-- and shows the bag only while it has a shown button.
function BagMixin:Layout()
    local shownButtons, cellSize = {}, Bag.BUTTON_SIZE
    for _, button in ipairs(addon.Members.InBag(self)) do
        if button:IsShown() then
            shownButtons[#shownButtons + 1] = button
            cellSize = math.max(cellSize, button:GetWidth(), button:GetHeight())
        end
    end
    table.sort(shownButtons, byLabel)
    cellSize = cellSize + Bag.CELL_SPACING

    local top = Bag.PADDING + Bag.TITLE_HEIGHT
    for position, button in ipairs(shownButtons) do
        local column = (position - 1) % Bag.COLUMNS
        local row = math.floor((position - 1) / Bag.COLUMNS)
        addon.Members.Place(button, self.panel,
            Bag.PADDING + (column + 0.5) * cellSize, top + (row + 0.5) * cellSize)
    end
    local columns = math.min(#shownButtons, Bag.COLUMNS)
    local rows = math.ceil(#shownButtons / Bag.COLUMNS)
    self.panel.title:SetText(addon.BagName(self.index))
    local width = math.max(columns * cellSize, self.panel.title:GetStringWidth()) + 2 * Bag.PADDING
    self.panel:SetSize(width, top + rows * cellSize + Bag.PADDING)

    self.button:SetShown(#shownButtons > 0)
    if #shownButtons == 0 then self.panel:Hide() end
end

function BagMixin:Toggle()
    if self.panel:IsShown() then
        self.panel:Hide()
        return
    end
    if openBag then openBag.panel:Hide() end
    openBag = self
    self:AnchorPanel()
    self.panel:Show()
end
