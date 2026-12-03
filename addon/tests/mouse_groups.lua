local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local combat,pressed=false,false
local x,y=0,0
function GetCursorPosition() return x,y end
function IsMouseButtonDown() return pressed end
function InCombatLockdown() return combat end
function SetBinding() error("Grouping must not change bindings") end
function PlaceAction() error("Grouping must not change slots") end
local function near(a,b) assert(math.abs(a-b)<1e-6, tostring(a).." vs "..tostring(b)) end
local menu
local function node()
    local m={}
    function m:CreateButton(name,fn) local sub=node(); self[name]=fn or sub; return sub end
    function m:CreateTitle() end
    function m:CreateDivider() self.dividers=(self.dividers or 0)+1 end
    function m:CreateCheckbox() end
    function m:CreateRadio() end
    return m
end
MenuUtil={CreateContextMenu=function(_,build) menu=node(); build(nil,menu) end}
local function invoke(b,...) b.scripts.OnClick(b,"LeftButton"); local f=menu
    for i=1,select("#",...) do f=assert(f[select(i,...)]) end
    f()
end
local function geom(p,v)
    return {p.layoutX+v.col*T.buttonSize*p.zoom,p.layoutY-v.row*T.buttonSize*p.zoom,v.scale*T.buttonSize*p.zoom,v.entry.button}
end
local function same(a,b)
    near(a[1],b[1]);near(a[2],b[2]);near(a[3],b[3]);assert(a[4]==b[4])
end
local function verify(panel,snapshot)
    for _,v in ipairs(panel.buttonViews) do same(geom(panel,v),snapshot[v.entry.command]) end
end
local function record(panel)
    local result={}
    for _,v in ipairs(panel.buttonViews) do result[v.entry.command]=geom(panel,v) end
    return result
