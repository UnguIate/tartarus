local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
function SetBinding() error("Grouping a row changed a binding") end
function PickupAction() error("Grouping a row picked up an action") end
T.Refresh()
local function roster() return assert(T.MouseGroupRoster()) end
local function makeGroup(indices,name)
    local r=roster()
    local set={}
    for _,i in ipairs(indices) do set[r.slots[i].command]=true end
    local ok,id=T.AssignMouseGroup(r,set,"new",name)
    assert(ok,id)
    return id
end
local function shape()
    local result={}
    for i,s in ipairs(roster().slots) do
        local v,p=s.view,s.view.panel
        local pitch=T.buttonSize*p.zoom
        result[i]={x=p.layoutX+v.col*pitch,y=p.layoutY-v.row*pitch,size=v.scale*pitch,id=s.group,button=v.entry.button}
    end
    return result
end
local row={[1]=true,[4]=true,[7]=true,[10]=true}
local function compare(before,undo)
    for i,s in ipairs(shape()) do
        local q=before[i]
        assert(math.abs(s.x-q.x)<1e-5 and math.abs(s.y-q.y)<1e-5 and math.abs(s.size-q.size)<1e-5,"Moved button "..i)
        assert(s.button==q.button)
        if undo or not row[i] then assert(s.id==q.id) end
    end
end
local preferred=makeGroup({1,4},"Upper row")
local partial=makeGroup({7,8},"Keep this column")
local singleton=makeGroup({10},"Last")
local r=roster()
local p=r.slots[10].view.panel
T.SetPanelBorderPolicy(T.PanelBorderKey(p),"never")
local borderKey=T.PanelBorderKey(p)
T.SaveClusterPlacement(p,p.layoutX+.5,p.layoutY+1.3,p.zoom)
T.ToggleArrangement()
local before=shape()
local pick=assert(T.MouseStripCandidate(roster().slots[4].view,"row"))
assert(pick.count==4 and pick.target==preferred)
assert(not T.MouseStripCandidate(roster().slots[4].view,"diagonal"))
T.CloseArrangement()
assert(not T.GroupMouseStrip(pick))
T.ToggleArrangement()
T.SaveClusterPlacement(p,p.layoutX+.5,p.layoutY,p.zoom)
assert(not T.GroupMouseStrip(pick),"Old position was reused after a move")
T.SaveClusterPlacement(p,p.layoutX-.5,p.layoutY,p.zoom)
pick=assert(T.MouseStripCandidate(roster().slots[4].view,"row"))
local ok,id=T.GroupMouseStrip(pick)
assert(ok and id==preferred and not T.GroupMouseStrip(pick))
compare(before)
r=roster()
assert(#r.groups[preferred].commands==4 and r.groups[preferred].name=="Upper row")
assert(#r.groups[partial].commands==1 and r.groups[partial].name=="Keep this column")
assert(not r.groups[singleton] and not T.MouseStripCandidate(r.slots[4].view,"row"))
T.char.clusterLayout.Unrelated={x=17,y=-53,scale=1}
assert(T.UndoAutoArrange())
assert(T.char.clusterLayout.Unrelated.x==17)
compare(before,true)
r=roster()
assert(r.groups[partial].name=="Keep this column" and r.groups[singleton].name=="Last")
assert(T.GetPanelBorderPolicy(borderKey)=="never")
-- A different axis at the intersection has its own set of members.
local vertical=assert(T.MouseStripCandidate(r.slots[1].view,"column"))
assert(vertical.count==3 and vertical.commands[r.slots[2].command] and vertical.commands[r.slots[3].command])
assert(T.GroupMouseStrip(vertical))
assert(T.UndoAutoArrange())
compare(before,true)
-- A hidden button leaves a real gap; the farther group is not collected.
T.EditButtonView(roster().slots[7].view,"hidden",true)
assert(not T.MouseStripCandidate(roster().slots[1].view,"row"))
-- A hand-placed key can be slightly off the other three. If the menu
-- recognises a row, the same row must support insertion and turning.
T.EditButtonView(roster().slots[7].view,"hidden",false)
local side=before[1].size
T.SaveClusterPlacement(p,p.layoutX,before[1].y+side*.14,p.zoom)
local uneven=assert(T.MouseStripCandidate(roster().slots[4].view,"row"))
assert(uneven.count==4 and T.GroupMouseStrip(uneven))
r=roster()
local source=r.slots[1].view
local target=r.slots[4].view
local g=shape()
local pull=assert(T.BeginMousePull(source))
local members=T.MouseArrangeSets(source.panel)[1]
local drop=T.MouseReorderDrop(pull,members,target,g[4].x+side/2,g[4].y-side/2)
assert(drop and drop.kind=="reorder")
drop=T.MouseReorderDrop(pull,members,source,g[1].x+side/2,g[1].y+2)
assert(drop and drop.kind=="reshape" and drop.axis=="column")
assert(T.UndoAutoArrange())
-- Every neighbour in a staircase could pass pairwise checks even though
-- the full set has no common line. It must not be offered as one strip.
r=roster()
local fourth=r.slots[10].view.panel
local third=r.slots[7].view.panel
T.SaveClusterPlacement(third,third.layoutX,before[1].y+side*.13,third.zoom)
T.SaveClusterPlacement(fourth,fourth.layoutX,before[1].y+side*.26,fourth.zoom)
local staircase=T.MouseStripCandidate(roster().slots[7].view,"row")
assert(not staircase or staircase.count<4)
print("Straight mouse strip discovery, tolerance, group preservation, partial donors and Undo passed.")
