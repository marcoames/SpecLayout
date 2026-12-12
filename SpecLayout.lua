local SpecLayoutDB

local function ensureSavedVariables()
    _G.SpecLayoutDB = _G.SpecLayoutDB or {}
    _G.SpecLayoutDB.specGroups = _G.SpecLayoutDB.specGroups or {}
    _G.SpecLayoutDB.specGroups[1] = _G.SpecLayoutDB.specGroups[1] or {}
    _G.SpecLayoutDB.specGroups[2] = _G.SpecLayoutDB.specGroups[2] or {}
    SpecLayoutDB = _G.SpecLayoutDB
    return SpecLayoutDB
end

ensureSavedVariables()

local NO_LAYOUT = "__none"
local refreshPanel
local addonLoaded = false

local function getActiveSpecGroup()
    if C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup then
        local ok, group = pcall(C_SpecializationInfo.GetActiveSpecGroup)
        if ok and (group == 1 or group == 2) then return group end
    end
    if GetActiveSpecGroup then
        local ok, group = pcall(GetActiveSpecGroup)
        if ok and (group == 1 or group == 2) then return group end
    end
    if GetActiveTalentGroup then
        local ok, group = pcall(GetActiveTalentGroup)
        if ok and (group == 1 or group == 2) then return group end
    end
    return 1
end

local function getGroupConfig(groupIndex)
    ensureSavedVariables()
    return SpecLayoutDB.specGroups[groupIndex]
end

local function getCDMManager()
    if not (CooldownViewerSettings and CooldownViewerSettings.GetLayoutManager) then return nil end
    local ok, manager = pcall(CooldownViewerSettings.GetLayoutManager, CooldownViewerSettings)
    if ok and type(manager) == "table" then
        if manager.IsLoaded then
            local loadedOk, loaded = pcall(manager.IsLoaded, manager)
            if loadedOk and not loaded then return nil end
        end
        return manager
    end
end

local function getCDMLayoutByName(manager, layoutName)
    if not layoutName then return nil end

    if manager.GetLayoutByName then
        local ok, layout = pcall(manager.GetLayoutByName, manager, layoutName)
        if ok then
            if type(layout) == "table" then return layout end
            if type(layout) == "number" then
                if manager.GetLayout then
                    local gotOk, result = pcall(manager.GetLayout, manager, layout)
                    if gotOk and type(result) == "table" then return result end
                end
            end
        end
    end

    if type(manager.layouts) == "table" then
        for _, layout in pairs(manager.layouts) do
            if type(layout) == "table" and layout.layoutName == layoutName then
                return layout
            end
        end
    end
end

local pendingCDMLayout

StaticPopupDialogs["SPECLAYOUT_CDM_RELOAD"] = {
    text = "O perfil do Cooldown Manager foi trocado. Recarregar a interface para atualizar os buffs?",
    button1 = "Recarregar",
    button2 = "Agora nao",
    OnAccept = function()
        local manager = getCDMManager()
        if manager and manager.SaveLayouts then
            pcall(manager.SaveLayouts, manager)
        end
        if ReloadUI then ReloadUI() end
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
}

local function armCDMReload(layoutID)
    pendingCDMLayout = layoutID
    if StaticPopup_Show then
        StaticPopup_Show("SPECLAYOUT_CDM_RELOAD", tostring(layoutID))
    end
end

local function switchCDM(layoutID)
    if layoutID == nil then return end
    if InCombatLockdown and InCombatLockdown() then
        pendingCDMLayout = layoutID
        return
    end

    local manager = getCDMManager()
    if not manager then
        print("|cffff5555[SpecLayout]|r CDM: layout manager nao disponivel")
        return
    end

    local activeLayoutID
    if manager.GetActiveLayoutID then
        local ok, id = pcall(manager.GetActiveLayoutID, manager)
        if ok then activeLayoutID = id end
    end

    if activeLayoutID == layoutID then return end

    local ok = false
    if CooldownViewerSettings.SetActiveLayoutByID then
        ok = pcall(CooldownViewerSettings.SetActiveLayoutByID, CooldownViewerSettings, layoutID)
    end
    if not ok then
        ok = pcall(manager.SetActiveLayoutByID, manager, layoutID)
    end
    if not ok then
        print("|cffff5555[SpecLayout]|r CDM: nao foi possivel ativar o perfil")
        return
    end

    if manager.SaveLayouts then
        pcall(manager.SaveLayouts, manager)
    end

    armCDMReload(layoutID)
end

