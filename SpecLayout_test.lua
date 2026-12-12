local failures = 0

local function fail(message)
    failures = failures + 1
    print("FAIL: " .. message)
end

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        fail((message or "valor inesperado") .. ": esperado=" .. tostring(expected) .. ", atual=" .. tostring(actual))
    end
end

_G.SpecLayoutDB = {
    specGroups = {
        [1] = { cdm = 101, edit = 2, editName = "Hunter-BM" },
        [2] = { cdm = 202, edit = 3, editName = "Hunter-SV" },
    },
}

local activeGroup = 1
local cdmApplied = nil
local cdmActive = nil
local editApplied = nil
local layoutInfoUpdates = 0
local eventFrame = nil
local timerQueue = {}
local activeEditLayout = 1

local function makeObject()
    return setmetatable({}, {
        __index = function(self, key)
            return function()
                return nil
            end
        end,
    })
end

local framePrototype = {}
framePrototype.SetScript = function(self, name, callback)
    if name == "OnEvent" then self.eventCallback = callback end
    return nil
end
framePrototype.RegisterEvent = function(self)
    eventFrame = self
    return nil
end
framePrototype.HookScript = function() return nil end
framePrototype.SetPoint = function() return nil end
framePrototype.SetSize = function() return nil end
framePrototype.SetHeight = function() return nil end
framePrototype.SetWidth = function() return nil end
framePrototype.SetJustifyH = function() return nil end
framePrototype.Hide = function() return nil end
framePrototype.Show = function() return nil end
framePrototype.SetText = function() return nil end
framePrototype.CreateFontString = function() return makeObject() end

CreateFrame = function(frameType, name, parent, template)
    local frame = setmetatable({}, { __index = framePrototype })
    if not eventFrame then eventFrame = frame end
    return frame
end

C_Timer = {
    After = function(delay, callback)
        table.insert(timerQueue, callback)
    end,
}

local function runTimers()
    local callbacks = timerQueue
    timerQueue = {}
    for _, callback in ipairs(callbacks) do
        callback()
    end
end

C_SpecializationInfo = {
    GetActiveSpecGroup = function()
        return activeGroup
    end,
    GetSpecialization = function(isInspect, isPet, specGroupIndex)
        if specGroupIndex == 1 then return 1 end
        if specGroupIndex == 2 then return 1 end
        return 1
    end,
    GetSpecializationInfo = function(specIndex)
        return 253, "Hunter"
    end,
}

CooldownViewerSettings = {
    SetActiveLayoutByID = function(_, layoutID)
        cdmApplied = layoutID
        cdmActive = layoutID
    end,
    GetLayoutManager = function()
        return {
            EnumerateLayouts = function()
                return function()
                    return nil
                end
            end,
            GetActiveLayoutID = function()
                return cdmActive
            end,
            SetActiveLayoutByID = function(_, layoutID)
                cdmApplied = layoutID
                cdmActive = layoutID
            end,
            SaveLayouts = function()
            end,
        }
    end,
}

Enum = { EditModeLayoutType = { Preset = 0 } }

C_EditMode = {
    GetLayouts = function()
        return {
            layouts = {
                [1] = { layoutName = "Hunter-BM", layoutType = 2 },
                [2] = { layoutName = "Hunter-SV", layoutType = 2 },
            },
            activeLayout = activeEditLayout,
        }
    end,
    SetActiveLayout = function(layoutIndex)
        editApplied = layoutIndex
        activeEditLayout = layoutIndex
    end,
}

EditModeManagerFrame = {
    layoutInfo = {},
    UpdateLayoutInfo = function()
        layoutInfoUpdates = layoutInfoUpdates + 1
    end,
    GetLayouts = function()
        return {
            [1] = { layoutName = "Classic", layoutIndex = 1, layoutType = 0 },
            [2] = { layoutName = "Hunter-BM", layoutIndex = 2, layoutType = 2 },
            [3] = { layoutName = "Hunter-SV", layoutIndex = 3, layoutType = 2 },
        }
    end,
    layouts = nil,
}

Settings = {
    RegisterCanvasLayoutCategory = function() return {} end,
    RegisterAddOnCategory = function() end,
}

StaticPopupDialogs = {}
StaticPopup_Show = function() return nil end
ReloadUI = function() return nil end

MenuUtil = nil

CooldownManagerLayout_GetID = function(layoutInfo) return layoutInfo and layoutInfo.id end
CooldownManagerLayout_GetName = function(layoutInfo) return layoutInfo and layoutInfo.name end

assert(loadfile("SpecLayout.lua") or loadfile("e:\\Program Files\\World of Warcraft\\_forever_\\Interface\\AddOns\\SpecLayout\\SpecLayout.lua"))()

saveDropdownSelection({ specGroup = 1, field = "cdm" }, { value = 101, text = "BM-CDM" })
saveDropdownSelection({ specGroup = 1, field = "edit" }, { value = 2, text = "Hunter-BM" })
saveDropdownSelection({ specGroup = 2, field = "cdm" }, { value = 202, text = "SV-CDM" })
saveDropdownSelection({ specGroup = 2, field = "edit" }, { value = 3, text = "Hunter-SV" })

-- Simula /reload mantendo o SavedVariable na memoria.
assert(loadfile("SpecLayout.lua") or loadfile("e:\\Program Files\\World of Warcraft\\_forever_\\Interface\\AddOns\\SpecLayout\\SpecLayout.lua"))()
assertEqual(_G.SpecLayoutDB.specGroups[1].cdm, 101, "CDM primaria deve permanecer apos reload")
assertEqual(_G.SpecLayoutDB.specGroups[1].editName, "Hunter-BM", "Edit primaria deve permanecer apos reload")
assertEqual(_G.SpecLayoutDB.specGroups[2].cdm, 202, "CDM secundaria deve permanecer apos reload")
assertEqual(_G.SpecLayoutDB.specGroups[2].editName, "Hunter-SV", "Edit secundaria deve permanecer apos reload")

local editLayouts = getEditModeLayouts()
assertEqual(resolveSavedEditSelection(_G.SpecLayoutDB.specGroups[1], editLayouts), 2, "Edit primaria deve restaurar Hunter-BM pelo nome")
assertEqual(resolveSavedEditSelection(_G.SpecLayoutDB.specGroups[2], editLayouts), 3, "Edit secundaria deve restaurar Hunter-SV pelo nome")
local bmIndex, svIndex
for _, layout in ipairs(editLayouts) do
    if layout.text == "Hunter-BM" then bmIndex = layout.value end
    if layout.text == "Hunter-SV" then svIndex = layout.value end
end
assertEqual(bmIndex, 2, "Hunter-BM deve aparecer com índice 2")
assertEqual(svIndex, 3, "Hunter-SV deve aparecer com índice 3")

activeGroup = 1
cdmActive = 101
eventFrame.eventCallback(eventFrame, "ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
runTimers()
assertEqual(cdmApplied, 202, "CDM ao trocar para secundária")
assertEqual(editApplied, 3, "Edit Mode ao trocar para secundária")


activeGroup = 2
cdmActive = 202
eventFrame.eventCallback(eventFrame, "ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
runTimers()
assertEqual(cdmApplied, 101, "CDM ao trocar para primária")
assertEqual(editApplied, 2, "Edit Mode ao trocar para primária")


if failures == 0 then
    print("PASS: 6 verificações de lista e troca passaram")
else
    error(failures .. " teste(s) falharam")
end
