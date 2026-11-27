-- Debug only, not in the release zip (.pkgmeta ignore, toc do-not-package).
-- Lists every frame on the minimap (children of Minimap, MinimapBackdrop and
-- MinimapCluster) with what Minimap Bags looks at to pick an addon's button,
-- and keeps the list in MinimapBagsDebugDB, written to disk on /reload.
--   /mbag debug    prints the list again
-- Once per RUN_ID, after login, a check runs on its own: with 2 bags for a
-- moment, the first button found is hidden and the others split between
-- bag 1 and bag 2, bag 1 opens, a screenshot is taken, bag 2 is removed (its
-- buttons should show on the map), All to bag 1 runs (the hidden one stays
-- hidden), then the bag count and every button go back where their settings say. It also lists the looks
-- whose icon the game lacks. A hidden interface (Alt-Z) shows for the
-- screenshot and hides again. The findings are in MinimapBagsDebugDB.check;
-- a box with a Reload button (writes them to disk) and the ready-check chime
-- end it.
-- A watch runs from login on, into MinimapBagsDebugDB.watch: each change of the
-- row the controller is on (SmartNavigation), every refused action, and the
-- game's "Interface action failed" message with the stack that printed it.
local _, addon = ...
local Debug = { SECONDS_AFTER_LOGIN = 3, SECONDS_BEFORE_CHECK = 5, SECONDS_PER_STEP = 1, RUN_ID = 7 }
addon.Debug = Debug

local function say(text) print("|cff88ccffmbag debug|r " .. text) end

local function describe(frame, parentName)
    local name = frame:GetName()
    local minimapX, minimapY = Minimap:GetCenter()
    local frameX, frameY = frame:GetCenter()
    local distance
    if minimapX and frameX then
        distance = math.floor(math.sqrt((frameX - minimapX) ^ 2 + (frameY - minimapY) ^ 2) + 0.5)
    end
    return {
        name = name or "(no name)",
        parent = parentName,
        objectType = frame:GetObjectType(),
        width = math.floor(frame:GetWidth() + 0.5),
        height = math.floor(frame:GetHeight() + 0.5),
        secureName = name and issecurevariable(name) or false,
        protected = frame:IsProtected() and true or false,
        shown = frame:IsShown(),
        onClick = frame:HasScript("OnClick") and frame:GetScript("OnClick") ~= nil,
        onMouseUp = frame:GetScript("OnMouseUp") ~= nil,
        onDragStart = frame:GetScript("OnDragStart") ~= nil,
        distance = distance,
        picked = addon.Scan and addon.Scan.IsAddonButton(frame) or nil,
    }
end

function Debug.Collect()
    local frames = {}
    for _, parentName in ipairs({ "Minimap", "MinimapBackdrop", "MinimapCluster" }) do
        local parent = _G[parentName]
        if parent then
            for _, child in ipairs({ parent:GetChildren() }) do
                if not child:IsForbidden() then frames[#frames + 1] = describe(child, parentName) end
            end
        end
    end
    MinimapBagsDebugDB = MinimapBagsDebugDB or {}
    MinimapBagsDebugDB.frames = frames
    MinimapBagsDebugDB.when = date("%Y-%m-%d %H:%M:%S")
end

local function describeInBag(button, bag)
    local panelLeft, panelTop = bag.panel:GetLeft(), bag.panel:GetTop()
    local buttonX, buttonY = button:GetCenter()
    return {
        inPanel = button:GetParent() == bag.panel,
        visible = button:IsVisible(),
        alpha = math.floor(button:GetAlpha() * 100 + 0.5) / 100,
        effectiveAlpha = math.floor(button:GetEffectiveAlpha() * 100 + 0.5) / 100,
        strata = button:GetFrameStrata(),
        level = button:GetFrameLevel(),
        fromPanelLeft = buttonX and math.floor(buttonX - panelLeft + 0.5),
        fromPanelTop = buttonY and math.floor(panelTop - buttonY + 0.5),
    }
end

-- Addon code can't call ReloadUI(): Reload is a secure /reload button.
local function showReloadBox(text)
    local box = CreateFrame("Frame", nil, UIParent, "TooltipBackdropTemplate")
    box:SetFrameStrata("DIALOG")
    box:SetSize(420, 80)
    box:SetPoint("TOP", 0, -40)
    local label = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOP", 0, -12)
    label:SetText(text)
    local reload = CreateFrame("Button", "MinimapBagsDebugReload", box,
        "SecureActionButtonTemplate,UIPanelButtonTemplate")
    reload:SetSize(120, 24)
    reload:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -5, 12)
    reload:SetText(RELOADUI or "Reload")
    reload:SetAttribute("type", "macro")
    reload:SetAttribute("macrotext", "/reload")
    reload:RegisterForClicks("AnyUp", "AnyDown")
    local later = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    later:SetSize(120, 24)
    later:SetPoint("BOTTOMLEFT", box, "BOTTOM", 5, 12)
    later:SetText(LATER or "Later")
    later:SetScript("OnClick", function() box:Hide() end)
    PlaySound(SOUNDKIT.READY_CHECK, "Master")
