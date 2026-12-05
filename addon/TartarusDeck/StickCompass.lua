local _,T=...
local S=T.StickAngle
local live,editDial
local size=116
local root="Interface\\AddOns\\TartarusDeck\\"
local modes={physical=true,corrected=true,both=true}
local homeX,homeY=115,-45

-- The tile order is shared with tools/art/compass.py. Pointer colour and raw
-- vs corrected semantics stay consistent across all instruments.
S.CircleThemes={
    {id="clean",name="Classic",tile=0},
    {id="whisper",name="Whisper",tile=1},
    {id="ranger",name="Ranger sight",tile=2},
    {id="survey",name="Survey instrument",tile=3},
    {id="sun",name="Sunforged",tile=4},
    {id="arcane",name="Arcane astrolabe",tile=5},
    {id="grove",name="Wildvine",tile=6},
    {id="frost",name="Runefrost",tile=7},
    {id="moonblade",name="Moonblade",pointerOnly=true,arrow=0},
    {id="wayfinder",name="Wayfinder",pointerOnly=true,arrow=1},
    {id="soulshard",name="Soulshard",pointerOnly=true,arrow=2},
    {id="wisp",name="Wisp",pointerOnly=true,arrow=3,halo=true},
    {id="cardinal",name="Cardinal marks",tile=8,collection="minimal"},
    {id="pinpoint",name="Bearing dots",tile=9,collection="minimal"},
    {id="crosshair",name="Open crosshair",tile=10,collection="minimal"},
    {id="hairline",name="Hairline dial",tile=11,collection="minimal"},
    {id="needle",name="Needle",arrow=4,pointerOnly=true,collection="minimal"},
    {id="chevron",name="Chevron",arrow=5,pointerOnly=true,collection="minimal"},
    {id="kite",name="Kite",arrow=6,pointerOnly=true,collection="minimal"},
    {id="lance",name="Lance",arrow=7,pointerOnly=true,collection="minimal"},
}
local byID={}
for _,theme in ipairs(S.CircleThemes) do byID[theme.id]=theme end

function S.CircleTheme()
    return byID[T.char and T.char.circleTheme] or S.CircleThemes[1]
end

function S.CircleUsesSingle(theme)
    theme=type(theme)=="string" and byID[theme] or theme or S.CircleTheme()
    return type(theme)=="table" and theme.pointerOnly==true
end

function S.CircleColour()
    return T.char and T.char.circleColour=="quadrant" and "quadrant" or "fixed"
end

function S.SetCircleColour(mode)
    if not T.char or mode~="fixed" and mode~="quadrant" then return false end
    T.char.circleColour=mode=="quadrant" and mode or nil
    T.SyncDirectionCircle()
    return true
end

function S.CircleDialOpacity()
    local value=T.char and T.char.circleDialOpacity
    return (value==0 or value==25 or value==50 or value==75) and value or 100
end

function S.SetCircleDialOpacity(value)
    if not T.char or value~=0 and value~=25 and value~=50 and value~=75 and value~=100 then return false end
    T.char.circleDialOpacity=value~=100 and value or nil
    T.SyncDirectionCircle()
    return true
end

function S.SetCircleTheme(id)
    if not byID[id] or not T.char then return false end
    T.char.circleTheme=id~="clean" and id or nil
    T.SyncDirectionCircle()
    return true
end

local responses={scale=true,travel=true}
local guides={cardinal=8,ring=13,eight=14,none=false}
local animations={pulse=true,shimmer=true}

local function choice(field,default,options)
    local value=T.char and T.char[field]
    return options[value]~=nil and value or default
end

local function refreshDisplay()
    T.SyncDirectionCircle()
    if T.UpdateEditor then T.UpdateEditor() end
end

local function setChoice(field,value,default,options)
    if not T.char or (value~=default and options[value]==nil) then return false end
    if choice(field,default,options)~=value then
        T.char[field]=value~=default and value or nil
        refreshDisplay()
    end
    return true
end

function S.CircleResponse() return choice("circleResponse","fixed",responses) end
function S.SetCircleResponse(v) return setChoice("circleResponse",v,"fixed",responses) end
function S.CircleBorder() return choice("circleBorder","original",guides) end
function S.SetCircleBorder(v) return setChoice("circleBorder",v,"original",guides) end
function S.CircleAnimation() return choice("circleAnimation","off",animations) end
function S.SetCircleAnimation(v) return setChoice("circleAnimation",v,"off",animations) end

