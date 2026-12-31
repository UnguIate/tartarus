local _, T = ...
local SIZE = T.buttonSize
T.accent = { Base = {0.40, 0.89, 0.68}, Shift = {1.00, 0.76, 0.42},
    Ctrl = {0.43, 0.79, 0.99}, Alt = {0.80, 0.68, 0.99} }

function T.Fill(frame, layer, r, g, b, a)
    local tex = frame:CreateTexture(nil, layer)
    tex:SetAllPoints()
    tex:SetColorTexture(r, g, b, a or 1)
    return tex
end

function T.Text(frame, font, str, x, y)
    local fs = T.StyleUIText(frame:CreateFontString(nil, "OVERLAY", font))
    fs:SetPoint("TOPLEFT", frame, "TOPLEFT", x or 0, -(y or 0))
    fs:SetJustifyH("LEFT")
    fs:SetText(str or "")
    return fs
end

function T.ShowKeypadLegend(frame, text, hotkey, hideHotkey)
    local label = frame.tartarusLegend
    if text then
        if not label then
            label = (hotkey and hotkey:GetParent() or frame):CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            label:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
            frame.tartarusLegend = label
        end
        label:SetText(text)
        label:Show()
    elseif label then
        label:Hide()
    end
    if hotkey then
        if text or hideHotkey then
            if frame.tartarusHotkeyAlpha == nil then frame.tartarusHotkeyAlpha = hotkey:GetAlpha() end
            hotkey:SetAlpha(0)
        elseif frame.tartarusHotkeyAlpha ~= nil then
            hotkey:SetAlpha(frame.tartarusHotkeyAlpha)
            frame.tartarusHotkeyAlpha = nil
        end
    end
end

