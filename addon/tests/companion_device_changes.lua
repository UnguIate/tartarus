-- Check controller identity across the delayed WoW hotplug reconciliation.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local now,active,combat,failWrite=100,32,false,false
local pending={}
local writes=0
local xInput=function() return {vendorID=0x045e,productID=0x028e,rawAxes={.2,-.9}} end
local keypad=function() return {vendorID=0x1532,productID=0x02eb,rawAxes={0,-1}} end
local other={vendorID=123,productID=5,rawAxes={0,0}}
local devices={[4]=keypad(),[32]=other}
function GetTime() return now end
function InCombatLockdown() return combat end
C_Timer={After=function(_,fn) pending[#pending+1]=fn end}
C_CVar={GetCVar=function() return tostring(active) end,SetCVar=function(_,id)
    writes=writes+1
    assert(not combat,"changed routing in combat")
    if failWrite then failWrite=false;error("temporary write failure") end
    active=id
end}
C_GamePad={
    GetAllDeviceIDs=function() local ids={}; for id in pairs(devices) do ids[#ids+1]=id end;return ids end,
    GetDeviceRawState=function(id) return devices[id] end,
    GetDeviceMappedState=function(id) return devices[id] and {sticks={{x=.9,y=.1,len=1}}} end,
    IsEnabled=function() return true end, StickIndexToConfigName=function() return "Movement" end,
}
local T=scene:Load()
local S=T.StickAngle
local function hotplug(name)
    for _,f in ipairs(scene.nodes) do
        if f.events and f.events.GAME_PAD_DISCONNECTED then f.scripts.OnEvent(f,name);return end
    end
end
local function settle()
    local callbacks=pending;pending={}
    for _,fn in ipairs(callbacks) do fn() end
end
local function arm()
    S.Pair()
    assert(S.PairState()=="waiting")
end
local function confirm(id)
    devices[id]=xInput();S.Scan();assert(S.PairState()=="ready")
    S.Pair();assert(S.PairState()=="paired" and active==id)
end
-- A missing disconnect notification must not allow a second controller to
-- take over a ready candidate after the first disappears or changes slot.
arm();devices[8]=xInput();S.Scan()
devices[8]=nil;S.Scan()
assert(not S.PairState(),"a lost unconfirmed controller left pairing armed")
devices[9]=xInput();S.Pair();assert(not S.PairState() and active==32)
devices[9]=nil;arm();devices[9]=xInput();S.Scan()
devices[9],devices[10]=nil,xInput();S.Scan()
assert(not S.PairState(),"a different candidate inherited a previous pairing")
devices[10]=nil;arm();devices[9]=xInput();S.Scan()
devices[4],devices[6]=nil,keypad();S.Scan()
assert(not S.PairState(),"a different physical Tartarus inherited a pending pairing")
devices[9]=nil;arm();confirm(9)
devices[6],devices[4]=nil,keypad();S.Scan()
assert(not S.PairState() and active==32,"a different physical Tartarus inherited a confirmed pairing")
devices[9]=nil;arm();confirm(9)
-- The index still exists and now reports another identical model. WoW's
-- mapped-state path must not label that replacement as the corrected output.
devices[9]=xInput();hotplug("GAME_PAD_DISCONNECTED")
local _,_,origin=S.ActiveMovement()
assert(origin=="Unavailable" and not S.Route(),"compass used an unconfirmed controller during hotplug")
assert(not S.Corrected() and not S.HasLegacyCompanion())
combat=true;settle()
_,_,origin=S.ActiveMovement()
assert(origin=="Unavailable" and active==9,"combat deferred restore exposed a replacement controller")
combat=false;failWrite=true;S.Scan()
assert(active==9 and T.char.stickOwner==9,"a failed restore lost the original selection")
S.Scan();assert(active==32 and not T.char.stickOwner,"a temporary restore failure was not retried")
-- With two identical devices, the numeric ID of a previous controller can be
-- reused after unplugging it. Prefer WoW's default over restoring a guess.
devices[9]=nil;devices[33]={vendorID=other.vendorID,productID=other.productID}
arm();confirm(9);devices[32]=devices[33];devices[33]=nil
hotplug("GAME_PAD_DISCONNECTED");settle()
assert(active==0 and not T.char.stickOwner,"restored a different controller of the same model")
-- A combat reload must not try to write protected settings. The fresh Lua
-- session restores the old choice after combat without trusting the Xbox pad.
devices[9]=nil;active=32
arm();confirm(9);combat=true
local before=writes
hotplug("PLAYER_LOGOUT");assert(writes==before,"attempted a controller write on combat logout")
local nextSession={char=T.char,db=T.db}
assert(loadfile("TartarusDeck/StickAngle.lua"))("TartarusDeck",nextSession)
local nextStick=nextSession.StickAngle
nextStick.Scan()
assert(active==9 and not nextStick.PairState() and not nextStick.Route())
combat=false;nextStick.Scan()
assert(active==32 and not nextSession.char.stickOwner,"reloaded session failed to restore original controller")
print("Competing controllers, cold candidate changes, deferred hotplug and rollback retries passed.")
