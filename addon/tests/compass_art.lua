local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local S=T.StickAngle
local function near(x,y) assert(math.abs(x-y)<.00001,tostring(x).." vs "..tostring(y)) end
local function center(saved)
    return saved.x+58*saved.scale,saved.y-58*saved.scale
end

-- A saved appearance may precede a direction mode or even the first live frame.
assert(S.CircleTheme().id=="clean" and S.CircleScale()==1 and not TartarusDeckStickCompass)
assert(S.SetCircleScale(1.5) and not TartarusDeckStickCompass)
near(S.CircleScale(),1.5)
local saved=T.char.clusterLayout.StickCompass
local x,y=center(saved); near(x,115+58); near(y,-45-58)
assert(not S.SetCircleScale(0/0) and S.CircleScale()==1.5)
S.SetCircleScale(5); near(S.CircleScale(),2.5)
local xx,yy=center(saved); near(x,xx); near(y,yy)
S.SetCircleScale(.25); near(S.CircleScale(),.5)
xx,yy=center(saved); near(x,xx); near(y,yy)
assert(not S.SetCircleTheme("missing") and S.CircleTheme().id=="clean")
local small=S.CreateCirclePreview(UIParent,42)
local large=S.CreateCirclePreview(UIParent,142)
assert(not small.scripts.OnUpdate and not small.raw.text and not large.out.text)
local nodes=#scene.nodes
local visited={}
for _,theme in ipairs(S.CircleThemes) do
    assert(S.SetCircleTheme(theme.id))
    small:Refresh(theme.id); large:Refresh(theme.id)
    local key=theme.pointerOnly and ("arrow"..theme.arrow) or table.concat(small.plate.texCoord,",")
    assert(not visited[key]); visited[key]=true
    assert(small.theme==theme and S.CircleTheme()==theme)
    assert(small.plate.texture:match("CompassFaces$") and small.out.dot.texture:match(theme.pointerOnly and "CompassArrowheads$" or "CompassPointers$"))
    for i,m in ipairs(small.markers) do
        local other=large.markers[i]
        near(m.dot:GetWidth()/other.dot:GetWidth(),42/142)
        local _,_,_,sx,sy=m.dot:GetPoint(1)
        local _,_,_,lx,ly=other.dot:GetPoint(1)
        near(sx,lx*42/142); near(sy,ly*42/142)
        if m.dot:IsShown() then
            local width=theme.pointerOnly and .25 or .125
            local height=theme.pointerOnly and .5 or .25
            for corner=1,8,2 do
                assert(math.abs(m.dot.texCoord[corner]-m.u)<=width/2)
                assert(math.abs(m.dot.texCoord[corner+1]-m.v)<=height/2)
            end
        end
    end
end
assert(#scene.nodes==nodes)
T.char.stickCircle="both"; T.char.circleAtRest=true; T.LayoutDirectionCircle(false)
local panel=TartarusDeckStickCompass
assert(panel.dial.theme.id=="lance")
near(panel.zoom,.5)
local beforeX=panel.layoutX+58*panel.zoom
local beforeY=panel.layoutY-58*panel.zoom
assert(S.SetCircleScale(1.25))
near(panel.layoutX+58*panel.zoom,beforeX);near(panel.layoutY-58*panel.zoom,beforeY)
assert(S.SetCircleTheme("grove") and panel.dial.theme.id=="grove")
local sizeLimit=.5
local combat=InCombatLockdown; function InCombatLockdown() return true end
assert(not S.SetCircleScale(sizeLimit) and S.CircleScale()==1.25)
InCombatLockdown=combat
local a,b
S.Directions=function() return 0,1,a,b end
local mark=panel.dial.out
for _,pair in ipairs({{0,1},{1,0},{0,-1},{-1,0},{-.707,.707}}) do
    a,b=pair[1],pair[2]; panel.scripts.OnUpdate(panel,1/60)
    local _,_,_,ox,oy=mark.dot:GetPoint(1); near(ox,panel.dial.reach*a); near(oy,panel.dial.reach*b)
    -- Upward source artwork must be sampled from the reported screen direction.
    local uv=mark.dot.texCoord
    local u=(uv[1]+uv[7])/2; local v=(uv[2]+uv[8])/2
    local ix=(uv[5]-uv[1])/2;local iy=(uv[3]-uv[1])/2
    local jx=(uv[6]-uv[2])/2;local jy=(uv[4]-uv[2])/2
    near(u+a*ix-b*iy,(mark.face.theme.tile+.5)/8)
    assert(v+a*jx-b*jy<v)
end
assert(S.SetCircleTheme("clean") and not T.char.circleTheme)
print("Eight compass faces, filtered pointer coordinates, preview reuse and center-preserving sizing passed.")

