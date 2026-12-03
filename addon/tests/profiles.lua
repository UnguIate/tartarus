-- Run from wow-tartarus-deck with Lua 5.1: lua tests/profiles.lua
local T, overrides = {}, {}
local combat, reject, writes = false, nil, 0
local ordinary = { TAB = "TARGETNEARESTENEMY", ESCAPE = "TOGGLEGAMEMENU", SPACE = "JUMP" }
function CreateFrame() return {} end
function InCombatLockdown() return combat end
function GetBindingAction(key) return ordinary[key] or "" end
function ClearOverrideBindings()
    assert(not combat)
    overrides, writes = {}, writes + 1
end
function SetOverrideBinding(_, priority, key, command)
    assert(not combat and priority == false)
    if key == reject then reject = nil; error("simulated client rejection") end
    overrides[key] = command
end
for _, name in ipairs({"Layout", "Bindings", "FingerGuides"}) do
    assert(loadfile("TartarusDeck/" .. name .. ".lua"))("TartarusDeck", T)
end
T.Refresh, T.Say = function() end, function() end
T.db, T.char = {}, {active = "off"}
T.InitProfiles(T.db)
local wow, sweet, dragon = T.db.wow, T.db.sweetie, T.db.dpad
assert(T.Select("wow") and overrides.W == "ACTIONBUTTON2" and overrides["SHIFT-W"] == "ACTIONBUTTON8")
assert(overrides["CTRL-A"] == "MULTIACTIONBAR2BUTTON1" and overrides["ALT-1"] == "MULTIACTIONBAR7BUTTON7")
assert(overrides.Z == "SHAPESHIFTBUTTON1" and overrides.X == "SHAPESHIFTBUTTON2" and overrides.C == "SHAPESHIFTBUTTON3")
assert(overrides.M == "TOGGLEWORLDMAP" and overrides.NUMPADMULTIPLY == "TOGGLESHEATH")
assert(overrides.I == "TOGGLEPROFESSIONBOOK" and overrides.SPACE == "JUMP")
assert(not overrides.UP and not overrides.LSHIFT and not overrides.TAB)
local before = writes
assert(T.Change(wow, "left", true) and writes == before and wow.left and not sweet.left)
assert(T.EditReason("wow", wow, 19, "Base") and T.EditReason("wow", wow, 24, "Shift"))
assert(T.Learn(19, "F10"))
assert(not T.EditReason("wow", wow, 19, "Base"))
assert(T.Change(wow.binds.Base, 19, "ACTIONBUTTON6") and overrides.F10 == "ACTIONBUTTON6")
assert(T.Change(wow.binds.Shift, 19, "ACTIONBUTTON11") and overrides["SHIFT-F10"] == "ACTIONBUTTON11")
assert(T.Change(wow, "left", false) and overrides.F10 == "ACTIONBUTTON6")
assert(T.Change(wow.inputs, 19, nil) and not overrides.F10 and not overrides.LSHIFT)
assert(T.BindingKey("wow", wow, 13) == 7)
assert(T.Change(wow.binds.Base, 7, "ACTIONBUTTON5") and overrides.TAB == "ACTIONBUTTON5")
assert(T.Effective("wow", wow, 13, "Base") == "ACTIONBUTTON5")
assert(T.Learn(13, "F11") and T.BindingKey("wow", wow, 13) == 13)
assert(T.Change(wow.binds.Base, 13, "ACTIONBUTTON6") and overrides.F11 == "ACTIONBUTTON6")
assert(not T.Learn(24, "F11") and not wow.inputs[24])
assert(T.Change(wow.binds.Base, 7, false) and not overrides.TAB)
assert(T.Effective("wow", wow, 7, "Base") == ordinary.TAB)
assert(T.Select("sweetie") and not overrides.F11)
for chord, command in pairs({UP = "MOVEFORWARD", E = "MOVEFORWARD", LEFT = "STRAFELEFT", S = "STRAFELEFT",
    DOWN = "MOVEBACKWARD", D = "MOVEBACKWARD", RIGHT = "STRAFERIGHT", F = "STRAFERIGHT"}) do
    assert(overrides[chord] == command, chord)