function S.CircleRays()
    return not T.char or T.char.hideCircleRays~=true
end

function S.SetCircleRays(show)
    if not T.char or type(show)~="boolean" then return false end
    if show~=S.CircleRays() then
        T.char.hideCircleRays=not show or nil
        refreshDisplay()
    end
    return true
end

local function placedDial()
    local panel=T.editingBlizzard and editDial or live
    if panel and panel:IsShown() and panel.layoutX then return panel end
end

function S.CircleScale()
    local panel=placedDial()
    if panel then return panel.zoom end
    local layout=T.char and T.char.clusterLayout
    return (layout and layout.StickCompass and layout.StickCompass.scale) or 1
end

function S.SetCircleScale(scale)
    if not T.char or InCombatLockdown() or type(scale)~="number" or scale~=scale then return false end
    local layout=T.char.clusterLayout
    local saved=layout.StickCompass or {}
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local footprint=T.char.hideCircleLabels and size or size+28
    scale=math.min(math.max(.5,scale),2.5,w/size,h/footprint)
    local before=S.CircleScale()
    local delta=(before-scale)*size/2
    local panel=placedDial()
    local x=((panel and panel.layoutX) or saved.x or homeX)+delta
    local y=((panel and panel.layoutY) or saved.y or homeY)-delta
    if T.editingBlizzard then T.RememberEditChange("StickCompass",layout.StickCompass) end
    saved.x=math.max(-w/2,math.min(w/2-size*scale,x))
    saved.y=math.min(h/2,math.max(-h/2+footprint*scale,y))
    saved.scale=scale
    layout.StickCompass=saved
    T.LayoutDirectionCircle(T.char.bars and T.char.active~="off")
    return true
end

function S.CircleEnabled()
    return T.char and modes[T.char.stickCircle] and S.Profile()~=nil
end

-- SDL's physical endpoint already includes Synapse orientation. Undo Razer's
-- quarter-turn only for the hardware illustration when the user selects it.
function S.DeviceVector(x,y,rotated)
    if x==nil then return end
    if rotated then return y,-x end
    return x,y
end

local function filteredTexture(face,layer,level,texture)
    local region=face:CreateTexture(nil,layer,nil,level)
    region:SetTexture(root..texture,"CLAMP","CLAMP","TRILINEAR")
    if region.SetSnapToPixelGrid then region:SetSnapToPixelGrid(false) end
    if region.SetTexelSnappingBias then region:SetTexelSnappingBias(0) end
    return region
end

local function marker(face,physical,labels)
    local r,g,b=1,.79,.42
    if physical then r,g,b=.50,.85,1 end
    local ray=face:CreateLine(nil,"ARTWORK")
    ray:SetColorTexture(r,g,b,physical and .70 or .96)
    if ray.SetSnapToPixelGrid then ray:SetSnapToPixelGrid(false) end
    ray:SetStartPoint("CENTER",face,0,0)
    local dot=filteredTexture(face,"OVERLAY",physical and 1 or 2,"CompassPointers")
    dot:SetVertexColor(r,g,b,1)
    local text
    if labels then
        text=face:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        text:SetTextColor(r,g,b)
        text:SetPoint("TOP",face,"BOTTOM",0,0)
    end
    return {face=face,ray=ray,dot=dot,text=text,physical=physical,name=physical and "Physical" or "Corrected"}
end

local rawColour={.50,.85,1}
local outputColour={1,.79,.42}
local neutralColour={.85,.90,.94}
local forwardColour,sideColour,backColour={.46,1,.72},{1,.73,.33},{1,.47,.58}
local function ink(mark,x,y,directional)
    local value=mark.physical and rawColour or outputColour
    if mark.face.theme.pointerOnly then
        if mark.name=="Physical" then value=rawColour
        elseif mark.name~="Corrected" then value=neutralColour end
    end
    if directional and S.CircleColour()=="quadrant" and x and (x~=0 or y~=0) then
        if math.abs(x)>math.abs(y) then value=sideColour
        else value=y>=0 and forwardColour or backColour end
    end
    if value~=mark.ink then
        mark.ink=value
        local r,g,b=unpack(value)
        mark.dot:SetVertexColor(r,g,b,1)
        mark.ray:SetColorTexture(r,g,b,mark.physical and .70 or .96)
        if mark.text then mark.text:SetTextColor(r,g,b) end
    end
end