end

local function missingLooks()
    local probe = UIParent:CreateTexture()
    local missing = {}
    for index, look in ipairs(addon.Bag.LOOKS) do
        probe:SetTexture(nil)
        probe:SetTexture(look.icon)
        if not probe:GetTextureFileID() then missing[#missing + 1] = index .. " " .. look.name end
    end
    return missing
end

local function finishCheck(check, bag)
    for name, button in pairs(addon.Scan.found) do check.buttons[name] = describeInBag(button, bag) end
    check.bag2Shown = addon.bags[2].button:IsShown()
    if check.hiddenName then check.hiddenVisible = addon.Scan.found[check.hiddenName]:IsVisible() end
    Screenshot()
    C_Timer.After(Debug.SECONDS_PER_STEP, function()
        bag.panel:Hide()
        local settings = addon.Settings()
        settings.bagCount = 1
        addon.BagCountChanged()
        check.afterRemovingBag2 = { bag2Shown = addon.bags[2].button:IsShown() }
        for name, button in pairs(addon.Scan.found) do
            check.afterRemovingBag2[name] = { parent = button:GetParent():GetName(), visible = button:IsVisible() }
        end
        addon.MoveAll(1)
        check.afterAllToBag1 = {}
        for name, button in pairs(addon.Scan.found) do
            check.afterAllToBag1[name] = { inBag1 = button:GetParent() == addon.bags[1].panel,
                place = settings.buttonBags[name], shown = button:IsShown() }
        end
        for name in pairs(addon.Scan.found) do settings.buttonBags[name] = check.settingsBefore[name] end
        settings.bagCount = check.bagCountBefore
        addon.Apply()
        check.parentsAfter = {}
        check.afterOnMap = {}
        for name, button in pairs(addon.Scan.found) do
            check.parentsAfter[name] = button:GetParent():GetName()
            check.afterOnMap[name] = { strata = button:GetFrameStrata(), level = button:GetFrameLevel(),
                fixedStrata = button:HasFixedFrameStrata(), fixedLevel = button:HasFixedFrameLevel() }
        end
        if check.interfaceWasHidden then SetUIVisibility(false) end
        MinimapBagsDebugDB.check = check
        MinimapBagsDebugDB.checkRunId = Debug.RUN_ID
        say("check done: screenshot taken, buttons back. /reload saves the findings")
        showReloadBox("Minimap Bags check done.\nReload to save the findings.")
    end)
end

function Debug.RunCheck()
    say("check: buttons into bags 1 and 2, one hidden, for a moment")
    local settings = addon.Settings()
    local check = { settingsBefore = {}, buttons = {}, optionsRegistered = addon.SettingsPage.category ~= nil,
        interfaceWasHidden = not UIParent:IsShown() }
    if check.interfaceWasHidden then SetUIVisibility(true) end
    check.onMap = {}
    check.missingLooks = missingLooks()
    check.bagCountBefore = settings.bagCount
    settings.bagCount = 2
    local names = {}
    for name in pairs(addon.Scan.found) do names[#names + 1] = name end
    table.sort(names)
    for position, name in ipairs(names) do
        local button = addon.Scan.found[name]
        check.onMap[name] = { strata = button:GetFrameStrata(), level = button:GetFrameLevel(),
            fixedStrata = button:HasFixedFrameStrata(), fixedLevel = button:HasFixedFrameLevel() }
        check.settingsBefore[name] = settings.buttonBags[name]
        if position == 1 then
            settings.buttonBags[name] = addon.HIDDEN
            check.hiddenName = name
        else
            settings.buttonBags[name] = position % 2 == 0 and 1 or 2
        end
    end
    addon.Apply()
    local bag = addon.bags[1]
    bag:Toggle()
    check.bagShown, check.panelShown = bag.button:IsShown(), bag.panel:IsShown()
    check.panelWidth = math.floor(bag.panel:GetWidth() + 0.5)
    check.panelHeight = math.floor(bag.panel:GetHeight() + 0.5)
    C_Timer.After(Debug.SECONDS_PER_STEP, function() finishCheck(check, bag) end)
end

function Debug.Print()
    local store = MinimapBagsDebugDB
    if not (store and store.frames) then say("nothing yet") return end
    for _, info in ipairs(store.frames) do
        say(string.format("%s %s %dx%d secure=%s picked=%s", info.parent, info.name, info.width, info.height,
            tostring(info.secureName), tostring(info.picked)))
    end
end

-- The watch (see the top of the file).
local WATCH_EVERY, WATCH_KEPT = 0.25, 200
local function watchNote(entry)
    local watch = MinimapBagsDebugDB.watch
    entry.time = string.format("%.2f", GetTime())
    watch[#watch + 1] = entry
    while #watch > WATCH_KEPT do table.remove(watch, 1) end
end

local function rowLabel(button)
    if not button then return "none" end
    local row = button
    for _ = 1, 4 do
        if row.Text and row.Text.GetText then return tostring(row.Text:GetText()) end
        row = row:GetParent()
        if not row then break end
    end
    return button.GetDebugName and button:GetDebugName() or "?"
end

function Debug.StartWatch()
    MinimapBagsDebugDB = MinimapBagsDebugDB or {}
    MinimapBagsDebugDB.watch = {}
    local lastLabel
    C_Timer.NewTicker(WATCH_EVERY, function()
        local navigation = SmartNavigation
        local label = navigation and navigation:IsShown() and rowLabel(navigation:GetCurrentButton()) or "off"
        if label ~= lastLabel then
            lastLabel = label
            watchNote({ row = label })
        end
    end)
    if type(DisplayInterfaceActionBlockedMessage) == "function" then
        hooksecurefunc("DisplayInterfaceActionBlockedMessage", function()
            watchNote({ blocked = "Interface action failed", stack = debugstack(2, 30, 0) })
        end)
    end
    local refused = CreateFrame("Frame")
    refused:RegisterEvent("ADDON_ACTION_BLOCKED")
    refused:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    refused:SetScript("OnEvent", function(_, event, addonName, action)
        watchNote({ refused = event .. " " .. tostring(addonName) .. " " .. tostring(action),
            stack = debugstack(2, 30, 0) })
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
    events:UnregisterEvent("PLAYER_ENTERING_WORLD")
    Debug.StartWatch()
    C_Timer.After(Debug.SECONDS_AFTER_LOGIN, Debug.Collect)
    if not (MinimapBagsDebugDB and MinimapBagsDebugDB.checkRunId == Debug.RUN_ID) then
        C_Timer.After(Debug.SECONDS_BEFORE_CHECK, Debug.RunCheck)
    end
end)
