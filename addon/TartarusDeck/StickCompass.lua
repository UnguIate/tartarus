local _,T=...
local S=T.StickAngle
local live,editDial
local size=116
local root="Interface\\AddOns\\TartarusDeck\\"
local modes={physical=true,corrected=true,both=true}
local homeX,homeY=115,-45

-- Keep the shipped atlas coordinates. A hairline dial uses the same movement
-- chevron as the default display.
S.CircleThemes={
    {id="chevron",name="Chevron",arrow=5},
    {id="lance",name="Lance",arrow=7},
    {id="hairline",name="Hairline dial",arrow=5,tile=11},
}
local byID={}
for _,theme in ipairs(S.CircleThemes) do
    local tile=theme.arrow
    theme.u,theme.v=(tile%4+.5)/4,(math.floor(tile/4)+.5)/2
    byID[theme.id]=theme
end
local guides={cardinal=8,ring=13,eight=14,none=false}

local function refreshDisplay()
    T.SyncDirectionCircle()
    if T.UpdateEditor then T.UpdateEditor() end
end

function S.CircleTheme()
    return byID[T.char and T.char.circleTheme] or byID.chevron
end

function S.SetCircleTheme(id)
    if not byID[id] or not T.char then return false end
    T.char.circleTheme=id~="chevron" and id or nil
    refreshDisplay()
    return true
end

function S.CircleBorder()
    local id=T.char and T.char.circleBorder
    return guides[id] and id or "none"
end

function S.SetCircleBorder(id)
    if not T.char or guides[id]==nil then return false end
    T.char.circleBorder=id~="none" and id or nil
    refreshDisplay()
    return true
end

function S.CircleDialOpacity()
    local value=T.char and T.char.circleDialOpacity
    return (value==0 or value==25 or value==50 or value==75) and value or 100
end

function S.SetCircleDialOpacity(value)
    if not T.char or value~=0 and value~=25 and value~=50 and value~=75 and value~=100 then return false end
    T.char.circleDialOpacity=value~=100 and value or nil
    refreshDisplay()
    return true
end

function S.CentrePointer()
    local saved=T.char and T.char.circleStrafeCue
    return saved==true or saved=="centre" or saved=="rim"
end

function S.SetCentrePointer(enabled)
    if not T.char then return end
    T.char.circleStrafeCue=enabled and true or nil
    refreshDisplay()
end

function S.SetCircleEnabled(enabled)
    if InCombatLockdown() or not S.Profile() then return end
    -- Retain the legacy enabled value for compatibility with saved layouts.
    T.char.stickCircle=enabled and "corrected" or nil
    T.LayoutDirectionCircle(false)
    T.UpdateEditor()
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
    scale=math.min(math.max(.5,scale),2.5,w/size,h/size)
    local before=S.CircleScale()
    local delta=(before-scale)*size/2
    local panel=placedDial()
    local x=((panel and panel.layoutX) or saved.x or homeX)+delta
    local y=((panel and panel.layoutY) or saved.y or homeY)-delta
    if T.editingBlizzard then T.RememberEditChange("StickCompass",layout.StickCompass) end
    saved.x=math.max(-w/2,math.min(w/2-size*scale,x))
    saved.y=math.min(h/2,math.max(-h/2+size*scale,y))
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

-- Rotate source coordinates about this pointer's tile, so its tip always
-- follows the reported bearing. The transparent padding contains every rotated
-- sample inside the tile, including diagonals at non-integer HUD scales.
local function aim(mark,region,c,s)
    local u,v=mark.u,mark.v
    local ux,uy=.35/4*c,-.35/2*s
    local vx,vy=.35/4*s,.35/2*c
    region:SetTexCoord(u-ux-vx,v-uy-vy,u-ux+vx,v-uy+vy,u+ux-vx,v+uy-vy,u+ux+vx,v+uy+vy)
end

-- The selected input source supplies its own neutral reading. An extra HUD
-- dead zone can hide a direction already moving the character.
local function hasDirection(x,y)
    return x~=nil and (x~=0 or y~=0)
end