end
assert(T.SharedJump("sweetie", sweet) and overrides.SPACE == "JUMP" and not overrides.M)
assert(T.EditReason("sweetie", sweet, 23, "Base") and T.Learn(23, "M"))
assert(overrides.M == "TOGGLEWORLDMAP" and overrides.SPACE == "JUMP")
assert(T.Change(sweet, "move", "WASD") and overrides.W == "MOVEFORWARD" and overrides.LEFT == "MOVEBACKWARD")
assert(overrides.S == "MOVEBACKWARD" and overrides.A == "STRAFELEFT" and overrides.D == "STRAFERIGHT")
assert(T.Select("dpad") and overrides[","] == "ACTIONBUTTON2" and overrides["."] == "MULTIACTIONBAR1BUTTON3")
assert(overrides.NUMPADMINUS == "MULTIACTIONBAR1BUTTON1" and overrides.NUMPADMULTIPLY == "MULTIACTIONBAR1BUTTON2")
assert(overrides.BUTTON5 == "JUMP")
assert(T.Change(dragon, "move", "ESDF") and overrides[","] == "ACTIONBUTTON3")
assert(T.Change(dragon.binds.Base, "Up", "ACTIONBUTTON12") and overrides[","] == "ACTIONBUTTON12")
assert(T.Change(dragon, "pad", false) and not overrides[","])
assert(T.Select("wow") and overrides.F11 == "ACTIONBUTTON6")
reject = "SHIFT-1"
assert(not T.Change(wow.binds.Base, 2, "ACTIONBUTTON12"))
assert(wow.binds.Base[2] == nil and overrides["1"] == "MULTIACTIONBAR5BUTTON1" and overrides.F11 == "ACTIONBUTTON6")
combat = true
T.Select("sweetie")
assert(T.pending == "sweetie" and T.char.active == "wow" and overrides.W == "ACTIONBUTTON2")
T.Select("dpad")
assert(T.pending == "dpad" and not T.Change(wow, "left", true))
combat = false
assert(T.Select(T.pending) and not T.pending and T.char.active == "dpad")
assert(T.Select("off") and next(overrides) == nil and ordinary.TAB == "TARGETNEARESTENEMY")
print("Profile routing, hardware aliases, layers, left-column editing, rollback and combat switching passed.")

assert(T.Select("dpad") and T.Change(dragon, "pad", true))
ordinary["CTRL-,"] = "OPENALLBAGS"
for i,layer in ipairs(T.padModifiers) do
    assert(T.EditReason("dpad",dragon,"Up",layer))
    assert(T.Change(dragon.padLayers, layer, true) and not T.EditReason("dpad",dragon,"Up",layer))
    for j,dir in ipairs(T.directions) do
        local chord = T.Chord(layer, T.Input("dpad",dragon,dir))
        if ordinary[chord] then
            assert(not overrides[chord] and T.Effective("dpad",dragon,dir,layer) == ordinary[chord])
        else assert(overrides[chord] == T.barPrefixes[4]..((i-1)*4+j)) end
    end
end
assert(T.Change(dragon.binds.Ctrl, "Up", "ACTIONBUTTON4") and overrides["CTRL-,"]=="ACTIONBUTTON4")
assert(T.Change(dragon.padLayers, "Ctrl", nil) and not overrides["CTRL-,"])
assert(T.Change(dragon.padLayers, "Ctrl", true) and overrides["CTRL-,"]=="ACTIONBUTTON4")
local shift,ctrl,alt
function IsShiftKeyDown() return shift end
function IsControlKeyDown() return ctrl end
function IsAltKeyDown() return alt end
T.char.dynamic = {mode="split",static="Alt"}
local allowed = T.DynamicLayers()
shift,ctrl,alt = false,false,true
assert(T.HeldLayer(allowed) == "Base" and T.HeldLayer() == "Alt")
shift,ctrl = true,true
assert(T.HeldLayer(allowed) == "Shift" and T.HeldLayer({Ctrl=true}) == "Ctrl")
assert(T.LayerVisibility("Ctrl",{Ctrl=true}) == "[mod:ctrl] show; hide")
print("Modified D-pad bindings, ordinary chords, stored edits and Dynamic modifier priority passed.")

