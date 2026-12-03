local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local devices,selected={},0
C_CVar={GetCVar=function() return tostring(selected) end,SetCVar=function(_,v) selected=v end}
C_GamePad={GetAllDeviceIDs=function() local l={}; for k in pairs(devices) do l[#l+1]=k end; return l end,
    IsEnabled=function() return true end,GetDeviceRawState=function(i) return devices[i] end,
    GetCombinedDeviceID=function() return 90 end}
local raw={vendorID=0x1532,productID=0x2eb,rawAxes={-.80,0}}
local out={vendorID=0x1209,productID=9,rawAxes={-.28,-.49}}
devices[4],devices[5],devices[90]=raw,out,raw
local T=scene:Load()
T.db.wow.stickCorrection=false
T.db.wow.thumbPanel=true
T.db.wow.keyLabels="physical"
T.Refresh(); T.OpenStickAngle()
assert(selected==4 and not TartarusDeckStickCompass)
local editor=TartarusDeckEditor
local dialog=editor.stickPanel
local function tick(f) f.scripts.OnUpdate(f,.04) end
local function near(a,b) assert(math.abs(a-b)<.001,tostring(a).." vs "..tostring(b)) end
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateRadio=function(self,label,_,choose,value)
        self[label]=function() return choose(value) end
    end}; build(nil,menu)
end}
local function display()
    scene:Click("Styles & display",editor.pages.Compass)
    return editor.pages.Compass
end
local function mode(label)
    display()
    editor.circleMode.scripts.OnClick(editor.circleMode,"LeftButton")
    assert(menu[label],label)()
end
local function clickControl(button)
    assert(button.enabled and button:IsVisible())
    button.scripts.OnClick(button,"LeftButton")
end
assert(T.char.editorTab=="Compass" and editor.compassSection=="stick" and dialog:GetParent()==editor.pages.Compass)
tick(dialog)
scene:Click("Set my forward",dialog); tick(dialog); dialog:Start()
assert(scene:Button("Cancel capture",dialog))
dialog.scripts.OnKeyDown(dialog,"ESCAPE"); tick(dialog)
assert(scene:Button("Set my forward",dialog) and dialog:IsVisible())
mode("Both")
local panel=TartarusDeckStickCompass; tick(panel)
local face=panel.dial
assert(face:IsVisible() and face.raw.dot:IsVisible() and face.out.dot:IsVisible())
assert(face.raw.text:GetText()=="Physical  -90°" and face.out.text:GetText()=="Corrected  -30°")
-- The HUD caption switch applies to both readings at once, including at rest.
local withLabels=panel:GetHeight()
clickControl(editor.circleLabels); tick(panel)
assert(T.char.hideCircleLabels and not face.raw.text:IsShown() and not face.out.text:IsShown())
assert(face.raw.dot:IsVisible() and face.raw.ray:IsVisible() and face.out.dot:IsVisible() and face.out.ray:IsVisible())
assert(withLabels-panel:GetHeight()==28)
T.SyncDirectionCircle(); T.LayoutDirectionCircle(false); tick(panel)
assert(not face.raw.text:IsVisible() and not face.out.text:IsVisible())
clickControl(editor.circleLabels); tick(panel)
assert(not T.char.hideCircleLabels and panel:GetHeight()==withLabels and face.raw.text:IsVisible() and face.out.text:IsVisible())
local function point(mark)
    local _,_,_,x,y=mark.dot:GetPoint(1); return x,y
end
local x,y=point(face.raw); near(x,-.8*face.reach); near(y,0)
x,y=point(face.out); near(x,-.28*face.reach); near(y,.49*face.reach)
-- Reorient only the blue diagram. It must never rotate an already-corrected reading.
scene:Click("Stick calibration",editor.pages.Compass)
tick(dialog); scene:Click("Physical reference · Controller axes",dialog)
menu["Device top is up (Synapse Rotated)"](); tick(panel)
x,y=point(face.raw); near(x,0); near(y,.8*face.reach); assert(face.raw.text:GetText()=="Physical  0°")
x,y=point(face.out); near(x,-.28*face.reach); near(y,.49*face.reach); assert(selected==4)
mode("Corrected"); tick(panel); assert(not face.raw.text:IsVisible())
devices[5]=nil; T.StickAngle.Scan(); tick(panel); assert(not face:IsVisible())
clickControl(editor.circleRest); tick(panel)
assert(face:IsVisible() and not face.out.dot:IsShown() and face.out.text:GetText()=="Corrected  —")
devices[5]=out; T.StickAngle.Scan(); tick(dialog)
mode("Both"); scene:Click("Stick calibration",editor.pages.Compass); tick(dialog); scene:Click("Use corrected",dialog); assert(selected==5)
raw.rawAxes,out.rawAxes={0,0},{0,0}; tick(panel)
assert(face:IsVisible() and not face.raw.dot:IsVisible() and not face.out.dot:IsVisible())
display(); clickControl(editor.circleRest); tick(panel); assert(not face:IsVisible())
-- Independent of the bar visibility. The same Arrange handle moves and resizes the circle.
T.char.bars=false; T.Refresh(); display(); clickControl(editor.circleMove)
tick(panel); assert(panel.handle:IsVisible() and face:IsVisible())
local cx,cy=60,60; function GetCursorPosition() return cx,cy end
function IsMouseButtonDown() return true end
local px,py=panel.layoutX,panel.layoutY
panel.handle.scripts.OnMouseDown(panel.handle,"LeftButton"); cx,cy=100,80
panel.handle.scripts.OnMouseUp(panel.handle,"LeftButton"); near(panel.layoutX,px+40); near(panel.layoutY,py+20)
panel.handle.scripts.OnMouseWheel(panel.handle,1); near(panel.zoom,1.05)
T.CloseArrangement(); T.Refresh(); near(T.char.clusterLayout.StickCompass.scale,1.05)
tick(panel); assert(not face:IsVisible())
T.char.active="sweetie"; T.SyncDirectionCircle(); assert(not panel:IsShown())
T.char.active="wow"; T.SyncDirectionCircle(); assert(panel:IsShown())
T.OpenStickAngle(); mode("Off"); assert(not panel:IsShown())
local offx,offy=T.StickAngle.DeviceVector(nil,nil,true); assert(not offx and not offy)
near(T.StickAngle.MeasuredOffset(-.5,.8660254,0,1),-30); assert(not T.StickAngle.MeasuredOffset(0,0,0,1))
-- Physical names stay in the editor detail and off the three thumb faces.
T.char.bars=true; T.Refresh()
scene:Click("Keybindings")
for _,k in ipairs(T.thumbControls) do
    local cap=editor.caps[k]
    assert(not cap.number:IsShown() and cap.label:GetText()=="")
    assert(T.KeypadLegend(T.db.wow,k,"Shift","F9",false)=="")
end
assert(TartarusDeckThumbButtons.pages.Shift.mirrors[1].hotkey:GetText()=="")
T.db.wow.keyLabels=nil; T.UpdateEditor()
assert(not editor.caps.HyperShift.number:IsShown() and editor.caps.HyperShift.label:GetText()=="B")
assert(T.KeypadLegend(T.db.wow,"Up","Base",",",true)==",")
print("Two real endpoints, housing-relative reference, rest display, resize and thumb labels passed.")
