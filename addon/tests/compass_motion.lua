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
assert(S.CircleResponse()=="fixed" and S.CircleBorder()=="original" and S.CircleAnimation()=="off")
assert(not S.SetCircleAnimation("spin") and not S.SetCircleResponse("large") and not S.SetCircleBorder("x"))
for _,id in ipairs({"moonblade","needle","chevron","kite","lance"}) do
    for _,response in ipairs({"fixed","scale","travel"}) do
        S.SetCircleResponse(response)
        preview:Refresh(id,.2,0)
        local m=preview.out
        local softX,softY=pos(m.dot)
        local softSize=m.dot:GetWidth()
        preview:Refresh(id,1,0)
        local fullX,fullY=pos(m.dot)
        near(fullY,0); near(softY,0)
        if response=="travel" then
            assert(fullX>25 and fullX+m.dot:GetWidth()*.5<58)
            near(softX,.2*fullX); near(softSize,m.dot:GetWidth())
        else
            near(fullX,0); near(softX,0)
            if response=="fixed" then near(softSize,m.dot:GetWidth())
            else assert(softSize<m.dot:GetWidth()*.5) end
        end
        preview:Refresh(id,0,0); assert(not m.dot:IsShown() and preview.restDot:IsShown())
        preview:Refresh(id,1,1)
        local x,y=pos(m.dot)
        near(x,y); near(math.sqrt(x*x+y*y),fullX); near(m.dot:GetWidth(),response=="scale" and 90 or softSize)
    end
end
for _,diameter in ipairs({38,58,116,290}) do
    preview:SetSize(diameter,diameter)
    local radius
    for step=0,15 do
        local a=step*math.pi/8
        preview:Refresh("clean",math.sin(a),math.cos(a))
        local x,y=pos(preview.out.dot)
        near(x,math.sin(a)*preview.reach); near(y,math.cos(a)*preview.reach)
        local extent=math.sqrt(x*x+y*y)+preview.raw.dot:GetWidth()/2
        near(extent,diameter*.46)
        if radius then near(radius,extent) end
        radius=extent
    end
end
for guide,expected in pairs({cardinal="0,0.25,0.5,0.75",ring="0.25,0.5,0.75,1",eight="0.5,0.75,0.75,1"}) do
    assert(S.SetCircleBorder(guide) and S.CircleBorder()==guide and T.char.circleBorder==guide)
    for _,theme in ipairs(S.CircleThemes) do
        preview:Refresh(theme.id,.4,-.5)
        assert(preview.plate:IsShown() and uv(preview.plate)==expected)
    end
end
assert(S.CircleRays() and not S.SetCircleRays("off"))
preview:Refresh("clean",.2,.7)
local px,py=pos(preview.out.dot)
local marker=uv(preview.out.dot)
assert(preview.raw.ray:IsShown() and preview.out.ray:IsShown())
assert(S.SetCircleRays(false) and not S.CircleRays() and T.char.hideCircleRays)
preview:Refresh("clean",.2,.7)
local mx,my=pos(preview.out.dot);near(mx,px);near(my,py)
assert(not preview.raw.ray:IsShown() and not preview.out.ray:IsShown() and preview.raw.dot:IsShown() and uv(preview.out.dot)==marker)
preview:Refresh("clean",.7,.2)
mx,my=pos(preview.out.dot);near(mx,py);near(my,px)
assert(uv(preview.out.dot)~=marker and preview.plate:IsShown())
assert(S.SetCircleRays(true) and S.CircleRays() and not T.char.hideCircleRays)
preview:Refresh("chevron",.7,.2);assert(not preview.raw.ray:IsShown() and not preview.out.ray:IsShown())
S.SetCircleDialOpacity(25); preview:Refresh("needle"); near(preview.plate:GetAlpha(),.25)
S.SetCircleBorder("none"); preview:Refresh("ranger"); assert(not preview.plate:IsShown())
assert(preview.out.dot:IsShown() and preview.raw.ray:IsShown())
preview.gallerySwatch=true; preview:Refresh("ranger"); assert(preview.plate:IsShown() and preview.plate:GetAlpha()==1)
S.SetCircleAnimation("pulse");preview:Refresh("needle",.3,.6)
assert(not preview.out.fx and preview.response=="fixed")
local thumbnail=S.CreateCirclePreview(UIParent,52,true)
thumbnail:Refresh("needle"); thumbnail:Animate(.5)
assert(not thumbnail.raw.fx and not thumbnail.out.fx and thumbnail.response=="fixed")
near(preview.out.dot:GetWidth(),90*preview:GetWidth()/116)
preview.gallerySwatch=nil; preview:Refresh("ranger"); assert(not preview.plate:IsShown())

