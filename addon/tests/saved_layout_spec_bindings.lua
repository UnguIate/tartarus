local T = {layers={"Base","Shift","Ctrl","Alt"}, profileLabels={wow="Analog preset"}, char={active="wow", specBindingsEnabled=true}}
local function bindings(command)
    return {Base={[9]=command}, Shift={}, Ctrl={}, Alt={}}
end
local function actions(command)
    return {binds=bindings(command), snap={wow={Base={[9]={command=command}}}}, extras={["Base/9"]=command}}
end
local shared, arms, tank = actions("shared"), actions("Arms"), actions("tank")
local p = {binds=shared.binds, thumbMenuExtras=shared.extras, inputs={[9]="W"}}
T.db = {wow=p}
T.char.snapFlex = shared.snap
local active, pending = arms, false
function T.KeyBindings() assert(not pending); return active.binds end
function T.SpecSnapBindings() assert(not pending); return active.snap end
function T.SpecThumbExtras() assert(not pending); return active.extras end
function T.SpecBindingEditError() return pending and "Talent group pending." or nil end
function InCombatLockdown() return false end
function T.ReleaseNative() end
function T.ClearZoneHistory() end
function T.Refresh() end
function T.Say() end
local accept = true
function T.Select() return accept, "Rejected inputs." end
assert(loadfile("TartarusDeck/SavedLayouts.lua"))("TartarusDeck", T)

local function check(group, expected)
    assert(group.binds.Base[9]==expected)
    assert(group.snap.wow.Base[9].command==expected)
    assert(group.extras["Base/9"]==expected)
end

T.char.layout = "native"
assert(T.SaveNamedLayout("Arms keypad",false,true))
assert(T.TogglePresetLayout("Arms keypad"))
local saved = T.GetSavedLayout("Arms keypad")
assert(saved.bindings.binds.Base[9]=="Arms" and saved.snap.Base[9].command=="Arms")
assert(saved.bindings.thumbMenuExtras["Base/9"]=="Arms")
active = tank
p.inputs[9], T.char.layout = "F9", "dynamic"
-- A default can apply even while the game is still resolving the new talent
-- group. No action accessor may run during this automatic layout restore.
pending = true
assert(T.LoadPresetDefault("wow",true))
assert(p.inputs[9]=="W" and T.char.layout=="native")
check(tank,"tank"); check(arms,"Arms"); check(shared,"shared")
assert(not T.LoadNamedLayout("Arms keypad",false,true))
assert(not T.SaveNamedLayout("Pending",false,true))
pending = false

accept = false
assert(not T.LoadNamedLayout("Arms keypad",false,true))
check(tank,"tank"); check(arms,"Arms"); check(shared,"shared")
accept = true
assert(T.LoadNamedLayout("Arms keypad",false,true))
check(tank,"Arms"); check(arms,"Arms"); check(shared,"shared")
tank.binds.Base[9], tank.extras["Base/9"] = "edited", "edited"
tank.snap.wow.Base[9].command = "edited"
check(arms,"Arms"); check(shared,"shared")
assert(saved.bindings.binds.Base[9]=="Arms" and saved.snap.Base[9].command=="Arms")
assert(saved.bindings.thumbMenuExtras["Base/9"]=="Arms")
print("Named layouts capture the active spec, restore it explicitly, and preserve it on automatic preset changes.")
