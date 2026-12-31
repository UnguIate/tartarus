local _, T = ...

local function paragraph(frame, text, x, y, width)
    local label = T.Text(frame,"GameFontHighlight",text,x,y)
    label:SetWidth(width)
    label:SetWordWrap(true)
    return label
end

local function suggestedCopyName(source)
    local stem = #source <= 48 and source.." copy" or "Layout copy"
    local name, number = stem, 2
    while T.char.savedLayouts and T.char.savedLayouts[name] ~= nil do
        name, number = stem.." "..number, number+1
    end
    return name
end

local function duplicatePrompt(page, lib)
    local dialog = CreateFrame("Frame",nil,page)
    dialog:SetAllPoints(page)
    dialog:SetFrameLevel(page:GetFrameLevel()+30)
    dialog:EnableMouse(true)
    dialog:EnableKeyboard(true)
    dialog:SetPropagateKeyboardInput(false)
    T.Fill(dialog,"BACKGROUND",.02,.035,.05,.92)
    local panel = CreateFrame("Frame",nil,dialog)
    panel:SetSize(500,268); panel:SetPoint("CENTER")
    T.Fill(panel,"BACKGROUND",.095,.14,.17)
    T.Text(panel,"GameFontNormalLarge","Duplicate layout",18,15)
    local sourceLabel = paragraph(panel,"",18,50,464)
    sourceLabel:SetMaxLines(1)
    local hudLabel = paragraph(panel,"",18,76,464)
    T.Text(panel,"GameFontNormalSmall","New layout name",18,127)
    local name = T.StyleUIText(CreateFrame("EditBox",nil,panel,"InputBoxTemplate"))
    name:SetPoint("TOPLEFT",panel,"TOPLEFT",23,-146); name:SetSize(456,29)
    name:SetAutoFocus(false); name:SetMaxLetters(60)
    local issue = paragraph(panel,"",18,186,464)
    issue:SetTextColor(1,.70,.46)
    local source, snapshot

    local function submit()
        if not dialog:IsVisible() or source~=lib.selected or T.GetSavedLayout(source)~=snapshot then return end
        local copy, err = T.DuplicateNamedLayout(source,name:GetText())
        if not copy then
            issue:SetText(err or "The layout could not be duplicated.")
            name:SetFocus()
            return
        end
        dialog:Hide()
        lib.selected, lib.applyHUD, lib.confirm = copy, true, nil
        lib.feedback:SetText("Loaded "..copy.." with its own WoW HUD. After arranging it, choose Update from current setup.")
        lib:Update()
    end
    dialog.accept = T.Control(panel,"Duplicate and load",18,222,222,30,submit)
    dialog.cancel = T.Control(panel,"Cancel",253,222,228,30,function() dialog:Hide() end)
    dialog.name, dialog.help, dialog.issue = name, hudLabel, issue
    name:SetScript("OnTextChanged",function() issue:SetText("") end)
    name:SetScript("OnEnterPressed",submit)
    name:SetScript("OnEscapePressed",function() dialog:Hide() end)
    dialog:SetScript("OnKeyDown",function(self,k) if k=="ESCAPE" then self:Hide() end end)
    dialog:SetScript("OnHide",function()
        name:ClearFocus()
        source, snapshot = nil, nil
    end)
    dialog:Hide()
    function dialog:Start()
        source = lib.selected
        snapshot = T.GetSavedLayout(source)
        if not snapshot then return end
        lib.confirm = nil
        lib.feedback:SetText("")
        sourceLabel:SetText("Copy of "..source)
        if snapshot.hud then
            hudLabel:SetText("The copy opens with a separate WoW Edit Mode layout based on this saved HUD.")
        elseif T.CanSaveHUD() then
            hudLabel:SetText("This layout has no saved HUD. Its copy will use your current WoW HUD in a separate Edit Mode layout.")
        else
            hudLabel:SetText("This layout needs your current WoW HUD to make a copy. Save and close Edit Mode and return to your regular HUD first.")
        end
        name:SetText(suggestedCopyName(source))
        issue:SetText("")
        self:Show(); name:SetFocus()
        if name.HighlightText then name:HighlightText() end
        lib:Update()
    end
    function dialog:CheckSource()
        if self:IsShown() and (source~=lib.selected or snapshot~=T.GetSavedLayout(source)) then self:Hide() end
    end
    return dialog
end

