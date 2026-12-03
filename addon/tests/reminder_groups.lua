local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local held,combat="Base",false
function IsShiftKeyDown() return held=="Shift" end
function IsControlKeyDown() return held=="Ctrl" end
function IsAltKeyDown() return held=="Alt" end
function InCombatLockdown() return combat end
C_ActionBar.GetActionTexture=function(slot) return 70000+slot end
C_ActionBar.HasAction=function() return true end
UIParent:SetScale(.8)
local menu,cursorX,cursorY,down
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateDivider=function() end,CreateRadio=function() end}
    function menu:CreateButton(name,fn) self[name]=fn;return self end
    function menu:CreateCheckbox(label,selected,toggle) self[label]={selected=selected,toggle=toggle} end
    build(nil,menu)
end}
function GetCursorPosition() return cursorX,cursorY end
function IsMouseButtonDown() return down end
local function near(actual,expected) assert(math.abs(actual-expected)<.001,tostring(actual).." vs "..expected) end
local function click(button) assert(button:IsVisible()); button.scripts.OnClick(button,"LeftButton") end
local function drag(panel,x,y)
    local handle=panel.handle
    assert(handle:IsVisible())
    local scale=UIParent:GetEffectiveScale()
    cursorX,cursorY,down=75,125,true
    handle.scripts.OnMouseDown(handle,"LeftButton")
    cursorX,cursorY=cursorX+(x-panel.layoutX)*scale,cursorY+(y-panel.layoutY)*scale
    handle.parent.scripts.OnUpdate(handle.parent)
    down=false
    handle.scripts.OnMouseUp(handle,"LeftButton")
