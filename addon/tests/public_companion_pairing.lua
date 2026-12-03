local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local now,selected,combat=100,0,false
local tartarus={vendorID=0x1532,productID=0x2eb,rawAxes={.3,-.8}}
local xbox={vendorID=0x045e,productID=0x028e,rawAxes={.1,-.9}}
local devices={[3]=tartarus,[9]=xbox}
C_Timer={After=function(_,fn) fn() end}
function GetTime() return now end
function InCombatLockdown() return combat end
C_CVar={GetCVar=function() return tostring(selected) end,SetCVar=function(_,id) selected=id end}
C_GamePad={GetAllDeviceIDs=function() local ids={}; for id in pairs(devices) do ids[#ids+1]=id end; return ids end,
    GetDeviceRawState=function(id) return devices[id] end,IsEnabled=function() return true end}
local T=scene:Load()
local S=T.StickAngle
local function event(e)
    for _,f in ipairs(scene.nodes) do
        if f.events and f.events.GAME_PAD_DISCONNECTED and f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e) end
    end
    S.Scan()
end
S.Scan()
assert(not S.Corrected() and selected==0 and not S.PairState())
assert(S.Pair():match("disconnect other Xbox") and not S.PairState())
devices[9]=nil
T.OpenStickAngle()
local panel=TartarusDeckEditor.stickPanel
local function tick() panel.scripts.OnUpdate(panel,.05) end
tick()
scene:Click("Pair companion",panel);tick()
assert(S.PairState()=="waiting" and not S.Corrected())
devices[9]=xbox
S.Scan();tick()
assert(S.PairState()=="ready" and selected==0 and not S.Corrected())
scene:Click("Confirm companion",panel);tick()
assert(S.PairState()=="paired" and selected==9 and S.Route()=="corrected" and not S.ReportedProfile() and not S.FourWay())
assert(S.Physical()==.3 and S.Corrected()==.1)
assert(not pcall(scene.Button,scene,"Save angle & reload",panel))
scene:Click("Unpair companion",panel);tick()
assert(not S.PairState() and selected==0 and not S.Corrected() and not T.char.stickOwner)
-- If another controller was selected, unpair restores that selection.
devices[33]={vendorID=123,productID=4}; selected=33;devices[9]=nil
TartarusDeck_Command("pair");devices[9]=xbox
TartarusDeck_Command("pair");assert(selected==9 and T.char.stickPrevious==33)
-- WoW reports a disconnect without a device ID. Reusing the same numerical slot
-- must never let the next controller inherit consent.
event("GAME_PAD_DISCONNECTED")
assert(selected==33 and not S.PairState() and not S.Corrected())
devices[9]=nil;S.Pair();now=now+61;devices[8]=xbox;S.Scan()
assert(not S.PairState() and selected==33 and not S.Corrected())
devices[8]=nil;S.Pair();devices[8]=xbox;devices[9]=xbox;S.Scan()
assert(not S.PairState() and not S.Corrected() and selected==33)
devices[8],devices[9]=nil,nil;S.Pair();devices[8]=xbox;S.Pair()
assert(selected==8);devices[9]=xbox;S.Scan()
assert(not S.PairState() and selected==33 and not S.Corrected())
-- WoW may itself select the new controller before the player confirms.
devices[8],devices[9]=nil,nil;S.Pair();devices[8]=xbox;selected=8
S.Pair();assert(T.char.stickPrevious==33 and S.Corrected()==.1)
combat=true;event("GAME_PAD_DISCONNECTED")
assert(not S.PairState() and not S.Corrected())
combat=false;event("PLAYER_REGEN_ENABLED");assert(selected==33 and not T.char.stickOwner)
devices[8]=nil;S.Pair();devices[8]=xbox;devices[3]=nil;S.Scan()
assert(not S.PairState() and not S.Corrected())
print("Explicit Windows companion pairing, timeout, ambiguity, disconnect, and previous selection restoration passed.")
