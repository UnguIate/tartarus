local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
T.Say=function(msg) assert(not msg:find("backup action buttons"),msg) end
local combat,held=false,"Base"
function InCombatLockdown() return combat end
function IsShiftKeyDown() return held=="Shift" end
function IsControlKeyDown() return held=="Ctrl" end
function IsAltKeyDown() return held=="Alt" end
local function near(a,b) assert(math.abs(a-b)<0.0001,tostring(a).." differs from "..tostring(b)) end
local menu
local function makeMenu()
    local m={}
    function m:CreateRadio(text,selected,choose,value) self[text]=function() choose(value) end end
    m.CreateCheckbox=m.CreateRadio
    function m:CreateButton(label,choose) self[label]=choose end
    function m:CreateTitle() end
    m.CreateDivider=m.CreateTitle
    return m
end
MenuUtil={CreateContextMenu=function(_,build) menu=makeMenu(); build(nil,menu) end}
local function click(b) assert(b:IsVisible() and b.enabled); b.scripts.OnClick(b,"LeftButton") end
local function choose(b,text)
    click(b); assert(menu[text],text)()
end

-- Old layout choices are translated once, including the two old companion behaviours.
local cases={{"dynamic","single","dynamic","single"},{"dynamic","fixed","dynamic","single"},
    {"dynamic","focus","dynamic","single"},{"dynamic","split","dynamic","split"},
    {"dynamic","rest","dynamic","rest"},{"compact","single","dynamic","split"},{"native","focus","native","single"}}
for _,c in ipairs(cases) do
    local ch={layout=c[1],dynamic={mode=c[2],static="Ctrl",hideRest=true,combatOnly=true},
        clusterLayout={CompactBase={x=20,y=23,scale=1.2},NativeFocusCenter={x=11,y=9,scale=1.4}},
        gridShapes={compact={preset="full",cols=6,rows=5}},second="Shift"}
    T.InitPanelModes(ch)
    assert(ch.layout==c[3] and ch.dynamic.mode==c[4] and not ch.dynamic.combatOnly)
    if c[1]=="compact" then
        assert(ch.clusterLayout.NativeDynamic.x==20 and ch.gridShapes.dynamic.cols==6 and ch.dynamic.static=="Shift")
    elseif c[2]=="focus" then assert(ch.clusterLayout.NativeDynamic.scale==1.4) end
    ch.dynamic.mode="single"; T.InitPanelModes(ch); assert(ch.dynamic.mode=="single")
end
local fresh={}; T.InitPanelModes(fresh); assert(fresh.layout=="native" and fresh.activeZoneBorders.native=="Layer colour")
local stationary={layout="dynamic",dynamic={mode="focus"},activeZoneBorders={focus="Gold"},
    clusterLayout={NativeFocusShift={x=31,y=55,scale=0.84}},nativeZones={{id="Zone5",layer="Shift"}}}
T.InitPanelModes(stationary)
assert(stationary.layout=="native" and stationary.activeZoneBorders.native=="Gold" and stationary.clusterLayout.NativeZone5.x==31)
local old={dpad={pad=true,padLayers={Shift=true}},wow={pad=false,thumbPanel=false}}
T.InitProfiles(old)
assert(old.dpad.thumbPanel and old.dpad.separatePadLayers and not old.wow.thumbPanel)
old.dpad.thumbPanel=false; T.InitProfiles(old); assert(not old.dpad.thumbPanel)

T.char.active="dpad"
T.InitPanelModes(T.char)
T.Refresh(); T.OpenPanels()
local e,p=TartarusDeckEditor,T.db.dpad
assert(e:GetWidth()>890 and e:GetHeight()>512 and e.movable)
assert(e.panelEditor.families.native:IsShown() and e.panelEditor.families.dynamic.label:GetText()=="Focus")
assert(not e.panelEditor.more and not e.panelEditor.families.compact)
local list=e.panelEditor.list
list.scripts.OnDragStart(list); assert(e.moving)
local cx,cy=UIParent:GetCenter()
e.GetCenter=function() return (cx+65)/e:GetScale(),(cy-38)/e:GetScale() end
list.scripts.OnDragStop(list); assert(not e.moving)
T.CloseEditor(); T.OpenPanels()
local _,_,_,x,y=e:GetPoint(1); near(x,65); near(y,-38)
UIParent:SetSize(700,410); e.scripts.OnEvent(e,"DISPLAY_SIZE_CHANGED")
assert(e:GetScale()<1); local _,_,_,offset=e:GetPoint(1); assert(math.abs(offset*e:GetScale())<12)
UIParent:SetSize(1600,900); e.scripts.OnEvent(e,"DISPLAY_SIZE_CHANGED")