end
local function title(panel)
    if not panel.watchGroup then return end
    local visible={}
    for _,p in ipairs(panel.watchGroup) do
        if p.watchTitle:IsShown() then visible[#visible+1]=p.watchTitle:GetText() end
    end
    assert(#visible<=1)
    return visible[1]
end
local p=T.db.wow
T.InitPanelModes(T.char); T.SetLayout("focus"); T.Refresh(); T.OpenPanels()
local options=TartarusDeckEditor.panelEditor.reminderOptions
click(options); assert(not menu["Snap nearby reminders"].selected() and menu["Move and resize snapped reminders together"].selected())
for _,spec in ipairs({{2,"Shift"},{3,"Shift"},{4,"Ctrl"},{5,"Alt"}}) do T.ToggleWatch(p,unpack(spec)) end
local a,b,c,d=TartarusDeckWatchwowShift2,TartarusDeckWatchwowShift3,TartarusDeckWatchwowCtrl4,TartarusDeckWatchwowAlt5
assert(a:IsVisible() and b:IsVisible() and not a.watchGroup and not b.watchGroup)
scene:Click("Place reminders")
T.SaveClusterPlacement(a,0,60,1)
T.SaveClusterPlacement(b,-100,150,1)
T.SaveClusterPlacement(c,180,60,1)
T.SaveClusterPlacement(d,-240,-15,1)
T.RebuildWatchGroups()
drag(b,42,60); near(b.layoutX,42); assert(not b.watchGroup)
-- Right-click the pin during arrangement to change snapping. Five pixels is 6.25 UI units here.
b.handle.scripts.OnMouseUp(b.handle,"RightButton")
menu["Snap nearby reminders"].toggle()
drag(b,45,60); near(b.layoutX,45); assert(not b.watchGroup)
drag(b,43.5,59); near(b.layoutX,38); near(b.layoutY,60)
assert(a.watchGroup and a.watchGroup==b.watchGroup and title(a)=="Shift")
drag(b,78,85); near(a.layoutX,40); near(a.layoutY,85); near(c.layoutX,180); near(d.layoutX,-240)
drag(c,118,85); near(c.layoutX,116); assert(c.watchGroup==a.watchGroup and title(a)=="Shift / Ctrl")
-- Disable snapping independently of group dragging. A disconnected pin stays where it was.
c.handle.scripts.OnMouseUp(c.handle,"RightButton"); menu["Snap nearby reminders"].toggle()
drag(a,20,70); near(b.layoutX,58); near(c.layoutX,96); near(d.layoutY,-15)
drag(a,900,600); near(a.layoutX,800-3*38); near(a.layoutY,450); near(c.layoutX,800-38)
drag(a,20,70)
a.handle.scripts.OnMouseUp(a.handle,"RightButton"); menu["Hide modifier prefixes"].toggle()
assert(a.badge.chord:GetText()=="1" and a.badge.entry.chord=="S-1")
T.CloseArrangement()
held,combat="Shift",true; T.PaintWatches()
assert(not a:IsVisible() and not b:IsVisible() and c:IsVisible() and title(c)=="Ctrl")
held="Ctrl"; T.PaintWatches(); assert(a:IsVisible() and not c:IsVisible() and title(a)=="Shift")
held,combat="Base",false; T.PaintWatches(); assert(title(a)=="Shift / Ctrl")
T.Refresh()
near(a.layoutX,20); near(c.layoutX,96); assert(title(a)=="Shift / Ctrl")
T.OpenPanels(); click(options); menu["Show group modifier titles"].toggle()
assert(not title(a))
scene:Click("Place reminders")
a.handle.scripts.OnMouseUp(a.handle,"RightButton"); menu["Move and resize snapped reminders together"].toggle()
drag(b,350,-200); near(a.layoutX,20); near(c.layoutX,96); assert(not a.watchGroup and not b.watchGroup and not c.watchGroup)
-- A first unplaced reminder used as a docking target receives a durable anchor.
T.CloseArrangement()
T.ToggleWatch(p,2,"Alt")
local fresh=TartarusDeckWatchwowAlt2
assert(fresh:IsVisible() and not T.char.clusterLayout[fresh.clusterKey])
T.OpenPanels(); scene:Click("Place reminders")
d.handle.scripts.OnMouseUp(d.handle,"RightButton"); menu["Snap nearby reminders"].toggle()
drag(d,fresh.layoutX+fresh:GetWidth()*fresh.zoom+2,fresh.layoutY)
assert(d.watchGroup and d.watchGroup==fresh.watchGroup and T.char.clusterLayout[fresh.clusterKey])
T.ToggleWatch(p,2,"Alt"); assert(not d.watchGroup and not fresh:IsVisible())
-- A shared grip uses the outer rectangle even if its representative is an
-- inner tile. Detaching a bridge gives both remaining components their own
-- identities, including a durable right to stay separate when placed flush.
T.CloseArrangement()
T.ToggleWatch(p,6,"Shift")
local e=TartarusDeckWatchwowShift6
local row={a,b,c,d,e}
local saved=T.char.clusterLayout
for i,pin in ipairs(row) do
    T.SaveClusterPlacement(pin,-160+(i-1)*38,135,1)
    saved[pin.clusterKey].watchGroup=nil
end
T.char.dragReminderGroups,T.char.snapReminders=true,true
local builds,paints=0,0
local refresh,paint=T.RefreshWatchOutlines,T.UpdateWatchOutline
T.RefreshWatchOutlines=function(list)
    assert(list==T.GetWatchGroups())
    builds=builds+1
    if refresh then refresh(list) end
end
T.UpdateWatchOutline=function(group)
    assert(group==group[1].watchGroup)
    paints=paints+1
    if paint then paint(group) end
end
T.RebuildWatchGroups()
assert(#T.GetWatchGroups()==1 and #a.watchGroup==5 and builds==1)
local shared=T.BeginWatchDrag(c)
assert(T.ResizeWatchDrag(shared,190*.25,38*.25,"GROUPBOTTOMRIGHT"))
near(a.layoutX,-160); near(a.layoutY,135)
near(e.layoutX+38*e.zoom,-160+190*1.25)
assert(paints==1 and builds==1)
assert(not T.ResizeWatchDrag(shared,190*.25,38*.25,"GROUPBOTTOMRIGHT") and paints==1)
local originalID=saved[c.clusterKey].watchGroup
local initialX=c.layoutX
local single=T.BeginWatchDrag(c,true)
assert(#single.members==1)
local remembered={}
local remember=T.RememberPanelPlacement
T.RememberPanelPlacement=function(key)
    if not remembered[key] then remembered[key]=T.CopyPanelPlacement(saved[key]) end
    remember(key)
end
assert(not T.MoveWatchDrag(single,0,0,true))
-- At 80% UI scale this is less than three physical pixels.
assert(not T.MoveWatchDrag(single,3.5,0,true))
assert(not next(remembered) and saved[c.clusterKey].watchGroup==originalID and builds==1)
assert(T.MoveWatchDrag(single,4,0,false))
near(c.layoutX,initialX+4)
assert(builds==2 and #T.GetWatchGroups()==2)
for _,pin in ipairs(row) do assert(remembered[pin.clusterKey].watchGroup==originalID) end
assert(not c.watchGroup and saved[c.clusterKey].watchGroup==false)
assert(#a.watchGroup==2 and a.watchGroup==b.watchGroup and d.watchGroup==e.watchGroup)
assert(saved[a.clusterKey].watchGroup~=saved[d.clusterKey].watchGroup)
assert(T.MoveWatchDrag(single,0,0,true))
near(c.layoutX,initialX)
T.RebuildWatchGroups()
assert(not c.watchGroup and #T.GetWatchGroups()==2)
-- Freely align the two resulting runs: neither absorbs the other on reload.
T.MoveWatchDrag(T.BeginWatchDrag(c,true),0,115,true)
T.char.snapReminders=false
T.MoveWatchDrag(T.BeginWatchDrag(d),-38*d.zoom,0,true)
T.Refresh()
near(b.layoutX+38*b.zoom,d.layoutX)
assert(a.watchGroup~=d.watchGroup and #a.watchGroup==2 and #d.watchGroup==2 and not c.watchGroup)
-- Restore the captured changes as Undo does. Original geometry and IDs agree
-- for every participant; a fresh rebuild recovers the complete group.
T.RememberPanelPlacement=remember
for key,value in pairs(remembered) do saved[key]=value end
T.Refresh(); assert(#a.watchGroup==5 and #T.GetWatchGroups()==1)
T.SetWatchPanels({}); assert(#T.GetWatchGroups()==0)
print("Reminder edge snapping at physical pixel threshold, independent groups, combat titles and prefix controls passed.")
