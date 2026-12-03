local _, T = ...
local S = T.StickAngle

local function setText(label,text)
    if label:GetText()~=text then label:SetText(text) end
end

-- Calibration samples arrive at 30 Hz. Only redraw a control when its state changes.
local function mark(button,selected,enabled)
    if button.lastSelected~=selected or button.lastEnabled~=enabled then
        button.lastSelected,button.lastEnabled=selected,enabled
        T.Mark(button,selected,enabled)
    end
end

local function plot(panel, label, left, colour)
    local title=T.Text(panel, "GameFontNormalSmall", label, left, 87)
    local box = CreateFrame("Frame", nil, panel)
    box:SetPoint("TOPLEFT", left, -109)
    box:SetSize(128, 128)
    T.Fill(box, "BACKGROUND", .055, .085, .105)
    for i = 1, 2 do
        local axis = box:CreateTexture(nil, "ARTWORK")
        axis:SetColorTexture(.27,.34,.37)
        axis:SetPoint("CENTER")
        axis:SetSize(i == 1 and 116 or 1, i == 2 and 116 or 1)
    end
    local dot = box:CreateTexture(nil, "OVERLAY")
    dot:SetSize(7,7)
    dot:SetColorTexture(unpack(colour))
    local lastX,lastY
    dot:Hide()
    return function(x,y)
        if x==lastX and y==lastY then return end
        lastX,lastY=x,y
        dot:SetShown(x~=nil)
        if x then dot:SetPoint("CENTER",box,"CENTER",58*x,58*y) end
    end, function(show)
        title:SetShown(show)
        box:SetShown(show)
    end
end

local function numeric(text)
    local v=tonumber((text:gsub(",", ".")))
    if v and v==v and math.abs(v)<=180 then return v end
end

function T.SetCircleMode(mode)
    if InCombatLockdown() or not S.Profile() then return end
    T.char.stickCircle=mode~="off" and mode or nil
    T.LayoutDirectionCircle(false)
    T.UpdateEditor()
end

function T.ToggleCircleLabels()
    if InCombatLockdown() then return end
    T.char.hideCircleLabels=not T.char.hideCircleLabels or nil
    T.LayoutDirectionCircle(false)
    T.UpdateEditor()
end

local pairSteps={
    idle={
        title="Calibrate in Windows", button="Pair companion",
        guide="In the companion, choose Set my forward. Centre the stick, then hold your comfortable forward direction.",
        hint="To steer with the corrected angle, disconnect other Xbox 360 controllers, leave steering off and choose Pair companion.",
    },
    waiting={
        title="Enable steering in Windows", button="Cancel pairing",
        guide="In the companion, choose Enable steering, centre the stick, then return here to confirm.",
        hint="Pairing expires after 60 seconds. You can cancel here at any time.",
    },
    ready={
        title="Confirm the new controller", button="Confirm companion",
        guide="If you just enabled steering in the companion, choose Confirm companion. Otherwise cancel pairing.",
        hint="Confirm within 60 seconds of starting pairing.",
    },
    paired={
        title="Companion paired", button="Unpair companion",
        guide="Move the stick to compare both plots. To recalibrate, choose Disconnect steering in Windows first.",
        hint="Pair again after a UI reload, logout or controller disconnect.",
    },
}

