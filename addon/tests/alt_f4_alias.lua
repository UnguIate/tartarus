-- The optional Companion alias mirrors a native keypad press in each preset.
local scene = assert(loadfile("tests/fixtures/ui.lua"))()
local saved, external, owners, timers = {}, {}, {}, {}
local combat, group, writes, reject = false, 1, 0, false
C_SpecializationInfo = {GetActiveSpecGroup=function() return group end}
C_Timer = {After=function(_, fn) timers[#timers+1] = fn end}
function InCombatLockdown() return combat end
function GetBindingAction(key, overrides)
    if overrides then
        if external[key] then return external[key] end
        for _, bindings in pairs(owners) do if bindings[key] then return bindings[key] end end
    end
    return saved[key] or ""
end
function ClearOverrideBindings(owner)
    assert(not combat)
    owners[owner], writes = {}, writes+1
end
function SetOverrideBinding(owner, _, key, command)
    assert(not combat)
    if reject and key=="ALT-6" then reject=false; error("rejected alias") end
    owners[owner][key], writes = command, writes+1
end
function SetBinding() error("unexpected persistent binding change or action") end
SaveBindings, PlaceAction, UseAction = SetBinding, SetBinding, SetBinding
local function event(name)
    for _, frame in ipairs(scene.nodes) do
        if frame.events and frame.events[name] then frame.scripts.OnEvent(frame, name) end
    end
    while #timers>0 do table.remove(timers,1)() end
end

local T = scene:Load()
local last
T.Say = function(message) last=message end
local keys = {wow=11, sweetie=12, dpad=6}
TartarusDeckDB = {}
for id, key in pairs(keys) do TartarusDeckDB[id]={inputs={[key]="F4"},keyLabels="physical"} end
TartarusDeckCharacter = {active="wow", bars=false, introduced=true}
scene:Login()
local controller = TartarusDeckProfileSwap:GetFrameRef("controller")
local function prepared(id, key)
    for i=1,assert(controller:GetAttribute(id.."-count")) do
        if controller:GetAttribute(id.."-key"..i)==key then return controller:GetAttribute(id.."-action"..i) end
    end
end
local function active(target)
    assert(owners[controller]["ALT-6"]==target and T.DeckOverride("ALT-6")==target)
    assert(prepared(T.char.active, "ALT-6")==target)
end
assert(SLASH_TARTARUSDECKSHIELD1=="/tdshield")
local cmd = assert(SlashCmdList.TARTARUSDECKSHIELD)
active(nil)
for id in pairs(keys) do assert(not prepared(id,"ALT-6")) end
reject=true
cmd("on")
assert(not reject and not T.char.altF4Alias and last:find("rejected alias"))
active(nil)
cmd(" ON ")
assert(TartarusDeckCharacter.altF4Alias and not TartarusDeckDB.altF4Alias)
assert(last:find("Tartarus Deck Companion"))
for _, id in ipairs(T.profiles) do
    local target = T.GridCommand(keys[id], "Alt")
    assert(prepared(id,"ALT-6")==target)
    assert(T.Select(id, true, true))
    active(target)
    assert(GetBindingAction("ALT-F4",true)==target)
    assert(GetBindingAction("F4",true)==T.GridCommand(keys[id],"Base"))
    assert(T.KeypadSlotLegends(id, T.db[id])[target].key==keys[id])
end
assert(T.Select("off",true,true))
active(nil)
assert(T.Select("wow",true,true))
local original = T.GridCommand(keys.wow, "Alt")
local slot = T.Slot(original)
function GetActionInfo(n) if n==slot then return "spell",871 end end
function C_Spell.GetSpellName(id) if id==871 then return "Shield Wall" end end
local before = writes
cmd("status")
assert(last:find("Shield Wall") and last:find("Matches Alt+F4",1,true))
cmd("")
cmd("invalid")
event("UPDATE_BINDINGS")
assert(writes==before and T.char.altF4Alias)

-- A saved binding or a different effective override takes precedence on reapply.
for _, source in ipairs({saved, external}) do
    source["ALT-6"]="TOGGLECHARACTER0"
    event("UPDATE_BINDINGS")
    active(nil)
    assert(GetBindingAction("ALT-6",true)=="TOGGLECHARACTER0")
    for id in pairs(keys) do assert(not prepared(id,"ALT-6")) end
    cmd("on")
    active(nil)
    source["ALT-6"]=nil
    event("UPDATE_BINDINGS")
    active(original)
end

-- Respect a learned key, a pass-through and both kinds of Snap Flex release.
local p = T.db.wow
assert(T.Change(p.inputs,10,"6"))
active(T.GridCommand(10,"Alt"))
assert(T.Change(p.binds.Alt,10,false))
active(nil)
assert(T.Change(p.inputs,10,nil))
assert(T.SaveSnap("wow",8,"Base",{output="ALT-6"}))
active(nil)
assert(T.SaveSnap("wow",8,"Base",{output="ALT-6",command="ACTIONBUTTON8"}))
active("ACTIONBUTTON8")
assert(T.SaveSnap("wow",8,"Base",nil))
active(original)
assert(T.Change(p.inputs,keys.wow,nil))
active(nil)
assert(T.SaveSnap("wow",8,"Base",{output="ALT-F4",command="ACTIONBUTTON8"}))
active(nil)
assert(T.SaveSnap("wow",8,"Base",nil))
assert(T.Change(p.inputs,keys.wow,"F4"))
assert(T.Change(p.binds.Alt,keys.wow,"TOGGLEGAMEMENU"))
active(nil)
assert(T.Change(p.binds.Alt,keys.wow,nil))

assert(T.SetSpecBindingsEnabled(true))
group=2
event("ACTIVE_TALENT_GROUP_CHANGED")
assert(T.Change(T.KeyBindings("wow",p).Alt,keys.wow,"ACTIONBUTTON7"))
active("ACTIONBUTTON7")
combat=true
cmd("off")
assert(T.char.altF4Alias)
group=1
event("ACTIVE_TALENT_GROUP_CHANGED")
active("ACTIONBUTTON7")
combat=false
event("PLAYER_REGEN_ENABLED")
active(original)
cmd("off")
active(nil)
assert(not TartarusDeckCharacter.altF4Alias and GetBindingAction("ALT-F4",true)==original)
for id in pairs(keys) do assert(not prepared(id,"ALT-6")) end
print("Companion Alt+6 alias checks passed")