-- Exactly one secure Focus page matches each combination of held and enabled modifiers.
local function visible(rule)
    local down = {shift=shift, ctrl=ctrl, alt=alt}
    for clause in rule:gmatch("[^;]+") do
        local mod = clause:match("%[mod:(%a+)%]")
        if not mod or down[mod] then return clause:match("(%a+)$") == "show" end
    end
end
T.char.dynamic = {mode="single", static="Alt"}
for mask=0,7 do
    shift,ctrl,alt=mask%2==1,math.floor(mask/2)%2==1,mask>=4
    for _,enabled in ipairs({T.DynamicLayers(),{Ctrl=true,Alt=true},{}}) do
        local held=T.HeldLayer(enabled)
        for _,layer in ipairs(T.layers) do
            assert(visible(T.LayerVisibility(layer,enabled))==(held==layer))
        end
    end
end
T.char.dynamic.mode="split"
assert(T.DynamicLayers().Shift and not T.DynamicLayers().Alt)
T.char.dynamic.layers={Alt=true}
assert(T.DynamicLayers().Alt and not T.DynamicLayers().Shift)
print("Focus selects exactly one page for every combination of held and enabled modifiers.")

for _, layer in ipairs(T.padModifiers) do
    assert(T.ShortChord(layer, "Q") == layer:sub(1,1).."-Q")
    assert(T.ShortChord(layer, "Q", true) == "Q")
    assert(T.WithoutLayerModifier(T.Chord(layer, "Q"), layer) == "Q")
end
assert(T.ShortChord("Shift", "NUMPADMINUS", true) == "N-")
assert(T.WithoutLayerModifier("CTRL-SHIFT-Q", "Shift") == "CTRL-Q")
assert(T.WithoutLayerModifier("SHIFT-CTRL--", "Shift") == "CTRL--")
assert(T.WithoutLayerModifier("ALT--", "Alt") == "-")
assert(T.WithoutLayerModifier("ALT-Q", "Shift") == "ALT-Q")
assert(T.WithoutLayerModifier("LSHIFT", "Shift") == "LSHIFT")

assert(T.Input("dpad",dragon,"HyperShift")=="SPACE" and T.Input("dpad",dragon,"KeymapCycle")=="M")
assert(T.Input("dpad",dragon,"ProfileCycle")=="B" and T.BindingKey("dpad",dragon,"ProfileCycle")==25)
assert(T.Effective("dpad",dragon,"HyperShift","Base")=="JUMP" and not overrides.SPACE and not overrides.M)
assert(T.EditReason("dpad",dragon,"ProfileCycle","Base"):find("Key 25") and overrides.B=="TOGGLESHEATH")
assert(not T.Learn("ProfileCycle","M") and not dragon.inputs.ProfileCycle)
assert(T.Learn("ProfileCycle","F12") and not T.EditReason("dpad",dragon,"ProfileCycle","Base"))
for _,layer in ipairs(T.layers) do
    assert(T.Change(dragon.binds[layer],"ProfileCycle","ACTIONBUTTON4"))
    assert(overrides[T.Chord(layer,"F12")]=="ACTIONBUTTON4")
end
assert(overrides.B=="TOGGLESHEATH" and T.Select("wow") and not overrides.F12 and not overrides["SHIFT-F12"])
assert(T.Select("dpad") and overrides["CTRL-F12"]=="ACTIONBUTTON4")
combat=true
assert(not T.Learn("ProfileCycle","F9") and dragon.inputs.ProfileCycle=="F12")
combat=false
assert(T.Change(dragon.inputs,"ProfileCycle",nil) and not overrides.F12 and overrides.B=="TOGGLESHEATH")
assert(T.Change(dragon,"pad",false) and not overrides["SHIFT-F12"] and not overrides[","] and overrides.B=="TOGGLESHEATH")
assert(T.Change(dragon,"pad",true))