local function applyTheme(face,theme)
    local opacity=face.gallerySwatch and 100 or S.CircleDialOpacity()
    if face.opacity~=opacity then face.plate:SetAlpha(opacity/100); face.opacity=opacity end
    local border=face.gallerySwatch and "original" or S.CircleBorder()
    local response=face.gallerySwatch and "fixed" or S.CircleResponse()
    local width=face:GetWidth()
    if face.theme==theme and face.borderMode==border and face.response==response and face.layoutWidth==width then return end
    face.theme,face.borderMode,face.response,face.layoutWidth=theme,border,response,width
    local tile=guides[border]
    if border=="original" then tile=theme.halo and 1 or theme.tile end
    face.plate:SetShown(not not tile)
    if tile then
        local col,row=tile%4,math.floor(tile/4)
        face.plate:SetTexCoord(col/4,(col+1)/4,row/4,(row+1)/4)
    end
    local quiet=theme.id=="whisper"
    local scale=width/size
    local glyph=theme.pointerOnly and 90 or quiet and 15 or theme.id=="clean" and 24 or 21
    -- Equal physical and corrected vectors share a centre. Reserve enough room
    -- for the larger, hollow pointer at full deflection, at every UI scale.
    face.reach=(size*.46-glyph*.60)*scale
    face.restDot:SetSize(width*.035,width*.035)
    for _,mark in ipairs(face.markers) do
        mark.baseSize=glyph*scale*(mark.physical and 1.2 or 1)
        mark.dot:SetSize(mark.baseSize,mark.baseSize)
        mark.ray:SetThickness((mark.physical and 2 or 1.2)*scale*(quiet and .65 or 1))
        local cols,rows,col,row
        if theme.pointerOnly then
            cols,rows,col,row=4,2,theme.arrow%4,math.floor(theme.arrow/4)
        else
            cols,rows,col,row=8,4,theme.tile%8,math.floor(theme.tile/8)*2+(mark.physical and 0 or 1)
        end
        local file=theme.pointerOnly and "CompassArrowheads" or "CompassPointers"
        if mark.file~=file then
            mark.dot:SetTexture(root..file,"CLAMP","CLAMP","TRILINEAR")
            mark.file=file
        end
        mark.u,mark.v=(col+.5)/cols,(row+.5)/rows
        mark.spanU,mark.spanV=.35/cols,.35/rows
        mark.lastX,mark.lastY,mark.nx,mark.drawSize=nil,nil,nil,nil
    end
end

-- Rotate source coordinates about this pointer's tile, so its tip always
-- follows the reported bearing. The transparent padding contains every rotated
-- sample inside the tile, including diagonals at non-integer HUD scales.
local function aim(mark,region,c,s)
    local u,v=mark.u,mark.v
    local ux,uy=mark.spanU*c,-mark.spanV*s
    local vx,vy=mark.spanU*s,mark.spanV*c
    region:SetTexCoord(u-ux-vx,v-uy-vy,u-ux+vx,v-uy+vy,u+ux-vx,v+uy-vy,u+ux+vx,v+uy+vy)
end

-- The selected input source supplies its own neutral reading. An extra HUD
-- dead zone can hide a direction already moving the character.
local function hasDirection(x,y)
    return x~=nil and (x~=0 or y~=0)
end

local function drawMark(mark,on,x,y,directional)
    local moving=on and hasDirection(x,y)
    mark.moving=moving
    mark.ray:SetShown(moving and not mark.face.theme.pointerOnly and S.CircleRays())
    mark.dot:SetShown(not not moving)
    if mark.text then mark.text:SetShown(on and not T.char.hideCircleLabels) end
    if not on then return end
    ink(mark,x,y,directional)
    if moving and (mark.lastX~=x or mark.lastY~=y) then
        local face=mark.face
        local length=math.sqrt(x*x+y*y)
        local magnitude=math.min(1,length)
        local width=mark.baseSize
        local travel=face.reach*magnitude
        if face.theme.pointerOnly then
            travel=0
            if face.response=="scale" then width=width*(.34+.66*magnitude)
            elseif face.response=="travel" then
                width=width*.49
                travel=(face.layoutWidth*.46-width*.5)*magnitude
            end
        end
        local nx,ny=x/length,y/length
        local dx,dy=nx*travel,ny*travel
        if not face.theme.pointerOnly then mark.ray:SetEndPoint("CENTER",face,dx,dy) end
        mark.dot:SetPoint("CENTER",face,"CENTER",dx,dy)
        if mark.drawSize~=width then mark.dot:SetSize(width,width); mark.drawSize=width end
        if nx~=mark.nx or ny~=mark.ny then aim(mark,mark.dot,ny,nx) end
        mark.nx,mark.ny,mark.dx,mark.dy=nx,ny,dx,dy
        mark.lastX,mark.lastY=x,y
    end
    if not mark.text or not mark.text:IsShown() then return end
    local bearing=moving and math.floor(S.Angle(x,y)+.5)
    local value=bearing and (bearing.."°") or (x and "·" or "—")
    local caption=mark.name.."  "..value
    if caption~=mark.value then mark.text:SetText(caption); mark.value=caption end
