local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
function SetBinding() error("Reorder changed a binding") end
function PlaceAction() error("Reorder changed an action") end
function PickupAction() error("Reorder changed an action") end
local function near(a,b) assert(math.abs(a-b)<1e-5,tostring(a).." vs "..tostring(b)) end
local function copy(value)
    if type(value)~="table" then return value end
    local r={};for k,v in pairs(value) do r[k]=copy(v) end;return r
end
local function slots() return T.MouseGroupRoster().slots end
local function guard()
    local all={}
    for i,s in ipairs(slots()) do
        local v,p=s.view,s.view.panel
        local pitch=p.zoom*T.buttonSize
        all[i]={left=p.layoutX+v.col*pitch,top=-p.layoutY+v.row*pitch,size=v.scale*pitch,
            cmd=s.command,button=v.entry.button,id=s.group}
    end
    return all
end
local function check(before,drop)
    local tx={}
    for _,t in ipairs(drop and drop.tiles or {}) do tx[t.command]=t end
    for i,t in ipairs(guard()) do
        local old=before[i];local expected=tx[t.cmd] or old
        near(t.left,expected.left);near(t.top,expected.top);near(t.size,old.size)
        assert(t.cmd==old.cmd and t.button==old.button and t.id==old.id)
    end
end
local function at(from,to,rx,ry)
    local v=slots()[to].view;local box=guard()[to]
    local e=T.BeginMousePull(slots()[from].view)
    local set
    for _,g in ipairs(T.MouseArrangeSets(v.panel)) do
        for _,member in ipairs(g) do if member==v then set=g end end
    end
    local drop,why=T.MouseReorderDrop(e,set,v,box.left+rx*box.size,-box.top-ry*box.size)
    return e,drop,why
end
local function commit(e,d) return T.CommitMouseComponent(e,d.dx,d.dy,1,d) end
T.Refresh();local root=TartarusDeckNativeMouse
T.SaveClusterPlacement(root,-350,-170,1)
local selected={}
for i=1,4 do selected[slots()[i].command]=true end
local ok,id=T.AssignMouseGroup(T.MouseGroupRoster(),selected,"new","Consumables");assert(ok)
local p=slots()[1].view.panel
T.SaveClusterPlacement(p,-170,155,.83)
local pos={}
for i,a in ipairs({{-.5,.75},{.25,1.25},{1.5,1},{2.5,1.5}}) do
    local v=slots()[i].view
    T.EditButtonView(v,"scale",a[2])
    pos[v.entry.command]={col=a[1],row=.3}
end
local scope=p.utilityCells.scope
T.char.utilityPositions=T.char.utilityPositions or {};T.char.utilityPositions[scope]=pos;T.Refresh()
local before=guard()
local e,d=at(1,3,.5,.5);assert(d.kind=="reorder" and d.index==3 and d.count==4 and #d.tiles==3)
assert(commit(e,d));check(before,d);assert(slots()[1].group==id)
local after=guard()
near(after[2].left,before[1].left);near(after[3].left,after[2].left+after[2].size)
near(after[1].left,after[3].left+after[3].size)
T.char=copy(T.char);T.Refresh();assert(T.UndoAutoArrange());check(before)
assert(T.MouseGroupRoster().groups[id].name=="Consumables")
-- Pivot at the right endpoint and grow upwards. The rightmost button remains
-- there and the others keep their physical order and unequal screen sizes.
assert(T.SaveNamedLayout("Conflicting keys",false,true))
local inputs=T.GetSavedLayout("Conflicting keys").bindings.inputs
inputs[2],inputs[3]="F7","F7"
e,d=at(1,4,.5,-.4);assert(d.kind=="reshape" and d.axis=="column");assert(commit(e,d));check(before,d)
after=guard()
near(after[4].left,before[4].left);near(after[4].top,before[4].top)
for i=1,3 do near(after[i].left,after[4].left);near(after[i].top+after[i].size,after[i+1].top) end
-- A rejected layout cannot invalidate the actual mouse-group Undo record.
assert(not T.LoadNamedLayout("Conflicting keys",false,true))
check(before,d)
assert(T.UndoAutoArrange());check(before)
local idle=T.char.autoArrangeUndo
e,d=at(1,1,.5,.5);assert(d.kind=="stay" and not commit(e,d) and T.char.autoArrangeUndo==idle)
local why
e,d,why=at(1,4,.5,-.8);assert(not d and not why)
e,d,why=at(1,2,.5,-.4);assert(not d and not why) -- Only endpoints flip.
e,d=at(1,4,1.5,.5);assert(d.kind=="reorder" and #d.tiles==4)
T.EditButtonView(slots()[4].view,"scale",1);assert(not commit(e,d))
-- A hand-placed outsider directly underneath the left endpoint blocks a flip.
local single={};single[slots()[5].command]=true
assert(T.AssignMouseGroup(T.MouseGroupRoster(),single,"new","Separate"))
local left=guard()[1]
T.SaveClusterPlacement(slots()[5].view.panel,left.left,-left.top-left.size,1)
before=guard();e,d,why=at(3,1,.5,1.3)
assert(not d and why=="blocked");check(before)
-- A sparse, mixed-size swap that would cover another member is rejected.
for i,data in ipairs({{0,0,2},{2,0,1},{3,0,1},{0,3,1}}) do
    local v=slots()[i].view
    T.EditButtonView(v,"scale",data[3]);pos[v.entry.command]={col=data[1],row=data[2]}
end
T.char.utilityPositions[scope]=pos;T.Refresh()
before=guard();e,d,why=at(1,2,.5,.5)
assert(not d and why=="blocked");check(before)
-- Four hand-placed cells share a lane despite small vertical differences.
-- A proper staircase stays sparse; only a swap is offered there.
for i=1,4 do
    local v=slots()[i].view
    T.EditButtonView(v,"scale",1)
    pos[v.entry.command]={col=i-1,row=(i-1)*.08}
end
T.char.utilityPositions[scope]=pos;T.Refresh()
e,d=at(1,3,.5,.5);assert(d.kind=="reorder" and d.index==3)
assert(commit(e,d) and T.UndoAutoArrange())
for i=1,4 do pos[slots()[i].command].row=(i-1)*.13 end
T.char.utilityPositions[scope]=pos;T.Refresh()
e,d=at(1,3,.5,.5);assert(d.kind=="swap")
assert(not T.nativeIssue)
print("Mixed-size reorder, endpoint flip, exact preview, scope, collision checks and saved undo passed.")
