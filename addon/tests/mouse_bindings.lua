-- Run from wow-tartarus-deck with Lua 5.1.
local T, lists, overrides = {}, {}, {}
local bindingSet, saves, combat, reject, failSave = 1, 0, false
function CreateFrame() return {} end
function InCombatLockdown() return combat end
function GetCurrentBindingSet() return bindingSet end
C_KeyBindings = {GetBindingContextForAction = function() return 7 end}
local function ordinary(key)
    for command, keys in pairs(lists) do
        for i, candidate in ipairs(keys) do if key == candidate then return command, i end end
    end
end
function GetBindingKey(command, _, context)
    assert(context == 7)
    return unpack(lists[command] or {})
end
function GetBindingAction(key, active, context)
    assert(context == nil or context == 7)
    return (active and overrides[key]) or ordinary(key) or ""
end
function SetBinding(key, command, context)
    assert(context == 7 and not combat)
    if command and key == reject then reject = nil; return false end
    local previous, i = ordinary(key)
    if previous then table.remove(lists[previous], i) end
    if command then
        lists[command] = lists[command] or {}
        table.insert(lists[command], key)
    end
    return true
end
function SaveBindings(set)
    assert(not combat and set == bindingSet)
    if failSave then failSave = false; error("simulated save failure") end
    saves = saves+1
end
function ClearOverrideBindings() assert(not combat); overrides = {} end
function SetOverrideBinding(_, _, key, command) assert(not combat); overrides[key] = command end
for _, file in ipairs({"Layout","Zones","Bindings","NativeBars","MouseBindings"}) do
    assert(loadfile("TartarusDeck/"..file..".lua"))("TartarusDeck",T)
end
T.db, T.char = {}, {active="off", mouseColumns=4}
T.Refresh, T.Say = function() end, function() end
T.InitProfiles(T.db)
local index, unrelated = 4, "TOGGLEWORLDMAP"
local _, target = T.MouseBindings(index)
assert(target == "MULTIACTIONBAR5BUTTON12")
lists[target] = {"BUTTON3", "CTRL-BUTTON5", "F11"}
lists[unrelated] = {"M", "CTRL-F6", "F12"}
local function edit(old, chord, previous) return T.EditMouseBinding(index,old,chord,previous,bindingSet) end
local function check(command, keys) assert(table.concat(lists[command], "/")==keys) end

assert(edit("BUTTON3","ALT-MOUSEWHEELUP"))
check(target, "ALT-MOUSEWHEELUP/CTRL-BUTTON5/F11")
assert(edit(nil,"SHIFT-BUTTON4") and saves == 2)
for _, columns in ipairs({6,2,4,3}) do
    T.char.mouseColumns = columns
    local keys, command = T.MouseBindings(index)
    assert(command == target and keys[4] == "SHIFT-BUTTON4")
end
assert(not edit(nil,"M") and not edit(nil,"CTRL-BUTTON5",target) and saves == 2)
assert(edit("CTRL-BUTTON5","CTRL-F6",unrelated) and saves==3)
check(target,"ALT-MOUSEWHEELUP/CTRL-F6/F11/SHIFT-BUTTON4"); check(unrelated,"M/F12")
assert(edit("F11",nil)); check(target,"ALT-MOUSEWHEELUP/CTRL-F6/SHIFT-BUTTON4")
assert(not edit("F11","F5"))
assert(not T.EditMouseBinding(index,nil,"F4",nil,2))
combat = true
assert(not edit(nil,"F4")); combat = false
assert(saves==4)

