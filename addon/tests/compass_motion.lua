local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local S=T.StickAngle
local function near(a,b) assert(math.abs(a-b)<1e-6,("%f != %f"):format(a,b)) end
local function pos(region)
    local _,_,_,x,y=region:GetPoint(1)
    return x,y
end
local function uv(region) return table.concat(region.texCoord,",") end
local preview=S.CreateCirclePreview(UIParent,116)
assert(S.CircleBorder()=="none" and not S.SetCircleBorder("x"))
-- Old settings cannot switch on extra layers or change the response.
T.char.circleAnimation,T.char.circleColour,T.char.circleResponse="pulse","quadrant","fixed"
T.char.circleTheme="moonblade"
assert(S.CircleTheme().id=="chevron")
for _,theme in ipairs(S.CircleThemes) do
    preview:Refresh(theme.id,.2,0)
    local m=preview.out
    local softX,softY=pos(m.dot)
    local softSize=m.dot:GetWidth()
    preview:Refresh(theme.id,1,0)
    local fullX,fullY=pos(m.dot)
    near(fullY,0); near(softY,0)
    assert(fullX>25 and fullX+m.dot:GetWidth()*.5<58)
    near(softX,.2*fullX); near(softSize,m.dot:GetWidth())
    preview:Refresh(theme.id,0,0); assert(not m.dot:IsShown() and preview.restDot:IsShown())
    preview:Refresh(theme.id,1,1)
    local x,y=pos(m.dot)
    near(x,y); near(math.sqrt(x*x+y*y),fullX); near(m.dot:GetWidth(),softSize)
    assert(not m.ray and not m.text and not m.fx and not preview.Animate and not preview.raw)
end
for _,diameter in ipairs({38,58,116,290}) do
    local preview=S.CreateCirclePreview(UIParent,diameter)
    local radius
    for step=0,15 do
        local a=step*math.pi/8
        preview:Refresh("chevron",math.sin(a),math.cos(a))
        local x,y=pos(preview.out.dot)
        near(x,math.sin(a)*preview.reach); near(y,math.cos(a)*preview.reach)
        local extent=math.sqrt(x*x+y*y)+preview.out.dot:GetWidth()/2
        near(extent,diameter*.46)
        if radius then near(radius,extent) end
        radius=extent
    end
end
for guide,expected in pairs({cardinal="0,0.25,0.5,0.75",ring="0.25,0.5,0.75,1",eight="0.5,0.75,0.75,1"}) do
    assert(S.SetCircleBorder(guide) and S.CircleBorder()==guide and T.char.circleBorder==guide)
    for _,theme in ipairs(S.CircleThemes) do
        preview:Refresh(theme.id,.4,-.5)
        assert(preview.plate:IsShown()==(theme.id=="hairline"))
        if theme.id=="hairline" and guide=="ring" then
            assert(not preview.guides:IsShown())
        else
            assert(preview.guides:IsShown() and uv(preview.guides)==expected)
        end
    end
end
S.SetCircleDialOpacity(25); preview:Refresh("hairline")
near(preview.plate:GetAlpha(),.25)
S.SetCircleBorder("none"); preview:Refresh("lance")
assert(not preview.plate:IsShown() and not preview.guides:IsShown())
local thumbnail=S.CreateCirclePreview(UIParent,52,true)
thumbnail:Refresh("hairline")
assert(thumbnail.plate:IsShown() and thumbnail.plate:GetAlpha()==1)
-- Both rendering paths use the same routed direction and travel distance.
local value=.4
S.ActiveMovement=function() return value,0,"Corrected" end
S.SetCircleTheme("lance")
T.char.stickCircle="both";T.char.circleAtRest=true;T.LayoutDirectionCircle(false)
local hud=TartarusDeckStickCompass.dial
preview:Refresh("lance",value,0)
local hx,hy=pos(hud.out.dot); local sx,sy=pos(preview.out.dot);near(hx,sx);near(hy,sy)
value=0;TartarusDeckStickCompass.scripts.OnUpdate(TartarusDeckStickCompass,.03)
assert(hud.restDot:IsShown() and not hud.out.dot:IsShown())
value=.7;S.SetCircleTheme("chevron");S.SetCircleBorder("eight")
assert(hud.out.dot:IsVisible() and uv(hud.guides)=="0.5,0.75,0.75,1")
S.SetCircleBorder("none");assert(not T.char.circleBorder and not hud.guides:IsShown())
print("Travel, guide marks, neutral state, full-throw clearance and routed HUD parity passed.")
