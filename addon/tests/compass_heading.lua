local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local selected,raw,out=0,4,6
local devices,maps,keys={},{},{}
C_CVar={GetCVar=function() return tostring(selected) end,SetCVar=function(_,v) selected=v end}
C_GamePad={
    IsEnabled=function() return true end,GetCombinedDeviceID=function() return 90 end,
    GetAllDeviceIDs=function() return {4,6,24,90} end,
    GetDeviceRawState=function(id) return devices[id] end,
    GetDeviceMappedState=function(id) return maps[id] end,
    StickIndexToConfigName=function(i) return i==1 and "Movement" or "Camera" end,
}
function IsKeyDown(key) return keys[key] end
devices[raw]={vendorID=0x1532,productID=0x02eb,rawAxes={-.6,-.3}}
devices[out]={vendorID=0x1209,productID=1,rawAxes={.4,-.8}}
devices[24]={vendorID=3,productID=1,rawAxes={0,0}}
local T=scene:Load()
local S=T.StickAngle
S.Choose(true)
T.char.stickCircle="both"; T.char.circleAtRest=true
assert(S.SetCircleTheme("moonblade")); T.LayoutDirectionCircle(false)
local panel=TartarusDeckStickCompass
local f=panel.dial
local function tick() panel.scripts.OnUpdate(panel,.022) end
local function near(a,b) assert(math.abs(a-b)<.00001) end
local function points(x,y,label)
    tick();assert(f.out.dot:IsVisible() and not f.raw.dot:IsVisible() and not f.out.ray:IsShown())
    assert(not f.raw.text:IsVisible() and f.out.text:IsVisible() and f.out.name==label)
    local _,_,_,px,py=f.out.dot:GetPoint(1)
    near(px,0); near(py,0)
    local length=math.sqrt(x*x+y*y)
    near(f.out.nx,x/length); near(f.out.ny,y/length)
end
-- A read from the movement stick follows the selected endpoint even when the
-- player's comparison preference is Physical, and the other endpoint diverges.
T.char.stickCircle="physical"
points(.4,.8,"Corrected")
T.db.wow.circleRotated=true; S.Choose(false);points(-.6,.3,"Physical")
maps[raw]={stickCount=2,sticks={{x=-.2,y=-.1,len=.23},{x=.55,y=.24,len=.6}}}
points(.55,.24,"Physical")
maps[raw].sticks[2].len=0; tick()
assert(not f.out.dot:IsShown() and f.restDot:IsVisible())
-- A single nonzero Movement step must wake even a hidden compass. WoW can
-- also return cached coordinates with len=0 when its mapped stick is neutral.
T.char.circleAtRest=nil;tick();assert(not f:IsVisible())
local movement=maps[raw].sticks[2]
local step=1/32767
movement.x,movement.y,movement.len=0,-step,step
points(0,-step,"Physical");assert(not f.restDot:IsShown())
movement.x,movement.y,movement.len=.12,0,.12
points(.12,0,"Physical")
movement.x,movement.y,movement.len=-step,0,step
points(-step,0,"Physical")
movement.len=0;tick();assert(not f:IsVisible())
T.char.circleAtRest=true;tick();assert(f.restDot:IsVisible() and not f.out.dot:IsVisible())
S.Choose(true)
devices[out].productID=11; S.Scan();points(.4,.8,"Corrected")
devices[raw].rawAxes={0,0};devices[out].rawAxes={0,0}
keys.UP=true;TartarusDeckForwardRequest="1700000000:-109"
devices[out].productID=1;S.Scan()
local _,_,_,_,source=S.Directions();assert(source=="preview")
tick();assert(not f.out.dot:IsShown() and f.out.name=="Corrected")
-- A combined or third controller selection is labelled and read directly. An
-- unavailable sample can never show a bearing from a different controller.
selected=0;maps[90]={sticks={{},{x=0,y=-.7,len=.7}}}
points(0,-.7,"Combined")
selected=24;maps[24]={sticks={{},{x=1,y=0,len=1}}}
points(1,0,"Controller")
maps[24]=nil;tick();assert(not f.out.dot:IsVisible() and f.out.name=="Unavailable" and not f.restDot:IsVisible())
local gallery=S.CreateCirclePreview(UIParent,100)
gallery:Refresh("chevron",step,0)
assert(gallery.out.dot:IsVisible() and not gallery.restDot:IsShown())
local function rgb(mark)
    return table.concat(mark.ink,",")
end
assert(S.CircleColour()=="fixed" and S.SetCircleColour("quadrant") and not S.SetCircleColour("x"))
local function directionColour(x,y)
    gallery:Refresh("wayfinder",x,y)
    assert(not gallery.raw.dot:IsShown() and not gallery.plate:IsShown())
    return rgb(gallery.out)
end
local forward,side,back=directionColour(0,1),directionColour(1,0),directionColour(0,-1)
assert(forward~=side and back~=side and forward~=back)
for _,sign in ipairs({-1,1}) do
    assert(directionColour(sign,0)==side)
    assert(directionColour(sign*.8,.6)==side and directionColour(sign*.8,-.6)==side)
    assert(directionColour(sign*.6,.8)==forward and directionColour(sign*.6,-.8)==back)
    assert(directionColour(sign*.5,.5)==forward and directionColour(sign*.5,-.5)==back)
end
gallery:Refresh("clean",0,1);local blue=rgb(gallery.raw)
gallery:Refresh("clean",1,0);assert(rgb(gallery.raw)==blue)
assert(S.SetCircleColour("fixed") and not T.char.circleColour)
gallery:Refresh("moonblade",1,0);local fixed=rgb(gallery.out)
gallery:Refresh("moonblade",0,1);assert(rgb(gallery.out)==fixed)
gallery:Refresh("moonblade",0,0);assert(not gallery.out.dot:IsShown() and gallery.restDot:IsVisible())
for _,id in ipairs({"moonblade","wayfinder","soulshard","wisp"}) do
    assert(S.CircleUsesSingle(id))
    gallery:Refresh(id)
    assert(gallery.plate:IsShown()==(id=="wisp") and gallery.out.dot:GetWidth()>70)
end
assert(not S.CircleUsesSingle("arcane") and not S.CircleUsesSingle("invalid"))
for _,alpha in ipairs({100,75,50,25,0}) do
    assert(S.SetCircleDialOpacity(alpha) and S.CircleDialOpacity()==alpha)
    gallery:Refresh("wisp");near(gallery.plate:GetAlpha(),alpha/100);near(gallery.out.dot:GetAlpha(),1)
end
assert(not S.SetCircleDialOpacity(24) and S.CircleDialOpacity()==0)
assert(S.SetCircleDialOpacity(100) and not T.char.circleDialOpacity)
print("Active movement source, neutral/deadzone, combined, four-way, borderless pointers, direction colours and dial opacity passed.")