local defaults = {Index={5,6,11,12,17,18,23,27}, Middle={4,10,16,22}, Ring={2,3,9,15,21,26}, Pinky={20}}
for finger,keys in pairs(defaults) do for _,position in ipairs(keys) do assert(T.FingerFor(dragon,position)==finger) end end
for _,position in ipairs({1,7,8,13,14,19,24,25,"Left","HyperShift","Mouse1"}) do assert(not T.FingerFor(dragon,position)) end
local bindingWrites=writes
T.SetFinger(dragon,4,nil)
assert(T.FingerFor(dragon,4)==nil and dragon.fingers[4]==false and T.FingerFor(wow,4)=="Middle")
T.SetFinger(dragon,4,"Middle")
assert(T.FingerFor(dragon,4)=="Middle" and dragon.fingers[4]==nil)
T.SetFinger(dragon,"Mouse1","Thumb")
assert(T.FingerFor(dragon,"Mouse1")=="Thumb" and not T.FingerFor(sweet,"Mouse1") and writes==bindingWrites)
print("Thumb key aliases, learning, modifiers and profile-specific finger assignments passed.")

-- The stick can stay analogue while its three neighbouring buttons send ordinary keys.
assert(T.Select("wow") and wow.move=="Stick" and not wow.pad)
local functionInputs = {HyperShift="F8", KeymapCycle="F9", ProfileCycle="F10"}
for index, layer in ipairs(T.layers) do
    assert(T.EditReason("wow",wow,"Up",layer))
    for control, input in pairs(functionInputs) do
        assert(not T.EditReason("wow",wow,control,layer))
        if layer=="Base" then assert(T.Learn(control,input)) end
        local command = "ACTIONBUTTON"..index
        assert(T.Change(wow.binds[layer],control,command) and overrides[T.Chord(layer,input)]==command)
    end
end
assert(not T.Learn("HyperShift","F9") and not T.Learn(19,"F10"))
assert(T.Select("off") and not next(overrides))
assert(T.Select("wow") and not overrides.UP and overrides["ALT-F9"]=="ACTIONBUTTON4")
assert(T.Change(wow,"pad",true) and not wow.padLayers.Ctrl and overrides["CTRL-F10"]=="ACTIONBUTTON3")
assert(T.Change(wow,"pad",false) and overrides["SHIFT-F8"]=="ACTIONBUTTON2")

-- A dormant direction need not reserve its keystroke. When enabled it owns a shared input.
assert(T.Select("dpad") and T.Change(dragon,"pad",false) and T.Learn("ProfileCycle",","))
assert(T.Change(dragon.binds.Base,"ProfileCycle","ACTIONBUTTON4") and overrides[","]=="ACTIONBUTTON4")
assert(T.Change(dragon,"pad",true) and T.BindingKey("dpad",dragon,"ProfileCycle")=="Up")
assert(overrides[","]=="ACTIONBUTTON12" and T.EditReason("dpad",dragon,"ProfileCycle","Base"):find("D%-pad up"))
assert(T.Change(dragon,"pad",false) and overrides[","]=="ACTIONBUTTON4")
assert(T.Change(dragon.inputs,"ProfileCycle",nil) and not overrides[","] and overrides.B=="TOGGLESHEATH")

-- Changing movement layouts must still activate a profile whose thumb output now also moves the player.
assert(T.Select("sweetie") and T.Change(sweet,"move","Stick") and T.Learn("HyperShift","E"))
assert(T.Change(sweet.binds.Base,"HyperShift","ACTIONBUTTON10"))
assert(T.Change(sweet.binds.Alt,"HyperShift","ACTIONBUTTON11"))
assert(T.Change(sweet,"move","ESDF") and overrides.E=="MOVEFORWARD" and overrides["ALT-E"]=="ACTIONBUTTON11")
assert(T.EditReason("sweetie",sweet,"HyperShift","Base") and not T.EditReason("sweetie",sweet,"HyperShift","Alt"))
assert(T.Change(sweet,"move","Stick") and overrides.E=="ACTIONBUTTON10")
print("All three joystick-side buttons bind independently across four layers with analogue movement, shared inputs and profile changes.")
