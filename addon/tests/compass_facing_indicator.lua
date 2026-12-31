local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local S=T.StickAngle
local x,y,heading=1,0,0
local cameraFacingTarget=S.CameraFacingTarget
local facingReads=0
local input,fx,fy="Corrected",0,1
S.ActiveMovement=function() return x,y,input end
S.Directions=function() return -x,y,x,y,"corrected" end
S.CameraFacingTarget=function(ax,ay,source)
    facingReads=facingReads+1
    -- This layer must pass the selected game input, even on a rotated physical dial.
    assert(ax==x and ay==y and source==input)
    if input=="Corrected" and (x~=0 or y~=0) then return fx,fy end
end
local worldReads=0
function GetPlayerFacing() worldReads=worldReads+1; return heading end
function UnitPosition() error("A facing indicator must never sample travel") end
T.char.stickCircle="corrected"
assert(S.SetCircleTheme("chevron"))
T.LayoutDirectionCircle(false)
local hud=TartarusDeckStickCompass
local dial=hud.dial
local function tick() hud.scripts.OnUpdate(hud,1/60) end
local function near(a,b) assert(math.abs(a-b)<.00001) end
local function centred(texture)
    local _,_,_,cx,cy=texture:GetPoint(1)
    near(cx,0); near(cy,0)
end
local function pointerFacing(texture,fx,fy)
    local uv={texture:GetTexCoord()}
    near((uv[3]-uv[1])/(2*.35/4),fx)
    near((uv[5]-uv[1])/(2*.35/4),fy)
end
tick()
assert(not dial.facingPointer:IsShown() and not dial.rimTick and facingReads==0)
local travel=dial.out.dx
assert(travel>0)
S.SetCentrePointer(true)
local pointer=assert(dial.facingPointer)
assert(pointer:IsVisible() and not dial.out.text and S.CentrePointer())
-- The centre always uses the chevron, including for characters with old rim
-- and shape settings and with a different movement pointer selected.
T.char.circleStrafeStyle="lance"
for _,saved in ipairs({true,"centre","rim"}) do
    T.char.circleStrafeCue=saved
    for _,theme in ipairs(S.CircleThemes) do
        assert(S.SetCircleTheme(theme.id))
        assert(S.CentrePointer() and pointer:IsVisible() and not dial.rimTick)
        pointerFacing(pointer,0,1);centred(pointer)
        local uv={pointer:GetTexCoord()}
        near((uv[1]+uv[7])/2,1.5/4)
        near((uv[2]+uv[8])/2,1.5/2)
        assert(S.CircleTheme()==theme and dial.out.dx==travel and dial.out.nx==1)
    end
end
-- A camera-forward left strafe looks the same at every world bearing.
x=-1
for _,angle in ipairs({0,math.pi/2,math.pi,math.pi*1.5}) do
    heading=angle; tick()
    pointerFacing(pointer,0,1); centred(pointer)
    near(dial.out.dx,-travel)
end
assert(worldReads==0)
fx,fy=0,-1; x=.25; tick()
pointerFacing(pointer,0,-1); centred(pointer)
near(dial.out.dx,travel*.25)
T.char.stickCircle="physical"; T.db.wow.circleRotated=true; tick()
assert(pointer:IsVisible() and not dial.raw)
x,y=0,0; tick(); assert(not dial:IsVisible())
local reads=facingReads
tick(); assert(facingReads==reads)
T.char.circleAtRest=true; tick()
assert(dial:IsVisible() and not pointer:IsShown() and not dial.out.dot:IsVisible() and facingReads==reads)
x,y=1,0; fx,fy=1,0; tick(); pointerFacing(pointer,1,0)
input="4-way input"; tick(); assert(not pointer:IsShown())
input="Corrected"; tick(); assert(pointer:IsVisible())
local preview=S.CreateCirclePreview(UIParent,100)
reads=facingReads
preview:Refresh("chevron",1,0)
assert(preview.facingPointer:IsVisible() and facingReads==reads)
pointerFacing(preview.facingPointer,0,1); centred(preview.facingPointer)
S.SetCentrePointer(false)
assert(not S.CentrePointer() and not T.char.circleStrafeCue and not pointer:IsShown())
x,y=1,0; tick(); assert(facingReads==reads)

-- Exercise the full path from the player's actual 135/180 policy to both HUD
-- markers. Turning north/east/south/west must never rotate a left-strafe target.
S.CameraFacingTarget=cameraFacingTarget
local now,combat=10,false
function GetTime() return now end
function UnitAffectingCombat() return combat end
function IsSwimming() return false end
function IsMounted() return false end
function IsMouseButtonDown() return false end
C_PlayerInfo={GetGlidingInfo=function() return false,false,0 end}
local cv={GamePadTankTurnSpeed="0",GamePadFaceMovementMaxAngle="135",
    GamePadFaceMovementMaxAngleCombat="180",GamePadBackPedalThreshold="0.6"}
C_CVar={GetCVar=function(key) return cv[key] end}
assert(S.SetCircleTheme("chevron"))
x,y=-1,0
S.SetCentrePointer(true)
for _,world in ipairs({0,math.pi/2,math.pi,math.pi*1.5}) do
    now,heading=now+1,world
    tick()
    near(dial.out.nx,-1); near(dial.out.ny,0); near(dial.out.dx,-travel)
    pointerFacing(pointer,0,1)
end
-- The combat setting changes the facing target even with identical stick input.
x,y=0,-1; now=now+1; tick(); pointerFacing(pointer,0,-1)
combat=true; now=now+1; tick(); pointerFacing(pointer,0,1)
near(dial.out.ny,-1)
assert(worldReads==0)
print("Camera-forward strafe, selected game input, centre chevron, rest, combat and legacy settings passed.")
