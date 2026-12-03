-- Hardware reports arrive independently of the character's movement layout.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local devices,selected,tick,combat,now={},0,nil,false,1796070000
C_Timer={After=function(_,fn) fn() end,NewTicker=function(seconds,fn)
    if seconds==1 then tick=fn end
    return {Cancel=function() end}
end}
C_CVar={GetCVar=function() return tostring(selected) end,SetCVar=function(_,id) selected=id end}
C_GamePad={
    GetAllDeviceIDs=function() local ids={}; for k in pairs(devices) do ids[#ids+1]=k end;return ids end,
    GetDeviceRawState=function(id) return devices[id] end,
    GetCombinedDeviceID=function() return 90 end,IsEnabled=function() return true end,
}
function InCombatLockdown() return combat end
function GetServerTime() return now end
local T=scene:Load()
local S=T.StickAngle
local updates=0
T.UpdateSynapseStatus=function() updates=updates+1 end
T.db.followSynapse=true
local helper={vendorID=0x1209,productID=2,rawAxes={0,0}}
devices[6]=helper
local function state(profile,observed)
    assert(T.char.active==profile,"active: "..tostring(T.char.active))
    assert(S.ReportedProfile()==observed,"observed: "..tostring(S.ReportedProfile()))
end
-- Keyboard-only device: send no GAME_PAD events and reuse a single runtime ID.
tick();state("sweetie","sweetie"); assert(selected==0)
local before=updates;tick();tick();assert(updates==before)
helper.productID=3;tick();state("dpad","dpad")
-- Read hardware even in combat. Keep the newest request for the secure button.
combat=true;helper.productID=2;tick();state("dpad","sweetie");assert(T.pending=="sweetie")
helper.productID=3;tick();assert(not T.pending)
helper.productID=2;tick();assert(T.pending=="sweetie")
devices[6]=nil;tick();state("dpad",nil);assert(not T.pending)
combat=false;devices[6]=helper;tick();state("sweetie","sweetie")
assert(TartarusDeckProfileRequest==nil,"observing Synapse must never send a request back")
-- Off ignores incoming profile selection while still reporting actual hardware.
assert(T.Select("off",true));helper.productID=1;tick();state("off","wow")
assert(T.Select("dpad",true)); S.Follow(false);helper.productID=2;tick();state("dpad","wow")
S.Follow(true);state("sweetie","sweetie")
-- Two indistinguishable helper pads must never supply an arbitrary profile.
devices[7]={vendorID=0x1209,productID=3};tick();state("sweetie",nil)
devices[7]=nil;helper.productID=9;tick();state("sweetie",nil)
helper.productID=2;tick();state("sweetie","sweetie")
-- A local request survives a UI reload. The old pad can disappear and return
-- without rolling back the requested preset or being labelled as confirmed.
assert(T.Select("wow",true));S.ExpectProfile("wow")
assert(loadfile("TartarusDeck/StickAngle.lua"))("TartarusDeck",T);S=T.StickAngle
tick();state("wow","sweetie");assert(S.NeedsProfileSync())
devices[6]=nil;tick();devices[6]=helper;tick();state("wow","sweetie")
-- Time alone must not apply the stale observation.
now=now+20;tick();state("wow","sweetie");assert(not T.char.synapseHandoff)
-- Once expired, a fresh hardware change is followed again.
helper.productID=3;tick();state("dpad","dpad")
helper.productID=2;tick();state("sweetie","sweetie")
-- The requested state independently confirms the switch and clears the hold.
assert(T.Select("wow",true));S.ExpectProfile("wow")
helper.productID=11;tick();state("wow","wow");assert(not S.NeedsProfileSync() and not T.char.synapseHandoff)
-- A genuinely different hardware choice takes precedence over a pending request.
assert(T.Select("dpad",true));S.ExpectProfile("dpad");helper.productID=2;tick()
state("sweetie","sweetie");assert(not T.char.synapseHandoff)
print("Keyboard, analogue, four-way, sticky Off, combat, same-ID swaps, reconnect and request/confirmation races passed.")