end
UIParent:SetScale(.77)
T.Refresh()
local mouse=TartarusDeckNativeMouse
local connectedMenu=node()
T.MouseGroupMenu(connectedMenu,mouse)
assert(not connectedMenu.dividers and not connectedMenu["Split Mouse into touching groups"])
T.SaveClusterPlacement(mouse,-120,60,1.25)
local sourceScope=mouse.utilityCells.scope
local originals={}
for _,v in ipairs(mouse.buttonViews) do originals[#originals+1]=v.entry.command end
T.char.utilityPositions={[sourceScope]={}}
for i,command in ipairs(originals) do
    local pos=i<=5 and {col=-4.25+i-1,row=-1.67} or {col=5.125,row=-2.5+i-6}
    T.char.utilityPositions[sourceScope][command]=pos
end
T.Refresh()
T.EditButtonView(mouse.buttonViews[1],"scale",.75)
T.EditButtonView(mouse.buttonViews[2],"scale",1.25)
-- Bridge the small first button into its row. Differently sized buttons keep their size.
T.MoveUtilityButton(mouse.utilityCells,originals[2],-3.5,-1.67)
T.Refresh()
local before=record(mouse)
T.OpenAppearance("Labels & layout")
local shortcut=scene:Button("Mouse groups…")
assert(shortcut.enabled)
shortcut.scripts.OnClick(shortcut,"LeftButton")
assert(menu["Arrange individual buttons…"] and menu["Split Mouse into touching groups"])
menu["Split Mouse into touching groups"]()
assert(not mouse:IsVisible() and T.ArrangingPanels() and not T.MovingButtons())
local function group(id) return _G["TartarusDeckNativeMouseGroupwow_mouse4_"..id] end
local row,col=group(1),group(2)
assert(row:IsVisible() and col:IsVisible() and #row.buttonViews==5 and #col.buttonViews==7)
verify(row,before);verify(col,before)
T.OpenMouseGroups(row)
menu["Arrange individual buttons…"]()
assert(T.MovingButtons())
TartarusDeckArrange.mode.scripts.OnClick(TartarusDeckArrange.mode,"LeftButton")
local parked=record(col)
-- Scroll and drag one row through the actual panel handles, including at non-unit UI scale.
local previous=row.zoom
T.char.linkPanelSizes=true
local control=assert(row.mouseArrangeOutlines[1])
assert(control.corner:IsVisible())
control.corner.scripts.OnMouseWheel(control.corner,1)
near(row.zoom,previous+.05);verify(col,parked)
local rx,ry=row.layoutX,row.layoutY
local hit=assert(row.mouseArrangeOutlines[1].members[1])
assert(hit:IsVisible())
pressed=true; hit.scripts.OnMouseDown(hit,"LeftButton")
x,y=21.56,13.86
pressed=false;hit.scripts.OnMouseUp(hit,"LeftButton")
near(row.layoutX,rx+28);near(row.layoutY,ry+18);verify(col,parked)
local moved=record(row)
T.char.linkPanelSizes=nil
T.Refresh();verify(row,moved);verify(col,parked)
-- Shape, preset, and visibility scope are independent. Native and Focus share the same Mouse layout.
T.char.mouseColumns=6;T.Refresh();assert(mouse:IsVisible() and #mouse.buttonViews==12 and not row:IsVisible())
T.char.mouseColumns=4;T.Refresh();verify(row,moved)
T.char.layout="dynamic";T.Refresh();verify(row,moved);verify(col,parked)
T.char.layout="native";T.char.hideNativeMouse=true;T.Refresh();assert(not row:IsVisible() and not col:IsVisible() and not T.CanArrangeMouseGroups())
T.char.hideNativeMouse=nil;T.Refresh();verify(col,parked)
T.char.active="sweetie";T.Refresh();assert(mouse:IsVisible() and #mouse.buttonViews==12 and not row:IsVisible())
T.char.active="wow";T.Refresh();verify(row,moved)
combat=true;assert(not T.CanArrangeMouseGroups());combat=false
T.OpenMouseGroups(row);local returnOld=menu["Return all groups to Mouse"];returnOld()
assert(not T.char.mouseGroups and mouse:IsVisible() and not row:IsVisible() and not col:IsVisible());verify(mouse,before)
-- Detach a hand-selected row in an otherwise connected mouse grid.
T.ResetUtilityPositions(mouse.utilityCells)
T.CloseArrangement();T.OpenMouseGroups(mouse);menu["Arrange individual buttons…"]()
assert(T.MovingButtons())
local rootKey=T.PanelBorderKey(mouse)
T.SetPanelBorderPolicy(rootKey,"never")
invoke(mouse.buttonHandles[1],"Make independent mouse group","This row")
returnOld()
assert(row:IsVisible() and T.char.mouseGroups)
assert(T.GetPanelBorderPolicy(row.clusterKey)=="never")
assert(T.GetPanelBorderPolicy(rootKey)=="never")
assert(row:IsVisible() and #row.buttonViews==4 and mouse:IsVisible() and #mouse.buttonViews==8)
local independent=record(row)
T.SaveClusterPlacement(mouse,220,-100,1.5);verify(row,independent)
invoke(row.buttonHandles[1],"Return this group to Mouse")
assert(#mouse.buttonViews==12 and not row:IsVisible() and not T.char.mouseGroups)
assert(T.GetPanelBorderPolicy(row.clusterKey)=="inherit" and T.GetPanelBorderPolicy(rootKey)=="never")
T.SetPanelBorderPolicy(rootKey,"always")
-- Hidden slots stay attached to Mouse; their homes cannot connect two visible sets.
T.CloseArrangement()
T.SaveClusterPlacement(mouse,0,0,1)
T.EditButtonView(mouse.buttonViews[4],"hidden",true)
T.MoveUtilityButton(mouse.utilityCells,originals[1],-2,0)
T.MoveUtilityButton(mouse.utilityCells,originals[4],-1,0)
T.ToggleArrangement(true,true)

T.OpenMouseGroups(mouse)
local split=menu["Split Mouse into touching groups"];assert(split);split()
assert(mouse:IsVisible() and #mouse.buttonViews==1 and mouse.buttonViews[1].entry.command==originals[4] and mouse.buttonViews[1].hidden)
assert(row:IsVisible() and #row.buttonViews==1 and T.GetPanelBorderPolicy(row.clusterKey)=="always")
T.SetPanelBorderMode("all")
assert(mouse.mouseDormant and not mouse.handle:IsShown() and (not mouse.border or not mouse.border:IsShown()))
TartarusDeckArrange.mode.scripts.OnClick(TartarusDeckArrange.mode,"LeftButton")
assert(T.MovingButtons() and mouse.buttonHandles[1]:IsVisible())
local only=row.buttonViews[1]
local oldX,oldY=row.layoutX,row.layoutY
T.MoveUtilityGroup({{panel=row,view=only,scope=row.utilityCells.scope,index=1,command=only.entry.command,
    col=only.col,row=only.row,pitch=T.buttonSize*row.zoom,size=only.scale*T.buttonSize*row.zoom,
    left=oldX+only.col*T.buttonSize*row.zoom,top=-oldY+only.row*T.buttonSize*row.zoom}},10,15)
near(row.layoutX,oldX+10);near(row.layoutY,oldY-15);near(row.buttonViews[1].col,0)
local oldView=row.buttonViews[1]
T.OpenMouseGroups(mouse);menu["Return all groups to Mouse"]()
assert(mouse.buttonViews[4].hidden and not row:IsVisible() and not T.char.mouseGroups)
T.EditButtonView(oldView,"scale",2)
assert(not T.char.utilityPositions[sourceScope.."/group1"])
for key in pairs(T.char.clusterLayout) do assert(not key:find("MouseGroup",1,true)) end
assert(not T.nativeIssue)
print("Independent Mouse group membership, axis selection, native slots, move, resize, rejoin and scope passed.")