local function getEditModeLayoutObjects()
    if EditModeManagerFrame and EditModeManagerFrame.layoutInfo
        and EditModeManagerFrame.GetLayouts then
        local ok, layouts = pcall(EditModeManagerFrame.GetLayouts, EditModeManagerFrame)
        if ok and type(layouts) == "table" then
            return layouts
        end
    end

    if C_EditMode and C_EditMode.GetLayouts then
        local ok, result = pcall(C_EditMode.GetLayouts)
        if ok and type(result) == "table" then
            local layouts = result.layouts
            if type(layouts) == "table" then return layouts end
        end
    end

    return nil
end

local function switchEdit(layoutName)
    if not layoutName then return end
    local layouts = getEditModeLayoutObjects()
    if not layouts then return end

    if EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive then
        local ok, active = pcall(EditModeManagerFrame.IsEditModeActive, EditModeManagerFrame)
        if ok and active then
            C_Timer.After(0.5, function() switchEdit(layoutName) end)
            return
        end
    end

    for index, layout in ipairs(layouts) do
        if type(layout) == "table" and layout.layoutName == layoutName then
            local activeLayout
            if C_EditMode and C_EditMode.GetLayouts then
                local ok, editLayouts = pcall(C_EditMode.GetLayouts)
                if ok and type(editLayouts) == "table" then
                    activeLayout = editLayouts.activeLayout
                end
            end

            if index ~= activeLayout and C_EditMode and C_EditMode.SetActiveLayout then
                C_EditMode.SetActiveLayout(index)
            end
            return
        end
    end
end

local function applyForGroup(groupIndex)
    if groupIndex ~= 1 and groupIndex ~= 2 then
        groupIndex = getActiveSpecGroup()
    end

    local config = getGroupConfig(groupIndex)
    if not config then return end

    if config.cdm ~= nil then switchCDM(config.cdm) end
    if config.editName then switchEdit(config.editName) end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == "SpecLayout" then
            addonLoaded = true
            C_Timer.After(0.5, function()
                if refreshPanel then refreshPanel() end
            end)
        end
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
        local curr = ...
        local group = curr
        if type(group) == "string" then group = tonumber(group) end
        if group ~= 1 and group ~= 2 then
            group = getActiveSpecGroup()
        end

        C_Timer.After(0.3, function() applyForGroup(group) end)
    elseif event == "PLAYER_LOGIN" then
        C_Timer.After(1, function()
            local refresh = refreshPanel
            if refresh then refresh() end
        end)
    elseif event == "EDIT_MODE_LAYOUTS_UPDATED" then
        C_Timer.After(0.2, function()
            if refreshPanel then refreshPanel() end
            applyForGroup(getActiveSpecGroup())
        end)
    elseif event == "PLAYER_REGEN_ENABLED" and pendingCDMLayout then
        local layoutID = pendingCDMLayout
        pendingCDMLayout = nil
        C_Timer.After(0.2, function() switchCDM(layoutID) end)
    end
end)


local function getCDMLayouts()
    local layouts = {
        { value = NO_LAYOUT, text = "Sem perfil" },
        { value = 0, text = "Perfil inicial" },
    }
    local ok, manager = pcall(function()
        return CooldownViewerSettings:GetLayoutManager()
    end)
    if not ok or not manager then return layouts end

    pcall(function()
        if manager.EnumerateLayouts then
            for _, layoutInfo in manager:EnumerateLayouts() do
                local layoutID = CooldownManagerLayout_GetID and CooldownManagerLayout_GetID(layoutInfo)
                local layoutName = CooldownManagerLayout_GetName and CooldownManagerLayout_GetName(layoutInfo)
                if layoutID == nil then
                    layoutID = layoutInfo.layoutID or layoutInfo.id or layoutInfo.index
                end
                if not layoutName then
                    layoutName = layoutInfo.layoutName or layoutInfo.name
                end
                if layoutID ~= nil and layoutName then
                    table.insert(layouts, { value = layoutID, text = layoutName })
                end
            end
        end
    end)

    if #layouts == 2 and manager.GetLayouts then
        pcall(function()
            local availableLayouts = manager:GetLayouts()
            for index, layoutInfo in ipairs(availableLayouts or {}) do
                local layoutID = layoutInfo.layoutID or layoutInfo.id or index
                local layoutName = layoutInfo.layoutName or layoutInfo.name or ("Layout " .. tostring(layoutID))
                table.insert(layouts, { value = layoutID, text = layoutName })
            end
        end)
    end
    return layouts
end

