local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local devices, configs, keys = {}, {}, {}
local selected=0
C_CVar={GetCVar=function() return tostring(selected) end,SetCVar=function(_,n) selected=n end}
C_GamePad={
    IsEnabled=function() return true end,
    GetAllDeviceIDs=function() local ids={}; for id in pairs(devices) do ids[#ids+1]=id end; return ids end,
    GetDeviceRawState=function(id) return devices[id] end,
    GetConfig=function(id) return configs[id.productID] end,
    SetConfig=function(c) configs[c.configID.productID]=c end, ApplyConfigs=function() end,
    GetDeviceMappedState=function(id) return devices[id] end,
    ButtonBindingToIndex=function(key) return ({PADDUP=0,PADDDOWN=1,PADDLEFT=2,PADDRIGHT=3})[key] end
}
function IsKeyDown(key, allowOverride) assert(allowOverride); return keys[key] end
local physical={vendorID=0x1532,productID=0x02eb,rawAxes={0,0},buttons={false,false,false,false}}
local analogue={vendorID=0x1209,productID=1,rawAxes={0,0}}
local digital={vendorID=0x1209,productID=11,rawAxes={.19,-.98}}
devices[4],devices[6]=physical,analogue
local T=scene:Load()
local S=T.StickAngle
T.db.followSynapse=false
T.db.wow.pad=false
S.Choose(true)
assert(selected==6 and not S.ClaimsArrows("wow",T.db.wow))
assert(configs[12].comment=="TartarusDeckFourWay/on")
TartarusDeckForwardRequest="1796043264:-109"
local function near(a,b) assert(a and math.abs(a-b)<.0001,tostring(a).." vs "..tostring(b)) end
-- Before the companion handoff a key-only reading is explicitly a preview.
keys.UP=true
local x,y,ox,oy,source=S.Directions()
assert(x==0 and y==1 and source=="preview")
local px,py=S.Rotate(0,1,-10.9); near(ox,px); near(oy,py)
physical.rawAxes={-.18,-.9}; analogue.rawAxes={0,-.92}
x,y,ox,oy,source=S.Directions(); assert(x==-.18 and y==.9 and ox==0 and oy==.92 and not source)
physical.rawAxes={0,0}
-- WoW clears the old SDL handle on hotplug. The real corrected device is authoritative.
devices[6]=nil; selected=0; devices[9]=digital; S.Scan()
assert(configs[12].comment=="TartarusDeckFourWay/active")
assert(selected==9 and S.FourWay() and S.Status()=="Using calibrated 4-way movement.")
assert(S.ClaimsArrows("wow",T.db.wow) and not S.ClaimsArrows("sweetie",T.db.sweetie))
x,y,ox,oy,source=S.Directions(); assert(x==0 and y==1 and ox==.19 and oy==.98 and source=="digital")
for _,prefix in ipairs({"","SHIFT-","CTRL-","ALT-","CTRL-SHIFT-","ALT-CTRL-SHIFT-"}) do
    for _,dir in ipairs(S.arrowKeys) do assert(T.DeckOverride(prefix..dir)=="TARTARUSDECK_FOURWAY") end
end
T.char.stickCircle="both"; T.LayoutDirectionCircle(false)
local panel=TartarusDeckStickCompass
local function tick() panel.scripts.OnUpdate(panel,.04) end
tick(); assert(panel.dial.out.text:GetText()=="Corrected  11°" and panel.dial.raw.text:GetText()=="Physical  0°")
T.char.hideCircleLabels=true; T.LayoutDirectionCircle(false); tick()
assert(panel.dial.raw.dot:IsVisible() and panel.dial.out.dot:IsVisible() and not panel.dial.out.text:IsVisible())
keys.RIGHT=true
x,y=S.Directions(); near(x,1/math.sqrt(2)); near(y,1/math.sqrt(2))
keys.UP,keys.RIGHT=nil,nil; physical.buttons[3]=true
x,y=S.Directions(); assert(x==-1 and y==0)
physical.buttons[3]=false; digital.rawAxes={0,0}; tick(); assert(not panel.dial:IsShown())
devices[4]=nil; S.Scan(); assert(S.ClaimsArrows("wow",T.db.wow) and selected==9)
keys.DOWN=true; digital.rawAxes={0,1}; tick(); assert(panel.dial:IsVisible())
assert(T.Select("sweetie",true)); assert(not S.ClaimsArrows("sweetie",T.db.sweetie) and configs[12].comment=="TartarusDeckFourWay/off")
assert(T.DeckOverride("UP")~="TARTARUSDECK_FOURWAY" and not S.CircleEnabled())
devices[4]=physical; assert(T.Select("wow",true)); S.Choose(false)
assert(selected==4 and not S.ClaimsArrows("wow",T.db.wow) and T.DeckOverride("UP")~="TARTARUSDECK_FOURWAY")
S.Choose(true); assert(selected==9 and configs[12].comment=="TartarusDeckFourWay/active")
devices[9]=nil; devices[7]=analogue; selected=0; S.Scan()
assert(selected==7 and not S.FourWay() and T.DeckOverride("UP")~="TARTARUSDECK_FOURWAY")
assert(TartarusDeckForwardRequest=="1796043264:-109")
-- A genuine external device selection must survive a rescan.
devices[21]={vendorID=8,productID=7};selected=21;S.Scan();assert(selected==21)
print("Saved calibration, hotplug, real and estimated directions, the HUD and exclusive four-way movement passed.")