function T.Control(frame, str, x, y, w, h, fn)
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(w, h)
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
    button.fill = T.Fill(button, "BACKGROUND", 0.14, 0.19, 0.23)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    button.hover = hover
    hover:SetColorTexture(0.63, 0.88, 0.84, 0.15)
    local label = T.StyleUIText(button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    label:SetPoint("LEFT",button,"LEFT",3,0)
    label:SetPoint("RIGHT",button,"RIGHT",-3,0)
    label:SetMaxLines(1)
    label:SetWordWrap(false)
    label:SetJustifyH("CENTER")
    label:SetText(str)
    button.label = label
    button:SetScript("OnEnter",function(self)
        if label.IsTruncated and label:IsTruncated() then
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(label:GetText())
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave",function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnClick", fn)
    return button
end

function T.Mark(button, on, enabled)
    if on then button.fill:SetColorTexture(0.15, 0.37, 0.32, 1)
    else button.fill:SetColorTexture(0.14, 0.19, 0.23, 1) end
    button:SetEnabled(enabled ~= false)
    button:SetAlpha(enabled == false and 0.55 or 1)
end

function T.Slot(command)
    local fixed=T.DirectActionSlot and T.DirectActionSlot(command)
    if fixed then return fixed end
    local bar, index = T.BarInfo(command)
    if not bar then return end
    local native = _G[T.barFrames[bar] .. index]
    if native and native.CalculateAction then return native:CalculateAction() end
    local page = T.barPages[bar]
    if bar == 1 then
        page = (MainActionBar and MainActionBar:GetAttribute("actionpage")) or C_ActionBar.GetActionBarPage()
    end
    return (page - 1) * 12 + index
end

local function petFace(slot)
    if not GetPetActionInfo or (PetHasActionBar and not PetHasActionBar()) then return end
    local name,texture,isToken=GetPetActionInfo(slot)
    if not name then return end
    if isToken then texture,name=_G[texture],_G[name] end
    return texture,name
end

local function slotMacroName(slot, id)
    local name = C_ActionBar.GetActionText(slot)
    if name and name ~= "" then return name end
    if id then return (GetMacroInfo(id)) end
end

function T.SlotName(slot)
    if not slot then return end
    local kind, id = GetActionInfo(slot)
    if kind == "spell" and C_Spell then return C_Spell.GetSpellName(id) end
    if kind == "item" and C_Item then return C_Item.GetItemNameByID(id) end
    if kind == "macro" then return slotMacroName(slot, id) end
end

function T.SetDeckIcon(region, texture)
    if T.char and T.char.cleanMode then texture=T.DeckIcon(texture) end
    region:SetTexture(texture)
    if region.deckMenuCoords then
        region:SetTexCoord(unpack(region.deckMenuCoords))
        region.deckMenuCoords=nil
    end
    if T.char and T.char.cleanMode then
        if not region.deckOriginalCrop then region.deckOriginalCrop={region:GetTexCoord()} end
        region:SetTexCoord(.08,.92,.08,.92)
    elseif region.deckOriginalCrop then
        region:SetTexCoord(unpack(region.deckOriginalCrop))
        region.deckOriginalCrop=nil
    end
end

-- Prefer the player's portrait or the menu's own atlas when it exists on this client.
-- Restore the crop when a reusable slot changes back to an ability.
function T.SetFaceTexture(region, texture, command)
    local menu=command and command:match("^MENUICON (.+)$") or command
    local frame=T.MenuFrame and T.MenuFrame(menu)
    local normal=frame and frame.GetNormalTexture and frame:GetNormalTexture()
    local atlas=normal and normal:GetAtlas()
    local portrait=menu=="TOGGLECHARACTER0" and SetPortraitTexture
    if atlas or portrait then
        if not region.deckMenuCoords then region.deckMenuCoords={region:GetTexCoord()} end
        if portrait then SetPortraitTexture(region,"player"); region:SetTexCoord(0,1,0,1)
        else region:SetAtlas(atlas) end
    else
        T.SetDeckIcon(region,texture)
    end
end

-- A named WoW macro or spell can supply a tile without occupying an action slot.
function T.FaceInfo(command, slot, iconAction)
    local pet=T.PetSlot and T.PetSlot(command)
    if pet then
        local texture=petFace(pet)
        return texture,nil,nil,pet
    end
    local kind, name
    if type(command)=="string" then kind,name=command:match("^(%u+) (.+)$") end
    if kind=="MENUICON" then
        local _,actionSlot,spell=T.FaceInfo(iconAction,slot)
        return T.MenuIcon(name,true),actionSlot,spell
    end
    slot = slot or T.Slot(command)
    if slot then return C_ActionBar.GetActionTexture(slot), slot end
    if type(command) ~= "string" then return end
    if T.MenuIcon and (not kind or kind=="CLICK") then return T.MenuIcon(command) end
    if kind == "ICON" then
        -- A texture changes only the art. Its timers still belong to the release action.
        local _, actionSlot, spell = T.FaceInfo(iconAction)
        return tonumber(name), actionSlot, spell
    end
    if kind == "SPELL" then
        local info = C_Spell.GetSpellInfo(name)
        if info then return info.iconID, nil, info.spellID end
    elseif kind == "MACRO" then
        local index = GetMacroIndexByName(name)
        if index and index > 0 then
            local _, icon = GetMacroInfo(index)
            local spell = GetMacroSpell(index)
            if spell and (not icon or icon == 134400) then icon = C_Spell.GetSpellTexture(spell) or icon end
            return icon, nil, spell
        end
    end
end

function T.MacroOnBinding(chord)
    local command = GetBindingAction(chord, false)
    if command and command:match("^MACRO ") then return command end
    local slot = T.Slot(command)
    if slot then
        local kind, index = GetActionInfo(slot)
        if kind == "macro" then
            local name = slotMacroName(slot, index)
            local macroIndex = name and GetMacroIndexByName(name)
            if macroIndex and macroIndex > 0 then return "MACRO " .. name end
        end
    end
end

local function slotOf(button)
    if button.fixedSlot then return button.fixedSlot end
    if button.barNumber then return button:CalculateAction() end
end

local commandMarks = { MOVEFORWARD = "FWD", MOVEBACKWARD = "BACK", STRAFELEFT = "LEFT", STRAFERIGHT = "RIGHT",
    JUMP = "Jump", TARGETNEARESTENEMY = "Tab", TOGGLEGAMEMENU = "Esc", STOPAUTORUN = "Stop\nrun" }
local mirrors = {}
local function setDuration(cooldown, duration)
    if duration then cooldown:SetCooldownFromDurationObject(duration)
    else cooldown:Clear() end
end

function T.SetSlotCooldown(cooldown, slot, ignoreGlobal)
    if C_ActionBar.GetActionCooldownDuration and cooldown.SetCooldownFromDurationObject then
        setDuration(cooldown, C_ActionBar.GetActionCooldownDuration(slot, ignoreGlobal or false))
    else
        local cd = C_ActionBar.GetActionCooldown(slot, ignoreGlobal or false)
        if cd then CooldownFrame_Set(cooldown, cd.startTime, cd.duration, cd.isEnabled, false, cd.modRate)
        else cooldown:Clear() end
    end
end

function T.SetFaceCooldown(cooldown, count, slot, spell, ignoreGlobal, pet)
    if pet and GetPetActionCooldown then
        local start,duration,enabled=GetPetActionCooldown(pet)
        CooldownFrame_Set(cooldown,start,duration,enabled)
        count:SetText("")
        return
    end
    if slot then
        T.SetSlotCooldown(cooldown, slot, ignoreGlobal)
        count:SetText(C_ActionBar.GetActionDisplayCount(slot))
        return
    end
    if spell and C_Spell.GetSpellDisplayCount then
        count:SetText(C_Spell.GetSpellDisplayCount(spell))
    else
        count:SetText("")
    end
    if spell then
        if C_Spell.GetSpellCooldownDuration and cooldown.SetCooldownFromDurationObject then
            setDuration(cooldown, C_Spell.GetSpellCooldownDuration(spell, ignoreGlobal or false))
            return
        elseif C_Spell.GetSpellCooldown then
            local cd = C_Spell.GetSpellCooldown(spell)
            if cd then CooldownFrame_Set(cooldown, cd.startTime, cd.duration, cd.isEnabled, false, cd.modRate); return end
        end
    end
    cooldown:Clear()
end
-- A conditional macro or cast sequence can change its icon or spell on a cast.
-- Keep resolving those during cooldown notifications, including custom release art.
function T.HasMacroFace(command,slot,release)
    return (slot and GetActionInfo(slot)=="macro") or
        (type(command)=="string" and command:sub(1,6)=="MACRO ") or (type(release)=="string" and release:sub(1,6)=="MACRO ")
end

local function paintTimers(button)
    T.SetFaceCooldown(button.cooldown,button.count,button.timerSlot,button.timerSpell,false,button.timerPet)
    if button.chargeCooldown then
        if button.timerSlot and C_ActionBar.GetActionChargeDuration then
            setDuration(button.chargeCooldown, C_ActionBar.GetActionChargeDuration(button.timerSlot))
        elseif button.timerSpell and C_Spell.GetSpellChargeDuration then
            setDuration(button.chargeCooldown, C_Spell.GetSpellChargeDuration(button.timerSpell))
        else
            button.chargeCooldown:Clear()
        end
    end
end

-- Use the same three colors as Blizzard's action buttons. Reset the tint when
-- a spec or layout change assigns an ordinary action to a reused spell tile.
function T.PaintFaceUsability(button, spell, pet, slot)
    local usable, insufficientPower = true, false
    local spellUsable = C_Spell and C_Spell.IsSpellUsable or IsUsableSpell
    if spell and spellUsable then
        usable, insufficientPower = spellUsable(spell)
    elseif pet and GetPetActionSlotUsable then
        usable = GetPetActionSlotUsable(pet)
    elseif slot then
        local actionUsable = C_ActionBar.IsUsableAction or IsUsableAction
        if actionUsable then usable, insufficientPower = actionUsable(slot) end
    end
    local tint
    if not (issecretvalue and (issecretvalue(usable) or issecretvalue(insufficientPower))) and not usable then
        tint = insufficientPower and "power" or "unusable"
    end
    if button.usabilityTint == tint then return end
    button.usabilityTint = tint
    if tint == "power" then button.icon:SetVertexColor(0.5, 0.5, 1)
    elseif tint == "unusable" then button.icon:SetVertexColor(0.4, 0.4, 0.4)
    else button.icon:SetVertexColor(1, 1, 1) end
end

local function paint(button,stateOnly)
    if stateOnly and not button.macroFace then
        T.PaintFaceUsability(button,button.timerSpell,button.timerPet,button.timerSlot)
        if stateOnly~="usability" and (button.timerSlot or button.timerSpell or button.timerPet) then paintTimers(button) end
        return
    end
    local texture, slot, spell, pet = T.FaceInfo(button.face, not button.snap and slotOf(button) or nil, button.command)
    button.macroFace=T.HasMacroFace(button.face,slot,button.command)
    button.timerSlot,button.timerSpell,button.timerPet=texture and slot,spell,texture and pet
    T.SetFaceTexture(button.icon,texture,button.face)
    button.icon:SetShown(texture ~= nil)
    T.PaintFaceUsability(button,button.timerSpell,button.timerPet,button.timerSlot)
    local text = ""
    if not slot and not texture and not pet then
        text = commandMarks[button.face] or (button.snap and T.CommandName(button.face)) or (button.face and button.face ~= "" and "Key") or ""
        if T.modifiers[button.input] then text = "" end
    end
    button.mark:SetText(text)
    paintTimers(button)
end

function T.PaintBars(stateOnly)
    if T.hud and T.hud:IsVisible() then
        for _, button in ipairs(T.hud.cells) do
            if button:IsVisible() then paint(button,stateOnly) end
        end
    end
    for _, button in ipairs(mirrors) do
        if button:IsVisible() then paint(button,stateOnly) end
    end
end

local function tooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    local _, slot, spell, pet = T.FaceInfo(button.face, nil, button.command)
    if slot and C_ActionBar.HasAction(slot) then
        GameTooltip:SetAction(slot)
        GameTooltip:AddLine(" ")
    elseif pet then
        local _,name=petFace(pet)
        if name then GameTooltip:SetText(name) else GameTooltip:AddLine("Empty pet button") end
    elseif spell then
        GameTooltip:SetSpellByID(spell)
        GameTooltip:AddLine(" ")
    end
    if button.direct then
        GameTooltip:AddLine(T.CommandName(button.direct), 0.46, 0.92, 0.73)
        GameTooltip:AddLine(pet and "Uses this position on your current pet bar." or "Drop a spell here. Shift-drag to move it.", 0.76, 0.8, 0.84)
        GameTooltip:Show()
        return
    end
    GameTooltip:AddLine(T.KeyName(button.key) .. "   /   " .. T.layerNames[button.layer], 0.46, 0.92, 0.73)
    if button.snap then
        GameTooltip:AddLine("Press  " .. T.Short(button.input) .. "  ·  " .. T.CommandName(button.press), 1, 1, 1, true)
        GameTooltip:AddLine("Release  " .. button.snap.output .. "  ·  " .. T.CommandName(button.command), 1, 1, 1, true)
        if button.snap.display then GameTooltip:AddLine("Panel icon  ·  " .. T.CommandName(button.face), 0.76, 0.8, 0.84, true) end
        GameTooltip:AddLine("Right-click to edit Snap Flex.", 0.76, 0.8, 0.84)
        GameTooltip:Show()
        return
    end
    if T.thumbNames[button.key] and not button.input then
        GameTooltip:AddLine("Assign a keystroke in Synapse, then use Learn input in Setup → Other keys.", 1, 0.83, 0.47, true)
    end
    local menu=(T.thumbNames[button.key] or button.key=="StickClick")
        and ((T.MenuIcon and T.MenuIcon(button.command)) or button.extraMenu)
    if T.thumbNames[button.key] and not slot and not menu then
        GameTooltip:AddLine("Choose an action-bar slot in Setup → Other keys to show its cooldown.", 0.76, 0.8, 0.84, true)
    end
    GameTooltip:AddLine(T.CommandName(button.command) .. "   ·   " .. T.Short(button.input), 1, 1, 1)
    if slot then
        GameTooltip:AddLine("Drop a spell here. Shift-drag to move it.", 0.76, 0.8, 0.84)
    elseif menu then
        GameTooltip:AddLine("Press the bound key or click to open. Right-click to edit this layer.",0.76,0.8,0.84,true)
    elseif button.command and button.command ~= "" then
        GameTooltip:AddLine("Use the bound key for this command.", 0.76, 0.8, 0.84)
    end
    GameTooltip:Show()
end

-- The secure binding receives both key edges even when a cast fails. A spell
-- can be on multiple keys, so match the actual chord as well as the command.
local spellButtons, heldSpells = {}, {}
local function paintSpellPress(b)
    local down = b.spellMouseDown or (b.pressChord and heldSpells[b.pressChord] and heldSpells[b.pressChord] == b.press)
        or (b.snap and heldSpells[b.snap.output] and heldSpells[b.snap.output] == b.command)
    b.spellPushed:SetShown(not not down)
    b.tartarusBezel:SetShown(not T.char.cleanMode and not down and not b.roundThumb)
end

function T.SpellBindingPressed(chord, name, down)
    local command = "SPELL " .. name
    if down then heldSpells[chord] = command
    elseif heldSpells[chord] == command then heldSpells[chord] = nil end
    for b in pairs(spellButtons) do
        if b.pressChord == chord or (b.snap and b.snap.output == chord) then paintSpellPress(b) end
    end
end

function T.ResetSpellPresses()
    for chord in pairs(heldSpells) do heldSpells[chord] = nil end
    for b in pairs(spellButtons) do paintSpellPress(b) end
end

local function configureSpellPress(b)
    b.spellMouseDown = nil
    if (b.command or ""):match("^SPELL ") or (b.press or ""):match("^SPELL ") then
        b.pressChord = T.Chord(b.layer, b.input)
        spellButtons[b] = true
        if not b.spellPushed then
            local tex = b:CreateTexture(nil, "ARTWORK", nil, 3)
            tex:SetAllPoints(b)
            local stock = ActionButton1 and ActionButton1.PushedTexture
            local atlas = stock and stock:GetAtlas()
            if stock and not atlas and stock:GetTexture() then tex:SetTexture(stock:GetTexture())
            else tex:SetAtlas(atlas or "UI-HUD-ActionBar-IconFrame-Down") end
            if b.roundThumb then tex:AddMaskTexture(b.thumbMask) end
            b.spellPushed = tex
        end
    else
        spellButtons[b], b.pressChord = nil, nil
        if b.spellPushed then b.spellPushed:Hide() end
    end
end

local function newCell(parent, name)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b.background = T.Fill(b, "BACKGROUND", 0.14, 0.18, 0.21)
    local ico = b:CreateTexture(nil, "ARTWORK")
    ico:SetAllPoints(b)
    ico:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    b.icon = ico
    b.tartarusBezel = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.tartarusBezel:SetAtlas("UI-HUD-ActionBar-IconFrame")
    b.tartarusBezel:SetAllPoints(b)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(ico)
    b.cooldown:SetDrawEdge(false)
    local labels = CreateFrame("Frame", nil, b)
    b.labels = labels
    labels:SetAllPoints()
    labels:SetFrameLevel(b.cooldown:GetFrameLevel() + 2)
    b.hotkey = labels:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.hotkey:SetPoint("TOPRIGHT", -2, -2)
    b.count = labels:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.mark = labels:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.mark:SetPoint("CENTER")
    b.mark:SetWidth(SIZE-3)
    b.mark:SetMaxLines(2)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    b.hover = hover
    hover:SetColorTexture(1, 1, 1, 0.17)
    b:HookScript("PostClick",function(self,which,down)
        -- Named interface commands use the same call as Blizzard's own UI. A micro
        -- button instead receives one secure click through its preconfigured target.
        if which=="LeftButton" and not down and not self.menuTarget and (T.thumbNames[self.key] or self.key=="StickClick")
            and ((T.MenuIcon and T.MenuIcon(self.command)) or self.extraMenu)
            and not (KeybindFrames_InQuickKeybindMode and KeybindFrames_InQuickKeybindMode()) then
            RunBinding(self.command)
        end
    end)
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnMouseDown", function(self, which)
        if which == "LeftButton" and spellButtons[self] then
            self.spellMouseDown = true
            paintSpellPress(self)
        end
    end)
    b:SetScript("OnHide", function(self)
        if self.spellMouseDown then self.spellMouseDown = nil; paintSpellPress(self) end
    end)
    b:SetScript("OnMouseUp", function(self, which)
        if which == "LeftButton" and self.spellMouseDown then
            self.spellMouseDown = nil
            paintSpellPress(self)
        end
        if which == "RightButton" and type(self.key) == "number" and not InCombatLockdown() and not KeybindFrames_InQuickKeybindMode() then
            T.OpenSnapEditor(self.key, self.layer)
        elseif which=="RightButton" and (T.thumbNames[self.key] or self.key=="StickClick")
            and not InCombatLockdown() and not KeybindFrames_InQuickKeybindMode() then
            T.OpenThumbBinding(self.key,self.layer)
        end
    end)
    b:SetScript("OnDragStart", function(self)
        local slot = slotOf(self)
        if slot and not self.snap and not InCombatLockdown() and IsShiftKeyDown() then PickupAction(slot) end
    end)
    b:SetScript("OnReceiveDrag", function(self)
        local slot = slotOf(self)
        if slot and not self.snap and not InCombatLockdown() and GetCursorInfo() then PlaceAction(slot) end
    end)
    return b
