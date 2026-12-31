local _, T = ...
local hover, clock
local outlines = {}

local function visible(frame)
    if not frame or not frame:IsVisible() then return false end
    local alpha=frame:GetEffectiveAlpha()
    return not (issecretvalue and issecretvalue(alpha)) and alpha and alpha>.01
end

local function visibleTarget(panel,view)
    local target=view.face or view.anchor
    if not view.hidden and not view.emptyFaded and visible(target)
        and (not view.page or view.page:IsVisible())
        and (not panel.stock or panel.stock:IsVisible()) then return target end
end

local function mark(index,target)
    local rim=outlines[index]
    if not rim then
        rim=CreateFrame("Frame",nil,UIParent)
        rim:SetFrameStrata("HIGH")
        rim:EnableMouse(false)
        T.Fill(rim,"BACKGROUND",1,.80,.16,.15)
        outlines[index]=rim
    end
    if rim.locatedFace~=target then
        rim:ClearAllPoints()
        rim:SetAllPoints(target)
        rim.locatedFace=target
        T.DrawClusterBorder(rim,"Gold",3,2,"Simple")
    end
    rim:Show()
end

local function clearFrom(first)
    for i=first,#outlines do
        local rim=outlines[i]
        if rim.locatedFace then
            rim:Hide()
            rim:ClearAllPoints()
            rim.locatedFace=nil
        end
    end
end

function T.StopBindingLocator(owner)
    if not hover or (owner and owner~=hover.owner) then return end
    if GameTooltip:IsOwned(hover.owner) then GameTooltip:Hide() end
    hover=nil
    clock:Hide()
    clearFrom(1)
end

-- The physical control and layer identify a keypad tile even when multiple keys
-- send the same WoW command. Mouse tiles represent native bar commands instead.
local function matches(e)
    if hover.source=="Mouse" then return e.command==hover.command end
    return e.key==hover.control and e.layer==hover.layer
end

local function repaint(force)
    if not hover then return end
    local editor=TartarusDeckEditor
    local stale
    if hover.source=="Panels" then
        stale=T.char.editorTab~="Panels" or hover.owner.key~=hover.control or hover.owner.layer~=hover.layer
    else
        local section=hover.source=="Keypad" and "Setup" or "Mouse"
        stale=T.char.editorTab~="Setup" or editor.bindingSource~=section
    end
    if stale or InCombatLockdown() or T.char.active~=hover.profile or not hover.owner:IsVisible() then
        T.StopBindingLocator()
        return
    end
    local count,names=0,{}
    local function found(target,panel)
        count=count+1
        mark(count,target)
        local name=panel.clusterName
        if name~=names[#names] then names[#names+1]=name end
    end
    if T.char.bars and T.char.active~="off" then
        for _,panel in T.EachCluster() do
            if not panel.editPreview and not panel.mouseDormant and visible(panel) then
                local list=panel.buttonViews
                if list then
                    for _,view in ipairs(list) do
                        local target=matches(view.entry) and visibleTarget(panel,view)
                        if target then found(target,panel) end
                    end
                end
                local badge=panel.badge
                if badge and badge.entry and matches(badge.entry) and visible(badge) then
                    found(badge,panel)
                end
            end
        end
    end
    clearFrom(count+1)
    local status=count>0 and ("Highlighted on "..table.concat(names,", ")) or "No matching button on a visible panel."
    local slot=hover.command and T.Slot(hover.command)
    local occupied=slot and C_ActionBar.HasAction(slot)
    if force or hover.status~=status or hover.slot~=slot or hover.occupied~=occupied then
        hover.status,hover.slot,hover.occupied=status,slot,occupied
        hover.tooltip(hover.owner,status,slot,occupied)
    end
end

function T.RefreshBindingLocator(layer)
    if hover and hover.source=="Keypad" and hover.layer~=layer then T.StopBindingLocator(); return end
    repaint(true)
end

function T.StartBindingLocator(owner,source,control,layer,tooltip)
    if not clock then
        clock=CreateFrame("Frame")
        local elapsed=0
        clock:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=.10 then elapsed=0; repaint(false) end
        end)
    end
    local command
    if source=="Mouse" then command=select(3,T.MouseSlot(control,T.char.mouseColumns)) end
    hover={owner=owner,source=source,control=control,layer=layer,profile=T.char.active,command=command,tooltip=tooltip}
    clock:Show()
    repaint(true)