function T.MakeLayoutLibrary(page, card, menuButton)
    local lib = {}
    local create = card(page,20,118,454,380)
    local recall = card(page,486,118,534,380)
    T.Text(create,"GameFontNormalLarge","Save this setup",16,14)
    paragraph(create,"Arrange the keypad and panels, then give this layout a name.",16,48,414)
    T.Text(create,"GameFontNormalSmall","Layout name",16,95)
    lib.name = T.StyleUIText(CreateFrame("EditBox",nil,create,"InputBoxTemplate"))
    lib.name:SetSize(408,29); lib.name:SetPoint("TOPLEFT",create,"TOPLEFT",20,-117)
    lib.name:SetAutoFocus(false); lib.name:SetMaxLetters(60)
    lib.name:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)

    -- Prefer HUD capture when Edit Mode has finished loading.
    lib.hudToggle = T.Control(create,"",16,166,217,28,function()
        lib.hud = not lib.hud
        lib:Update()
    end)
    lib.editHUD = T.Control(create,"Arrange WoW HUD",244,166,190,28,function()
        local m = EditModeManagerFrame
        if InCombatLockdown() or not m or not m:CanEnterEditMode() then return end
        -- Let the player's chat submission enter Edit Mode in Blizzard's own
        -- execution context. Opening the manager here taints unit-frame setup.
        T.CloseEditor()
        if ChatFrameUtil and ChatFrameUtil.OpenChat then
            T.Say("Press Enter to open WoW Edit Mode.")
            ChatFrameUtil.OpenChat(SLASH_EDITMODE1 or "/editmode",DEFAULT_CHAT_FRAME)
        else
            T.Say("Press Esc and choose Edit Mode to arrange your WoW HUD.")
        end
    end)
    paragraph(create,"Include positions saved in WoW Edit Mode, such as chat, unit frames and the menu bar.",16,203,408)
    lib.bindingToggle = T.Control(create,"",16,263,217,28,function()
        lib.bindings = not lib.bindings
        lib:Update()
    end)
    paragraph(create,"Include the selected preset’s Deck key assignments.",16,301,408)

    T.Text(recall,"GameFontNormalLarge","Saved layouts",16,14)
    lib.choose = menuButton(recall,"Choose a layout",16,52,498,function(button)
        T.ContextMenu(button,function(_,root)
            for _, value in ipairs(T.SavedLayoutNames()) do
                local name = value
                root:CreateRadio(name,function() return lib.selected == name end,function()
                    lib.selected, lib.confirm, lib.applyHUD = name, nil, nil
                    lib:Update()
                end)
            end
        end)
    end)
    lib.summary = paragraph(recall,"",16,100,488)
    local function report(ok, err, message)
        lib.feedback:SetText(err or (ok and message) or "")
        lib:Update()
    end
    lib.restore = T.Control(recall,"",16,155,242,28,function()
        lib.applyHUD = lib.applyHUD == false
        lib:Update()
    end)
    lib.default = T.Control(recall,"",16,196,498,28,function()
        report(T.TogglePresetLayout(lib.selected))
    end)

    function lib:Save()
        local name, err = T.SaveNamedLayout(self.name:GetText(),self.hud,self.bindings)
        if name then
            self.selected, self.confirm, self.applyHUD = name, nil, nil
            self.name:SetText(""); self.name:ClearFocus()
        end
        report(name,err,name and ("Saved "..name.."."))
    end
    lib.save = T.Control(create,"Save new layout",16,338,418,29,function() lib:Save() end)
    lib.name:SetScript("OnEnterPressed",function() lib:Save() end)
    lib.load = T.Control(recall,"Load layout",16,245,241,30,function()
        lib.confirm=nil
        local name, err = T.LoadNamedLayout(lib.selected, lib.applyHUD)
        report(name,err,name and ("Loaded "..name.."."))
    end)
    lib.update = T.Control(recall,"Update from current setup",271,245,243,30,function()
        local s = T.GetSavedLayout(lib.selected)
        if not s then return end
        if lib.confirm ~= "update" then lib.confirm="update"; lib:Update(); return end
        local name, err = T.SaveNamedLayout(lib.selected, s.hud ~= nil, s.bindings ~= nil, true)
        lib.confirm=nil
        report(name,err,name and ("Updated "..name.."."))
    end)
    lib.duplicatePrompt = duplicatePrompt(page,lib)
    lib.duplicate = T.Control(recall,"Duplicate…",16,293,241,30,function() lib.duplicatePrompt:Start() end)
    lib.delete = T.Control(recall,"Delete",271,293,113,30,function()
        if lib.confirm ~= "delete" then lib.confirm="delete"; lib:Update(); return end
        local ok, err = T.DeleteNamedLayout(lib.selected)
        if ok then lib.selected, lib.applyHUD = nil, nil end
        lib.confirm=nil
        report(ok,err,"Layout deleted.")
    end)
    lib.cancel = T.Control(recall,"Cancel",394,293,120,30,function() lib.confirm=nil; lib:Update() end)
    -- The active talent group owns this backup independently of the named layout.
    if T.BarGuardStatus and T.BarGuardCommand then
        lib.barGuard = menuButton(recall,"Protect action bars",16,338,498,function(button)
            if InCombatLockdown() then return end
            local status, saved, auto = T.BarGuardStatus()
            local function run(command)
                if InCombatLockdown() or not button:IsVisible() then return end
                lib.confirm=nil
                if T.BarGuardStatus() ~= status then
                    lib.feedback:SetText("Your active spec or backup changed. Open the action bar menu again.")
                else
                    local message = T.BarGuardCommand(command)
                    lib.feedback:SetText(message or "")
                end
                lib:Update()
            end
            T.ContextMenu(button,function(_,root)
                root:CreateTitle(status)
                if saved then
                    root:CreateButton("Check for missing actions",function() run("check") end)
                    root:CreateButton("Restore missing actions",function() run("restore") end)
                    root:CreateButton("Update saved bars"):CreateButton("Replace with current bars",function() run("replace") end)
                else
                    root:CreateButton("Save current bars",function() run("save") end)
                end
                if auto then
                    root:CreateButton("Turn off automatic restore",function() run("off") end)
                elseif saved then
                    root:CreateButton("Turn on automatic restore",function() run("on") end)
                end
            end)
        end)
    end
    lib.feedback = T.Text(page,"GameFontHighlightSmall","",24,509)
    lib.feedback:SetWidth(980)
    page:HookScript("OnHide",function()
        lib.confirm=nil
        lib.duplicatePrompt:Hide()
    end)
    function lib:Update()
        local active = T.char.active
        local available = T.CanSaveHUD()
        if self.hud == nil and available then self.hud=true end
        local s, issue = T.GetSavedLayout(self.selected)
        if not s and not issue then
            self.selected = T.GetSavedLayout(T.char.currentLayout) and T.char.currentLayout or T.SavedLayoutNames()[1]
            self.confirm, self.applyHUD = nil, nil
            s, issue = T.GetSavedLayout(self.selected)
        end
        self.duplicatePrompt:CheckSource()
        self.hudToggle.label:SetText("Include WoW HUD · "..(self.hud and "On" or "Off"))
        self.bindingToggle.label:SetText("Include Deck bindings · "..(self.bindings and "On" or "Off"))
        T.Mark(self.hudToggle,self.hud,available or self.hud == true)
        T.Mark(self.editHUD,false,EditModeManagerFrame and EditModeManagerFrame.CanEnterEditMode and EditModeManagerFrame:CanEnterEditMode() or false)
        T.Mark(self.bindingToggle,self.bindings)
        T.Mark(self.save,false,T.db[active] ~= nil)
        self.choose.label:SetText(self.selected or "No saved layouts")
        T.Mark(self.choose,false,self.selected ~= nil)
        self.summary:SetText(s and (T.profileLabels[s.preset].."  ·  "..(s.panels.layout=="native" and "Native zones" or "Focus")
            ..(s.bindings and "  ·  Includes bindings" or "")..(s.hud and "  ·  Includes WoW HUD" or ""))
            or issue or "Save your first layout on the left. You can keep several layouts for the same preset.")
        local useHUD = s and s.hud and self.applyHUD ~= false
        self.restore.label:SetText("Restore WoW HUD · "..(useHUD and "On" or "Off"))
        T.Mark(self.restore,useHUD,s and s.hud ~= nil or false)
        local linked = s and T.char.presetLayouts and T.char.presetLayouts[s.preset]==self.selected
        self.default.label:SetText(s and ("Load when switching to "..T.profileLabels[s.preset].." · "..(linked and "On" or "Off")) or "Load when switching presets")
        T.Mark(self.default,linked,s ~= nil)
        T.Mark(self.load,s and self.selected == T.char.currentLayout,s ~= nil)
        T.Mark(self.update,false,s ~= nil and active == s.preset)
        T.Mark(self.delete,false,self.selected ~= nil)
        T.Mark(self.duplicate,false,s ~= nil)
        self.delete.label:SetText(self.confirm=="delete" and "Confirm delete" or "Delete")
        self.update.label:SetText(self.confirm=="update" and "Confirm update" or "Update from current setup")
        self.cancel:SetShown(self.confirm ~= nil)
        if self.barGuard then
            local status = T.BarGuardStatus()
            self.barGuard.label:SetText("Protect action bars  ·  "..status)
            T.Mark(self.barGuard,false,not InCombatLockdown())
        end
    end
    return lib
end
