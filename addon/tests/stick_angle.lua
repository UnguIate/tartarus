-- Run from wow-tartarus-deck with Lua 5.1.
local devices, chosen, combat, callback, messages = {}, 0, false, nil, {}
C_CVar = { GetCVar = function() return tostring(chosen) end,
    SetCVar = function(_, id) chosen = id end }
C_GamePad = { GetAllDeviceIDs = function()
    local ids = {}; for id in pairs(devices) do ids[#ids+1] = id end; return ids
end, GetDeviceRawState = function(id) return devices[id] end, IsEnabled = function() return true end }
function CreateFrame() return {RegisterEvent=function() end, SetScript=function(_,_,fn) callback=fn end} end
function InCombatLockdown() return combat end
function GetServerTime() return 1700000000 end
C_Timer = {After=function(_, fn) fn() end}
SlashCmdList = {}
local T = { db = {wow={move="Stick"}, keys={move="ESDF"}}, char = {active="wow"},
    Say = function(s) messages[#messages+1] = s end }
assert(loadfile("TartarusDeck/StickAngle.lua"))("TartarusDeck", T)
local S = T.StickAngle
local physical = {vendorID=0x1532, productID=0x02EB, rawAxes={-0.4,-0.8}}
local virtual = {vendorID=0x1209, productID=0x0009, rawAxes={0,-0.9}}
devices[8] = physical
T.SyncStickProfile(); assert(chosen == 0 and S.Status():match("Windows helper"))
devices[11] = virtual
callback(nil,"GAME_PAD_CONNECTED"); assert(chosen == 11 and T.char.stickPrevious == 0)
local x,y = S.Physical(); assert(x == -0.4 and y == 0.8)
local a,b = S.Corrected(); assert(a == 0 and b == 0.9)
S.Choose(false); assert(chosen == 8 and T.char.stickPrevious == 0)
S.Choose(true); assert(chosen == 11)
T.char.active = "keys"; T.SyncStickProfile(); assert(chosen == 0)
T.char.active = "wow"; T.SyncStickProfile(); assert(chosen == 11)
chosen = 24; callback(nil,"CVAR_UPDATE","GamePadSingleActiveID"); assert(chosen == 24)
devices[24] = {vendorID=7,productID=9}
S.Scan(); assert(chosen == 24)
S.Choose(true); assert(chosen == 11 and T.char.stickPrevious == 24)
devices[13] = virtual; S.Scan(); assert(chosen == 24 and not S.Physical())
devices[13] = nil; S.Scan(); assert(chosen == 24)
chosen = 8; S.Scan(); assert(chosen == 11)
devices[11] = nil; S.Scan(); assert(chosen == 8)
combat = true; devices[11] = virtual; S.Scan(); assert(chosen == 8 and not S.Save(13))
combat = false; callback(nil,"PLAYER_REGEN_ENABLED"); assert(chosen == 11)
-- A hotplug can reuse the numeric slot while leaving its ID selected.
-- Neither the compass nor an automatic rescan may adopt a third-party pad.
devices[11]={vendorID=7,productID=12,rawAxes={1,1}}
devices[12]=virtual
assert(not S.Corrected(), "the compass read axes from a replacement controller")
S.Scan()
assert(chosen==11 and not T.char.stickOwner, "a reused slot overwrote the player's controller")
S.Choose(true);assert(chosen==12 and T.char.stickPrevious==11)
-- Restore the previous pad only if the same device still occupies that slot.
devices[11]={vendorID=8,productID=99}
T.char.active="keys"; T.SyncStickProfile();assert(chosen==0 and not T.char.stickOwner)
-- If WoW selects the replacement Deck controller during hotplug, keep its
-- ownership so turning the profile off can still restore the user's choice.
chosen=8;T.char.active="wow";T.SyncStickProfile();assert(chosen==12)
devices[12]=nil;devices[11]=virtual;chosen=11;S.Scan()
assert(T.char.stickOwner==11 and T.char.stickPrevious==8)
T.char.active="keys";T.SyncStickProfile();assert(chosen==8)
T.char.active="wow";T.SyncStickProfile();assert(chosen==11)
for _,degrees in ipairs({-179.9,-90,-38.3,0,29.9,90,180}) do
    local radians = math.rad(degrees)
    for _,radius in ipairs({0,0.05,0.35,0.8,1}) do
        local px,py = radius*math.sin(radians), radius*math.cos(radians)
        local cx,cy = S.Rotate(px,py,degrees)
        assert(math.abs(cx)<0.000000001 and math.abs(cy-radius)<0.000000001)
    end
    local sample = {}
    for i=1,30 do assert(not S.Observe(sample,1,0,1/30)) end
    assert(not S.Observe(sample,0,0,1/30))
    local found
    for i=1,25 do found=S.Observe(sample,0.8*math.sin(radians),0.8*math.cos(radians),1/30) end
    assert(found and math.abs(found-degrees)<0.000000001)
end
local hold = {}; S.Observe(hold,0,0,0.03); assert(not S.Observe(hold,1,0,2))
for i=1,12 do assert(not S.Observe(hold,1,0,1/30)) end
for i=1,12 do assert(not S.Observe(hold,0,1,1/30)) end
assert(not S.LastRequest() and not S.Save(181) and not S.Save(-181))
assert(S.Save(-38.3) and TartarusDeckForwardRequest == "1700000000:-383" and S.LastRequest() == -38.3)
assert(S.Save(31.2) and TartarusDeckForwardRequest == "1700000001:312")
local outgoing
C_GamePad.GetConfig = function() end
C_GamePad.SetConfig = function(config) outgoing = config end
C_GamePad.ApplyConfigs = function() end
assert(S.RequestProfile("sweetie") and TartarusDeckProfileRequest=="1700000000:sweetie")
assert(outgoing.comment=="TartarusDeckProfile/1700000000:sweetie" and outgoing.configID.productID==10)
assert(not S.RequestProfile("off"))
T.names = {wow="Analog",sweetie="ESDF",dpad="WASD"}
T.Select = function(id,quiet) assert(quiet); T.char.active=id end
devices[11] = {vendorID=0x1209,productID=2,rawAxes={0,0}}
S.Scan(); assert(T.char.active=="sweetie" and S.SyncStatus():match("ESDF"))
devices[11].productID=3; S.Scan(); assert(T.char.active=="dpad")
S.Follow(false); devices[11].productID=1; S.Scan(); assert(T.char.active=="dpad" and not S.RequestProfile("wow"))
S.Follow(true); assert(T.char.active=="wow" and not S.NeedsProfileSync())
T.char.active="sweetie"; assert(S.NeedsProfileSync())
T.char.active="off"; assert(not S.NeedsProfileSync())
T.char.active="wow"
callback(nil,"PLAYER_LOGOUT"); assert(chosen == 8 and not T.char.stickOwner)
print("Deck routing, profile changes, selection rollback, ambiguity, combat, sustained calibration, both signs and save ordering passed.")
