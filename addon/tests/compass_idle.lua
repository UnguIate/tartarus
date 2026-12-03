local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local selected=4
local raw={vendorID=0x1532,productID=0x02eb,rawAxes={0,0}}
local state={sticks={{x=0,y=0,len=0}},buttons={false,false,false,false}}
local indices={PADDUP=0,PADDRIGHT=1,PADDDOWN=2,PADDLEFT=3}
local reads,lookups=0,0
C_CVar={GetCVar=function() return tostring(selected) end,SetCVar=function(_,id) selected=id end}
C_GamePad={
    IsEnabled=function()return true end,GetAllDeviceIDs=function()return {4} end,
    GetDeviceRawState=function(id) return id==4 and raw end,
    GetDeviceMappedState=function(id) assert(id==4);reads=reads+1;return state end,
    ButtonBindingToIndex=function(name) lookups=lookups+1;return indices[name] end,
    StickIndexToConfigName=function()return "Movement" end,
}
local T=scene:Load()
local S=T.StickAngle
T.db.wow.stickCorrection=false
T.char.stickCircle="corrected"
T.Refresh();S.SetCircleTheme("chevron")
local panel=TartarusDeckStickCompass
local function tick() panel.scripts.OnUpdate(panel,1/60) end
tick()
reads,lookups=0,0
for i=1,120 do tick() end
assert(reads==120 and lookups==0,("120 idle samples made %d mapped reads and %d static button lookups"):format(reads,lookups))
assert(not panel.dial:IsShown())
-- A hat movement still wakes the pointer on the very next sample and uses the
-- current WoW binding, even when that binding changes without a relayout.
function GetBindingAction(key) return key=="PADDLEFT" and "STRAFELEFT" or "" end
state.buttons[4]=true;tick();assert(panel.dial:IsShown() and panel.dial.out.nx==-1)
function GetBindingAction() return "ACTIONBUTTON1" end
tick();assert(not panel.dial:IsShown())
print("120 idle compass samples reuse mapped input and static hat indices without delaying movement changes.")
