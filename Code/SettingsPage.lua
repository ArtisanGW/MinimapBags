-- Options page, registered after login once buttons are found. No addon code in
-- the game's redraw (conditions, asked redraws): it taints controller nav. The
-- refresh adds rows but never removes them: removed bags go on the next draw.
local _, addon = ...
local SettingsPage = {}
addon.SettingsPage = SettingsPage

local buttonVariables = {}
local buttonSettings = {}     -- the button settings, in label order
local countSetting, sideSetting
local lookSettings = {}       -- bag index -> its Look setting
-- A removed bag, bag name or All to change since the rows were made.
local rowsOutdated = false
local bagsWithRows = 0        -- how many bags have rows on the page
local buttonsHeader           -- Buttons header row: new bags' rows go above it
local allToBagRow
local buttonOptions           -- the button sliders' range, shared by all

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
                rowsOutdated = true
                initializer.data.name = addon.BagName(bagIndex)
                if row.data == initializer.data then row.Text:SetText(initializer.data.name) end
                for _, variable in ipairs(buttonVariables) do Settings.NotifyUpdate(variable) end
            end },
            { text = CANCEL },
        },
    })
end

-- The sliders on screen keep their old place until the page is drawn again.
local function moveAll(bagIndex)
    addon.MoveAll(bagIndex)
    rowsOutdated = true
end

local function byLabel(first, second) return first.label < second.label end

-- Every setting, once. A bag's Look exists for every possible bag; its row
-- only while the bag does.
local function registerSettings(category, foundButtons)
    countSetting = Settings.RegisterAddOnSetting(category, "MinimapBags_bagCount", "bagCount", addon.Settings(),
        Settings.VarType.Number, "Bags", 1)
    Settings.SetOnValueChangedCallback("MinimapBags_bagCount", addon.BagCountChanged)
    sideSetting = Settings.RegisterAddOnSetting(category, "MinimapBags_side", "side", addon.Settings(),
        Settings.VarType.Number, "Side", addon.DEFAULT_SIDE)
    Settings.SetOnValueChangedCallback("MinimapBags_side", addon.LineUpBags)
    for bagIndex = 1, addon.MAX_BAGS do
        local variable = "MinimapBags_look" .. bagIndex
        lookSettings[bagIndex] = Settings.RegisterAddOnSetting(category, variable, bagIndex, addon.Settings().bagLooks,
            Settings.VarType.Number, "Look", addon.BagLook(bagIndex))
        Settings.SetOnValueChangedCallback(variable, function() addon.bags[bagIndex]:UpdateLook() end)
    end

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

local function allToBagLabel()
    return addon.BagCount() == 1 and "All to bag" or ("All to " .. addon.BagName(1))
end

-- A bag's Rename and Look rows, at that place in the page's rows.
local function insertBagRows(initializers, position, bagIndex)
    local renameRow
    renameRow = CreateSettingsButtonInitializer(addon.BagName(bagIndex), "Rename",
        function(clickedButton) askNewName(bagIndex, renameRow, clickedButton) end,
        "Name shown on the bag.", false)
    table.insert(initializers, position, renameRow)
    table.insert(initializers, position + 1, Settings.CreateSliderInitializer(lookSettings[bagIndex],
        sliderOptions(1, #addon.Bag.LOOKS, SettingsPage.FormatLook), "Icon of the bag."))
end

-- A new bag while the page is on screen: its rows join the list just before
-- the game's own refresh, which shows them (it adds rows, never removes them:
-- a removed bag's rows wait for the next draw).
local function addNewBagRows(layout)
    local initializers = layout:GetInitializers()
    for bagIndex = bagsWithRows + 1, addon.BagCount() do
        for position, row in ipairs(initializers) do
            if row == buttonsHeader then insertBagRows(initializers, position, bagIndex) break end
        end
    end
    bagsWithRows = addon.BagCount()
    buttonOptions.maxValue = bagsWithRows
    buttonOptions.steps = bagsWithRows - addon.HIDDEN
    allToBagRow.data.name = allToBagLabel()
end

-- The page's rows for the current bag count, from scratch.
local function addRows(category, layout)
    local initializers = layout:GetInitializers()
    for index = #initializers, 1, -1 do initializers[index] = nil end

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Bags"))
    Settings.CreateSlider(category, countSetting, sliderOptions(1, addon.MAX_BAGS, nil),
        "How many bags. Removing one removes the last bag; its buttons go back on the map, "
            .. "and its rows go once this page is opened again.")
    Settings.CreateSlider(category, sideSetting, sliderOptions(1, #addon.Placement.SIDES, SettingsPage.FormatSide),
        "Side of the map the bags line up on. Changing it lines up dragged bags too.")
    for bagIndex = 1, addon.BagCount() do insertBagRows(initializers, #initializers + 1, bagIndex) end
    bagsWithRows = addon.BagCount()

    buttonsHeader = layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Buttons"))
    allToBagRow = layout:AddInitializer(CreateSettingsButtonInitializer(allToBagLabel(), "Move",
        function() moveAll(1) end,
        "Every button below goes in " .. addon.BagName(1) .. ", except hidden ones. "
            .. "The rows show it once this page is opened again.", false))
    layout:AddInitializer(CreateSettingsButtonInitializer("All to map", "Move", function() moveAll(0) end,
        "Every button below goes back on the map, except hidden ones. "
            .. "The rows show it once this page is opened again.", false))
    buttonOptions = sliderOptions(addon.HIDDEN, addon.BagCount(), SettingsPage.FormatPlace)
    for _, setting in ipairs(buttonSettings) do
        Settings.CreateSlider(category, setting, buttonOptions,
            "Map, hidden, or the bag its button goes in. Hidden hides only the icon.")
    end
end

function SettingsPage.Register(foundButtons)
    local category, layout = addon.SettingsGroup.Register("Interface", "Minimap Bags")
    SettingsPage.category = category
    registerSettings(category, foundButtons)
    addRows(category, layout)
    -- Runs just before the game draws a page from its rows.
    hooksecurefunc(SettingsPanel, "SetCurrentLayout", function(_, shownLayout)
        if shownLayout ~= layout or not (rowsOutdated or bagsWithRows ~= addon.BagCount()) then return end
        rowsOutdated = false
        addRows(category, layout)
    end)
    -- The game calls it after a setting changes on the open page, just before
    -- it refreshes the page.
    hooksecurefunc(SettingsPanel, "CheckApplyButton", function()
        if SettingsPanel:GetCurrentLayout() == layout and addon.BagCount() > bagsWithRows then addNewBagRows(layout) end
    end)
end

function SettingsPage.Open()
    if SettingsPage.category then Settings.OpenToCategory(SettingsPage.category:GetID()) end
end