function T.MakeStickAnglePanel(e,parent,card)
    local panel=card(parent,20,169,1000,338)
    panel:Hide()
    T.Text(panel,"GameFontNormalLarge","Stick calibration",20,16)
    local status=T.Text(panel,"GameFontHighlight","",20,49)
    local publicView,displayedState
    local pair=T.Control(panel,"Pair companion",426,18,207,30,function()
        local actual=S.PairState()
        if displayedState=="waiting" and (actual=="waiting" or actual=="ready") then
            T.Say(S.Unpair())
        elseif displayedState==actual then
            if actual=="paired" then T.Say(S.Unpair()) else T.Say(S.Pair()) end
        end
    end)
    local cancel=T.Control(panel,"Cancel pairing",653,18,159,30,function()
        local state=S.PairState()
        if state=="ready" or state=="waiting" then T.Say(S.Unpair()) end
    end)
    cancel:Hide()
    local corrected=T.Control(panel,"Use corrected",653,18,159,30,function() S.Choose(true) end)
    local physical=T.Control(panel,"Use physical",820,18,159,30,function() S.Choose(false) end)
    local raw=plot(panel,"Controller input",22,{.40,.80,1})
    local output,showOutput=plot(panel,"Helper output · live",216,{1,.76,.32})
    local preview,showPreview=plot(panel,"Proposed correction",410,{.43,.89,.69})
    local hardware=T.Text(panel,"GameFontHighlightSmall","",22,252)
    local forwardTitle=T.Text(panel,"GameFontNormal","Forward angle (degrees)",653,86)
    local appHelp=T.Text(panel,"GameFontHighlight","Choose Set my forward in the Windows companion and hold your stick forward.",653,117)
    appHelp:SetWidth(320); appHelp:SetWordWrap(true); appHelp:Hide()
    local angle=T.StyleUIText(CreateFrame("EditBox",nil,panel,"InputBoxTemplate"))
    angle:SetPoint("TOPLEFT",660,-115); angle:SetSize(132,30)
    angle:SetAutoFocus(false); angle:SetMaxLetters(9)
    local sample,modified,observed,last,steady,elapsed,id,profile
    local function entered(v) angle:SetText(("%.1f"):format(v)) end
    local function stopCapture()
        sample=nil
        panel:EnableKeyboard(false)
    end
    angle:SetScript("OnTextChanged",function(_,user) if user then modified=true end end)
    angle:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    angle:SetScript("OnEscapePressed",function(self) stopCapture(); self:ClearFocus() end)
    panel:SetScript("OnKeyDown",function(self,key)
        if InCombatLockdown() then return end
        local escape=key=="ESCAPE" and sample~=nil
        self:SetPropagateKeyboardInput(not escape)
        if escape then stopCapture() end
    end)
    local capture=T.Control(panel,"Set my forward",809,115,170,30,function()
        if sample then stopCapture()
        elseif not InCombatLockdown() then
            sample={}; panel:EnableKeyboard(true); panel:SetPropagateKeyboardInput(true)
        end
        angle:ClearFocus()
    end)
    local save=T.Control(panel,"Save angle & reload",653,162,326,31,function()
        if not sample and id==T.char.active and profile==S.Profile() and S.Save(numeric(angle:GetText())) then ReloadUI() end
    end)
    local reference=T.Control(panel,"",653,210,326,30,function(button)
        T.ContextMenu(button,function(_,menu)
            local p=S.Profile()
            if not p then return end
            menu:CreateTitle("Physical reference")
            local function choose(rotated)
                if S.Profile()==p then p.circleRotated=rotated or nil end
            end
            menu:CreateRadio("Controller axes (as reported)",function() return not p.circleRotated end,function() choose(false) end)
            menu:CreateRadio("Device top is up (Synapse Rotated)",function() return p.circleRotated end,function() choose(true) end)
        end)
    end)
    local rule=panel:CreateTexture(nil,"BORDER")
    rule:SetColorTexture(.19,.27,.30); rule:SetSize(958,1); rule:SetPoint("TOPLEFT",20,-278)
    local hint=T.Text(panel,"GameFontHighlightSmall","",20,294)
    hint:SetWidth(958); hint:SetWordWrap(true)

    function panel:Start()
        local current=S.Profile()
        if id==T.char.active and current==profile then return end
        id,profile=T.char.active,current
        stopCapture()
        modified,observed,last,steady,elapsed=nil,nil,nil,0,0
        angle:ClearFocus()
        local saved=S.LastRequest()
        if saved then entered(saved) else angle:SetText("") end
        S.Scan()
    end
    panel:SetScript("OnShow",panel.Start)
    panel:SetScript("OnHide",function()
        stopCapture(); id,profile=nil,nil; angle:ClearFocus()
    end)
    panel:SetScript("OnUpdate",function(_,dt)
        if id~=T.char.active or profile~=S.Profile() then panel:Start() end
        elapsed=(elapsed or 0)+dt
        if elapsed<1/30 then return end
        dt,elapsed=elapsed,0
        local x,y,ox,oy,source=S.Directions()
        if source=="preview" then ox,oy=S.Corrected() end
        local route=S.Route()
        local ready=profile~=nil and not InCombatLockdown()
        setText(status,S.Status())
        local state=S.PairState()
        local public=not S.HasLegacyCompanion()
        if publicView~=public or displayedState~=state then
            publicView,displayedState=public,state
            if public then stopCapture(); angle:ClearFocus(); modified=nil end
            angle:SetShown(not public); capture:SetShown(not public); save:SetShown(not public)
            showPreview(not public); appHelp:SetShown(public); pair:SetShown(public)
            cancel:SetShown(public and state=="ready")
            local compare=not public or state=="paired"
            showOutput(compare); corrected:SetShown(compare); physical:SetShown(compare); hardware:SetShown(compare)
        end
        raw(x,y); output(ox,oy)
        local compare=not public or state=="paired"
        if compare then
            mark(corrected,route=="corrected",ready and ox~=nil)
            mark(physical,route=="physical",ready and S.Physical()~=nil)
        end
        setText(reference.label,profile and profile.circleRotated and "Physical reference · Device (Rotated)" or "Physical reference · Controller axes")
        mark(reference,false,ready)
        local delta=S.MeasuredOffset(x,y,ox,oy)
        if delta and source~="preview" then
            if last and math.abs((delta-last+180)%360-180)<.2 then steady=steady+1 else steady=0 end
            last=delta
            if steady>=3 then
                observed=delta
                if not public and not modified and not sample and not angle:HasFocus() and angle:GetText()=="" then entered(delta) end
            end
        else
            last,steady=nil,0
            if not ox or not x then observed=nil end
        end
        local offset=observed and ("%.1f°"):format(observed) or "—"
        if public then
            local step=pairSteps[state or "idle"]
            local canPair=profile~=nil and T.char.active=="wow"
            local tip=canPair and step.hint or "Choose Analog preset and Analogue stick movement to pair the Windows companion."
            setText(forwardTitle,step.title); setText(appHelp,step.guide)
            setText(hint,tip); setText(pair.label,step.button)
            mark(pair,state=="paired",ready and canPair); mark(cancel,false,ready)
            if compare then setText(hardware,"Measured offset  "..offset) end
            return
        end
        setText(forwardTitle,"Forward angle (degrees)")
        local saved=S.LastRequest()
        setText(hardware,("Saved forward  %s      Measured offset  %s"):format(saved and ("%.1f°"):format(saved) or "—",offset))
        if sample and (not ready or not x or source) then stopCapture() end
        if sample then
            local v=S.Observe(sample,x,y,dt)
            if v then stopCapture(); modified=true; entered(v) end
        end
        local value=numeric(angle:GetText())
        if x and value then preview(S.Rotate(x,y,value)) else preview(nil) end
        mark(capture,sample~=nil,ready and x~=nil and not source)
        setText(capture.label,sample and "Cancel capture" or "Set my forward")
        mark(save,false,ready and value~=nil and not sample)
        local text="Centre the stick, choose Set my forward, then hold it in the direction that feels straight ahead."
        if source=="digital" then text="Four-way movement uses the saved angle. Choose True Analog in Synapse to measure a new forward angle."
        elseif source=="preview" then text="Arrow input detected. The proposed correction uses your saved angle while the four-way controller connects." end
        if sample then text=sample.centered and "Hold the stick steady in your forward direction. Escape cancels." or "Release the stick to centre it. Escape cancels."
        elseif modified then text=value and "Check the proposed correction, then save the angle to apply it to the Windows companion." or "Enter an angle from −180 to 180 degrees." end
        setText(hint,text)
    end)
    return panel
end
