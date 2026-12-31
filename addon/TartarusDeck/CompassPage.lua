local _, T = ...

local S = T.StickAngle
local guideNames={none="None",ring="Thin ring",cardinal="4 cardinal marks",eight="8 compass marks"}
local function guideName(id) return guideNames[id] end
local function percent(n) return math.floor(n*100+.5).."%" end
local function state(enabled) return enabled and "On" or "Off" end

local function section(parent)
    local frame = CreateFrame("Frame",nil,parent)
    frame:SetAllPoints(parent)
    return frame
end

local function dropdown(parent, menuButton, title, x, y, width, values, get, set, format)
    return menuButton(parent,"",x,y,width,function(b)
        T.ContextMenu(b,function(_,menu)
            menu:CreateTitle(title)
            for _,value in ipairs(values) do
                menu:CreateRadio(format and format(value) or tostring(value),function(v) return get()==v end,set,value)
            end
        end)
    end)
end

local function sample(e,parent)
    local area=CreateFrame("Frame",nil,parent)
    area:SetSize(196,196)
    area:SetPoint("TOPLEFT",742,-60)
    area:EnableMouse(true)
    e.circleExample=S.CreateCirclePreview(area,196)
    e.circleExample:SetPoint("CENTER")
    T.Text(parent,"GameFontHighlightSmall","Move your cursor here to test.",742,274)
    e.aimX,e.aimY=-.85,0
    local function aim(self)
        local cx,cy=self:GetCenter()
        if not cx or not cy then return end
        local x,y=GetCursorPosition()
        local scale,radius=self:GetEffectiveScale(),self:GetWidth()/2
        x,y=(x/scale-cx)/radius,(y/scale-cy)/radius
        local clamp=math.max(1,math.sqrt(x*x+y*y))
        x,y=x/clamp,y/clamp
        if e.aimX~=x or e.aimY~=y then
            e.aimX,e.aimY=x,y
            e.circleExample:Refresh(nil,x,y)
        end
    end
    local function stop() area:SetScript("OnUpdate",nil) end
    area:SetScript("OnEnter",function(self) self:SetScript("OnUpdate",aim) end)
    area:SetScript("OnLeave",stop)
    area:SetScript("OnHide",stop)
    e.compassDisplay:HookScript("OnHide",stop)
    e.pages.Compass:HookScript("OnHide",stop)
    e:HookScript("OnHide",stop)
end

local function buildDisplay(e,page,card,menuButton)
    local display=card(page,20,169,1000,338)
    T.Text(display,"GameFontNormalLarge","Movement compass",20,19)
    e.circleStatus=T.Text(display,"GameFontHighlightSmall","",20,47)
    e.circleMode=T.Control(display,"",472,16,210,32,function()
        S.SetCircleEnabled(not S.CircleEnabled())
    end)
    e.circleTiles={}
    for i,theme in ipairs(S.CircleThemes) do
        local id=theme.id
        local b=T.Control(display,theme.name,20+(i-1)*226,78,210,100,function() S.SetCircleTheme(id) end)
        b.label:ClearAllPoints()
        b.label:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",3,10)
        b.label:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,10)
        b.line=b:CreateTexture(nil,"OVERLAY")
        b.line:SetColorTexture(.42,.90,.74)
        b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(2)
        b.preview=S.CreateCirclePreview(b,74,true)
        b.preview:SetPoint("TOP",b,"TOP",0,-1)
        b.preview:Refresh(id,0,.12)
        e.circleTiles[id]=b
    end
    local left,right,width=20,359,323
    e.circleCentre=T.Control(display,"",left,200,width,29,function() S.SetCentrePointer(not S.CentrePointer()) end)
    e.circleCentre:HookScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_TOP")
        GameTooltip:AddLine("Centre pointer")
        GameTooltip:AddLine("The small chevron estimates which way your character faces while moving. Straight up means camera forward.",1,1,1,true)
        GameTooltip:AddLine("It hides at rest and when the estimate is unavailable.",.8,.8,.8,true)
        GameTooltip:Show()
    end)
    e.circleCentre:HookScript("OnLeave",function() GameTooltip:Hide() end)
    e.circleRest=T.Control(display,"",right,200,width,29,function()
        T.char.circleAtRest=not T.char.circleAtRest or nil
        T.SyncDirectionCircle(); T.UpdateEditor()
    end)
    e.circleBorder=dropdown(display,menuButton,"Guide marks",left,241,width,{"none","ring","cardinal","eight"},
        S.CircleBorder,S.SetCircleBorder,guideName)
    e.circleOpacity=dropdown(display,menuButton,"Guide opacity",right,241,width,{0,25,50,75,100},
        S.CircleDialOpacity,S.SetCircleDialOpacity,function(v) return v.."%" end)
    e.circleScale=dropdown(display,menuButton,"Compass size",left,282,width,{.5,.75,1,1.25,1.5,2,2.5},
        S.CircleScale,function(n) S.SetCircleScale(n);T.UpdateEditor() end,percent)
    e.circleMove=T.Control(display,"Move / resize circle",right,282,width,29,function() T.ToggleArrangement(true) end)
    sample(e,display)