getEditModeLayouts = function()
    local layouts = { { value = NO_LAYOUT, text = "Sem perfil" } }

    if EditModeManagerFrame and EditModeManagerFrame.GetLayouts then
        local ok, objects = pcall(EditModeManagerFrame.GetLayouts, EditModeManagerFrame)
        if ok and type(objects) == "table" then
            if type(objects.layouts) == "table" then objects = objects.layouts end
            for index, layoutInfo in ipairs(objects) do
                if type(layoutInfo) == "table" and layoutInfo.layoutName then
                    table.insert(layouts, { value = index, text = layoutInfo.layoutName })
                end
            end
            if #layouts > 1 then return layouts end
        end
    end

    if C_EditMode and C_EditMode.GetLayouts then
        local ok, result = pcall(C_EditMode.GetLayouts)
        if ok and type(result) == "table" then
            local objects = result.layouts or result
            if type(objects) == "table" then
                for index, layoutInfo in ipairs(objects) do
                    if type(layoutInfo) == "table" then
                        local name = layoutInfo.layoutName or layoutInfo.name
                        if name then table.insert(layouts, { value = index + 2, text = name }) end
                    end
                end
            end
        end
    end

    return layouts
end

local settingsPanel

settingsPanel = CreateFrame("Frame")
settingsPanel.name = "SpecLayout"

local title = settingsPanel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("SpecLayout")

local cdmHeader = settingsPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
cdmHeader:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 195, -36)
cdmHeader:SetText("Cooldown Manager")

local editHeader = settingsPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
editHeader:SetPoint("TOPLEFT", cdmHeader, "TOPLEFT", 225, 0)
editHeader:SetText("Edit Mode")

local statusLabel = settingsPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
statusLabel:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)

local specializationRows = {}
local dropdownCounter = 0
local function getSpecializations()
    local specializations = {}
    for groupIndex = 1, 2 do
        local specializationIndex
        if C_SpecializationInfo and C_SpecializationInfo.GetSpecialization then
            local ok, result = pcall(C_SpecializationInfo.GetSpecialization, false, false, groupIndex)
            if ok then specializationIndex = result end
        elseif GetSpecialization then
            local ok, result = pcall(GetSpecialization, false, false, groupIndex)
            if ok then specializationIndex = result end
        end

        local specID, name
        if specializationIndex and C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo then
            local ok, resultID, resultName = pcall(C_SpecializationInfo.GetSpecializationInfo,
                specializationIndex, false, false, nil, nil, groupIndex)
            if ok then
                specID, name = resultID, resultName
            end
        elseif specializationIndex and GetSpecializationInfo then
            local ok, resultID, resultName = pcall(GetSpecializationInfo, specializationIndex, false, false)
            if ok then
                specID, name = resultID, resultName
            end
        end

        if specID and specID ~= 0 then
            table.insert(specializations, {
                id = specID,
                name = name or ("Spec " .. groupIndex),
                index = groupIndex,
            })
        end
    end
    return specializations
end

saveDropdownSelection = function(dropdown, option)
    ensureSavedVariables()
    local groupIndex = tonumber(dropdown.specGroup)
    if groupIndex ~= 1 and groupIndex ~= 2 then return end

    local config = SpecLayoutDB.specGroups[groupIndex]
    if type(config) ~= "table" then
        config = {}
        SpecLayoutDB.specGroups[groupIndex] = config
    end

    if option.value == NO_LAYOUT then
        if dropdown.field == "cdm" then
            config.cdm = nil
        elseif dropdown.field == "edit" then
            config.edit = nil
            config.editName = nil
            config.editIndex = nil
        end
    elseif dropdown.field == "cdm" then
        config.cdm = tonumber(option.value) or option.value
    elseif dropdown.field == "edit" then
        config.edit = tonumber(option.value) or option.value
        config.editName = option.text
        config.editIndex = tonumber(option.value) or nil
    end

    refreshPanel()
end