reject = "CTRL-F6" -- F12 is already moved when reinstalling the next existing chord fails.
assert(not edit("ALT-MOUSEWHEELUP","F12",unrelated))
check(target,"ALT-MOUSEWHEELUP/CTRL-F6/SHIFT-BUTTON4"); check(unrelated,"M/F12")
assert(saves==4)
failSave = true
assert(not edit("ALT-MOUSEWHEELUP","M",unrelated))
check(target,"ALT-MOUSEWHEELUP/CTRL-F6/SHIFT-BUTTON4"); check(unrelated,"M/F12")
bindingSet = 2
assert(edit("SHIFT-BUTTON4",nil) and edit("ALT-MOUSEWHEELUP",nil) and edit("CTRL-F6",nil))
assert(#T.MouseBindings(index)==0)

assert(T.Select("dpad") and T.Change(T.db.dpad.padLayers,"Shift",true))
assert(overrides["SHIFT-,"]=="MULTIACTIONBAR3BUTTON1")
assert(edit(nil,"SHIFT-,") and not overrides["SHIFT-,"] and GetBindingAction("SHIFT-,",true)==target)
assert(edit("SHIFT-,",nil) and overrides["SHIFT-,"]=="MULTIACTIONBAR3BUTTON1")
assert(overrides.BUTTON5=="JUMP")
assert(edit(nil,"BUTTON5") and ordinary("BUTTON5")==target)
local saved, effective = T.MouseOwners("BUTTON5",7)
assert(saved==target and not effective and not overrides.BUTTON5)
assert(T.FaceCommand("dpad",T.db.dpad,27,"Base")==target)
for _,id in ipairs({"sweetie","dpad","wow","off","dpad"}) do
    assert(T.Select(id) and GetBindingAction("BUTTON5",true)==target and not overrides.BUTTON5)
end
local p=T.db.dpad
assert(T.Change(p.binds.Base,27,"JUMP") and overrides.BUTTON5=="JUMP" and ordinary("BUTTON5")==target)
assert(T.Change(p.binds.Base,27,false) and GetBindingAction("BUTTON5",true)==target)
assert(T.Change(p.binds.Base,27,nil) and GetBindingAction("BUTTON5",true)==target)
assert(T.Change(p.binds.Shift,27,"ACTIONBUTTON3") and overrides["SHIFT-BUTTON5"]=="ACTIONBUTTON3" and not overrides.BUTTON5)
assert(T.Select("sweetie") and T.Learn(27,"BUTTON5") and T.Effective("sweetie",T.db.sweetie,27,"Base")==target)
assert(T.Change(T.db.sweetie.inputs,27,nil) and T.Input("sweetie",T.db.sweetie,27)=="SPACE")
assert(T.Select("dpad") and edit("BUTTON5",nil) and overrides.BUTTON5=="JUMP")
failSave=true
assert(not edit(nil,"BUTTON5") and not ordinary("BUTTON5") and overrides.BUTTON5=="JUMP")

-- WoW's own Keybindings and Quick Keybind change the saved binding outside the
-- Deck editor. Deliver their event to Core and advance the next-frame callback.
local onEvent, pending
local function noop() end
function CreateFrame() return {RegisterEvent=noop, SetScript=function(_,_,fn) onEvent=fn end} end
EventRegistry={RegisterCallback=noop}; SlashCmdList={}
C_Timer={After=function(_,fn) assert(not pending); pending=fn end}
assert(loadfile("TartarusDeck/Core.lua"))("TartarusDeck",T)
T.Refresh,T.PaintBars,T.PaintWatches,T.UpdateEditor=noop,noop,noop,noop
local function nextFrame()
    local fn=assert(pending); pending=nil; fn()
end
local mountSlot="MULTIACTIONBAR7BUTTON6"
assert(SetBinding("BUTTON5",mountSlot,7))
onEvent(nil,"UPDATE_BINDINGS"); onEvent(nil,"UPDATE_BINDINGS"); nextFrame()
assert(not overrides.BUTTON5 and GetBindingAction("BUTTON5",true)==mountSlot)
local plan=T.NativePlan("dpad",p,4,{{id="Base",layer="Base",shape="full"}})
assert(plan.mouse[7].command==mountSlot)
local key27=plan.zones.Base[27]
assert(key27.key==27 and key27.mirror and key27.command==mountSlot)
assert(SetBinding("BUTTON5",nil,7))
combat=true; onEvent(nil,"UPDATE_BINDINGS"); nextFrame()
assert(not overrides.BUTTON5)
combat=false; onEvent(nil,"PLAYER_REGEN_ENABLED"); nextFrame()
assert(overrides.BUTTON5=="JUMP")
print("Mouse binding edits, shared mouse buttons across presets, external rebinds, combat deferral and rollback passed.")
