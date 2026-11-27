-- The options page (Esc > Options > AddOns > Minimap Bags), controller-safe:
-- a slider for the side of the map the bags line up on, a Rename button per
-- bag, and a slider per addon button found on the map that picks where it
-- sits: on the map (the default) or in one of the bags.
-- Registered once the buttons are found, after login.
local _, addon = ...
local SettingsPage = {}
addon.SettingsPage = SettingsPage

local buttonVariables = {}

function SettingsPage.FormatPlace(value)
    local bagIndex = math.floor(value + 0.5)
    if bagIndex == 0 then return "Map" end
    return addon.BagName(bagIndex)
end

function SettingsPage.FormatSide(value)
    return addon.Placement.SIDES[math.floor(value + 0.5)].name
end

local function sliderOptions(minimum, maximum, formatLabel)
    local options = Settings.CreateSliderOptions(minimum, maximum, 1)
    options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatLabel)
    return options
end

-- The row's own label shows the new name right away; the game shows it from
-- the initializer the next time it draws the page.
local function askNewName(bagIndex, initializer, clickedButton)
    local row = clickedButton:GetParent()
    addon.Popup.Show({
        text = "Name of bag " .. bagIndex,
        input = true,
        inputText = addon.BagName(bagIndex),
        buttons = {
            { text = "Save", onClick = function(typed)
                addon.SetBagName(bagIndex, typed)
                initializer.data.name = addon.BagName(bagIndex)
                if row.data == initializer.data then row.Text:SetText(initializer.data.name) end
                for _, variable in ipairs(buttonVariables) do Settings.NotifyUpdate(variable) end
            end },
            { text = CANCEL },
        },
    })
end

local function addBagRows(category, layout)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Bags"))
    local sideSetting = Settings.RegisterAddOnSetting(category, "MinimapBags_side", "side", addon.Settings(),
        Settings.VarType.Number, "Side", addon.DEFAULT_SIDE)
    Settings.SetOnValueChangedCallback("MinimapBags_side", addon.LineUpBags)
    Settings.CreateSlider(category, sideSetting, sliderOptions(1, #addon.Placement.SIDES, SettingsPage.FormatSide),
        "Side of the map the bags line up on. Changing it lines up dragged bags too.")
    for bagIndex = 1, addon.BAG_COUNT do
        local initializer
        initializer = CreateSettingsButtonInitializer(addon.BagName(bagIndex), "Rename",
            function(clickedButton) askNewName(bagIndex, initializer, clickedButton) end,
            "Name shown on the bag.", false)
        layout:AddInitializer(initializer)
    end
end

local function byLabel(first, second) return first.label < second.label end

local function addButtonRows(category, layout, foundButtons)
    local rows = {}
    for buttonName in pairs(foundButtons) do
        rows[#rows + 1] = { buttonName = buttonName, label = addon.Scan.Label(buttonName) }
    end
    table.sort(rows, byLabel)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Buttons"))
    for _, row in ipairs(rows) do
        local variable = "MinimapBags_" .. row.buttonName
        buttonVariables[#buttonVariables + 1] = variable
        local setting = Settings.RegisterAddOnSetting(category, variable, row.buttonName, addon.Settings().buttonBags,
            Settings.VarType.Number, row.label, 0)
        Settings.SetOnValueChangedCallback(variable, addon.Apply)
        Settings.CreateSlider(category, setting, sliderOptions(0, addon.BAG_COUNT, SettingsPage.FormatPlace),
            "Map, or the bag its button goes in.")
    end
end

function SettingsPage.Register(foundButtons)
    local category, layout = Settings.RegisterVerticalLayoutCategory("Minimap Bags")
    SettingsPage.category = category
    addBagRows(category, layout)
    addButtonRows(category, layout, foundButtons)
    Settings.RegisterAddOnCategory(category)
end

function SettingsPage.Open()
    if SettingsPage.category then Settings.OpenToCategory(SettingsPage.category:GetID()) end
end