end

local function createHUD()
    local h = CreateFrame("Frame", "TartarusDeckBars", UIParent)
    h:SetFrameStrata("MEDIUM")
    -- The old compact frame supplies initial coordinates for existing characters.
    -- Its child clusters are individually positioned against UIParent.
    local pos = T.char.position
    if pos then h:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else h:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 160) end
    h.primary = T.NewCluster(h, "CompactBase", T.layerNames.Base)
    h.secondary = T.NewCluster(h, "CompactSecond", "")
    h.pad = T.NewCluster(h, "CompactPad", "D-pad")
    h.padPanels = {Base = h.pad}
    h.cells = {}
    T.hud = h
    return h
end

local function configure(b, panel, id, p, key, layer, x, y, direct, scale)
    scale = scale or 1
    if b:GetParent() ~= panel then b:SetParent(panel) end
    b.key, b.layer, b.direct = key, layer or "Base", direct
    b.background:SetShown(not T.IsDpadControl(key))
    if direct then
        b.input, b.snap, b.press, b.command, b.face = GetBindingKey(direct), nil, direct, direct, direct
    else
        b.input = T.Input(id, p, key)
        b.snap, b.press = T.SnapFor(id, key, layer), T.Effective(id, p, key, layer)
        b.command = b.press
        if b.snap then b.command = T.SnapRelease(b.snap) end
        b.face = T.FaceCommand(id, p, key, layer)
    end
    b.extraMenu=T.ExtraThumbMenu and (T.thumbNames[key] or key=="StickClick") and T.ExtraThumbMenu(id,p,key,layer,b.command)
    local bar, index = T.BarInfo(b.command)
    b.barNumber = bar
    b.fixedSlot = T.DirectActionSlot and T.DirectActionSlot(b.command)
    local pet=T.PetSlot and T.PetSlot(b.command)
    -- Blizzard's secure CalculateAction inherits the main bar's current page (including stances).
    b.bar = bar == 1 and MainActionBar or nil
    b:SetID(index or 0)
    b:SetAttribute("useparent-actionpage", bar == 1 or nil)
    b:SetAttribute("actionpage", bar and bar ~= 1 and T.barPages[bar] or nil)
    b:SetAttribute("action",b.fixedSlot or pet)
    local kind, name = (b.command or ""):match("^(%u+) (.+)$")
    b:SetAttribute("*macro1", kind == "MACRO" and name or nil)
    b:SetAttribute("*spell1", kind == "SPELL" and name or nil)
    b:SetAttribute("checkselfcast", kind == "SPELL" or nil)
    b:SetAttribute("checkfocuscast", kind == "SPELL" or nil)
    b.menuTarget=(T.thumbNames[key] or key=="StickClick") and T.MenuFrame and T.MenuFrame(b.command) or nil
    b:SetAttribute("*clickbutton1",b.menuTarget)
    if pet and RegisterAttributeDriver then
        if not b.petActionDriver then
            -- Leave the empty button available for layout work. Only Blizzard's
            -- secure state driver arms its click when a living pet is present.
            RegisterAttributeDriver(b,"*type1","[@pet,exists,nodead] pet; nil")
            b.petActionDriver=true
        end
    else
        if b.petActionDriver then UnregisterAttributeDriver(b,"*type1"); b.petActionDriver=nil end
        b:SetAttribute("*type1",(bar or b.fixedSlot) and "action" or kind=="MACRO" and "macro" or kind=="SPELL" and "spell" or b.menuTarget and "click" or nil)
    end
    b:ClearAllPoints()
    b:SetScale(scale)
    b:SetPoint("TOPLEFT", panel, "TOPLEFT", x/scale, -y/scale)
    local canShowCharges = (bar or b.fixedSlot) and C_ActionBar.GetActionChargeDuration or
        (kind=="SPELL" or kind=="MACRO") and C_Spell.GetSpellChargeDuration
    if canShowCharges and not b.chargeCooldown and b.cooldown.SetCooldownFromDurationObject then
        -- Draw WoW's recharge edge as a charge recovers while another is still usable.
        local charge = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        charge:SetAllPoints(b.icon)
        charge:SetDrawEdge(true)
        charge:SetDrawSwipe(false)
        charge:SetHideCountdownNumbers(true)
        charge:SetFrameLevel(b.cooldown:GetFrameLevel()+1)
        b.chargeCooldown = charge
    end
    if T.thumbNames[key] or b.roundThumb then
        b.hotkey:ClearAllPoints()
        if T.thumbNames[key] then b.hotkey:SetPoint("TOP",0,-5)
        else b.hotkey:SetPoint("TOPRIGHT",-2,-2) end
    end
    configureSpellPress(b)
    if b.spellPushed then
        if T.char.cleanMode then
            if not b.cleanPress then b.cleanPress=b.spellPushed:GetAtlas() or "UI-HUD-ActionBar-IconFrame-Down" end
            b.spellPushed:SetColorTexture(0,0,0,.32)
        elseif b.cleanPress then
            b.spellPushed:SetAtlas(b.cleanPress)
            b.cleanPress=nil
        end
    end
    T.StyleButtonFace(b, p, key)
    if spellButtons[b] then paintSpellPress(b) end
    b:Show()
    paint(b)