local function faceFor(parent,width)
    local face=CreateFrame("Frame",nil,parent)
    face:EnableMouse(false); face:SetSize(width,width)
    face.plate=filteredTexture(face,"BACKGROUND",0,"CompassFaces")
    face.plate:SetAllPoints(face)
    face.guides=filteredTexture(face,"BACKGROUND",1,"CompassFaces")
    face.guides:SetAllPoints(face)
    face.restDot=filteredTexture(face,"ARTWORK",0,"RoundButtonMask")
    face.restDot:SetSize(width*.035,width*.035); face.restDot:SetPoint("CENTER")
    face.restDot:SetVertexColor(.78,.85,.88,.70)
    face.out={dot=filteredTexture(face,"ARTWORK",1,"CompassArrowheads")}
    local glyph=width*(90*.49/size)
    face.out.dot:SetSize(glyph,glyph)
    face.out.dot:SetVertexColor(1,.79,.42)
    face.reach=width*.46-glyph*.5
    face.facingPointer=filteredTexture(face,"OVERLAY",4,"CompassArrowheads")
    face.facingPointer:SetPoint("CENTER",face,"CENTER",0,0)
    face.facingPointer:SetSize(width*.23,width*.23)
    return face
end

local function setTile(region,tile,opacity)
    region:SetShown(not not tile)
    if tile then
        local col,row=tile%4,math.floor(tile/4)
        region:SetTexCoord(col/4,(col+1)/4,row/4,(row+1)/4)
        region:SetAlpha(opacity/100)
    end
end

local function render(face,theme,x,y,fx,fy)
    local border=face.swatch and "none" or S.CircleBorder()
    local opacity=face.swatch and 100 or S.CircleDialOpacity()
    local mark=face.out
    -- A steady input still gets sampled each frame. Only write changed regions.
    if face.theme~=theme or face.borderMode~=border or face.opacity~=opacity then
        setTile(face.plate,theme.tile,opacity)
        setTile(face.guides,not (theme.tile and border=="ring") and guides[border],opacity)
        face.borderMode,face.opacity=border,opacity
    end
    if face.theme~=theme or face.outX~=x or face.outY~=y then
        face.theme,face.outX,face.outY=theme,x,y
        mark.moving=hasDirection(x,y)
        mark.dot:SetShown(mark.moving)
        face.restDot:SetShown(x~=nil and not mark.moving)
        if mark.moving then
            local length=math.sqrt(x*x+y*y)
            local travel=face.reach*math.min(1,length)
            mark.nx,mark.ny=x/length,y/length
            mark.dx,mark.dy=mark.nx*travel,mark.ny*travel
            mark.dot:SetPoint("CENTER",face,"CENTER",mark.dx,mark.dy)
            aim(theme,mark.dot,mark.ny,mark.nx)
        end
    end
    if face.facingX~=fx or face.facingY~=fy or face.facingPointer:IsShown()~=(fx~=nil) then
        face.facingX,face.facingY=fx,fy
        face.facingPointer:SetShown(fx~=nil)
        if fx then aim(byID.chevron,face.facingPointer,fy,fx) end
    end
end

function S.CreateCirclePreview(parent,diameter,swatch)
    local face=faceFor(parent,diameter or size)
    face.swatch=swatch
    function face:Refresh(id,x,y)
        if x==nil then x,y=.39,.73 end
        local forward=not self.swatch and S.CentrePointer() and hasDirection(x,y)
        render(self,byID[id] or S.CircleTheme(),x,y,forward and 0 or nil,forward and 1 or nil)
    end
    face:Refresh()
    return face
end

local function paint(panel)
    local face=panel.dial
    if not S.CircleEnabled() then face:Hide(); return end
    local x,y,source=S.ActiveMovement()
    face.out.name=source
    local moving=hasDirection(x,y)
    local show=T.char.circleAtRest or panel.editPreview or T.ArrangingPanels() or moving
    if face:IsShown()~=show then face:SetShown(show) end
    if not show then return end
    local fx,fy
    if moving and S.CentrePointer() then fx,fy=S.CameraFacingTarget(x,y,source) end
    render(face,S.CircleTheme(),x,y,fx,fy)
end

local function createDial(panel)
    panel.directionCircle=true
    panel.minZoom,panel.maxZoom=.5,2.5
    local face=faceFor(panel,size)
    panel.dial=face
    face:SetPoint("TOP",panel,"TOP",0,0); face:Hide()
    local elapsed=0
    panel:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=1/60 then
            elapsed=elapsed%(1/60)
            paint(panel)
        end
    end)
end

function T.SyncDirectionCircle()
    if editDial and editDial:IsVisible() then paint(editDial) end
    if live then
        live:SetShown(S.CircleEnabled() and not T.editingBlizzard or false)
        if live:IsShown() then paint(live) end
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
        T.PositionCluster(panel,size,size,homeX,homeY)
        if panel~=live then paint(panel) end
    end
    T.SyncDirectionCircle()
end

