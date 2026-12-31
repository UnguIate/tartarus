-- Drive the installed event handlers with separate Warrior bars for both specs.
local T = {char={active="wow"}, Say=function() end}
local now, timers, events = 0, {}, {}
function GetTime() return now end
function GetServerTime() return 1700000000 + math.floor(now) end
time = GetServerTime
C_Timer = {After=function(delay, fn)
    timers[#timers+1] = {at=now+delay, run=fn}
end}
local function advance(seconds)
    local stop = now + (seconds or 30)
    for _=1,250 do
        local index
        for i,t in ipairs(timers) do
            if t.at<=stop and (not index or t.at<timers[index].at) then index=i end
        end
        if not index then now=stop; return end
        local t = table.remove(timers,index)
        now = t.at
        t.run()
    end
    error("Bar recovery timers did not settle")
end
function CreateFrame()
    local f = {}
    function f:RegisterEvent(name) events[name]=self end
    function f:SetScript(name,fn) self[name]=fn end
    return f
end
local function fire(name,...)
    local f=assert(events[name],"Missing event "..name)
    f:OnEvent(name,...)
end
local function enter()
    fire("PLAYER_ENTERING_WORLD",false,false)
    advance()
end

local group, guid, combat = 1, "Player-1-00000001", false
local bars, cursor, pickupHook, denied = {}
local pickups, placements, violations = 0, 0, 0
function UnitGUID() return guid end
function UnitClass() return "Warrior","WARRIOR",1 end
function InCombatLockdown() return combat end
function issecretvalue() return false end
function HasAction(slot) return bars[slot]~=nil end
function GetActionInfo(slot)
    if type(bars[slot])=="table" then return unpack(bars[slot]) end
    if bars[slot] then return "spell",bars[slot] end
end
function GetCursorInfo() if cursor then return unpack(cursor) end end
function ClearCursor() cursor=nil end
C_SpecializationInfo = {GetActiveSpecGroup=function() return group end}
C_SpellBook = {IsSpellKnown=function(id) return id~=denied end}
C_ActionBar = {HasAction=HasAction}
C_Spell = {
    GetSpellName=function(id) return "Spell "..id end,
    PickupSpell=function(id)
        pickups=pickups+1
        if cursor or combat then violations=violations+1; return end
        if id==denied then return end
        cursor={"spell",7,"spell",id}
        if pickupHook then pickupHook() end
    end,
}
function PlaceAction(slot)
    placements=placements+1
    if combat or bars[slot] or not cursor then violations=violations+1; return end
    bars[slot],cursor=cursor[1]=="spell" and cursor[4] or cursor,nil
    if events.ACTIONBAR_SLOT_CHANGED then fire("ACTIONBAR_SLOT_CHANGED",slot) end
end
local function forbidden() violations=violations+1 end
PickupAction, SetBinding, SaveBindings, UseAction = forbidden, forbidden, forbidden, forbidden
local function spell(g,slot) return 10000*g+slot end
local function layout(g)
    local out={}
    for _,page in ipairs({1,3,4,5,6,7,8,9,13,14,15}) do
        for i=1,12 do
            local slot=(page-1)*12+i
            if i~=11 then out[slot]=spell(g,slot) end
        end
    end
    return out
end
local function switch(g)
    group,bars=g,layout(g)
    fire("ACTIVE_TALENT_GROUP_CHANGED")
end
local function load()
    timers,events={},{}
    assert(loadfile("TartarusDeck/BarGuard.lua"))("TartarusDeck",T)
    fire("PLAYER_ENTERING_WORLD",true,false)
    advance()
end

-- Login and zoning never silently bless the first bars they see.
bars=layout(1)
load()
bars[74]=nil
enter()
T.BarGuardCommand("restore")
assert(not bars[74] and pickups==0)
bars[74]=spell(1,74)
T.BarGuardCommand("save")
switch(2)
bars[74]=nil
advance()
assert(not bars[74] and pickups==0,"Primary leaked into an unsaved Secondary")
bars[74]=spell(2,74)
T.BarGuardCommand("save")

-- The real switch can expose transient pages before the final group settles.
switch(1)
bars[74]=nil
advance(0.05)
assert(not bars[74] and pickups==0,"Premature placement during talent change")
switch(2)
local gaps={2,61,74,86,98,108,145,157,180}
for _,slot in ipairs(gaps) do bars[slot]=nil end
bars[75],bars[83]=9001,9002 -- edited spell and an originally empty slot
advance()
for _,slot in ipairs(gaps) do assert(bars[slot]==spell(2,slot),"Wrong Secondary spell in "..slot) end
assert(placements==#gaps and bars[75]==9001 and bars[83]==9002 and not cursor)
advance(300)
bars[74]=nil
if events.ACTIONBAR_SLOT_CHANGED then fire("ACTIONBAR_SLOT_CHANGED",74) end
advance()
assert(not bars[74],"A normal edit was reversed")
fire("PLAYER_LEAVING_WORLD")
enter()
assert(bars[74]==spell(2,74) and bars[75]==9001,"Zoning lost or replaced a spell")

-- Several minutes after a swap, a group of lost spells merits a new check.
advance(180)
bars[74]=nil
for _=1,4 do fire("ACTIONBAR_SLOT_CHANGED",74) end
advance()
assert(not bars[74],"Duplicate notifications counted as separate losses")
for _,s in ipairs({74,86,98}) do bars[s]=nil; fire("ACTIONBAR_SLOT_CHANGED",s) end
advance()
for _,s in ipairs({74,86,98}) do assert(bars[s]==spell(2,s)) end
assert(bars[75]==9001)

-- Keep the last explicit save through reload and an empty loading screen.
switch(1)
advance()
bars[74]=nil
load()
assert(bars[74]==spell(1,74))
local before=pickups
bars={}
enter()
T.BarGuardCommand("save")
T.BarGuardCommand("replace")
assert(not next(bars) and pickups==before,"An all-empty transition caused a write")
bars=layout(1)
bars[74]=nil
T.BarGuardCommand("restore")
assert(bars[74]==spell(1,74),"Empty save destroyed the recovery point")
bars[61]=9090
T.BarGuardCommand("save")
bars[61]=nil
T.BarGuardCommand("restore")
assert(bars[61]==spell(1,61),"Unconfirmed save replaced an existing snapshot")
bars[61]=9090
T.BarGuardCommand("replace")
bars[61]=nil
T.BarGuardCommand("restore")
assert(bars[61]==9090,"Explicit replacement did not persist")
T.BarGuardCommand("undo")
assert(bars[61]==9090,"Undo overwrote an occupied slot")
bars[61]=nil
T.BarGuardCommand("check")
assert(not bars[61])
T.BarGuardCommand("restore")
assert(bars[61]==spell(1,61))

-- Never touch a player's cursor or run protected work in combat.
bars[86]=nil
cursor={"item",77}
before=pickups
enter()
T.BarGuardCommand("restore")
assert(cursor and cursor[2]==77 and pickups==before and not bars[86])
cursor=nil
combat=true
fire("PLAYER_ENTERING_WORLD",false,false)
advance(5)
T.BarGuardCommand("restore")
assert(not bars[86] and pickups==before)
combat=false
fire("PLAYER_REGEN_ENABLED")
advance()
assert(bars[86]==spell(1,86))

-- Failed pickup and last-moment target occupancy must leave everything alone.
bars[98]=nil
denied=spell(1,98)
before=placements
T.BarGuardCommand("restore")
assert(not bars[98] and not cursor and placements==before)
denied=nil
local place=PlaceAction
local rejected=0
function PlaceAction() rejected=rejected+1; error("Blocked by client") end
T.BarGuardCommand("restore")
assert(rejected==1 and not bars[98] and not cursor)
PlaceAction=place
pickupHook=function() bars[98]=9999 end
T.BarGuardCommand("restore")
assert(bars[98]==9999 and not cursor and placements==before)
pickupHook=nil

-- Pending work cannot outlive a world exit, character change or opt-out.
bars[74]=nil
before=pickups
fire("PLAYER_ENTERING_WORLD")
fire("PLAYER_LEAVING_WORLD")
advance()
assert(not bars[74] and pickups==before)
group=nil
enter()
T.BarGuardCommand("restore")
assert(not bars[74] and pickups==before)
group=1
local original=guid
guid="Player-1-00000002"
enter()
T.BarGuardCommand("restore")
assert(not bars[74] and pickups==before)
guid=original
fire("PLAYER_ENTERING_WORLD")
T.BarGuardCommand("off")
advance()
enter()
assert(not bars[74] and pickups==before)
T.BarGuardCommand("on")
enter()
assert(bars[74]==spell(1,74))

-- Follow a macro whose index changed. Skip duplicate names and missing items.
local count,macros=1,{"Taunt"}
function GetNumMacros() return #macros,0 end
function GetMacroInfo(i) return macros[i] end
function PickupMacro(i) cursor={"macro",i} end
C_Item={GetItemCount=function() return count end,PickupItem=function(id) cursor={"item",id} end}
C_EquipmentSet={GetEquipmentSetInfo=function(id) if id==0 then return "Shield" end end,
    GetEquipmentSetID=function() return 0 end,PickupEquipmentSet=function(id) cursor={"equipmentset",id} end}
bars[62],bars[63],bars[64]={"item",555},{"macro",1},{"equipmentset","Shield"}
T.BarGuardCommand("replace")
bars[62],bars[63],bars[64]=nil,nil,nil
count,macros=0,{"Taunt","Taunt"}
T.BarGuardCommand("restore")
assert(not bars[62] and not bars[63] and bars[64][1]=="equipmentset" and bars[64][2]==0)
count,macros=1,{"Other","Taunt"}
T.BarGuardCommand("restore")
assert(bars[62][1]=="item" and bars[62][2]==555 and bars[63][1]=="macro" and bars[63][2]==2)
assert(violations==0 and not cursor,"Unsafe cursor, binding or action operation")
print("Bar recovery preserves Warrior stances, talent groups and manual edits through reloads and zoning.")
