local T = {db={}, char={}}
assert(loadfile("TartarusDeck/Layout.lua"))("TartarusDeck", T)
local group, combat, refreshes, installs = 1, false, 0, 0
function InCombatLockdown() return combat end
C_SpecializationInfo = {GetActiveSpecGroup=function() return group end}
for _, id in ipairs(T.profiles) do
    T.db[id] = {binds={Base={[9]="SPELL Shield Slam", [15]=false}, Shift={}, Ctrl={}, Alt={}}}
end
T.db.wow.thumbMenuExtras = {["Base/HyperShift"]="OPENALLBAGS"}
T.char.snapFlex = {wow={Base={[3]={output="F10", command="SPELL Shield Slam"}}}}
local function loadModule()
    assert(loadfile("TartarusDeck/SpecBindings.lua"))("TartarusDeck", T)
end
loadModule()
local function keys(id) return T.KeyBindings(id or "wow", T.db[id or "wow"]) end
local function snap() return T.SpecSnapBindings().wow.Base[3] end
local function extra() return T.SpecThumbExtras("wow", T.db.wow) end
function T.SyncBindingOverrides()
    installs = installs + 1
    if keys().Base[9] == "invalid" then return nil, "release chord collision" end
    return true
end
function T.Refresh() refreshes = refreshes + 1 end

assert(T.SyncSpecBindings(true))
assert(keys() == T.db.wow.binds and T.SpecSnapBindings() == T.char.snapFlex)
assert(T.SetSpecBindingsEnabled(true) and T.SpecBindingLabel() == "Primary")
assert(keys() ~= T.db.wow.binds and keys().Base[15] == false)
keys().Shift[9] = "Primary-only"
snap().display = "press"
extra()["Base/HyperShift"] = "Primary-only"

group = 2
assert(T.SpecBindingEditError() and T.SyncSpecBindings())
assert(T.SpecBindingLabel() == "Secondary" and not T.SpecBindingEditError())
assert(not keys().Shift[9] and not snap().display and extra()["Base/HyperShift"] == "OPENALLBAGS")
keys().Base[9] = "SPELL Mortal Strike"
snap().command = "SPELL Sweeping Strikes"
keys("sweetie").Alt[3] = "Secondary ESDF only"
assert(not keys().Alt[3] and not keys("dpad").Alt[3])
local secondary = keys()
loadModule() -- Simulate /reload while the secondary talent group is active.
assert(T.SyncSpecBindings(true) and keys() == secondary and T.SpecBindingLabel() == "Secondary")
assert(installs == 2 and refreshes == 2)

combat, group = true, 1
assert(T.SyncSpecBindings() and T.SpecBindingLabel() == "Secondary" and T.SpecBindingEditError())
group = 2
assert(T.SyncSpecBindings() and not T.SetSpecBindingsEnabled(false))
combat = false
assert(T.SyncSpecBindings() and installs == 2)
group = 1
assert(T.SyncSpecBindings() and keys().Base[9] == "SPELL Shield Slam" and keys().Shift[9] == "Primary-only")
assert(snap().display == "press" and extra()["Base/HyperShift"] == "Primary-only")

-- A failed target plan leaves the installed source selected and blocks edits to it.
secondary.Base[9] = "invalid"
group = 2
local ok, err = T.SyncSpecBindings()
assert(not ok and err == "release chord collision" and T.SpecBindingLabel() == "Primary" and T.SpecBindingEditError())
secondary.Base[9] = "SPELL Mortal Strike"
assert(T.SyncSpecBindings() and keys() == secondary)
group = nil
assert(not T.SyncSpecBindings() and keys() == secondary and T.SpecBindingEditError())

-- A missing group on first login can display the account preset, but must never seed
-- or opt into a guessed talent group. Disabling while the API is unavailable is safe.
loadModule()
assert(not T.SyncSpecBindings(true) and not T.SpecBindingLabel() and keys() == T.db.wow.binds)
assert(T.SpecBindingEditError() and T.SetSpecBindingsEnabled(false) and not T.SpecBindingEditError())
assert(not T.SetSpecBindingsEnabled(true))
assert(keys().Base[9] == "SPELL Shield Slam" and not keys().Shift[9])
assert(snap().command == "SPELL Shield Slam" and not snap().display)
assert(extra()["Base/HyperShift"] == "OPENALLBAGS")
group = 2
assert(T.SetSpecBindingsEnabled(true) and keys() == secondary and snap().command == "SPELL Sweeping Strikes")
local original = T.char
T.char = {specBindingsEnabled=true}
assert(T.SyncSpecBindings(true) and keys() ~= secondary and keys().Base[9] == "SPELL Shield Slam")
assert(not next(T.SpecSnapBindings(true)) and not T.char.snapFlex)
T.char = original
assert(T.SyncSpecBindings(true) and keys() == secondary)
print("Talent groups preserve independent character, preset, modifier, release and menu bindings through swaps, errors and reloads.")