scene:Click("Setup")
local thumb,pad=TartarusDeckThumbButtons,TartarusDeckNativePad
assert(thumb:IsVisible() and pad:IsVisible() and #pad.pages.Base.cells==4)
local buttons=thumb.pages.Base.mirrors
assert(buttons[1]:GetScale()==1.5 and buttons[2]:GetScale()==1 and buttons[1].thumbRing:IsVisible())
assert(buttons[1].icon.mask and buttons[1].cooldown.circular and not buttons[1].tartarusBezel:IsShown())
click(e.otherKeys)
assert(e.caps.HyperShift:IsVisible() and e.caps.HyperShift:GetWidth()>e.caps.KeymapCycle:GetWidth() and e.caps.HyperShift.texture.mask)
e.keyChooser:Hide()
local ax,ay=thumb.layoutX,thumb.layoutY
T.SaveClusterPlacement(pad,pad.layoutX-80,pad.layoutY+40,pad.zoom); T.Refresh()
near(thumb.layoutX,ax); near(thumb.layoutY,ay)
local px,py=pad.layoutX,pad.layoutY
T.SaveClusterPlacement(thumb,ax+50,ay,1); T.Refresh(); near(pad.layoutX,px); near(pad.layoutY,py)
choose(e.dpad,"8-way D-pad"); click(e.otherKeys)
assert(p.padWays==8 and #pad.pages.Base.cells==8 and e.caps.UpLeft:IsVisible())
for i,key in ipairs(T.eightDirections) do
    if T.diagonals[key] then assert(not T.Assignment("dpad",p,key,"Base")) end
    assert(pad.pages.Base.cells[i].entry.key==key)
end
click(e.caps.UpLeft)
assert(not e.keyChooser:IsVisible() and e.panelEditor.inspector:IsVisible())
assert(not e.assign.enabled and e.learn:IsVisible() and e.learn.enabled)
click(e.learn); e.capture.scripts.OnKeyDown(e.capture,"F8")
assert(not e.capture:IsShown() and T.Input("dpad",p,"UpLeft")=="F8")
scene:Click("Done",e.panelEditor.inspector)
assert(T.Learn("DownRight","F9"))
choose(e.padLayers,"Shift"); choose(e.padLayers,"Ctrl"); choose(e.padLayers,"Alt")
for i,layer in ipairs(T.layers) do
    assert(T.Change(p.binds[layer],"UpLeft","ACTIONBUTTON"..i))
    assert(T.BuildPlan("dpad",p)[T.Chord(layer,"F8")]=="ACTIONBUTTON"..i)
end
assert(pad.pages.Shift.attrs["rule-visibility"]=="[mod:shift] show; [mod:ctrl] hide; [mod:alt] hide; hide")
assert(pad.pages.Shift.cells[5].entry.command=="ACTIONBUTTON2")
choose(e.dpad,"4-way D-pad"); click(e.otherKeys)
assert(e.caps.Up:IsVisible() and not e.caps.UpLeft:IsVisible() and #pad.pages.Base.cells>=4)
e.keyChooser:Hide()
assert(not pad.pages.Base.cells[5]:IsShown() and not T.BuildPlan("dpad",p)["SHIFT-F8"])
assert(T.Change(p.binds.Shift,"Up","ACTIONBUTTON8"))
assert(T.BuildPlan("dpad",p)["SHIFT-,"]=="ACTIONBUTTON8")
-- A collision encountered only when re-enabling diagonals rolls back both the mode and the installed plan.
p.inputs.UpLeft="Q"; assert(not T.SetPadWays(p,8) and p.padWays==4 and p.pad)
p.inputs.UpLeft="F8"; choose(e.dpad,"8-way D-pad")
assert(T.BuildPlan("dpad",p)["SHIFT-F8"]=="ACTIONBUTTON2" and p.binds.Alt.UpLeft=="ACTIONBUTTON4")
choose(e.padLayers,"Show each layer as a separate D-pad")
assert(TartarusDeckNativePadShift:IsVisible() and pad.pages.Shift.attrs["rule-visibility"]=="hide")
choose(e.padLayers,"Show each layer as a separate D-pad")
assert(not TartarusDeckNativePadShift:IsVisible() and pad.pages.Shift.attrs["rule-visibility"]:find("mod:shift"))
-- The hardware chooser and all four action pages share one vertical axis.
local function checkDiagram()
    local centre,priorY
    for i,key in ipairs(T.thumbControls) do
        local cap=e.caps[key]
        local _,_,_,x,y=cap:GetPoint(1)
        local at=x+cap:GetWidth()/2
        if centre then near(at,centre); assert(y<priorY) end
        centre,priorY=at,y
        assert(cap.thumbRing:IsVisible())
    end
end
assert(thumb:GetHeight()==3.7*T.buttonSize and buttons[1]:GetScale()==1.5 and buttons[1].thumbRing:IsShown())
assert(buttons[1].icon.mask and buttons[1].cooldown.circular)
click(e.otherKeys); checkDiagram(); e.keyChooser:Hide()
choose(e.dpad,"Off"); assert(thumb:IsVisible() and not pad:IsVisible())
click(e.keypadThumbPanel); choose(e.dpad,"8-way D-pad"); assert(not thumb:IsVisible())

-- Place two reminders from different pages, then switch modifiers and edit one position.
scene:Click("Panels"); scene:Click("Focus")
local focus=TartarusDeckNativeDynamic
assert(focus.pages.Shift.attrs["rule-visibility"]:find("mod:shift") and not TartarusDeckNativeBase:IsShown())
C_ActionBar.GetActionTexture=function(slot) return 70000+slot end
C_ActionBar.HasAction=function() return true end
C_ActionBar.GetActionCooldownDuration=function(slot,ignoreGCD) return {slot=slot,ignore=ignoreGCD} end
local function pin(layer,key)
    held=layer
    local preview=e.panelEditor.focusPreview
    preview:Paint()
    assert(preview.main.layer==layer)
    local tile
    for _,cell in pairs(preview.main.cells) do
        if cell:IsVisible() and cell.key==key then tile=cell; break end
    end
    click(assert(tile))
    held="Base"; preview:Paint()
    assert(T.char.editorTab=="Panels" and e.panelEditor.inspector:IsVisible())
    scene:Click("Pin cooldown reminder",e.panelEditor.inspector)
    assert(T.IsWatched(p,key,layer) and not T.IsWatched(p,key,"Base"))
    scene:Click("Done",e.panelEditor.inspector)
end
pin("Shift",2); pin("Ctrl",3)
local a,b=TartarusDeckWatchdpadShift2,TartarusDeckWatchdpadCtrl3
assert(a:IsVisible() and b:IsVisible() and a.badge.slot and b.badge.slot)
T.SaveClusterPlacement(a,70,122,1.2); T.SaveClusterPlacement(b,-155,31,.8)
held="Shift"; combat=true; T.PaintWatches()
assert(not a:IsShown() and b:IsShown() and not T.SetPadWays(p,4))
held="Ctrl"; T.PaintWatches(); assert(a:IsShown() and not b:IsShown())
combat=false; scene:Click("Panels"); scene:Click("Place reminders")
assert(a.handle:IsVisible() and b.handle:IsVisible() and a.handle~=b.handle)
T.SaveClusterPlacement(a,98,130,1.2); T.CloseArrangement()
assert(a:IsVisible() and not b:IsShown()); near(b.layoutX,-155); near(b.layoutY,31)
T.Refresh(); near(a.layoutX,98); near(b.layoutX,-155)
T.OpenPanels()
local function selectCompanion(label,choice)
    local control=label=="Layer" and e.panelEditor.companionLayer or e.panelEditor.companion
    choose(control,choice)
end
T.ChooseBorderColour("active","Gold"); T.SetBorderWidth("active",2)
selectCompanion("Off","Dim in combat")
assert(T.GetPanelBorderMode()~="off" and T.GetActiveZoneColour()=="Gold" and T.GetBorderWidth("active")==2)
assert(T.char.dynamic.mode=="rest" and TartarusDeckNativeStatic:IsVisible())
selectCompanion("Layer","Shift")
assert(TartarusDeckNativeStatic.stock.mirrors[1].restShield.attrs["rule-visibility"]:find("combat"))
selectCompanion("Dim in combat","Hide in combat")
assert(TartarusDeckNativeStatic.stock.attrs["rule-visibility"]:find("%[combat%] hide"))
selectCompanion("Hide in combat","Off"); assert(not TartarusDeckNativeStatic:IsShown())
T.ToggleWatch(p,2,"Shift"); assert(not a:IsVisible() and T.IsWatched(p,3,"Ctrl")); near(b.layoutX,-155)
T.SetLayout("native"); assert(not b:IsVisible() and not focus:IsVisible())
print("Public modes, migration, independent watch positions, real modifier rules, eight-way bindings, hardware circles and draggable options passed.")
