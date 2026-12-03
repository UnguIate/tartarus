-- A travelling Chevron with its idle state hidden.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local selected,enabled=0,true
local devices,keys,bindings,configs={},{},{},{}
local reconcile,health,now,combat=nil,nil,0,false
C_Timer={NewTicker=function(interval,fn)
    if interval==1 then reconcile=fn else health=fn end
    return {Cancel=function() if interval~=1 then health=nil end end}
end,After=function(_,fn) fn() end}
C_CVar={GetCVar=function() return selected end,SetCVar=function(_,v) selected=v end}
C_GamePad={
    IsEnabled=function() return enabled end,
    GetAllDeviceIDs=function() local ids={}; for id in pairs(devices) do ids[#ids+1]=id end; return ids end,
    GetCombinedDeviceID=function() return 99 end,
    GetDeviceRawState=function(id) return devices[id] end,
    GetDeviceMappedState=function(id) return devices[id] and devices[id].mapped end,
    StickIndexToConfigName=function(i) return i==0 and "Movement" end,
    ButtonBindingToIndex=function(key) return ({PADDUP=0,PADDDOWN=1,PADDLEFT=2,PADDRIGHT=3})[key] end,
    GetConfig=function(id) return configs[id.productID] end,
    SetConfig=function(cfg) configs[cfg.configID.productID]=cfg end,
    ApplyConfigs=function() end,
}
function IsKeyDown(key,physical) assert(physical); return keys[key] end
function GetBindingAction(key) return bindings[key] or "" end
function GetTime() return now end
function InCombatLockdown() return combat end
local raw={vendorID=0x1532,productID=0x2eb,rawAxes={0,0},mapped={buttons={false,false,false,false}}}
local movement={x=0,y=0,len=0}
local out={vendorID=0x1209,productID=1,rawAxes={0,0},mapped={sticks={movement}}}
devices[4],devices[7]=raw,out
local T=scene:Load()
local S=T.StickAngle
T.db.followSynapse=false
S.Choose(true)
assert(selected==7 and configs[12].comment=="TartarusDeckFourWay/on")
T.char.stickCircle="corrected"; T.char.circleAtRest=nil
S.SetCircleTheme("chevron"); S.SetCircleResponse("travel")
T.LayoutDirectionCircle(false)
local panel=TartarusDeckStickCompass
local face=panel.dial
local function tick() panel.scripts.OnUpdate(panel,.04) end
local function expect(x,y,name)
    tick()
    assert(face:IsVisible() and face.out.dot:IsVisible(),name)
    assert(math.abs(face.out.nx-x)<.001 and math.abs(face.out.ny-y)<.001,name)
    assert(face.out.name==name,face.out.name)
    if S.CircleTheme().id=="chevron" then
        local _,_,_,ox,oy=face.out.dot:GetPoint(1)
        assert(ox*x+oy*y>0,"Travel must move the arrow toward its bearing")
    end
end
local function idle() tick();assert(not face:IsVisible(),"hide at rest") end
idle()
bindings.UP="MOVEFORWARD";keys.UP=true
expect(0,1,"4-way input")
-- The actual binding of a keyboard arrow determines whether it denotes movement.
bindings.UP="OPENALLBAGS"; idle()
bindings.UP="MOVEFORWARD"
keys.UP=nil; keys.LEFT=true;bindings.LEFT="TURNLEFT";expect(-1,0,"4-way input")
keys.LEFT=nil; keys.RIGHT=true;bindings.RIGHT="TURNRIGHT";expect(1,0,"4-way input")
keys.RIGHT=nil;keys.UP=true
for _,angle in ipairs({false,"42:-109"}) do
    TartarusDeckForwardRequest=angle or nil
    for _,mode in ipairs({"corrected","both"}) do
        T.char.stickCircle=mode; S.SetCircleTheme("clean"); T.SyncDirectionCircle()
        expect(0,1,"4-way input")
        assert(face.raw.dot:IsVisible()==(mode=="both"))
        keys.UP=nil;idle();keys.UP=true
    end
end
S.SetCircleTheme("chevron")
-- A controller-hat movement binding is visible even before the helper changes product.
keys.UP=nil;raw.mapped.buttons[3]=true;bindings.PADDLEFT="STRAFELEFT"
expect(-1,0,"4-way input")
bindings.PADDLEFT="ACTIONBUTTON2";idle();raw.mapped.buttons[3]=false
-- WoW reuses an existing runtime ID during the Synapse handoff, with no device event.
out.productID=11;out.rawAxes={.2,-.98}; assert(reconcile);reconcile()
assert(S.FourWay() and selected==7 and configs[12].comment=="TartarusDeckFourWay/active")
local length=math.sqrt(.2*.2+.98*.98)
expect(.2/length,.98/length,"4-way output")
-- If the mapped axis is active it is authoritative; the raw stick and arrows disagree.
movement.x,movement.y,movement.len=-1,0,1; keys.UP=true
expect(-1,0,"Corrected")
movement.x,movement.y,movement.len=0,0,0;out.rawAxes={0,0}
raw.mapped.buttons[4]=true
expect(1/math.sqrt(2),1/math.sqrt(2),"4-way input")
raw.mapped.buttons[4]=false;keys.UP=nil;idle()
-- A healthy centred device keeps its route. A genuinely silent device falls
-- back to keyboard movement out of combat; a working sample and release restore
-- the calibrated route without rewriting overrides repeatedly during the hold.
local function poll(seconds) now=now+seconds; assert(health)() end
poll(2);assert(S.ClaimsArrows("wow",T.db.wow))
keys.UP=true;combat=true;poll(.1);poll(1);assert(selected==7 and S.ClaimsArrows("wow",T.db.wow))
combat=false;poll(.1);poll(.31)
assert(selected==4 and S.ArrowMode("wow",T.db.wow)=="keys" and T.DeckOverride("UP")=="MOVEFORWARD")
assert(T.DeckOverride("CTRL-LEFT")=="STRAFELEFT" and configs[12].comment=="TartarusDeckFourWay/on")
expect(0,1,"4-way input")
out.rawAxes={.2,-.98};poll(.1);assert(selected==4)
keys.UP=nil;out.rawAxes={0,0};poll(.1)
assert(selected==7 and T.DeckOverride("UP")=="TARTARUSDECK_FOURWAY" and configs[12].comment=="TartarusDeckFourWay/active")
-- A deliberate third controller selection remains authoritative.
devices[21]={vendorID=12,productID=3,mapped={sticks={{x=0,y=0,len=0}}}}
selected=21;reconcile();keys.UP=true;idle()
assert(selected==21 and not S.ClaimsArrows("wow",T.db.wow))
keys.UP=nil
-- On replacement WoW can leave the old virtual ID selected across a reload.
devices[7],devices[21]=nil,nil
selected=7;devices[10]=out;reconcile()
assert(selected==10)
enabled=false;reconcile()
assert(not S.ClaimsArrows("wow",T.db.wow))
print("Chevron Travel, native arrows and hat, actual mapped/raw four-way, both faces, same-ID handoff and stale selection passed.")