end

-- Training uses the live keypad faces, but never clicks one, rewrites a
-- binding, or executes an action. The visible dialog owns practice input.
local trainer, session
T.trainingHintDelay=3
local stopEvents={"PLAYER_REGEN_DISABLED","PLAYER_LEAVING_WORLD","PLAYER_DEAD",
    "UPDATE_BINDINGS","ACTIONBAR_PAGE_CHANGED","UPDATE_SHAPESHIFT_FORM",
    "ACTIVE_TALENT_GROUP_CHANGED","UPDATE_MACROS","ACTIONBAR_SLOT_CHANGED"}
local reserved={ESCAPE=true,PRINTSCREEN=true,["ALT-F4"]=true,["ALT-TAB"]=true,
    ["ALT-ENTER"]=true,["ALT-SPACE"]=true,["ALT-ESCAPE"]=true,["CTRL-ESCAPE"]=true}

local function trainingSpell(command)
    local slot=T.Slot(command)
    local icon,spell
    if slot then
        local kind,id=GetActionInfo(slot)
        if issecretvalue and (issecretvalue(kind) or issecretvalue(id)) then return end
        if kind=="spell" then spell=id
        elseif kind=="macro" then
            local name=T.SlotName(slot)
            local index=name and GetMacroIndexByName(name)
            if index and index>0 then spell=GetMacroSpell(index) end
        end
        if spell then icon=C_ActionBar.GetActionTexture(slot) end
    elseif command:match("^SPELL ") or command:match("^MACRO ") then
        local texture,_,id=T.FaceInfo(command)
        icon,spell=texture,id
    end
    if issecretvalue and (issecretvalue(icon) or issecretvalue(spell)) then return end
    if not icon or not spell then return end
    return spell,icon,slot
end

-- Highlight the actual tile. A keyboard mapping is optional because a click
-- on the input shield can answer any visible spell, including an unbound copy.
local function panelCue(id,p,panel,view)
    local e=view.entry
    if not e.command then return end
    local target=visibleTarget(panel,view)
    if not target then return end
    local chord
    if e.key and T.layerNames[e.layer] and e.bindingMatches~=false
        and T.KeypadControlEnabled(p,e.key,e.layer)
        and T.FaceCommand(id,p,e.key,e.layer)==e.command then
        local input=T.Input(id,p,e.key)
        chord=T.Chord(e.layer,input)
        if reserved[input] or reserved[chord] then return end
    end
    local spell,_,slot=trainingSpell(e.command)
    if not spell and not (T.PetSlot and T.PetSlot(e.command) and T.FaceInfo(e.command)) then return end
    return {target=target,command=e.command,slot=slot,chord=chord}
end

