-- An unplaced Mouse panel with distant buttons can be clamped away from its
-- nominal default. Promoting a subset must not displace the surrounding zones.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local function near(a,b) assert(math.abs(a-b)<1e-6, tostring(a).." vs "..tostring(b)) end
local function geometry()
    local result={}
    for _,zone in ipairs(T.Zones()) do
        local key="Native"..zone.id
        local p=_G["TartarusDeck"..key]
        result[key]={x=p.layoutX,y=p.layoutY,scale=p.zoom}
    end
    return result
end
local function same(expected)
    local now=geometry()
    for key,p in pairs(expected) do
        near(p.x,now[key].x);near(p.y,now[key].y);near(p.scale,now[key].scale)
    end
end
T.Refresh()
T.EditZone(1,"duplicate")
local root=TartarusDeckNativeMouse
local scope=root.utilityCells.scope
local far=root.buttonViews[12].entry.command
T.char.utilityPositions={[scope]={[far]={col=25,row=0}}}
T.Refresh()
local before=geometry()
for key in pairs(before) do assert(not T.char.clusterLayout[key]) end
assert(not T.char.clusterLayout.NativeMouse)
local slots=T.MouseGroupRoster().slots
local s=assert(T.BeginMouseComponent(root,{slots[1].view,slots[2].view}))
assert(T.CommitMouseComponent(s,13,-23,1.2))
local undo=T.char.autoArrangeUndo.mousePull
assert(next(undo.neighbours) and T.char.clusterLayout.NativeMouse)
same(before);T.Refresh();same(before)
assert(T.UndoAutoArrange())
assert(not T.char.clusterLayout.NativeMouse and not T.char.mouseGroups)
for key in pairs(before) do assert(not T.char.clusterLayout[key]) end
same(before)
-- The pre-existing Split Mouse menu reaches the same native anchor helper.
local split,returned
local menu={CreateDivider=function() end,CreateButton=function(_,name,callback)
    if name=="Split Mouse into touching groups" then split=callback end
    if name=="Return all groups to Mouse" then returned=callback end
end}
T.MouseGroupMenu(menu,root,nil,false);assert(split)();same(before)
T.MouseGroupArrangeMenu(menu,false);assert(returned)()
for key in pairs(before) do T.char.clusterLayout[key]=nil end
T.char.clusterLayout.NativeMouse=nil;T.Refresh()
-- Previously saved groups can also exist alongside an automatic original
-- Mouse panel. Pull its edge button into an independent single-button group.
local roster=T.MouseGroupRoster()
assert(T.AssignMouseGroup(roster,{[roster.slots[1].command]=true,[roster.slots[2].command]=true},"new","Row"))
local donor=T.MouseGroupRoster().slots[1].view.panel
T.SaveClusterPlacement(donor,10000,10000,1.25)
T.char.clusterLayout.NativeMouse=nil
for key in pairs(before) do T.char.clusterLayout[key]=nil end
T.Refresh()
local old=geometry();local x,y,zoom=donor.layoutX,donor.layoutY,donor.zoom
s=assert(T.BeginMousePull(T.MouseGroupRoster().slots[1].view))
assert(T.CommitMouseComponent(s,-42,-36))
undo=T.char.autoArrangeUndo.mousePull
assert(next(undo.neighbours) and T.MouseGroupRoster().groups[1].name=="Row")
same(old);near(x,donor.layoutX);near(y,donor.layoutY);near(zoom,donor.zoom)
-- A subsequently placed non-mouse panel keeps its new anchor through Undo.
local independent=next(undo.neighbours)
local chosen={x=-280,y=233,scale=.85}
T.char.clusterLayout[independent]=chosen
assert(T.UndoAutoArrange())
assert(T.char.clusterLayout[independent]==chosen and not T.char.clusterLayout.NativeMouse)
for key in pairs(undo.neighbours) do if key~=independent then assert(not T.char.clusterLayout[key]) end end
assert(T.MouseGroupRoster().slots[1].group==1 and not T.nativeIssue)
print("Mouse promotion preserves unsaved Native zones, edge groups, and independent placements through Undo.")
