local _, T = ...
local button, picker, status, syncLabel
local profileLabels = {}

function T.UpdateProfileIndicator()
    if not button then return end
    for id, label in pairs(profileLabels) do
        label:SetText((id == T.char.active and "|cff65dfae●|r  " or "    ") .. T.profileLabels[id])
    end
    syncLabel:SetText("Synapse sync · " .. (T.db.followSynapse ~= false and "On" or "Off"))
    if T.pending then
        status:SetText("Click keypad for " .. T.profileLabels[T.pending])
    elseif T.char.bars and T.combatLayoutProfile and T.combatLayoutProfile ~= T.char.active then
        status:SetText("Bindings · " .. T.profileLabels[T.char.active] .. "\nPanels update after combat")
    else
        status:SetText("")
    end
end

local function makePicker()
    picker = CreateFrame("Frame", "TartarusDeckProfilePicker", UIParent, "SecureHandlerBaseTemplate")
    picker:SetSize(160, 132)
    picker:SetPoint("TOPRIGHT", button, "BOTTOMLEFT")
    picker:SetClampedToScreen(true)
    picker:SetFrameStrata("DIALOG")
    picker:EnableMouse(true)
    T.Fill(picker, "BACKGROUND", 0.045, 0.07, 0.085, 0.98)
    T.Text(picker, "GameFontNormal", "Switch profile", 10, 7)
    for i, id in ipairs({"wow", "sweetie", "dpad", "off"}) do
        local row = T.NewProfileSwitch(picker, nil, id, true)
        row:SetPoint("TOPLEFT", 4, -24 - (i - 1) * 26)
        row:SetSize(152, 25)
        T.Fill(row, "HIGHLIGHT", 0.32, 0.61, 0.52, 0.45)
        profileLabels[id] = T.Text(row, "GameFontHighlight", "", 5, 5)
    end
    local footer = CreateFrame("Frame", nil, picker, "SecureHandlerStateTemplate")
    footer:SetSize(160, 58)
    footer:SetPoint("TOP", picker, "BOTTOM")
    T.Fill(footer, "BACKGROUND", 0.045, 0.07, 0.085, 0.98)
    T.Control(footer, "Edit panels", 4, 2, 152, 25, function()
        if not InCombatLockdown() then picker:Hide(); T.OpenPanels() end
    end)
    local sync = T.Control(footer, "", 4, 29, 152, 25, function()
        if not InCombatLockdown() then
            T.StickAngle.Follow(T.db.followSynapse == false)
            T.UpdateProfileIndicator()
        end
    end)
    syncLabel = sync.label
    RegisterStateDriver(footer, "visibility", "[combat] hide; show")
    picker:Hide()
    button:SetFrameRef("picker", picker)
    button:SetAttribute("_onclick", [[
        if down then return end
        local picker = self:GetFrameRef("picker")
        if button == "RightButton" or SecureCmdOptionParse("[combat] yes; no") == "yes" then
            if picker:IsShown() then picker:Hide() else picker:Show() end
        else
            picker:Hide()
        end
    ]])
end

function T.InitMinimap()
    if button or not Minimap then return end
    button = CreateFrame("Button", "TartarusDeckMinimapButton", Minimap, "SecureHandlerClickTemplate")
    button:SetSize(30, 30)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel()+10)
    button:SetNormalTexture("Interface\\AddOns\\TartarusDeck\\MinimapIcon")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local function position()
        if InCombatLockdown() then return end
        local angle = T.char.minimapAngle or math.rad(220)
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle)*Minimap:GetWidth()/2, math.sin(angle)*Minimap:GetHeight()/2)
    end
    position()
    status = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetPoint("TOPRIGHT", button, "BOTTOM", 0, -3)
    makePicker()
    T.UpdateProfileIndicator()
    function T.CloseCombatPicker()
        picker:Hide()
        position()
        T.UpdateProfileIndicator()
    end
    Minimap:HookScript("OnSizeChanged", position)
    button:SetScript("OnMouseDown", function(self) self.dragged = false end)
    button:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        self.dragged = true
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            if InCombatLockdown() then return end
            local x,y = GetCursorPosition()
            local cx,cy = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            T.char.minimapAngle = math.atan2(y/scale-cy, x/scale-cx)
            position()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Tartarus Deck", 1, 0.84, 0.52)
        GameTooltip:AddLine("Active profile · " .. T.profileLabels[T.char.active], 1, 1, 1)
        if T.pending then GameTooltip:AddLine("Requested · " .. T.profileLabels[T.pending]) end
        GameTooltip:AddLine(InCombatLockdown() and "Click to switch bindings now."
            or "Click to open the editor. Right-click for profiles. Drag to move.", 0.76, 0.8, 0.84)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:HookScript("OnClick", function(self, mouseButton)
        GameTooltip:Hide()
        if not self.dragged and not InCombatLockdown() and mouseButton == "LeftButton" then T.OpenEditor() end
    end)
end
