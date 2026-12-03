-- Real native button views and saved layouts. No action or binding API is needed to regroup.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
function SetBinding() error("Changed a binding while editing mouse groups") end
function PlaceAction() error("Changed action slots while editing mouse groups") end
function PickupAction() error("Changed action slots while editing mouse groups") end
local function near(a,b) assert(math.abs(a-b)<1e-6, tostring(a).." vs "..tostring(b)) end
local function roster() return assert(T.MouseGroupRoster()) end
local function pick(...)
    local chosen,r={},roster()
    for _,n in ipairs({...}) do chosen[r.slots[n].command]=true end
    return chosen
end
local function assign(selected,target,name)
    local ok,id=T.AssignMouseGroup(roster(),selected,target,name)
    assert(ok,id);return id
end
local function geometry()
    local result={}
    for i,s in ipairs(roster().slots) do
        local v=s.view
        local p=v.panel
        local pitch=T.buttonSize*p.zoom
        result[i]={p.layoutX+v.col*pitch,p.layoutY-v.row*pitch,v.scale*pitch,v.entry.button,v.hidden}
    end
    return result
end
local function compare(before,dx,dy,affected)
    local now=geometry()
    for i,a in ipairs(before) do
        local b=now[i]
        near(b[1],a[1]+(affected and affected[i] and dx or 0))
        near(b[2],a[2]+(affected and affected[i] and dy or 0))
        near(b[3],a[3]);assert(a[4]==b[4] and a[5]==b[5])
    end
end
T.Refresh()
local root=TartarusDeckNativeMouse
T.SaveClusterPlacement(root,-210,130,1.15)
T.EditButtonView(root.buttonViews[1],"scale",1.5)
T.EditButtonView(root.buttonViews[6],"hidden",true)
local home=geometry()
assert(not T.char.mouseGroups and not T.char.mouseRootFactors)
local before=roster()
local id=assign(pick(1,3,6),"new","Side row")
assert(id==1 and roster().groups[1].name=="Side row" and #roster().groups[1].commands==3)
local g=roster().slots[1].view.panel
assert(g.clusterName=="Side row");compare(home)
assert(not T.AssignMouseGroup(before,pick(2),id))
assert(not T.RenameMouseGroup(before,id,"stale"))
local col=assign(pick(8,9),"new","Column")
local g2=roster().slots[9].view.panel
T.SaveClusterPlacement(g2,200,-46,.75)
T.EditButtonView(roster().slots[8].view,"scale",2)
local separate=geometry()
assign(pick(8,2),id)
assert(roster().slots[2].group==id and roster().slots[8].group==id and roster().slots[9].group==col)
compare(separate)
local context=roster()
assert(T.RenameMouseGroup(context,id,"  Patrol  "))
assert(roster().groups[id].name=="Patrol")
assert(not T.RenameMouseGroup(context,id,string.rep("é",33)))
assert(T.RenameMouseGroup(context,id,string.rep("é",32)))
assert(T.RenameMouseGroup(context,id,""))
assert(g.clusterName=="Mouse group 1")
-- Actual mouse-button drag moves the complete membership including the hidden button;
-- the adjacent ungrouped slots and a different group stay parked.
local held,x,y=false,0,0
function GetCursorPosition() return x,y end
function IsMouseButtonDown() return held end
T.char.dragButtonGroups=true;T.char.snapButtons=nil;T.char.snapButtonGrid=nil
T.ToggleArrangement(true,true)
local function drag(slot,dx,dy)
    local v=roster().slots[slot].view
    local h=v.panel.buttonHandles[v.index]
    h.scripts.OnMouseDown(h,"LeftButton");held=true;h.scripts.OnDragStart(h)
    x,y=x+dx,y+dy;held=false;h.scripts.OnDragStop(h)
end
drag(3,25,14);compare(separate,25,14,{[1]=true,[2]=true,[3]=true,[6]=true,[8]=true})
local shifted=geometry()
T.char.dragButtonGroups=nil;drag(3,12,9);compare(shifted,12,9,{[3]=true})
T.CloseArrangement()
local each=geometry()
assign(pick(9),id)
compare(each);assert(not roster().groups[col])
assign(pick(2,6),0);compare(each)
local remaining={}
for _,c in ipairs(roster().groups[id].commands) do remaining[c]=true end
assign(remaining,0);compare(each)
assert(not T.char.mouseGroups and not g:IsVisible())
-- A group may contain all twelve. Restore them to the dormant base at their new screen layout.
local all=pick(1,2,3,4,5,6,7,8,9,10,11,12)
local shared=assign(all,"new")
assert(not root:IsVisible() and #roster().groups[shared].commands==12)
T.SaveClusterPlacement(roster().slots[1].view.panel,-265,200,1.23)
local moved=geometry();assign(all,0);compare(moved)
T.Refresh();compare(moved)
-- Sizes stay scoped even though ordinary individual button-size choices are shared by preset.
T.char.mouseColumns=6;T.Refresh();assert(not roster().groups[1] and not roster().slots[1].view.entry.diameter)
T.char.mouseColumns=4;T.Refresh();compare(moved)
local last=roster()
local original=pick(1,4)
local lock=InCombatLockdown
function InCombatLockdown() return true end
assert(not T.MouseGroupRoster() and not T.AssignMouseGroup(last,original,"new"))
InCombatLockdown=lock
assert(not T.AssignMouseGroup(last,{bogus=true},2))
assert(not T.AssignMouseGroup(last,{},"new"))
T.char.active="sweetie";T.Refresh();assert(not T.AssignMouseGroup(last,original,"new"))
-- Saturated rosters can still turn selected existing groups into a new set, reusing a drained ID.
for i=1,12 do assign(pick(i),"new") end
local saturated=geometry()
local coalesced=assign(pick(2,5),"new","Pair")
compare(saturated);assert(#roster().groups[coalesced].commands==2)
-- If two independent panels lie at exactly the same coordinates, keep both intact on a rejected merge.
local a,b=roster().slots[1].view.panel,roster().slots[3].view.panel
T.SaveClusterPlacement(a,100,100,.9);T.SaveClusterPlacement(b,100,100,.97)
local overlap=geometry()
local untouched=roster()
assert(not T.AssignMouseGroup(untouched,pick(1),untouched.slots[3].group))
compare(overlap);assert(roster().groups[untouched.slots[1].group].identity==untouched.groups[untouched.slots[1].group].identity)
assert(not T.nativeIssue)
print("Explicit mouse membership, non-touching drag, mixed-size merges, hidden members, dissolve-in-place, native slots and scope passed.")