end

local function faceFor(parent,width,labels)
    local face=CreateFrame("Frame",nil,parent)
    face:EnableMouse(false); face:SetSize(width,width)
    face.plate=filteredTexture(face,"BACKGROUND",0,"CompassFaces")
    face.plate:SetAllPoints(face)
    face.restDot=filteredTexture(face,"ARTWORK",0,"RoundButtonMask")
    face.restDot:SetSize(width*.035,width*.035); face.restDot:SetPoint("CENTER",face,"CENTER",0,0)
    face.restDot:SetVertexColor(.78,.85,.88,.70); face.restDot:Hide()
    face.raw,face.out=marker(face,true,labels),marker(face,false,labels)
    face.markers={face.raw,face.out}
    return face
end

-- Animate a separate highlight. The base pointer remains continuously legible
-- and always points at the measured bearing, including through a shimmer pause.
local function animateMark(mark,mode,t)
    local fx=mark.fx
    if not mark.moving or mode=="off" then
        if fx and fx:IsShown() then fx:Hide() end
        return
    end
    if not fx then
        fx=filteredTexture(mark.face,"OVERLAY",3,"CompassFaces")
        fx:SetBlendMode("ADD")
        mark.fx=fx
    end
    if mode=="pulse" then
        if mark.fxFile~=mark.file then
            fx:SetTexture(root..mark.file,"CLAMP","CLAMP","TRILINEAR")
            mark.fxFile=mark.file
        end
        if mark.fxMode~=mode or mark.fxU~=mark.u or mark.fxV~=mark.v or mark.fxX~=mark.nx or mark.fxY~=mark.ny then
            aim(mark,fx,mark.ny,mark.nx)
            fx:SetPoint("CENTER",mark.dot,"CENTER",0,0)
            mark.fxU,mark.fxV,mark.fxX,mark.fxY=mark.u,mark.v,mark.nx,mark.ny
        end
        local wave=(1-math.cos(t*math.pi*2/2.4))*.5
        local width=mark.drawSize*(1+.16*wave)
        fx:SetSize(width,width); fx:SetAlpha(.08+.20*wave)
    else
        if mark.fxMode~=mode then
            fx:SetTexture(root.."CompassFaces","CLAMP","CLAMP","TRILINEAR")
            fx:SetTexCoord(0,.25,.75,1)
            mark.fxFile="CompassFaces"
        end
        mark.fxMode=mode
        local phase=(t%2.4)/1.35
        if phase>=1 then fx:Hide(); return end
        local light=math.sin(phase*math.pi)
        local distance=(phase-.46)*mark.drawSize*.68
        local width=mark.drawSize*(.32+.23*light)
        fx:SetSize(width,width); fx:SetAlpha(light*light*.9)
        fx:SetPoint("CENTER",mark.face,"CENTER",mark.dx+mark.nx*distance,mark.dy+mark.ny*distance)
    end
    mark.fxMode=mode
    if mark.fxColour~=mark.ink then fx:SetVertexColor(unpack(mark.ink)); mark.fxColour=mark.ink end
    fx:Show()
end

local function animate(face,dt)
    local mode=face.gallerySwatch and "off" or S.CircleAnimation()
    if mode=="off" and face.animation=="off" then return end
    face.animation=mode
    if dt and mode~="off" and (face.raw.moving or face.out.moving) then
        face.clock=((face.clock or 0)+dt)%2.4
    end
    local t=face.clock or 0
    animateMark(face.raw,face.out.moving and "off" or mode,t)
    animateMark(face.out,mode,t)
end

