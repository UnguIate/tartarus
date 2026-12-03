-- Exercise the shipped event handler, native keypad mirrors and press overrides.
local scene = assert(loadfile("tests/fixtures/ui.lua"))()
local group, combat, timers = 1, false, {}
C_SpecializationInfo = {GetActiveSpecGroup=function() return group end}
C_Timer = {After=function(_, fn) timers[#timers+1] = fn end}
function InCombatLockdown() return combat end

local spells = {["Shield Slam"]=1, ["Mortal Strike"]=2, ["Concussion Blow"]=3, ["Sweeping Strikes"]=4}
C_Spell.GetSpellInfo = function(name)
    local id = spells[name]
    if id then return {name=name, spellID=id, iconID=100+id} end
end
C_Spell.GetSpellCooldown = function() end
local presses = {}
function ClearOverrideBindings(owner) assert(not combat); presses[owner] = {} end
function SetOverrideBinding(owner, _, key, command)
    assert(not combat)
    presses[owner][key] = command
end
function SetBinding() error("The addon modified a saved WoW binding") end
SaveBindings, PlaceAction = SetBinding, SetBinding

local function event(name)
    local dispatched = false
    for _, frame in ipairs(scene.nodes) do
        if frame.events and frame.events[name] then
            dispatched = true
            frame.scripts.OnEvent(frame, name)
        end
    end
    assert(dispatched, name.." has no registered handler")
end
local function flush()
    while #timers>0 do table.remove(timers,1)() end
end
local T = scene:Load()
TartarusDeckDB = {wow={binds={Base={[9]="SPELL Shield Slam",[11]="SPELL Concussion Blow"}}}}
TartarusDeckCharacter = {active="wow", bars=true, layout="native", introduced=true}
scene:Login()
flush()
local p = T.db.wow
local controller = TartarusDeckProfileSwap:GetFrameRef("controller")
assert(T.Input("wow",p,9)=="W" and T.Input("wow",p,11)=="R")
local function checkKey(key, name)
    local command, input = "SPELL "..name, T.Input("wow",p,key)
    local click = assert(presses[controller][input])
    local target = assert(_G[assert(click:match("^CLICK (%w+):LeftButton$"))])
    assert(target:GetAttribute("*type1")=="spell" and target:GetAttribute("*spell1")==name and T.DeckOverride(input)==command)
    assert(target:GetAttribute("checkselfcast") and target:GetAttribute("checkfocuscast"))
    assert(T.CommandName(click)==T.CommandName(command))
    for _, button in pairs(TartarusDeckNativeBase.stock.mirrors) do
        if button.key==key and button.layer=="Base" and button:IsVisible() then
            assert(button.command==command and button.icon:IsShown() and button.icon.texture==100+spells[name])
            assert(button:GetAttribute("*type1")=="spell" and button:GetAttribute("*spell1")==name)
            assert(not button.spellPushed:IsShown() and button.tartarusBezel:IsShown())
            target.scripts.PostClick(target,"LeftButton",true)
            assert(button.spellPushed:IsShown() and not button.tartarusBezel:IsShown())
            for _, other in pairs(TartarusDeckNativeBase.stock.mirrors) do
                if other~=button and other.spellPushed and other:IsVisible() and other.pressChord~=input then
                    assert(not other.spellPushed:IsShown(),"a different physical key lit up")
                end
            end
            button.scripts.OnMouseDown(button,"LeftButton")
            target.scripts.PostClick(target,"LeftButton",false)
            assert(button.spellPushed:IsShown(),"held mouse press was lost on key release")
            button.scripts.OnMouseUp(button,"LeftButton")
            assert(not button.spellPushed:IsShown() and button.tartarusBezel:IsShown())
            return
        end
    end
    error("Missing native spell mirror for key "..key)
end
local function protection()
    checkKey(9, "Shield Slam"); checkKey(11, "Concussion Blow")
end
local function arms()
    checkKey(9, "Mortal Strike"); checkKey(11, "Sweeping Strikes")
end
assert(T.SetSpecBindingsEnabled(true))
protection()
flush()
local refresh,refreshes=T.Refresh,0
T.Refresh=function(...) refreshes=refreshes+1;return refresh(...) end
event("PLAYER_TALENT_UPDATE")
event("PLAYER_TALENT_UPDATE")
flush()
assert(refreshes==0,"unchanged talent group rebuilt secure buttons")
group = 2
event("ACTIVE_TALENT_GROUP_CHANGED")
event("PLAYER_TALENT_UPDATE")
event("UPDATE_BINDINGS")
flush()
assert(refreshes==1,"a talent and binding update should share one rebuild")
assert(T.SpecBindingLabel()=="Secondary")
local base = T.KeyBindings("wow",p).Base
assert(T.Change(base,9,"SPELL Mortal Strike"))
assert(T.Change(base,11,"SPELL Sweeping Strikes"))
arms()
-- Two physical keys can cast the same spell without sharing pressed feedback.
local mortalOnW = presses[controller].W
assert(T.Change(base,11,"SPELL Mortal Strike"))
assert(presses[controller].R~=mortalOnW and presses[controller].W==mortalOnW)
checkKey(11,"Mortal Strike")
assert(T.Change(base,11,"SPELL Sweeping Strikes"))
-- Core queues protected work during combat, then re-reads the talent group at regen.
combat = true
event("PLAYER_REGEN_DISABLED")
group = 1
event("ACTIVE_TALENT_GROUP_CHANGED")
flush()
arms()
combat = false
event("PLAYER_REGEN_ENABLED")
flush()
assert(T.SpecBindingLabel()=="Primary")
protection()
assert(presses[controller].W~=mortalOnW)
group = 2
event("PLAYER_TALENT_UPDATE")
flush()
arms()
assert(presses[controller].W==mortalOnW, "Secondary must reuse its prepared spell target")
assert(p.binds.Base[9]=="SPELL Shield Slam" and p.binds.Base[11]=="SPELL Concussion Blow")
assert(T.SetSpecBindingsEnabled(false))
protection()
print("Talent-group events switch warrior keypad spell icons, secure clicks and press overrides together.")