end

function T.MakeCompassPage(e,page,card,menuButton)
    e.compassTabs={}
    for i,entry in ipairs({{"display","Styles & display"},{"stick","Stick calibration"},{"pad","D-pad calibration"}}) do
        local id,name=unpack(entry)
        e.compassTabs[id]=T.Control(page,name,20+(i-1)*167,118,159,32,function() T.OpenCompass(id) end)
    end
    e.compassDisplay=section(page)
    e.buildCompassDisplay=function() buildDisplay(e,e.compassDisplay,card,menuButton) end
    e.buildStickPage=function() return T.MakeStickAnglePanel(e,page,card) end
    e.buildPadPage=function() return T.MakePadCalibration(e,page,card) end
end

local function updateDisplay(e,analogue)
    if not e.circleTiles then e.buildCompassDisplay() end
    local theme,border=S.CircleTheme(),S.CircleBorder()
    for id,b in pairs(e.circleTiles) do
        T.Mark(b,id==theme.id)
        b.line:SetShown(id==theme.id)
    end
    local enabled,centre=S.CircleEnabled(),S.CentrePointer()
    e.circleStatus:SetText(analogue and "The pointer travels farther as you push the stick."
        or "Choose analogue movement to use the compass.")
    e.circleMode.label:SetText("Show compass · "..state(enabled))
    e.circleCentre.label:SetText("Centre pointer · "..state(centre))
    e.circleRest.label:SetText("Show at rest · "..state(T.char.circleAtRest))
    e.circleScale.label:SetText("Size · "..percent(S.CircleScale()))
    e.circleBorder.label:SetText("Guide marks · "..guideName(border))
    e.circleOpacity.label:SetText("Guide opacity · "..S.CircleDialOpacity().."%")
    T.Mark(e.circleOpacity,false,border~="none" or theme.tile~=nil)
    T.Mark(e.circleCentre,centre)
    T.Mark(e.circleRest,T.char.circleAtRest)
    T.Mark(e.circleMode,enabled,not not analogue)
    T.Mark(e.circleMove,false,enabled and not T.editingBlizzard or false)
    e.circleExample:Refresh(theme.id,e.aimX,e.aimY)
end

function T.UpdateCompassPage(e,p)
    local sectionID=e.compassSection or "display"
    local analogue=p and p.move=="Stick"
    local pad=p and p.pad
    if (sectionID=="stick" and not analogue) or (sectionID=="pad" and not pad) then sectionID="display" end
    e.compassSection=sectionID
    for k,b in pairs(e.compassTabs) do
        local available=k=="display" or (k=="stick" and analogue) or (k=="pad" and pad)
        b:SetShown(not not available)
        T.Mark(b,k==sectionID)
    end
    -- Keyboard movement presets put D-pad calibration immediately after the display tab.
    e.compassTabs.pad:ClearAllPoints()
    e.compassTabs.pad:SetPoint("TOPLEFT",e.pages.Compass,"TOPLEFT",analogue and 354 or 187,-118)
    e.compassDisplay:SetShown(sectionID=="display")
    if sectionID=="stick" and not e.stickPanel then e.stickPanel=e.buildStickPage() end
    if sectionID=="pad" and not e.padCalibration then e.padCalibration=e.buildPadPage() end
    if e.stickPanel then e.stickPanel:SetShown(sectionID=="stick") end
    if e.padCalibration then e.padCalibration:SetShown(sectionID=="pad") end
    if sectionID=="stick" then e.stickPanel:Start()
    elseif sectionID=="pad" then e.padCalibration:Start()
    else updateDisplay(e,analogue) end
end
