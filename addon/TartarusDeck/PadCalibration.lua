local _, T = ...
local four={"Up","Right","Down","Left"}
local eight={"Up","UpRight","Right","DownRight","Down","DownLeft","Left","UpLeft"}
local names={Up="Up",UpRight="Up-right",Right="Right",DownRight="Down-right",Down="Down",
    DownLeft="Down-left",Left="Left",UpLeft="Up-left"}

function T.MakePadCalibration(editor,parent,card)
    local frame=card(parent,20,169,1000,338)
    frame:Hide()
    local panel=frame
    local title=T.Text(panel,"GameFontNormalLarge","",20,16)
    local step=T.Text(panel,"GameFontNormal","",338,100)
    local hint=T.Text(panel,"GameFontHighlight","",338,133)
    hint:SetWidth(616); hint:SetWordWrap(true)
    T.Text(panel,"GameFontHighlightSmall","Map each direction to the key the stick sends in this preset.",20,49)
    local note=T.Text(panel,"GameFontHighlightSmall","",338,205)
    note:SetWidth(616); note:SetWordWrap(true)
    local cells={}
    for _,dir in ipairs(eight) do
        local xy=T.cross[dir]
        local cell=CreateFrame("Frame",nil,panel)
        cell:SetSize(82,56); cell:SetPoint("TOPLEFT",28+(xy[1]-1)*88,-91-xy[2]*63)
        cell.fill=T.Fill(cell,"BACKGROUND",.12,.17,.20)
        local name=T.StyleUIText(cell:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"))
        name:SetPoint("TOP",0,-5); name:SetText(names[dir])
        cell.key=T.StyleUIText(cell:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"))
        cell.key:SetPoint("BOTTOM",0,5); cells[dir]=cell
    end
    local id,p,ways,order,stage,index,recorded,pressed,overlap,message,locked
    local start,save,reset
    local function valid()
        return not InCombatLockdown() and p and T.char.active==id and T.db[id]==p and p.pad and p.padWays==ways
    end
    local function listen(on)
        frame:EnableKeyboard(on)
        frame:EnableMouseWheel(on)
        if frame.EnableGamePadButton then frame:EnableGamePadButton(on) end
        if on then frame:SetPropagateKeyboardInput(false) end
    end
    local function draw()
        title:SetText(ways and (ways.."-way D-pad calibration") or "D-pad calibration")
        if not p or not p.pad or not ways then
            for _,c in pairs(cells) do c:Hide() end
            step:SetText("D-pad is off")
            hint:SetText("Choose 4-way or 8-way in Keybindings to calibrate this preset.")
            note:SetText("")
            start.label:SetText("Start calibration")
            for _,button in ipairs({start,save,reset}) do T.Mark(button,false,false) end
            return
        end
        T.Mark(start,false,valid())
        for _,dir in ipairs(eight) do
            local c=cells[dir]
            c:SetShown(ways==8 or not T.diagonals[dir])
            local key=stage=="idle" and T.Input(id,p,dir) or recorded[dir]
            c.key:SetText(key and T.Short(key) or "—")
            if stage=="record" and order[index]==dir then c.fill:SetColorTexture(.16,.42,.39)
            elseif stage~="idle" and recorded[dir] then c.fill:SetColorTexture(.13,.28,.25)
            else c.fill:SetColorTexture(.12,.17,.20) end
        end
        if stage=="record" then
            step:SetText(("Direction %d of %d"):format(index,#order))
            hint:SetText("Push "..names[order[index]].." and release.")
        elseif stage=="review" then
            step:SetText("Review your directions")
            hint:SetText("Save to use these directions on Native, Shift, Ctrl and Alt wherever those layers are enabled.")
        else
            step:SetText("Current direction keys")
            hint:SetText("Start calibration to teach this preset the keys Synapse sends. Assign each direction its own keystroke in Synapse.")
        end
        note:SetText(message or (stage=="record" and "Release each direction fully. Escape cancels this recording."
            or "Only this preset’s "..ways.."-way direction keys change. Your actions stay assigned to their directions."))
        start.label:SetText(stage=="record" and "Cancel recording" or stage=="review" and "Record again" or "Start calibration")
        T.Mark(save,false,valid() and stage=="review")
        T.Mark(reset,false,valid() and stage=="idle" and p.padCalibration and p.padCalibration[ways]~=nil or false)
    end
    local function idle(text)
        listen(false); stage,index,recorded,pressed,overlap,message="idle",1,{},{},false,text
        draw()
    end
    local function begin()
        if not valid() then frame:Start(); return end
        if stage=="record" then idle(); return end
        stage,index,recorded,pressed,overlap,message="record",1,{},{},false,nil
        listen(true); draw()
    end
    local function down(input)
        if stage~="record" then return end
        if not valid() then frame:Start(); return end
        if input=="ESCAPE" then idle(); return end
        if not input or pressed[input] then return end
        if next(pressed) or T.modifiers[input] or IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then
            overlap=true
            message="Release all keys. Each direction needs one distinct Synapse keystroke."
        end
        pressed[input]=true; draw()
    end
    local function up(input)
        if stage~="record" or not pressed[input] then return end
        if not valid() then frame:Start(); return end
        pressed[input]=nil
        if next(pressed) then return end
        if overlap then overlap=false; draw(); return end
        for _,dir in ipairs(order) do
            if recorded[dir]==input then
                message=T.Short(input).." already represents "..names[dir]..". Try this direction again."
                draw(); return
            end
        end
        recorded[order[index]]=input; message=nil
        index=index+1
        if index>#order then stage="review"; listen(false) end
        draw()
    end
    frame:SetScript("OnKeyDown",function(_,key) down(key) end)
    frame:SetScript("OnKeyUp",function(_,key) up(key) end)
    frame:SetScript("OnGamePadButtonDown",function(_,key) down(key) end)
    frame:SetScript("OnGamePadButtonUp",function(_,key) up(key) end)
    local function mouse(which)
        if which=="MiddleButton" then return "BUTTON3" end
        local n=which:match("^Button(%d+)$")
        if n then return "BUTTON"..n end
    end
    frame:HookScript("OnMouseDown",function(_,which) local key=mouse(which); if key then down(key) end end)
    frame:HookScript("OnMouseUp",function(_,which) local key=mouse(which); if key then up(key) end end)
    frame:SetScript("OnMouseWheel",function(_,delta)
        local key=delta>0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"; down(key); up(key)
    end)
    start=T.Control(panel,"Start calibration",338,266,204,34,begin)
    reset=T.Control(panel,"Restore inputs",767,266,190,34,function()
        if not valid() then frame:Start(); return end
        local ok,err=T.SavePadCalibration(id,p,ways,nil)
        idle(ok and "Restored the previous direction keys." or err)
    end)
    save=T.Control(panel,"Save calibration",553,266,204,34,function()
        if stage~="review" then return end
        if not valid() then frame:Start(); return end
        local ok,err=T.SavePadCalibration(id,p,ways,recorded)
        if ok then idle("Saved this preset’s "..ways.."-way calibration.")
        else message=err; draw() end
    end)
    function frame:Start()
        local current=T.db[T.char.active]
        local currentWays=current and current.pad and current.padWays or nil
        local inCombat=InCombatLockdown()
        if stage and id==T.char.active and p==current and ways==currentWays and locked==inCombat then return end
        id,p,ways,locked=T.char.active,current,currentWays,inCombat
        order=ways==8 and eight or four
        idle()
    end
    frame:SetScript("OnShow",frame.Start)
    frame:SetScript("OnHide",function()
        listen(false); stage=nil; pressed=nil; recorded=nil
    end)
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:SetScript("OnEvent",function()
        if frame:IsVisible() then frame:Start() end
    end)
    frame:SetScript("OnUpdate",function()
        local current=T.db[T.char.active]
        local currentWays=current and current.pad and current.padWays or nil
        if not stage or p~=current or id~=T.char.active or ways~=currentWays or locked~=InCombatLockdown() then frame:Start() end
    end)
    return frame
end
