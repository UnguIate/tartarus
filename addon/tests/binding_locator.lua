local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
Enum={BindingSet={Character=2}}
C_KeyBindings={GetBindingContextForAction=function() return 1 end}
function GetCurrentBindingSet() return 1 end
function GameTooltip:SetOwner(b) self.owner,self.lines,self.action=b,{},nil end
function GameTooltip:IsOwned(b) return self.owner==b end
function GameTooltip:AddLine(text) self.lines[#self.lines+1]=text end
function GameTooltip:SetAction(n) self.action=n end
local occupied=true
C_ActionBar.HasAction=function() return occupied end
C_ActionBar.GetActionTexture=function() return 77123 end -- identical spell art in every slot
local function enter(b) assert(b:IsVisible());b.scripts.OnEnter(b) end
local function leave(b) b.scripts.OnLeave(b) end
local function click(b) assert(b:IsVisible() and b.enabled); b.scripts.OnClick(b,"LeftButton") end
local function markers(wanted)
    local n=0
    for _,f in ipairs(scene.nodes) do
        if f.locatedFace then
            assert(f:IsVisible() and not f:IsMouseClickEnabled() and not f:IsMouseMotionEnabled())
            assert(not f.border:IsMouseClickEnabled() and f.all==f.locatedFace)
            if wanted then assert(f.locatedFace==wanted) end
            n=n+1
        end
    end
    return n
end
local function face(panel,key,layer)
    for _,v in ipairs(panel.buttonViews) do
        if v.entry.key==key and v.entry.layer==layer then return v.face or v.anchor,v end
    end
end
-- Physical keys 2 and 3 share a bound command as well as an icon.
T.db.wow.binds.Base[3]=T.Effective("wow",T.db.wow,2,"Base")
T.OpenPanels();T.Refresh()
local e=TartarusDeckEditor
local base,shift=TartarusDeckNativeBase,TartarusDeckNativeShift
local ui=e.panelEditor
enter(ui.grid.tiles[1]);assert(markers(face(base,2,"Base"))==1)
click(ui.grid.tiles[1]);assert(markers()==0)
scene:Click("Done",ui.inspector)
click(ui.listRows[2])
enter(ui.grid.tiles[1]);assert(markers(face(shift,2,"Shift"))==1)
leave(ui.grid.tiles[1]);assert(markers()==0)
scene:Click("Setup")
click(e.otherKeys)
enter(e.caps[2]);assert(markers(face(base,2,"Base"))==1)
click(e.layers.Shift);assert(markers()==0)
enter(e.caps[2]);assert(markers(face(shift,2,"Shift"))==1)
leave(e.caps[2]);assert(markers()==0)
e.keyChooser:Hide()
-- Setup should paint hardware keys only while their chooser is open.
local setFaceTexture, keypadPaints=T.SetFaceTexture,0
T.SetFaceTexture=function(...) keypadPaints=keypadPaints+1; return setFaceTexture(...) end
click(e.bindingSources.Mouse)
T.UpdateEditor()
assert(keypadPaints==0)
click(e.bindingSources.Setup)
assert(keypadPaints==0)
click(e.otherKeys)
assert(keypadPaints>=27)
T.SetFaceTexture=setFaceTexture
e.keyChooser:Hide()
click(e.bindingSources.Mouse)
local tile=e.mouseCaps[1]
local mouse=TartarusDeckNativeMouse
local command=select(3,T.MouseSlot(1,4))
enter(tile)
local view=mouse.buttonViews[1]
assert(view.entry.command==command and markers(view.face)==1 and GameTooltip.action==T.Slot(command))
assert(table.concat(GameTooltip.lines," "):find(T.CommandName(command),1,true))
-- Detaching or moving the same command keeps the marker over the actual slot.
local function menu()
    local m={}
    function m:CreateDivider() end
    function m:CreateButton(label,fn) local sub=menu();self[label]=fn or sub;return sub end
    return m
end
local m=menu()
T.MouseGroupMenu(m,mouse,view,false)
m["Make independent mouse group"]["This button"]()
local group=TartarusDeckNativeMouseGroupwow_mouse4_1
view=group.buttonViews[1]
T.EditButtonView(view,"position",3.25,-1.5)
view=group.buttonViews[1]
assert(markers(view.face)==1 and table.concat(GameTooltip.lines," "):find(group.clusterName,1,true))
T.EditButtonView(view,"hidden",true)
assert(markers()==0 and table.concat(GameTooltip.lines," "):find("No matching",1,true))
T.EditButtonView(group.buttonViews[1],"hidden",false)
occupied=false;T.char.hideUnused=true;T.Refresh()
assert(markers()==0 and not GameTooltip.action and table.concat(GameTooltip.lines," "):find("Empty action slot",1,true))
T.char.hideUnused=false;T.Refresh()
assert(markers(group.buttonViews[1].face)==1 and not GameTooltip.action)
occupied=true
T.Select("off",true);assert(markers()==0)
T.Select("wow",true)
enter(tile);assert(markers()==1)
click(e.bindingSources.Setup);assert(markers()==0)
T.db.dpad.thumbPanel=true
T.db.dpad.separatePadLayers=true
T.db.dpad.padLayers.Shift=true;T.Select("dpad",true);T.Refresh()
click(e.otherKeys); click(e.layers.Shift)
enter(e.caps.Up)
assert(markers(face(TartarusDeckNativePadShift,"Up","Shift"))==1)
leave(e.caps.Up)
local thumb=TartarusDeckThumbButtons
for layer,page in pairs(thumb.pages) do page:SetShown(layer=="Shift") end
enter(e.caps.HyperShift);assert(markers(face(thumb,"HyperShift","Shift"))==1)
leave(e.caps.HyperShift)
e.keyChooser:Hide()
-- In Focus, physically hidden pages stay hidden; a visible cooldown reminder can
-- identify an inactive layer even when the foreground slot uses the same artwork.
T.Select("wow",true);T.SetLayout("focus");T.ToggleWatch(T.db.wow,2,"Shift");T.Refresh()
local focus=TartarusDeckNativeDynamic
for layer,page in pairs(focus.pages) do page:SetShown(layer=="Base") end
local pin=TartarusDeckWatchwowShift2
click(e.otherKeys); click(e.layers.Shift)
enter(e.caps[2]);assert(pin:IsVisible() and markers(pin.badge)==1)
pin:Hide();T.RefreshBindingLocator("Shift");assert(markers()==0 and not focus.pages.Shift:IsVisible())
focus.pages.Shift:Show();T.RefreshBindingLocator("Shift");assert(markers(face(focus,2,"Shift"))==1)
T.CloseEditor();assert(markers()==0)
print("Binding tile hover locates exact commands and physical modifier controls across groups, pages, thumb, D-pad and reminders.")
