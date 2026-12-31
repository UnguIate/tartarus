local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local S=T.StickAngle
local function near(x,y) assert(math.abs(x-y)<.00001,tostring(x).." vs "..tostring(y)) end
local function center(saved)
    return saved.x+58*saved.scale,saved.y-58*saved.scale
end

-- A saved appearance may precede a direction mode or even the first live frame.
assert(S.CircleTheme().id=="chevron" and S.CircleScale()==1 and not TartarusDeckStickCompass)
assert(S.SetCircleScale(1.5) and not TartarusDeckStickCompass)
near(S.CircleScale(),1.5)
local saved=T.char.clusterLayout.StickCompass
local x,y=center(saved); near(x,115+58); near(y,-45-58)
assert(not S.SetCircleScale(0/0) and S.CircleScale()==1.5)
S.SetCircleScale(5); near(S.CircleScale(),2.5)
local xx,yy=center(saved); near(x,xx); near(y,yy)
S.SetCircleScale(.25); near(S.CircleScale(),.5)
xx,yy=center(saved); near(x,xx); near(y,yy)
assert(not S.SetCircleTheme("missing") and S.CircleTheme().id=="chevron")
local small=S.CreateCirclePreview(UIParent,42)
local large=S.CreateCirclePreview(UIParent,142)
assert(not small.scripts.OnUpdate and not small.raw and not large.out.text)
local nodes=#scene.nodes
local visited={}
assert(#S.CircleThemes==3)
for _,theme in ipairs(S.CircleThemes) do
    assert(S.SetCircleTheme(theme.id))
    small:Refresh(theme.id); large:Refresh(theme.id)
    local key=theme.tile and table.concat(small.plate.texCoord,",") or tostring(theme.arrow)
    assert(not visited[key]); visited[key]=true
    assert(small.theme==theme and S.CircleTheme()==theme)
    assert(small.plate.texture:match("CompassFaces$") and small.out.dot.texture:match("CompassArrowheads$"))
    local m,other=small.out,large.out
    near(m.dot:GetWidth()/other.dot:GetWidth(),42/142)
    local _,_,_,sx,sy=m.dot:GetPoint(1)
    local _,_,_,lx,ly=other.dot:GetPoint(1)
    near(sx,lx*42/142); near(sy,ly*42/142)
    for corner=1,8,2 do
        assert(math.abs(m.dot.texCoord[corner]-theme.u)<=.125)
        assert(math.abs(m.dot.texCoord[corner+1]-theme.v)<=.25)
    end
end
assert(#scene.nodes==nodes)
T.char.stickCircle="both"; T.char.circleAtRest=true; T.LayoutDirectionCircle(false)
local panel=TartarusDeckStickCompass
assert(panel.dial.theme.id=="hairline")
near(panel.zoom,.5)
local beforeX=panel.layoutX+58*panel.zoom
local beforeY=panel.layoutY-58*panel.zoom
assert(S.SetCircleScale(1.25))
near(panel.layoutX+58*panel.zoom,beforeX);near(panel.layoutY-58*panel.zoom,beforeY)
assert(S.SetCircleTheme("lance") and panel.dial.theme.id=="lance")
local sizeLimit=.5
local combat=InCombatLockdown; function InCombatLockdown() return true end
assert(not S.SetCircleScale(sizeLimit) and S.CircleScale()==1.25)
InCombatLockdown=combat
local a,b
S.ActiveMovement=function() return a,b,"Corrected" end
local mark=panel.dial.out
for _,pair in ipairs({{0,1},{1,0},{0,-1},{-1,0},{-.707,.707}}) do
    a,b=pair[1],pair[2]; panel.scripts.OnUpdate(panel,1/60)
    local _,_,_,ox,oy=mark.dot:GetPoint(1); near(ox,panel.dial.reach*a); near(oy,panel.dial.reach*b)
    -- Upward source artwork must be sampled from the reported screen direction.
    local uv=mark.dot.texCoord
    local u=(uv[1]+uv[7])/2; local v=(uv[2]+uv[8])/2
    local ix=(uv[5]-uv[1])/2;local iy=(uv[3]-uv[1])/2
    local jx=(uv[6]-uv[2])/2;local jy=(uv[4]-uv[2])/2
    near(u+a*ix-b*iy,panel.dial.theme.u)
    assert(v+a*jx-b*jy<v)
end
assert(S.SetCircleTheme("chevron") and not T.char.circleTheme)
print("Three compass styles, filtered pointer coordinates, preview reuse and center-preserving sizing passed.")

