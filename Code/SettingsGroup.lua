-- Our addons of one system (toc Category) share one Options > AddOns row, kept
-- in global ArtisanSettingsGroups. Instead of RegisterVerticalLayoutCategory:
--   local category, layout = addonTable.SettingsGroup.Register(system, name)

local _, addonTable = ...

local SettingsGroup = {}
addonTable.SettingsGroup = SettingsGroup

function SettingsGroup.Register(groupName, pageName)
    ArtisanSettingsGroups = ArtisanSettingsGroups or {}
    local group = ArtisanSettingsGroups[groupName]
    local isNewGroup = group == nil
    if isNewGroup then
        group = { category = Settings.RegisterVerticalLayoutCategory(groupName) }
        ArtisanSettingsGroups[groupName] = group
    end

    local category, layout = Settings.RegisterVerticalLayoutSubcategory(group.category, pageName)
    local categoryID = category:GetID()
    Settings.RegisterInitializer(group.category, CreateSettingsButtonInitializer(pageName, "Open",
        function() Settings.OpenToCategory(categoryID) end, nil, false))

    -- Registered once it has a page in it, so the list draws the row's +.
    if isNewGroup then Settings.RegisterAddOnCategory(group.category) end
    return category, layout
end
