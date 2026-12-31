-- A single drop changes membership, geometry and Undo together.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
T.Refresh()
local function near(a,b) assert(math.abs(a-b)<1e-5,tostring(a).." vs "..tostring(b)) end
local function copy(value)
    if type(value)~="table" then return value end
    local result={}
    for key,item in pairs(value) do result[key]=copy(item) end
    return result
end
local function sameSaved(a,b,path)
    if a==b then return end
    assert(type(a)=="table" and type(b)=="table",path)
    for k,v in pairs(a) do sameSaved(v,b[k],path.."/"..tostring(k)) end
    for k in pairs(b) do assert(a[k]~=nil,path.."/"..tostring(k)) end
end
local function slots() return assert(T.MouseGroupRoster()).slots end
local function selectGroup(name,...)
    local r=T.MouseGroupRoster()
    local selected={}
    for _,i in ipairs({...}) do selected[r.slots[i].command]=true end
    local ok,id=T.AssignMouseGroup(r,selected,"new",name)
    assert(ok); return id
end
local function panel(i) return slots()[i].view.panel end
local function location(v)
    local p=v.panel
    return p.layoutX+v.col*T.buttonSize*p.zoom,p.layoutY-v.row*T.buttonSize*p.zoom,v.scale*T.buttonSize*p.zoom
end
local function geometry()
    local result={}
    for i,s in ipairs(slots()) do
        local x,y,w=location(s.view)
        result[i]={cmd=s.command,id=s.group,x=x,y=y,w=w,button=s.view.entry.button}
    end
    return result
end
local function compare(before,slot,drop)
    for i,s in ipairs(geometry()) do
        local b=before[i]
        assert(s.cmd==b.cmd and s.button==b.button)
        near(s.w,b.w)
        near(s.x,i==slot and drop.x or b.x)
        near(s.y,i==slot and drop.y or b.y)
    end
end
local function setOf(i)
    local v=slots()[i].view
    for _,set in ipairs(T.MouseArrangeSets(v.panel)) do
        for _,other in ipairs(set) do if other==v then return set end end
    end
    error("No visible set for slot "..i)
end
local function candidate(i,j,targetX,targetY)
    local edit=assert(T.BeginMousePull(slots()[i].view))
    local drop=assert(T.MouseJoinDrop(edit,setOf(j),targetX-edit.left,targetY-edit.top))
    return edit,drop
end
local function commit(edit,drop)
    return T.CommitMouseComponent(edit,drop.dx,drop.dy,1,drop)
end
local source=selectGroup("Equipment",1)
local destination=selectGroup("Healing",4,5,6)
local from,to=panel(1),panel(4)
T.SaveClusterPlacement(from,-310,201,.8);T.SaveClusterPlacement(to,147,210,1.15)
T.EditButtonView(slots()[1].view,"scale",1.5)
T.EditButtonView(slots()[5].view,"hidden",true)
T.SetPanelBorderMode("all")
T.ChooseBorderArtwork(nil,"resting","Laurel")
local originalSaved=copy(T.char)
local initial=geometry()
local edit,drop=candidate(1,4,initial[5].x,initial[5].y)
assert(edit.whole and drop.target==destination)
local function disjoint(x,y,w,r)
    return x+w<=r.x+1e-5 or r.x+r.w<=x+1e-5 or y-w>=r.y-1e-5 or r.y-r.w>=y-1e-5
