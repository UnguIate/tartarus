local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local p=T.db.dpad
p.padLayers.Shift=true
p.binds.Shift.Up="ACTIONBUTTON9"
assert(T.Select("dpad",true))
T.OpenEditor()
scene:Click("Compass")
scene:Click("D-pad calibration")
local e=TartarusDeckEditor
local f=e.padCalibration
assert(T.char.editorTab=="Compass" and e.compassSection=="pad" and f:GetParent()==e.pages.Compass)
local four={"Up","Right","Down","Left"}
local eight={"Up","UpRight","Right","DownRight","Down","DownLeft","Left","UpLeft"}
local function send(event,key) f.scripts[event](f,key) end
local function tap(key) send("OnKeyDown",key); send("OnKeyUp",key) end
local function learn(order,keys)
    scene:Click("Start calibration",f)
    for i=1,#order do tap(keys[i]) end
    scene:Click("Save calibration",f)
end
local listening=false
function f:EnableKeyboard(on) listening=on end
assert(T.DeckOverride("SHIFT-,")=="ACTIONBUTTON9")
local angleRequest=TartarusDeckForwardRequest
scene:Click("Start calibration",f)
assert(listening)
-- Repeats, chords and duplicate diagonals must never shift the recording out of step.
send("OnKeyDown","F5"); send("OnKeyDown","F6"); send("OnKeyUp","F5"); send("OnKeyUp","F6")
tap("LSHIFT")
send("OnKeyDown","."); send("OnKeyDown","."); send("OnKeyUp","."); tap(".")
tap(","); tap("NUMPADMINUS"); tap("NUMPADMULTIPLY")
assert(not listening and not p.padCalibration and T.DeckOverride("SHIFT-,")=="ACTIONBUTTON9")
scene:Click("Save calibration",f)
local calibrated=p.padCalibration[4]
assert(calibrated.Up=="." and calibrated.Right=="," and calibrated.Down=="NUMPADMINUS" and calibrated.Left=="NUMPADMULTIPLY")
assert(T.DeckOverride("SHIFT-.")=="ACTIONBUTTON9" and T.DeckOverride("SHIFT-,")~="ACTIONBUTTON9")
assert(not T.db.sweetie.padCalibration and not T.db.wow.padCalibration)
local ok,err=T.SavePadCalibration("dpad",p,4,{Up="W",Right="F7",Down="F8",Left="F9"})
assert(not ok and err and p.padCalibration[4]==calibrated and T.DeckOverride("SHIFT-.")=="ACTIONBUTTON9")
assert(not T.SavePadCalibration("dpad",p,4,{Up="M",Right="F7",Down="F8",Left="F9"}))
assert(p.padCalibration[4]==calibrated)
assert(T.Learn("Up","F10") and T.Input("dpad",p,"Up")=="F10" and p.inputs.Up==nil)
assert(T.DeckOverride("SHIFT-F10")=="ACTIONBUTTON9")
assert(T.SetPadWays(p,8)); send("OnUpdate",.02); assert(f:IsVisible() and not listening)
T.OpenStickAngle()
local keys8={"F1","F2","F3","F4","F5","F6","F7","F8"}
learn(eight,keys8)
for i,dir in ipairs(eight) do assert(p.padCalibration[8][dir]==keys8[i]) end
assert(p.padCalibration[4].Up=="F10" and T.DeckOverride("SHIFT-F1")=="ACTIONBUTTON9")
scene:Click("Restore inputs",f)
assert(not p.padCalibration[8] and p.padCalibration[4].Up=="F10" and T.Input("dpad",p,"Up")==",")
scene:Click("Start calibration",f); tap("F4"); tap("ESCAPE"); assert(not listening)
assert(not p.padCalibration[8])
scene:Click("Start calibration",f); tap("F4")
local old=InCombatLockdown
function InCombatLockdown() return true end
send("OnEvent","PLAYER_REGEN_DISABLED")
assert(not listening and not p.padCalibration[8])
InCombatLockdown=old
T.OpenStickAngle(); scene:Click("Start calibration",f); tap("F4")
assert(T.Select("sweetie",true)); send("OnUpdate",.02)
assert(not f:IsVisible() and e.compassSection=="display" and not listening and not T.db.sweetie.padCalibration)
assert(T.Select("dpad",true)); assert(T.SetPadWays(p,4)); T.OpenStickAngle()
assert(T.Input("dpad",p,"Up")=="F10")
scene:Click("Restore inputs",f); assert(not p.padCalibration and T.DeckOverride("SHIFT-,")=="ACTIONBUTTON9")
-- A mixed analogue/D-pad preset has access to both calibrators.
assert(T.Select("wow",true)); assert(T.SetPadWays(T.db.wow,4)); T.OpenStickAngle()
assert(e.stickPanel:IsShown() and not f:IsShown())
scene:Click("Setup")
assert(e.dpad:IsVisible() and not e.stickPanel:IsVisible())
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateRadio=function() end,CreateDivider=function() end,
        CreateButton=function(self,name,action) self[name]=action end}
    build(nil,menu)
end}
e.dpad.scripts.OnClick(e.dpad,"LeftButton")
menu["Calibrate directions…"]()
assert(f:IsVisible() and not e.stickPanel:IsShown())
scene:Click("Start calibration",f); tap("F9")
scene:Click("Styles & display",e.pages.Compass)
assert(not listening and e.compassSection=="display" and not T.db.wow.padCalibration)
scene:Click("D-pad calibration",e.pages.Compass)
scene:Click("Start calibration",f); tap("F9")
T.CloseEditor(); assert(not f:IsShown() and not listening)
assert(TartarusDeckForwardRequest==angleRequest)
print("Four- and eight-way calibration, modifier bindings, collision rollback, capture cancellation and profile isolation passed.")
