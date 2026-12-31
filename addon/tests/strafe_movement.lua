local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local S=scene:Load().StickAngle
local now,reads,combat,mounted,swimming,gliding=10,0,false,false,false,false
local orbit=false
local settings={
    GamePadTankTurnSpeed=0, GamePadFaceMovementMaxAngle=135, GamePadFaceMovementMaxAngleCombat=180,
    GamePadBackPedalThreshold=.6, GamePadFaceMovementMount=1, GamePadFaceMovementSwimming=1,
    GamePadFaceMovementFreeFlying=1,
}
function GetTime() return now end
C_CVar={GetCVar=function(key) reads=reads+1; return settings[key] end}
function UnitAffectingCombat(unit) assert(unit=="player");return combat end
C_PlayerInfo={GetGlidingInfo=function() return gliding,true,0 end}
function IsMounted() return mounted end
function IsSwimming(unit) assert(unit=="player");return swimming end
function IsMouseButtonDown(button) assert(button=="LeftButton");return orbit end
function GetPlayerFacing() error("World north is irrelevant to this cue.") end
function UnitPosition() error("Do not derive camera yaw from travel.") end
local function change() now=now+.16 end
local function check(x,y,fx,fy,source)
    local ax,ay=S.CameraFacingTarget(x,y,source or "Corrected")
    if fx==nil then assert(ax==nil and ay==nil);return end
    assert(ax and math.abs(ax-fx)<.00001 and math.abs(ay-fy)<.00001)
end
local d=math.sqrt(.5)
-- Face the camera while strafing across the screen. The moving stick still has
-- its own bearing and these results do not depend on the player's world north.
for _,route in ipairs({"Physical","Corrected","Combined","Controller","4-way output"}) do
    check(-1,0,0,1,route)
    check(d,-d,0,1,route) -- at 135 degrees, only going past it turns the character
end
local nr=reads
check(0,0,nil);check(nil,nil,nil);check(0/0,1,nil)
check(-1,0,nil,nil,"4-way input");check(1,0,nil,nil,"Unavailable")
for i=1,120 do check(-1,0,0,1) end
assert(reads==nr)
check(0,-1,0,-1); check(.3,-.9,.3/math.sqrt(.9),-.9/math.sqrt(.9))
check(0,-.59,0,1); check(0,-.6,0,-1)
settings.GamePadFaceMovementMaxAngle=0; change()
check(-.1,0,-1,0); check(.1,.1,d,d); check(0,-.1,0,1)
settings.GamePadBackPedalThreshold=0; change()
check(0,-.1,0,-1)
settings.GamePadFaceMovementMaxAngle=135;settings.GamePadBackPedalThreshold=.6
combat=true;change();check(0,-1,0,1);check(-1,0,0,1)
mounted=true;swimming=true;gliding=true;change();check(0,-1,0,1)
combat=false; change();check(0,-1,0,-1)
settings.GamePadFaceMovementFreeFlying=0;change();check(-1,0,0,1)
gliding=false;mounted=false;change();check(-.3,0,-1,0)
swimming=false;mounted=true;change();check(.3,0,1,0)
settings.GamePadFaceMovementMount=0;change();check(.3,0,0,1)
mounted=false;settings.GamePadTankTurnSpeed=1;change();check(-1,0,nil)
settings.GamePadTankTurnSpeed=0;change();check(-1,0,0,1)
orbit=true;check(-1,0,nil);orbit=false;check(-1,0,0,1)
-- Missing or restricted state cannot yield a spurious camera-forward arrow.
settings.GamePadFaceMovementMaxAngle=nil;change();check(-1,0,nil)
settings.GamePadFaceMovementMaxAngle=135
local secret={};function issecretvalue(value) return rawequal(value,secret) end
settings.GamePadBackPedalThreshold=secret;change();check(-1,0,nil)
settings.GamePadBackPedalThreshold=.6;combat=secret;change();check(-1,0,nil)
combat=false;gliding=secret;change();check(-1,0,nil)
gliding=false;check(secret,.5,nil)
C_CVar.GetCVar=function() error("restricted") end;change();check(-1,0,nil)
print("Camera-relative gamepad movement targets, angle boundaries, combat, context, backpedal and hidden states passed.")