end

-- A second view of an action slot can share its cooldown and cast it without
-- taking the original Blizzard button away from its first location.
function T.ShowMirror(panel, index, id, p, key, layer, x, y, hidePrefix, direct, slotLegend, scale)
    panel.mirrors = panel.mirrors or {}
    local b = panel.mirrors[index]
    if not b then
        b = newCell(panel)
        b:SetScript("OnShow", function(self) if self.layer then paint(self) end end)
        panel.mirrors[index] = b
        mirrors[#mirrors+1] = b
    end
    configure(b, panel, id, p, key, layer, x, y, direct, scale)
    local legend = slotLegend or (not direct and T.KeypadLegend(p, key, layer, b.input, hidePrefix))
    b.hotkey:SetText(legend or (b.input and (direct and GetBindingText(b.input,1) or T.ShortChord(layer, b.input, hidePrefix))) or "")
    return b
end

local thumbPanel
local function keypadView(panel, page, id, p, key, layer, col, row)
    return T.ButtonView(panel, {key=key, layer=layer, col=col, row=row, label=T.KeyName(key),
        command=T.FaceCommand(id, p, key, layer)}, page)
end

local function thumbView(panel, page, id, p, key, layer, i)
    local col,row,diameter=T.ThumbGeometry(i)
    return T.ButtonView(panel,{key=key,layer=layer,col=col,row=row,diameter=diameter,
        label=T.KeyName(key),command=T.FaceCommand(id,p,key,layer)},page)
end

function T.LayoutThumbPanel(visible, preview)
    if InCombatLockdown() then return end
    local id = T.char.active
    local p = T.db[id]
    if not visible or not p or not p.thumbPanel then
        if thumbPanel then thumbPanel:Hide() end
        return
    end

    local panel
    if preview then
        if thumbPanel then thumbPanel:Hide() end
        panel = T.EditPreviewCluster("ThumbButtons", "Thumb buttons")
    else
        if not thumbPanel then
            local gate = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
            gate:SetAllPoints(UIParent)
            RegisterStateDriver(gate, "visibility", "[petbattle][overridebar][vehicleui][possessbar] hide; show")
            thumbPanel = T.NewCluster(gate, "ThumbButtons", "Thumb buttons")
            thumbPanel.pages = {}
        end
        panel = thumbPanel
    end
    local cols,rows=T.ThumbGeometry()
    local width,height=cols*SIZE,rows*SIZE
    local x,y=UIParent:GetWidth()/2-width-18,260-UIParent:GetHeight()/2
    -- Start the three functions beside the current stick. Both anchors can then be dragged freely.
    local prefix="TartarusDeck"..(preview and "Preview" or "")
    local pad=_G[prefix..(T.char.layout=="dynamic" and "NativeDynamicPad" or "NativePad")]
    if p.pad and pad and pad.layoutX and pad:IsShown() then
        x=pad.layoutX-width-6
        y=pad.layoutY+(height-pad:GetHeight()*pad.zoom)/2
    end
    T.PositionCluster(panel,width,height,x,y)
    if not preview and p.pad and not T.char.clusterLayout.ThumbButtons then
        T.SaveClusterPlacement(panel,panel.layoutX,panel.layoutY,panel.zoom)
    end

    if preview then
        local layer = T.HeldLayer()
        T.LayerTitle(panel, panel, layer)
        for i, key in ipairs(T.thumbControls) do
            local view = thumbView(panel, nil, id, p, key, layer, i)
            local cell = T.EditPreviewCell(panel, view.col*SIZE, view.row*SIZE, view.scale*SIZE, view.entry.command)
            T.ShowKeypadLegend(cell, T.KeypadLegend(p, key, layer, T.Input(id,p,key), true))
            T.StyleButtonFace(cell, p, key)
            T.AttachButtonView(view, cell)
        end
        return
    end

    local hidePrefix = (T.char.layout == "native" and T.char.hideNativePrefixes)
        or (T.char.layout == "dynamic" and T.char.dynamic.hidePadPrefix)
    for _, layer in ipairs(T.layers) do
        local page = panel.pages[layer]
        if not page then
            page = CreateFrame("Frame", nil, panel, "SecureHandlerStateTemplate")
            page:SetAllPoints(panel)
            RegisterStateDriver(page, "visibility", T.LayerVisibility(layer))
            panel.pages[layer] = page
        end
        T.LayerTitle(panel, page, layer)
        for i, key in ipairs(T.thumbControls) do
            local view = thumbView(panel, page, id, p, key, layer, i)
            local b = T.ShowMirror(page, i, id, p, key, layer, view.col*SIZE, view.row*SIZE, hidePrefix, nil, nil, view.scale)
            T.AttachButtonView(view, b)
        end
    end
    panel:Show()
end

function T.LayoutBars(visible, preview)
    if InCombatLockdown() then return end
    if not visible and not T.hud then return end
    local h = T.hud or createHUD()
    local id = T.char.active
    local visibility = visible and not preview and "[petbattle][overridebar][vehicleui][possessbar] hide; show" or "hide"
    if h.visibility ~= visibility then
        RegisterStateDriver(h, "visibility", visibility)
        h.visibility = visibility
    end
    if not visible then return end
    local p, secondary = T.db[id], T.char.second
    local cols, rows, keys = T.SharedGrid("compact",p)
    local group = math.max(cols*SIZE+14, 204 + (p.left and 40 or 0))
    local width = 12 + group * 2 + (p.pad and T.padColumns*SIZE+10 or 0)
    h:SetSize(width, math.max(rows*SIZE+56,p.left and 250 or 170))
    local cx, cy = UIParent:GetCenter()
    local x = h:GetLeft() - cx + 7
    local y = h:GetTop() - cy - 43
    local n = 0
    local function cell(panel, key, layer, col, row)
        local view = keypadView(panel, nil, id, p, key, layer, col, row)
        local cellX, cellY = view.col*SIZE, view.row*SIZE
        if preview then
            local command = T.FaceCommand(id, p, key, layer)
            local input = T.Input(id, p, key)
            local tile = T.EditPreviewCell(panel, cellX, cellY, view.scale*SIZE, command, commandMarks[command], T.IsDpadControl(key))
            T.ShowKeypadLegend(tile, T.KeypadLegend(p, key, layer, input, true))
            T.StyleButtonFace(tile, p, key)
            T.AttachButtonView(view, tile)
        else
            n = n + 1
            if not h.cells[n] then h.cells[n] = newCell(h, "TartarusDeckAction" .. n) end
            local b = h.cells[n]
            configure(b, panel, id, p, key, layer, cellX, cellY, nil, view.scale)
            b.hotkey:SetText(T.KeypadLegend(p, key, layer, b.input, true) or
                (b.input and (type(key) == "string" and T.ShortChord(layer, b.input) or T.Short(b.input))) or "")
            T.AttachButtonView(view, b)
        end
    end
    for i, layer in ipairs({"Base", secondary}) do
        local panel = i == 1 and h.primary or h.secondary
        panel.clusterName = T.layerNames[layer]
        if preview then panel = T.EditPreviewCluster(panel.clusterKey, panel.clusterName) end
        panel.arrangeKeypad=true
        T.PositionCluster(panel, cols*SIZE, rows*SIZE, x + (i-1)*group, y)
        T.LayerTitle(panel, panel, layer, i == 2)
        for j = 1, cols*rows do
            if keys[j] then cell(panel, keys[j], layer, (j-1)%cols, math.floor((j-1)/cols)) end
        end
    end
    local controls, padColumns, firstCol = T.PadLayout(p)
    for i, layer in ipairs(T.layers) do
        local enabled = p.pad and (layer == "Base" or p.padLayers[layer])
        local pad = h.padPanels[layer]
        if enabled then
            local suffix = layer == "Base" and "" or layer
            local name = layer == "Base" and "D-pad" or layer .. " D-pad"
            if preview then pad = T.EditPreviewCluster("CompactPad" .. suffix, name)
            elseif not pad then
                pad = T.NewCluster(h, "CompactPad" .. suffix, name)
                h.padPanels[layer] = pad
            end
            local px = i == 1 and x+2*group or x+(i-2)*(padColumns*SIZE+10)
            local py = i == 1 and y or y+3*SIZE+12
            T.PositionCluster(pad, padColumns*SIZE, 3*SIZE, px, py)
            T.LayerTitle(pad, pad, layer, false, true)
            pad:Show()
            for _, key in ipairs(controls) do
                local pos = T.cross[key]
                cell(pad, key, layer, pos[1]-firstCol, pos[2])
            end
        elseif pad and not preview then
            pad:Hide()
        end
    end
    if not preview then
        for i = n + 1, #h.cells do h.cells[i]:Hide() end
    end
end