local function createProfileDropdown(row, xOffset, specID, field)
    dropdownCounter = dropdownCounter + 1
    local dropdownName = "SpecLayoutProfileDropdown" .. dropdownCounter
    local dropdown = CreateFrame("Button", dropdownName, row, "UIPanelButtonTemplate")
    dropdown:SetPoint("TOPLEFT", row, "TOPLEFT", xOffset, 5)
    dropdown:SetSize(185, 26)
    dropdown.specID = specID
    dropdown.field = field
    dropdown:SetScript("OnClick", function(self, button)
        if (not MenuUtil or not MenuUtil.CreateContextMenu) or button == "RightButton" then
            local options = self.options or {}
            if #options == 0 then return end
            local currentIndex
            for index, option in ipairs(options) do
                if option.value == self.selectedValue then
                    currentIndex = index
                    break
                end
            end
            local nextIndex = (currentIndex or 1) % #options + 1
            if button == "RightButton" then
                nextIndex = (currentIndex or 2) - 1
                if nextIndex < 1 then nextIndex = #options end
            end
            saveDropdownSelection(self, options[nextIndex])
            return
        end

        MenuUtil.CreateContextMenu(self, function(owner, rootDescription)
            for _, option in ipairs(owner.options or {}) do
                local selectedOption = option
                rootDescription:CreateRadio(selectedOption.text,
                    function() return owner.selectedValue == selectedOption.value end,
                    function() saveDropdownSelection(owner, selectedOption) end,
                    selectedOption.value)
            end
        end)
    end)
    return dropdown
end

local function ensureSpecializationRows(specializations)
    local rowsMatch = #specializationRows == #specializations
    if rowsMatch then
        for index, specialization in ipairs(specializations) do
                if specializationRows[index].specID ~= specialization.id or specializationRows[index].groupIndex ~= specialization.index then
                rowsMatch = false
                break
            end
        end
    end
    if rowsMatch then return end

    for _, row in ipairs(specializationRows) do
        row.frame:Hide()
    end
    specializationRows = {}

    for index, specialization in ipairs(specializations) do
        local row = { specID = specialization.id, groupIndex = specialization.index }
        row.frame = CreateFrame("Frame", nil, settingsPanel)
        row.frame:SetHeight(42)
        row.frame:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 12, -105 - ((index - 1) * 58))
        row.frame:SetPoint("TOPRIGHT", settingsPanel, "TOPRIGHT", -12, -105 - ((index - 1) * 58))

        row.label = row.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.label:SetPoint("LEFT", row.frame, "LEFT", 4, 0)
        row.label:SetWidth(175)
        row.label:SetJustifyH("LEFT")

        row.cdm = createProfileDropdown(row.frame, 180, specialization.id, "cdm")
        row.edit = createProfileDropdown(row.frame, 405, specialization.id, "edit")
        row.cdm.specGroup = specialization.index
        row.edit.specGroup = specialization.index
        table.insert(specializationRows, row)
    end
end

resolveSavedEditSelection = function(config, editLayouts)
    if config.editName then
        for _, option in ipairs(editLayouts) do
            if option.text == config.editName then
                return option.value
            end
        end
    end
    return config.edit
end

local function updateProfileDropdown(dropdown, options, selectedValue)
    dropdown.options = options
    dropdown.selectedValue = selectedValue == nil and NO_LAYOUT or selectedValue

    local selectedText
    for _, option in ipairs(options) do
        if option.value == selectedValue then
            selectedText = option.text
            break
        end
    end
    if not selectedText and selectedValue ~= nil then
        selectedText = "Indisponível (" .. tostring(selectedValue) .. ")"
    end
    dropdown:SetText(selectedText or "Sem perfil")
end

refreshPanel = function()
    ensureSavedVariables()
    local ok, err = pcall(function()
        local specializations = getSpecializations()
        ensureSpecializationRows(specializations)
        if #specializations == 0 then
            statusLabel:SetText("Nenhuma especialização disponível para esta classe.")
            return
        end

        statusLabel:SetText("Clique para mudar; clique direito volta; a escolha é salva automaticamente.")
        local cdmLayouts = getCDMLayouts()
        local editLayouts = getEditModeLayouts()
        local currentSpecGroup = getActiveSpecGroup()

        for index, specialization in ipairs(specializations) do
            local row = specializationRows[index]
            local groupName = specialization.index == 1 and "Primária" or "Secundária"
            row.label:SetText("Spec " .. specialization.index .. " - " .. groupName .. " - " .. specialization.name .. (specialization.index == currentSpecGroup and "  (ativa)" or ""))
            local config = getGroupConfig(specialization.index) or {}
            updateProfileDropdown(row.cdm, cdmLayouts, config.cdm)

            local editSelectedValue = resolveSavedEditSelection(config, editLayouts)
            updateProfileDropdown(row.edit, editLayouts, editSelectedValue)
        end
    end)
    if not ok then
        statusLabel:SetText("Erro ao carregar perfis: " .. tostring(err))
        print("|cffff5555[SpecLayout]|r " .. tostring(err))
    end
end

settingsPanel:HookScript("OnShow", refreshPanel)

if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local category = Settings.RegisterCanvasLayoutCategory(settingsPanel, settingsPanel.name)
    Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(settingsPanel)
end

refreshPanel()