-- The options page (Esc > Options > AddOns > Minimap Bags), controller-safe:
-- a slider for how many bags there are, one for the side of the map they line
-- up on, a Rename button and a Look slider per bag, and a slider per addon
-- button found on the map that picks where it sits: hidden, on the map (the
-- default) or in one of the bags.
-- Rows for every possible bag are made once and shown while that bag exists.
-- A button slider's range ends at the last bag, so a new bag count makes new
-- button rows (a shown row keeps the range it was made with).
-- Registered once the buttons are found, after login.
local _, addon = ...
local SettingsPage = {}
addon.SettingsPage = SettingsPage

local buttonVariables = {}
local buttonSettings = {}     -- the button settings, in label order
local buttonRows = {}         -- initializer -> true, for the rows in the current bag count

function SettingsPage.FormatPlace(value)
    local bagIndex = math.floor(value + 0.5)
    if bagIndex == addon.HIDDEN then return "Hidden" end
    if bagIndex == 0 then return "Map" end
    return addon.BagName(bagIndex)
end

function SettingsPage.FormatSide(value)
    return addon.Placement.SIDES[math.floor(value + 0.5)].name
end

function SettingsPage.FormatLook(value)
    local look = addon.Bag.LOOKS[math.floor(value + 0.5)]
    return "|T" .. look.icon .. ":16|t " .. look.name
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
    local countSetting = Settings.RegisterAddOnSetting(category, "MinimapBags_bagCount", "bagCount", addon.Settings(),
        Settings.VarType.Number, "Bags", 1)
    Settings.CreateSlider(category, countSetting, sliderOptions(1, addon.MAX_BAGS, nil),
        "How many bags. Buttons in a bag taken away go back on the map.")
    local sideSetting = Settings.RegisterAddOnSetting(category, "MinimapBags_side", "side", addon.Settings(),
        Settings.VarType.Number, "Side", addon.DEFAULT_SIDE)
    Settings.SetOnValueChangedCallback("MinimapBags_side", addon.LineUpBags)
    Settings.CreateSlider(category, sideSetting, sliderOptions(1, #addon.Placement.SIDES, SettingsPage.FormatSide),
        "Side of the map the bags line up on. Changing it lines up dragged bags too.")

    for bagIndex = 1, addon.MAX_BAGS do
        local function bagExists() return bagIndex <= addon.BagCount() end
        local renameRow
        renameRow = CreateSettingsButtonInitializer(addon.BagName(bagIndex), "Rename",
            function(clickedButton) askNewName(bagIndex, renameRow, clickedButton) end,
            "Name shown on the bag.", false)
        renameRow:AddShownPredicate(bagExists)
        layout:AddInitializer(renameRow)

        local variable = "MinimapBags_look" .. bagIndex
        local lookSetting = Settings.RegisterAddOnSetting(category, variable, bagIndex, addon.Settings().bagLooks,
            Settings.VarType.Number, "Look", addon.BagLook(bagIndex))
        Settings.SetOnValueChangedCallback(variable, function() addon.bags[bagIndex]:UpdateLook() end)
        local lookRow = Settings.CreateSlider(category, lookSetting,
            sliderOptions(1, #addon.Bag.LOOKS, SettingsPage.FormatLook), "Icon of the bag.")
        lookRow:AddShownPredicate(bagExists)
    end
end

local function byLabel(first, second) return first.label < second.label end

local function registerButtonSettings(category, foundButtons)
    local rows = {}
    for buttonName in pairs(foundButtons) do
        rows[#rows + 1] = { buttonName = buttonName, label = addon.Scan.Label(buttonName) }
    end
    table.sort(rows, byLabel)
    for _, row in ipairs(rows) do
        local variable = "MinimapBags_" .. row.buttonName
        buttonVariables[#buttonVariables + 1] = variable
        buttonSettings[#buttonSettings + 1] = Settings.RegisterAddOnSetting(category, variable, row.buttonName,
            addon.Settings().buttonBags, Settings.VarType.Number, row.label, 0)
        Settings.SetOnValueChangedCallback(variable, addon.Apply)
    end
end

-- The button rows, from Hidden to the last bag, at the end of the page. Rows
-- made for the old bag count leave the page.
local function addButtonRows(layout)
    local initializers = layout:GetInitializers()
    for index = #initializers, 1, -1 do
        if buttonRows[initializers[index]] then table.remove(initializers, index) end
    end
    buttonRows = {}
    local rows = buttonRows
    local function current() return rows == buttonRows end
    local options = sliderOptions(addon.HIDDEN, addon.BagCount(), SettingsPage.FormatPlace)
    for _, setting in ipairs(buttonSettings) do
        local initializer = Settings.CreateSliderInitializer(setting, options,
            "Map, hidden, or the bag its button goes in. Hidden hides only the icon.")
        initializer:AddShownPredicate(current)
        buttonRows[initializer] = true
        layout:AddInitializer(initializer)
    end
end

function SettingsPage.Register(foundButtons)
    local category, layout = Settings.RegisterVerticalLayoutCategory("Minimap Bags")
    SettingsPage.category = category
    addBagRows(category, layout)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Buttons"))
    registerButtonSettings(category, foundButtons)
    addButtonRows(layout)
    Settings.SetOnValueChangedCallback("MinimapBags_bagCount", function()
        addon.BagCountChanged()
        addButtonRows(layout)
        SettingsInbound.RepairDisplay()
    end)
    Settings.RegisterAddOnCategory(category)
end

function SettingsPage.Open()
    if SettingsPage.category then Settings.OpenToCategory(SettingsPage.category:GetID()) end
end