local function trainingPool(id,p,hard,panels)
    local byName={}
    local cues,seen,slots,releases={},{},{},{}
    for _,layer in ipairs(T.layers) do
        for key=1,27 do
            local snap=T.SnapFor(id,key,layer)
            if snap and snap.output then releases[snap.output]=true end
        end
    end
    local function add(view,panel)
        local e=view.entry
        if type(e.key)~="number" or not T.layerNames[e.layer] or not e.command
            or e.bindingMatches==false or T.SnapFor(id,e.key,e.layer) then return end
        local input=T.Input(id,p,e.key)
        if not input or T.modifiers[input] or reserved[input] or T.IsMouseButton(input)
            or input:match("^MOUSEWHEEL") or input:match("^PAD") then return end
        local chord=T.Chord(e.layer,input)
        if reserved[chord] or seen[chord] or releases[chord]
            or T.Effective(id,p,e.key,e.layer)~=e.command then return end
        local target=visibleTarget(panel,view)
        if not target then return end
        local spell,icon,slot=trainingSpell(e.command)
        local name=spell and C_Spell.GetSpellName(spell)
        if not name or name=="" then return end
        seen[chord]=true
        if slot then slots[slot]=true end
        -- Without a visible key, identical spell prompts are indistinguishable.
        -- Accept any of their exact bindings and draw the spell once per shuffle.
        if hard then
            byName[name]=byName[name] or {}
            local existing=byName[name][icon]
            if existing then existing.chords[chord]=true; return end
        end
        local prefix=e.layer=="Base" and "Native  ·  " or e.layer.." + "
        local cue={target=target,layer=e.layer,name=name,icon=icon,
            hint=prefix..T.KeyName(e.key),chords={[chord]=true}}
        cues[#cues+1]=cue
        if hard then byName[name][icon]=cue end
    end
    for _,panel in T.EachCluster() do
        if (panels or panel.arrangeKeypad) and not panel.editPreview and not panel.mouseDormant
            and visible(panel) and panel.buttonViews then
            for _,view in ipairs(panel.buttonViews) do
                if panels then
                    local cue=panelCue(id,p,panel,view)
                    if cue then
                        cues[#cues+1]=cue
                        if cue.slot then slots[cue.slot]=true end
                    end
                else add(view,panel) end
            end
        end
    end
    return cues,slots,releases
end

local function score(s)
    local average=s.hits>0 and ("    Avg %.2f s"):format(s.elapsed/s.hits) or ""
    return ("Hits %d    Misses %d%s"):format(s.hits,s.misses,average)
end

function T.StopTraining()
    if session then trainer:Hide() end
end

local function compactPrompt(f,compact)
    f.card:SetHeight(compact and 76 or 110)
    f.nameText:ClearAllPoints()
    f.nameText:SetPoint("TOPLEFT",f.card,"TOPLEFT",77,compact and -29 or -16)
    f.hint:SetShown(not compact)
    f.stats:SetShown(not compact)
    f.stop:SetShown(not compact)
end

local function revealKey(s)
    local f,cue=trainer,s.cue
    if InCombatLockdown() or not visible(cue.target) then T.StopTraining(); return end
    if s.hard then s.hints=s.hints+1 end
    s.revealed=true
    f.rim:ClearAllPoints()
    f.rim:SetAllPoints(cue.target)
    f.rim:Show()
    T.DrawClusterBorder(f.rim,"Gold",4,0,"Simple")
    if s.panels then return end
    compactPrompt(f,false)
    f.hint:SetText(cue.hint)
    f.hint:SetTextColor(unpack(T.accent[cue.layer]))
    -- Keep the prompt clear of keys placed near the centre of the screen.
    local _,y=cue.target:GetCenter()
    local above=y and y*cue.target:GetEffectiveScale()>UIParent:GetHeight()*UIParent:GetEffectiveScale()/2
    f.card:ClearAllPoints()
    f.card:SetPoint("CENTER",UIParent,"CENTER",0,above and -86 or 86)
end

local function nextCue()
    local s=session
    -- Sample without replacement. Avoid repeating the last key on refill.
    local pool=s.cues
    local start=1
    if s.left==0 then
        s.left=#pool
        -- The last draw always finishes at index one.
        if s.cue and s.left>1 then start=2 end
    end
    local i=math.random(start,s.left)
    local cue=pool[i]
    pool[i],pool[s.left]=pool[s.left],cue
    s.left=s.left-1
    if InCombatLockdown() or not visible(cue.target) then T.StopTraining(); return end
    s.cue,s.started,s.waiting=cue,GetTime(),false
    local f=trainer
    if s.panels then revealKey(s); return end
    f.nameText:SetText(cue.name)
    T.SetDeckIcon(f.icon,cue.icon)
    f.rim:Hide()
    f.rim:ClearAllPoints()
    if not s.hard then revealKey(s); return end

    -- Start each recall prompt in the same place, with no layer or key cues.
    compactPrompt(f,true)
    f.hint:SetText("")
    f.card:ClearAllPoints()
    f.card:SetPoint("CENTER",UIParent,"CENTER",0,86)
    s.revealed=false
    s.round=s.round+1
    local round=s.round
    C_Timer.After(T.trainingHintDelay,function()
        -- A single-spell pool can draw the same object twice in a row.
        if session==s and round==s.round and not s.waiting and not s.revealed then
            revealKey(s)
        end
    end)
end

local function advanceOnRelease()
    local s=session
    if s and s.waiting and not next(s.down) and not IsAltKeyDown() and not IsShiftKeyDown()
        and not IsControlKeyDown() then nextCue() end
end

local function panelAnswer(cue,key,chord)
    if key=="BUTTON1" then return trainer.rim:IsMouseOver() end
    if chord==cue.chord then return true end
    -- Consult the live mapping, including WoW mouse/keyboard alternatives.
    local action=T.DeckOverride(chord) or GetBindingAction(chord,true)
    if not action or action=="" then return false end
    return action==cue.command or (cue.slot and T.Slot(action)==cue.slot)
end

local function trainingKey(_,key)
    local s=session
    if not s or not key then return end
    if key=="ESCAPE" or InCombatLockdown() or T.char.active~=s.profile then T.StopTraining(); return end
    if T.modifiers[key] or s.down[key] then return end
    s.down[key]=true
    local chord=T.Chord(T.HeldLayer(),key)
    if s.waiting or s.releases[chord] then return end
    local cue=s.cue
    local mods=(IsShiftKeyDown() and 1 or 0)+(IsControlKeyDown() and 1 or 0)+(IsAltKeyDown() and 1 or 0)
    local match
    if s.panels then
        if mods>1 then chord=CreateKeyChordStringUsingMetaKeyState(key) end
        match=panelAnswer(cue,key,chord)
    else
        match=mods<=1 and cue.chords[chord]
    end
    if match then
        s.hits,s.elapsed,s.waiting=s.hits+1,s.elapsed+(GetTime()-s.started),true
        if s.panels then return end
        trainer.hint:SetText("Correct  ·  Release to continue")
        trainer.hint:SetTextColor(.44,.96,.74)
    else
        s.misses=s.misses+1
        if s.panels then return end
        if not s.revealed then
            revealKey(s)
            if session~=s then return end
        end
        trainer.hint:SetText("Try again  ·  "..cue.hint)
        trainer.hint:SetTextColor(1,.61,.44)
    end
    trainer.stats:SetText(score(s))
end

local function makeTrainer()
    local f=CreateFrame("Frame","TartarusDeckTraining",UIParent)
    f:Hide()
    f:SetAllPoints(UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableKeyboard(true)
    f:SetPropagateKeyboardInput(false)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f.shade=T.Fill(f,"BACKGROUND",.015,.025,.04,.27)
    local rim=CreateFrame("Frame",nil,f)
    rim:EnableMouse(false)
    T.Fill(rim,"BACKGROUND",1,.80,.16,.18)
    f.rim=rim
    local card=CreateFrame("Frame",nil,f)
    f.card=card
    card:SetSize(370,110)
    card:SetClampedToScreen(true)
    T.Fill(card,"BACKGROUND",.045,.073,.092,.98)
    f.icon=card:CreateTexture(nil,"ARTWORK")
    f.icon:SetSize(48,48)
    f.icon:SetPoint("TOPLEFT",14,-14)
    f.nameText=T.Text(card,"GameFontNormalLarge","",77,16)
    f.hint=T.Text(card,"GameFontHighlight","",77,42)
    for _,line in ipairs({f.nameText,f.hint}) do
        line:SetWidth(282)
        line:SetMaxLines(1)
        line:SetWordWrap(false)
    end
    f.stats=T.Text(card,"GameFontHighlightSmall","",14,81)
    f.stop=T.Control(card,"Stop  ·  Esc",267,72,91,26,T.StopTraining)
    f:SetScript("OnKeyDown",trainingKey)
    local function release(_,key)
        if not session or not key then return end
        session.down[key]=nil
        advanceOnRelease()
    end
    f:SetScript("OnKeyUp",release)
    if f.EnableGamePadButton then
        f:SetScript("OnGamePadButtonDown",trainingKey)
        f:SetScript("OnGamePadButtonUp",release)
    end
    -- The full-screen shield receives these events, never the real action
    -- button. Score a direct click on release so the next tile stays put.
    f:SetScript("OnMouseDown",function(_,button)
        if session and session.panels and button~="LeftButton" then
            trainingKey(f,GetConvertedKeyOrButton(button))
        end
    end)
    f:SetScript("OnMouseUp",function(_,button)
        if not session or not session.panels then return end
        local key=GetConvertedKeyOrButton(button)
        if button=="LeftButton" then trainingKey(f,key) end
        release(f,key)
    end)
    f:SetScript("OnMouseWheel",function(_,delta)
        if not session or not session.panels then return end
        local key=delta>0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"
        trainingKey(f,key)
        release(f,key)
    end)
    f:SetScript("OnEvent",function(_,event,slot)
        if not session then return end
        if event=="MODIFIER_STATE_CHANGED" then advanceOnRelease(); return end
        if event=="ACTIONBAR_SLOT_CHANGED" and not (issecretvalue and issecretvalue(slot))
            and type(slot)=="number" and slot>0 and not session.slots[slot] then return end
        T.StopTraining()
    end)
    f:SetScript("OnHide",function(self)
        local s=session
        session=nil
        self:UnregisterEvent("MODIFIER_STATE_CHANGED")
        for _,event in ipairs(stopEvents) do self:UnregisterEvent(event) end
        self.rim:ClearAllPoints()
        -- A hidden UIParent must not bring the input shield back on its own.
        if self:IsShown() then self:Hide() end
        if s then
            local hints=s.hard and ("    Hints %d"):format(s.hints) or ""
            T.Say("Training stopped.  "..score(s)..hints)
        end
    end)
    return f
end

function T.StartTraining(mode)
    if session then return end
    local id=T.char.active
    local p=T.db[id]
    if InCombatLockdown() or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then
        T.Say("Start training while alive and out of combat."); return
    end
    if T.editingBlizzard or T.ArrangingPanels() or (GetCursorInfo and GetCursorInfo()) then
        T.Say("Finish editing your layout before training."); return
    end
    if not p or id=="off" or not T.char.bars then
        T.Say("Show your keypad panels and choose a preset to train."); return
    end
    if IsAltKeyDown() or IsControlKeyDown() or IsShiftKeyDown() then
        T.Say("Release modifier keys before training."); return
    end
    local hard,panels=mode=="hard",mode=="panels"
    local cues,slots,releases=trainingPool(id,p,hard,panels)
    if #cues==0 then
        T.Say(panels and "Place a spell on a visible panel to practise." or "Training needs a visible keypad key bound to a spell.")
        return
    end
    T.CloseEditor()
    T.StopBindingLocator()
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then
        T.Say("Finish typing before training."); return
    end
    trainer=trainer or makeTrainer()
    session={profile=id,cues=cues,left=0,slots=slots,releases=releases,down={},hits=0,misses=0,elapsed=0,
        hard=hard,panels=panels,round=0,hints=0}
    if trainer.EnableGamePadButton then trainer:EnableGamePadButton(panels) end
    trainer.card:SetShown(not panels)
    trainer.shade:SetShown(not panels)
    if panels then T.Say("Press the highlighted binding or click the gold tile. Esc stops training.") end
    trainer.stats:SetText(score(session))
    for _,event in ipairs(stopEvents) do trainer:RegisterEvent(event) end
    trainer:RegisterEvent("MODIFIER_STATE_CHANGED")
    trainer:Show()
    nextCue()
end
