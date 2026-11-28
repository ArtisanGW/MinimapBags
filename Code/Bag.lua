-- One bag: a button on the minimap's edge, styled like the addon buttons
-- there with the look picked for it (LOOKS), and the panel it opens with the addon buttons put in it (Members).
-- Click the bag to open or close its panel; a click anywhere else closes it,
-- and only one panel is open at a time. It shows only while one of its
-- buttons is shown; Placement.lua lines the shown bags up on a side of the map.
-- Drag a bag to take it out of the line and put it anywhere around the map.
local _, addon = ...
local Bag = {
    BUTTON_SIZE = 31,
    COLUMNS = 4,
    CELL_SPACING = 2,
    PADDING = 8,
    TITLE_HEIGHT = 18,
    -- The looks a bag can have (Options: Look), the game's bag icons. Bag 1
    -- starts with the first, bag 2 the second, and so on.
    LOOKS = {
        { icon = "Interface\\Icons\\INV_Misc_Bag_08", name = "Satchel" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_07", name = "Leather pack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_09", name = "Pouch" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_10", name = "Orange sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_10_Red", name = "Red sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_10_Green", name = "Green sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue", name = "Blue sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_10_Black", name = "Gray sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_11", name = "Red cloth" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_12", name = "Green cloth" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_01", name = "Tan box" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_02", name = "Pink box" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_03", name = "Olive box" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_04", name = "Purple box" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_05", name = "Lilac box" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_06", name = "Teal box" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_13", name = "Red rune" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_14", name = "Blue rune" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_15", name = "Mauve sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_16", name = "Navy sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_17", name = "Sky sack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_18", name = "Herb bag" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_19", name = "Brown pack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_20", name = "Teal pack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_21", name = "Purple pack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_22", name = "Red pack" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_EnchantedMageweave", name = "Mageweave" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_EnchantedRunecloth", name = "Runecloth" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_CoreFelclothBag", name = "Felcloth" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_SatchelofCenarius", name = "Cenarius" },
        { icon = "Interface\\Icons\\INV_Misc_Bag_SoulBag", name = "Soul bag" },
    },
}
addon.Bag = Bag
local BagMixin = {}

local openBag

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
    button.icon = addTexture(button, "ARTWORK", nil, 17, 7, -6)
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
            addon.SetBagAngle(bag.index, addon.Placement.CursorAngle())
            addon.Placement.Arrange()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    return button
end

local function createPanel(bag)
    local panel = CreateFrame("Frame", "MinimapBagsBag" .. bag.index .. "Panel", bag.button, "TooltipBackdropTemplate")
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
    bag:UpdateLook()
    return bag
end

function BagMixin:UpdateLook()
    self.button.icon:SetTexture(Bag.LOOKS[addon.BagLook(self.index)].icon)
end

-- offsetX, offsetY: the bag's center from the map's center.
function BagMixin:MoveTo(offsetX, offsetY)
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
-- and shows the bag only while it has a shown button (the bags in line move
-- up when one comes or goes).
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

    local wasShown = self.button:IsShown()
    self.button:SetShown(#shownButtons > 0)
    if #shownButtons == 0 then self.panel:Hide() end
    if self.button:IsShown() ~= wasShown then addon.Placement.Arrange() end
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
