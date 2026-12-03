local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local actions,checks,queue={},0,{}
C_ActionBar.HasAction=function(slot)
    checks=checks+1
    return actions[slot]~=nil
end
C_ActionBar.GetActionTexture=function(slot) return actions[slot] end
C_Timer={After=function(_,fn) queue[#queue+1]=fn end}
local function fire(event,arg)
    for _,f in ipairs(scene.nodes) do
        if f.events and f.events[event] then f.scripts.OnEvent(f,event,arg) end
    end
end
local function flush()
    while #queue>0 do table.remove(queue,1)() end
end
T.char.hideUnused=true
T.Refresh();flush()
local first,second,paged=TartarusDeckNativeBase.buttonViews[1],TartarusDeckNativeBase.buttonViews[2],TartarusDeckNativeBase.buttonViews[6]
local a,b=T.Slot(first.entry.command),T.Slot(second.entry.command)
assert(a~=b and not next(actions) and first.empty and second.empty)
checks=0;actions[a]=40001
fire("ACTIONBAR_SLOT_CHANGED",a);fire("ACTIONBAR_SLOT_CHANGED",a);flush()
local oneSlot=checks
assert(not first.empty and second.empty and first.anchor:GetAlpha()==1)
assert(oneSlot==1,"one slot update checked "..oneSlot.." action slots")
-- Several changed slots in one frame each become visible or empty.
actions[a],actions[b]=nil,40002
fire("ACTIONBAR_SLOT_CHANGED",b);fire("ACTIONBAR_SLOT_CHANGED",a);flush()
assert(first.empty and not second.empty and first.anchor:GetAlpha()==0)
-- Page switches and slot zero invalidate the entire grid, in either order.
local action=ActionButton1
action.slot=85;actions[85]=40003
fire("ACTIONBAR_SLOT_CHANGED",a);fire("ACTIONBAR_PAGE_CHANGED");flush()
assert(not paged.empty and T.Slot(paged.entry.command)==85)
actions[85]=nil;actions[b]=nil;actions[a]=40001
fire("ACTIONBAR_SLOT_CHANGED",0);fire("ACTIONBAR_SLOT_CHANGED",a);flush()
assert(paged.empty and second.empty and not first.empty)
-- After paging, the new slot remains independently addressable.
actions[85]=40003;fire("ACTIONBAR_SLOT_CHANGED",85);flush()
assert(not paged.empty)
-- An unknown/restricted event ID cannot be used as a table key or narrow a refresh.
actions[a]=nil;issecretvalue=function(v) return v==b end
fire("ACTIONBAR_SLOT_CHANGED",b);flush();issecretvalue=nil
assert(first.empty)
-- Two panels can mirror the same source. Both copies follow the same event.
assert(T.EditZone(2,"action",1,{kind="fixed",slot=a}))
local copy=TartarusDeckNativeShift.buttonViews[1]
first=TartarusDeckNativeBase.buttonViews[1]
assert(copy.empty and first.empty)
actions[a]=40001;fire("ACTIONBAR_SLOT_CHANGED",a);flush()
assert(not first.empty and not copy.empty)
print(("One changed action slot took %d occupancy check across four native zones; burst, mirrored and page changes passed."):format(oneSlot))