end
assert(disjoint(drop.x,drop.y,edit.width,initial[5])) -- Hidden member still owns its spot.
local staleViews=drop.views
T.Refresh()
assert(not T.MouseJoinDrop(edit,staleViews,drop.dx,drop.dy) and not commit(edit,drop))
edit,drop=candidate(1,4,initial[5].x,initial[5].y)
assert(commit(edit,drop));compare(initial,1,drop)
assert(not T.MouseGroupRoster().groups[source] and slots()[1].group==destination)
assert(T.MouseGroupRoster().groups[destination].name=="Healing")
near(panel(1).layoutX,to.layoutX);near(panel(1).layoutY,to.layoutY)
assert(not panel(1).border and T.GetBorderArtwork(nil,"resting")=="Laurel")
-- Re-read persisted settings without any in-memory undo record identity.
T.char=copy(T.char);T.Refresh();compare(initial,1,drop)
assert(T.UndoAutoArrange());compare(initial)
assert(slots()[1].group==source and T.MouseGroupRoster().groups[source].name=="Equipment")
sameSaved(T.char,originalSaved,"character")
-- Give the loose Mouse panel a separate receiving row. Unrelated slots retain
-- their positions and membership when this previously ungrouped row is joined.
local root=panel(2)
T.SaveClusterPlacement(root,-220,-155,1)
local r=slots()
local scope=root.utilityCells.scope
T.char.utilityPositions=T.char.utilityPositions or {}
T.char.utilityPositions[scope]={[r[2].command]={col=7,row=-3},[r[3].command]={col=8,row=-3}}
T.Refresh()
local before=geometry()
edit,drop=candidate(1,3,before[3].x,before[3].y)
assert(drop.target==0)
local ok,id=commit(edit,drop);assert(ok and id>0 and slots()[1].group==id)
assert(slots()[2].group==id and slots()[3].group==id)
for i=7,12 do assert(slots()[i].group==0) end
compare(before,1,drop);assert(T.UndoAutoArrange());compare(before)
-- Legacy records interleaved three obsolete style fields for each group.
-- Only their actual members and placements should be restored on reload.
edit,drop=candidate(1,3,before[3].x,before[3].y)
assert(commit(edit,drop))
T.char=copy(T.char)
local legacy=T.char.autoArrangeUndo.mousePull
assert(legacy.version==2 and legacy.transfer and legacy.loose and legacy.donor>0)
legacy.version=nil
for _,values in ipairs({legacy.before,legacy.after}) do
    values[14],values[10],values[9],values[8]=values[8],values[7],values[6],values[5]
    values[5],values[6],values[7]="always",true,{active="Fantasy"}
    values[11],values[12],values[13]="never",true,{resting="Simple"}
end
T.Refresh()
assert(T.UndoAutoArrange());compare(before)
assert(not T.char.panelBorder.overrides and T.GetBorderArtwork(nil,"resting")=="Laurel")
-- Two loose islands on the same root are separate destinations. The donor
-- island's remaining members stay ungrouped, and the receiving row is promoted.
edit=assert(T.BeginMousePull(slots()[7].view))
assert(not T.MouseJoinDrop(edit,setOf(7),100,100))
edit,drop=candidate(7,3,before[3].x,before[3].y)
ok,id=commit(edit,drop);assert(ok and id>0)
assert(slots()[1].group==source and slots()[2].group==id and slots()[3].group==id
    and slots()[7].group==id and slots()[8].group==0)
compare(before,7,drop);assert(T.UndoAutoArrange());compare(before)
-- A whole singleton Shift-drag into open space keeps its existing id/name.
edit=assert(T.BeginMousePull(slots()[1].view))
assert(T.CommitMouseComponent(edit,-14,-18))
assert(slots()[1].group==source and T.MouseGroupRoster().groups[source].name=="Equipment")
compare(before,1,{x=before[1].x-14,y=before[1].y-18})
assert(T.UndoAutoArrange());compare(before)
-- Usable half-edge fit when no full-side placement fits: the screen occupies
-- two sides, a smaller button the upper half of the right edge, and a full
-- button the bottom. The incoming tile fits flush with the smaller blocker.
selectGroup("Corner",10);selectGroup("Partial obstruction",11);selectGroup("Full obstruction",12)
local left,top=-UIParent:GetWidth()/2,UIParent:GetHeight()/2
local side=T.buttonSize
T.EditButtonView(slots()[1].view,"scale",1);T.SaveClusterPlacement(panel(1),-130,200,1)
T.EditButtonView(slots()[11].view,"scale",.5)
T.SaveClusterPlacement(panel(10),left,top,1)
T.SaveClusterPlacement(panel(11),left+side,top,1)
T.SaveClusterPlacement(panel(12),left,top-side,1)
edit,drop=candidate(1,10,left+side,top)
near(drop.x,left+side);near(drop.y,top-side/2)
assert(commit(edit,drop) and T.UndoAutoArrange())
-- If the donor was already clamped by a screen change, removing its outer
-- button must not move the remaining inner button back to the old saved anchor.
local pair=selectGroup("Edge pair",7,8)
local donor=panel(7)
T.MoveUtilityButton(donor.utilityCells,slots()[8].command,3,0)
T.char.clusterLayout[donor.clusterKey].x=10000;T.Refresh()
before=geometry()
edit,drop=candidate(8,4,before[4].x,before[4].y)
assert(commit(edit,drop));compare(before,8,drop);assert(slots()[7].group==pair)
assert(T.UndoAutoArrange());compare(before);assert(T.char.clusterLayout[donor.clusterKey].x==10000)
assert(not T.nativeIssue)
print("Mouse drop joins, preserved mixed sizes and hidden slots, loose islands and saved Undo passed.")
