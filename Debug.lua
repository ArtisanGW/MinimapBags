-- Debug only, not in the release zip (.pkgmeta ignore, toc do-not-package).
-- Lists every frame on the minimap (children of Minimap, MinimapBackdrop and
-- MinimapCluster) with what Minimap Bags looks at to pick an addon's button,
-- and keeps the list in MinimapBagsDebugDB, written to disk on /reload.
--   /mbag debug    prints the list again
local _, addon = ...
local Debug = { SECONDS_AFTER_LOGIN = 3 }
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
    MinimapBagsDebugDB = { frames = frames, when = date("%Y-%m-%d %H:%M:%S") }
end

function Debug.Print()
    local store = MinimapBagsDebugDB
    if not (store and store.frames) then say("nothing yet") return end
    for _, info in ipairs(store.frames) do
        say(string.format("%s %s %dx%d secure=%s picked=%s", info.parent, info.name, info.width, info.height,
            tostring(info.secureName), tostring(info.picked)))
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
    events:UnregisterEvent("PLAYER_ENTERING_WORLD")
    C_Timer.After(Debug.SECONDS_AFTER_LOGIN, Debug.Collect)
end)