-- Settings previews use the same artwork, pointer geometry and scale ratios
-- as the HUD. The caller can advance a visible preview without polling input.
function S.CreateCirclePreview(parent,diameter,gallerySwatch)
    local face=faceFor(parent,diameter or size,false)
    face.gallerySwatch=gallerySwatch==true
    function face:Refresh(id,x,y,time,mode)
        local theme=byID[id] or S.CircleTheme()
        applyTheme(self,theme)
        local rx,ry=-.43,.61
        if x and y then
            if mode=="physical" then rx,ry=x,y
            else rx,ry=x*.8660254-y*.5,x*.5+y*.8660254 end
        else x,y=.39,.73 end
        self.out.name="Corrected"
        drawMark(self.raw,not theme.pointerOnly and mode~="corrected",rx,ry,mode=="physical")
        drawMark(self.out,theme.pointerOnly or mode~="physical",x,y,true)
        self.restDot:SetShown(theme.pointerOnly and not self.out.moving)
        if time then self.clock=time%2.4 end
        animate(self)
    end
    face.Animate=animate
    face:Refresh()
    return face
end

local function paint(panel,dt)
    local face,p=panel.dial,S.Profile()
    local mode=T.char.stickCircle
    if not p or not modes[mode] then face:Hide(); return end
    local theme=S.CircleTheme()
    local x,y,ox,oy,source
    local rawOn,outOn
    if theme.pointerOnly then
        ox,oy,face.out.name=S.ActiveMovement()
        rawOn,outOn=false,true
    else
        x,y,ox,oy,source=S.Directions(true)
        face.out.name=source=="keys" and "4-way input" or "Corrected"
        rawOn,outOn=mode~="corrected",mode~="physical"
        x,y=S.DeviceVector(x,y,p.circleRotated)
    end
    local shown=face:IsShown()
    local show=T.char.circleAtRest or panel.editPreview or T.ArrangingPanels()
        or (rawOn and hasDirection(x,y)) or (outOn and hasDirection(ox,oy))
    if shown~=show then face:SetShown(show) end
    if not show then return end
    -- Held keys and centred sticks often report the same vectors for hundreds
    -- of frames. Keep sampling and animating, but leave stable HUD regions alone.
    if face.sampleMode==mode and face.theme==theme and face.sampleName==face.out.name
        and face.rawX==x and face.rawY==y and face.outX==ox and face.outY==oy then
        animate(face,dt)
        return
    end
    face.sampleMode,face.sampleName=mode,face.out.name
    face.rawX,face.rawY,face.outX,face.outY=x,y,ox,oy
    applyTheme(face,theme)
    drawMark(face.raw,rawOn,x,y,not outOn)
    drawMark(face.out,outOn,ox,oy,true)
    animate(face,dt)
    face.restDot:SetShown(theme.pointerOnly and ox~=nil and not face.out.moving)
    local labelRow=rawOn and -13 or 0
    if face.labelRow~=labelRow then
        face.out.text:SetPoint("TOP",face,"BOTTOM",0,labelRow)
        face.labelRow=labelRow
    end
end

local function createDial(panel)
    panel.directionCircle=true
    panel.minZoom,panel.maxZoom=.5,2.5
    local face=faceFor(panel,size,true)
    panel.dial=face
    face:SetPoint("TOP",panel,"TOP",0,0); face:Hide()
    local elapsed=0
    panel:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=1/60 then
            local remainder=elapsed%(1/60)
            paint(panel,elapsed-remainder)
            elapsed=remainder
        end
    end)
end

function T.SyncDirectionCircle()
    -- Display preferences (titles, colours, rays, opacity) apply immediately
    -- even if the stick stays still in the HUD or Blizzard's Edit Mode preview.
    if editDial and editDial:IsVisible() then
        editDial.dial.sampleMode=nil
        paint(editDial)
    end
    if live then
        live:SetShown(S.CircleEnabled() and not T.editingBlizzard or false)
        if live:IsShown() then live.dial.sampleMode=nil; paint(live) end
    end
end

function T.LayoutDirectionCircle(previewVisible)
    if modes[T.char.stickCircle] then
        if not live then live=T.NewCluster(UIParent,"StickCompass","Direction circle"); createDial(live) end
        local panel=live
        if T.editingBlizzard and previewVisible and S.Profile() then
            panel=T.EditPreviewCluster("StickCompass","Direction circle")
            editDial=panel
            if not panel.dial then createDial(panel) end
        end
        T.PositionCluster(panel,size,T.char.hideCircleLabels and size or size+28,homeX,homeY)
        if panel~=live then paint(panel) end
    end
    T.SyncDirectionCircle()
end