S.SetCircleResponse("fixed"); S.SetCircleAnimation("pulse")
preview:Refresh("chevron",.4,.6,0)
local m=preview.out
local fx=m.fx
assert(fx:IsVisible() and fx.blend=="ADD" and fx.texture==m.dot.texture and uv(fx)==uv(m.dot))
local baseWidth=m.dot:GetWidth()
local x,y=pos(m.dot)
local low=fx:GetWidth()
preview:Animate(1.2); assert(fx:GetWidth()>low and fx:GetAlpha()>.24)
near(m.dot:GetWidth(),baseWidth); local px,py=pos(m.dot);near(px,x);near(py,y)
preview:Refresh("chevron",0,0); assert(not fx:IsShown())
S.SetCircleAnimation("shimmer")
preview:Refresh("chevron",0,1,.2)
local _,first=pos(fx)
assert(fx:IsShown() and fx.texture:match("CompassFaces$") and uv(fx)=="0,0.25,0.75,1")
preview:Animate(.7);local gx,gy=pos(fx); near(gx,0); assert(gy>first)
preview:Animate(.8);assert(not fx:IsShown() and m.dot:IsShown())
preview:Refresh("clean",.8,.3,.5,"physical")
assert(not m.fx:IsShown() and preview.raw.fx:IsShown() and not preview.out.dot:IsShown())
near(preview.raw.dx,.8*preview.reach)
preview:Refresh("clean",.8,.3,.5,"corrected");assert(m.fx:IsShown() and not preview.raw.dot:IsShown())
S.SetCircleAnimation("off");preview:Refresh("clean",.8,.3)
assert(not m.fx:IsShown() and not preview.raw.fx:IsShown())

-- Both rendering paths use the same magnitude and motion, while input always
-- comes from the actual routed controller on the HUD.
local value=.4
S.ActiveMovement=function() return value,0,"Corrected" end
S.SetCircleTheme("needle"); S.SetCircleResponse("travel"); S.SetCircleAnimation("pulse")
T.char.stickCircle="both";T.char.circleAtRest=true;T.LayoutDirectionCircle(false)
local hud=TartarusDeckStickCompass.dial
preview:SetSize(116,116);preview:Refresh("needle",value,0)
local hx,hy=pos(hud.out.dot); local sx,sy=pos(preview.out.dot);near(hx,sx);near(hy,sy)
value=0;TartarusDeckStickCompass.scripts.OnUpdate(TartarusDeckStickCompass,.03)
assert(hud.restDot:IsShown() and not hud.out.fx:IsShown())
S.Directions=function() return .3,.1,-.3,.1 end
S.SetCircleTheme("clean"); S.SetCircleBorder("ring")
assert(hud.raw.ray:IsVisible() and hud.out.ray:IsVisible() and uv(hud.plate)=="0.25,0.5,0.75,1")
S.SetCircleRays(false)
assert(not hud.raw.ray:IsVisible() and not hud.out.ray:IsVisible() and hud.out.dot:IsVisible() and hud.raw.dot:IsVisible())
value=.7;S.SetCircleTheme("chevron");S.SetCircleBorder("eight")
assert(hud.out.dot:IsVisible() and not hud.out.ray:IsVisible() and uv(hud.plate)=="0.5,0.75,0.75,1")
S.SetCircleRays(true);assert(not hud.out.ray:IsVisible() and not T.char.hideCircleRays)
S.SetCircleResponse("fixed");S.SetCircleBorder("original");S.SetCircleAnimation("off")
assert(not T.char.circleResponse and not T.char.circleBorder and not T.char.circleAnimation)
print("Compass travel, scaling, border references, motion, neutral state, full-throw clearance and routed HUD parity passed.")
