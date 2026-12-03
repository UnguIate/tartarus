local _, T = ...

function T.AddSnapChoices(add)
    local account, character = GetNumMacros()
    local function macro(index)
        local name = GetMacroInfo(index)
        if name then add("MACRO " .. name, name, "Saved macro") end
    end
    for i = 1, account do macro(i) end
    for i = 1, character do macro(Constants.MacroConsts.MAX_ACCOUNT_MACROS + i) end

    local bank = Enum.SpellBookSpellBank.Player
    for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
        if line and not line.shouldHide then
            for offset = 1, line.numSpellBookItems do
                local item = C_SpellBook.GetSpellBookItemInfo(line.itemIndexOffset + offset, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and item.name and not item.isPassive and not item.isOffSpec then
                    add("SPELL " .. item.name, item.name, "Spell")
                end
            end
        end
    end
end

local function line(panel, font, x, y, width)
    local text = T.Text(panel, font, "", x, y)
    text:SetWidth(width)
    text:SetJustifyV("TOP")
    return text
end

function T.MakeSnapEditor(parent, modal, makePicker)
    local overlay, panel = modal(parent, 540, 394)
    local title = T.Text(panel, "GameFontNormalLarge", "", 16, 15)
    local guide = line(panel, "GameFontHighlightSmall", 18, 46, 504)
    guide:SetText("In Synapse, set a press key and a different shortcut for release.\nHere, record or pick that shortcut once and choose what it does in WoW.")
    T.Text(panel, "GameFontNormalSmall", "On press", 18, 90)
    T.Text(panel, "GameFontNormalSmall", "Release shortcut", 18, 127)
    T.Text(panel, "GameFontNormalSmall", "Release action", 18, 167)
    T.Text(panel, "GameFontNormalSmall", "Panel icon", 18, 226)
    local press = line(panel, "GameFontHighlight", 136, 88, 386)
    local output = line(panel, "GameFontHighlight", 136, 125, 191)
    local action = line(panel, "GameFontHighlight", 136, 165, 279)
    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(44, 44)
    icon:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -245)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    local iconName = line(panel, "GameFontHighlightSmall", 75, 276, 447)
    local note = line(panel, "GameFontNormalSmall", 18, 307, 504)
    local capture, capturePanel = modal(overlay, 440, 151)
    T.Text(capturePanel, "GameFontNormalLarge", "Record release shortcut", 16, 14)
    local prompt = line(capturePanel, "GameFontHighlight", 16, 45, 408)
    local status = line(capturePanel, "GameFontNormalSmall", 16, 107, 310)
    local picker = makePicker(overlay)
    local id, key, layer, draft, pressCommand, pressInput, pressChord
    local save, remove, showRelease, showPress, chooseIcon, followBinding

    local function redraw()
        local release = draft.output and T.SnapRelease(draft) or draft.command
        local face = draft.display or release
        if face == "press" then face = pressCommand end
        local shortcut = draft.output and T.MouseKeyName(draft.output)
        output:SetText(shortcut or "Not set")
        if draft.command then action:SetText(T.CommandName(draft.command))
        elseif shortcut then action:SetText("WoW · " .. T.CommandName(release))
        else action:SetText("Choose a spell, macro or binding") end
        icon:SetTexture((T.FaceInfo(face)) or 134400)
        iconName:SetText(T.CommandName(face))
        T.Mark(followBinding, shortcut and not draft.command, shortcut ~= nil)
        T.Mark(showRelease, not draft.display)
        T.Mark(showPress, draft.display == "press")
        T.Mark(chooseIcon, draft.display ~= nil and draft.display ~= "press")
        T.Mark(save, true, draft.output ~= nil)
        if not shortcut then
            note:SetText("Choose an unused shortcut to keep your usual keys free. A spell or saved macro needs no action-bar slot.")
        elseif draft.command then
            local name = draft.command:match("^SPELL (.+)$") or draft.command:match("^MACRO (.+)$") or T.CommandName(draft.command)
            local message = "Pressing " .. shortcut .. " directly also uses " .. name .. " while this profile is active."
            local saved = GetBindingAction(draft.output, false)
            if saved and saved ~= "" and saved ~= "NONE" and saved ~= draft.command then
                message = message .. "\nSaved WoW binding · " .. T.CommandName(saved)
            end
            note:SetText(message)
        elseif not release or release == "" or release == "NONE" then
            note:SetText(shortcut .. " has no saved WoW binding. Choose a release action or bind the shortcut in WoW.")
        else
            note:SetText("Releasing the keypad key and pressing " .. shortcut .. " directly both use its saved WoW binding.")
        end
    end

    local function setOutput(chord)
        -- Only offer the first shortcut's existing macro as a starting point.
        -- Changing the shortcut keeps the user's chosen action or follow-binding mode.
        if not draft.output and not draft.command then draft.command = T.MacroOnBinding(chord) end
        draft.output = chord
        redraw()
    end

    local function record(raw)
        if raw == "ESCAPE" or InCombatLockdown() then capture:Hide(); return end
        local input = GetConvertedKeyOrButton(raw)
        if not input or IsKeyPressIgnoredForBinding(input) then return end
        local chord = CreateKeyChordStringUsingMetaKeyState(input)
        if chord == pressInput or chord == pressChord then
            status:SetText("Press received. Release the keypad key now.")
            return
        end
        setOutput(chord)
        capture:Hide()
    end
    capture:EnableKeyboard(true)
    capture:SetPropagateKeyboardInput(false)
    capture:SetScript("OnKeyDown", function(_, raw) record(raw) end)
    capture:SetScript("OnGamePadButtonDown", function(_, raw) record(raw) end)
    capture:EnableMouseWheel(true)
    capture:SetScript("OnMouseWheel", function(_, delta) record(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
    capture:SetScript("OnMouseDown", function(_, raw)
        if raw ~= "LeftButton" and raw ~= "RightButton" then record(raw) end
    end)
    T.Control(capturePanel, "Cancel", 343, 105, 80, 27, function() capture:Hide() end)
    T.Control(panel, "Record…", 430, 117, 92, 27, function()
        prompt:SetText("Press and release " .. T.KeyName(key) .. " (" .. T.MouseKeyName(pressChord) ..
            ") on your Tartarus.\nOr press its release shortcut with any modifiers.")
        status:SetText("Waiting for the release shortcut…")
        capture:Show()
    end)
    T.Control(panel, "Pick key…", 333, 117, 89, 27, function(button)
        T.ContextMenu(button, function(_, menu)
            menu:CreateTitle("Release shortcut · current WoW action")
            local function add(chord)
                if chord == pressInput or chord == pressChord then return end
                local current = GetBindingAction(chord, true)
                local label = T.MouseKeyName(chord) .. " · " .. T.CommandName(current)
                menu:CreateRadio(label, function(value) return value == draft.output end, setOutput, chord)
            end
            for i = 1, 12 do add("F" .. i) end
            menu:CreateDivider()
            add("NUMLOCK")
            add("SCROLLLOCK")
        end)
    end)
    T.Control(panel, "Choose…", 430, 157, 92, 27, function()
        picker:Choose("Choose release action", false, function(command) draft.command = command; redraw() end)
    end)
    followBinding = T.Control(panel, "Use current WoW binding", 136, 187, 172, 23, function() draft.command = nil; redraw() end)
    showRelease = T.Control(panel, "Release action", 75, 242, 137, 26, function() draft.display = nil; redraw() end)
    showPress = T.Control(panel, "Press action", 220, 242, 137, 26, function() draft.display = "press"; redraw() end)
    chooseIcon = T.Control(panel, "Choose icon…", 365, 242, 157, 26, function()
        picker:Choose("Choose icon · spell, macro or texture ID", true, function(command) draft.display = command; redraw() end)
    end)
    remove = T.Control(panel, "Remove Snap Flex", 16, 352, 135, 28, function()
        local ok, err = T.SaveSnap(id, key, layer, nil)
        if ok then overlay:Hide() else note:SetText(err) end
    end)
    T.Control(panel, "Cancel", 325, 352, 89, 28, function() overlay:Hide() end)
    save = T.Control(panel, "Save", 426, 352, 96, 28, function()
        local ok, err = T.SaveSnap(id, key, layer, draft)
        if ok then overlay:Hide() else note:SetText(err) end
    end)
    overlay:SetScript("OnHide", function() capture:Hide(); picker:Hide() end)
    function overlay:Start(profileID, p, position, bank)
        id, key, layer = profileID, position, bank
        local saved = T.SnapFor(id, key, layer)
        draft = saved and {output=saved.output, command=saved.command, display=saved.display} or {}
        pressInput, pressCommand = T.Input(id, p, key), T.Effective(id, p, key, layer)
        title:SetText("Snap Flex · " .. T.KeyName(key) .. " / " .. T.layerNames[layer])
        pressChord = T.Chord(layer, pressInput)
        press:SetText(T.MouseKeyName(pressChord) .. "   ·   " .. T.CommandName(pressCommand))
        remove:SetShown(saved ~= nil)
        redraw()
        self:Show()
    end
    return overlay
end
