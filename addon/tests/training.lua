local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local methods=getmetatable(UIParent).__index
function methods:EnableKeyboard(on) self.keyboard=on end
function methods:SetPropagateKeyboardInput(on) self.propagate=on end
function methods:EnableGamePadButton(on) self.padEnabled=on end
function methods:EnableMouseWheel(on) self.wheel=on end
local combat,shift,ctrl,alt,now,focus=false,false,false,false,0,nil
function InCombatLockdown() return combat end
function IsShiftKeyDown() return shift end
function IsAltKeyDown() return alt end
function IsControlKeyDown() return ctrl end
function GetTime() return now end
function GetCurrentKeyBoardFocus() return focus end
local T=scene:Load()
local p=T.db.wow
local status
function T.Say(s) status=s end
local actions={}
function GetActionInfo(slot) if actions[slot] then return unpack(actions[slot]) end end
function C_ActionBar.GetActionTexture(slot) return actions[slot] and slot+10000 end
function C_ActionBar.HasAction(slot) return actions[slot]~=nil end
function C_ActionBar.GetActionText(slot) return slot and "Macro"..slot end
function GetMacroIndexByName(name) return tonumber(name:match("%d+$")) end
local macroSpell
function GetMacroSpell(id) if id==macroSpell then return 12 end end
function GetMacroInfo(id) return "Macro"..id,10001,"" end
function C_Spell.GetSpellName(id) return "Spell"..id end
local function add(key,layer,input,kind,id)
    p.inputs[key]=input
    local slot=assert(T.Slot(T.Effective("wow",p,key,layer)))
    actions[slot]={kind,id}
    return slot
end
local a=add(2,"Base","1","spell",1)
add(3,"Shift","2","spell",2)
add(4,"Alt","3","spell",3)
add(5,"Ctrl","4","spell",4)
add(6,"Alt","F4","spell",5) -- never prompt an OS shortcut
add(8,"Base","F1","item",6)
local macro=add(9,"Base","F2","macro",7)
add(10,"Base","F3","spell",8)
add(12,"Base","F5","spell",9)
add(14,"Shift","F6","spell",10)
add(15,"Base","F7","spell",11)
add(16,"Base","F8","spell",12)
local snap=T.SnapFor
T.SnapFor=function(id,key,layer)
    if key==10 and layer=="Base" then return {output="NUMLOCK",display="press"} end
    return snap(id,key,layer)
end
p.binds.Base[17]="SPELL Shadowmeld"
T.Refresh()
local base=TartarusDeckNativeBase
local function face(panel,key)
    for _,v in ipairs(panel.buttonViews) do
        if v.entry.key==key then return v.face or v.anchor,v end
    end
end
local _,hidden=face(base,12);hidden.hidden=true
local _,faded=face(TartarusDeckNativeShift,14);faded.emptyFaded=true
local _,different=face(base,15);different.entry.bindingMatches=false
local _,wrong=face(base,16);wrong.entry.command=T.Effective("wow",p,12,"Base")
local cues={
    Spell1={base,2,"Base"}, Spell2={TartarusDeckNativeShift,3,"Shift"},
    Spell3={TartarusDeckNativeAlt,4,"Alt"}, Spell4={TartarusDeckNativeCtrl,5,"Ctrl"},
    Spell58984={base,17,"Base"},
}
local function fail() error("Training must not invoke actions or change bindings") end
UseAction,CastSpellByName,RunMacro,SetBinding,SetOverrideBinding,ClearOverrideBindings=fail,fail,fail,fail,fail,fail
T.OpenPanels()
assert(not TartarusDeckTraining)
local trainingItems
MenuUtil={CreateContextMenu=function(button,build)
    trainingItems={}
    function trainingItems:CreateButton(label,action) self[label]=action end
    build(button,trainingItems)
end}
local function trainingMode(name)
    scene:Click("Training")
    assert(trainingItems["Highlight only"] and trainingItems.Guided and trainingItems.Hard)
    trainingItems[name]()
end
trainingMode("Guided")
local f=assert(TartarusDeckTraining)
assert(f:IsVisible() and not TartarusDeckEditor:IsVisible() and f.keyboard and f.propagate==false)
assert(f.clicks and f.wheel and not f.scripts.OnUpdate and not f:IsProtected())
local function down(key) f.scripts.OnKeyDown(f,key) end
local function up(key) f.scripts.OnKeyUp(f,key) end
local function event(name,slot) assert(f.events[name]);f.scripts.OnEvent(f,name,slot) end
local function stats(n,m) assert(f.stats.text:find("^Hits "..n.."    Misses "..m),f.stats.text) end
local prev
for round=1,3 do
    local seen={}
    for i=1,5 do
        local name=f.nameText.text
        local cue=assert(cues[name],name)
        assert(not seen[name] and prev~=name)
        seen[name],prev=true,name
        assert(f.rim:IsVisible() and f.rim.border:IsVisible() and f.rim.all==face(cue[1],cue[2]))
        assert(f.hint.text:find(T.KeyName(cue[2]),1,true))
        local key=p.inputs[cue[2]] or T.Input("wow",p,cue[2])
        local n=(round-1)*5+i
        local layer=cue[3]
        down("LSHIFT"); up("LSHIFT");down("NUMLOCK"); up("NUMLOCK")
        stats(n-1,n-1)
        shift,ctrl=true,true
        down(key);down(key);up(key)
        stats(n-1,n);assert(f.nameText.text==name)
        shift,ctrl,alt=layer=="Shift",layer=="Ctrl",layer=="Alt"
        now=now+0.75
        down(key);down(key)
        stats(n,n);assert(f.nameText.text==name)
        assert(f.stats.text:find("Avg 0.75 s",1,true))
        up(key)
        if layer~="Base" then assert(f.nameText.text==name) end
        shift,ctrl,alt=false,false,false
        event("MODIFIER_STATE_CHANGED")
        assert(f.nameText.text~=name)
    end
end
down("ESCAPE")
assert(not f:IsShown() and not next(f.events) and not f.rim.all and status:find("Hits 15"))
local deferred
C_Timer={After=function(_,fn) deferred=fn end}
focus={}
SlashCmdList.TARTARUSDECK("train")
assert(not f:IsShown())
focus=nil;deferred();assert(f:IsShown())
event("ACTIONBAR_SLOT_CHANGED",999);assert(f:IsShown())
event("ACTIONBAR_SLOT_CHANGED",a);assert(not f:IsShown())
T.StartTraining();scene:Click("Stop  ·  Esc",f);assert(not f:IsShown())
T.StartTraining();combat=true;event("PLAYER_REGEN_DISABLED")
assert(not f:IsVisible() and not next(f.events))
T.StartTraining();assert(not f:IsVisible())
combat=false
for _,ev in ipairs({"UPDATE_BINDINGS","PLAYER_LEAVING_WORLD","UPDATE_SHAPESHIFT_FORM","PLAYER_DEAD"}) do
    T.StartTraining();assert(f:IsVisible());event(ev);assert(not f:IsVisible())
end
alt=true;T.StartTraining();assert(not f:IsShown());alt=false
focus={};T.StartTraining();assert(not f:IsShown());focus=nil
T.char.bars=false;T.StartTraining();assert(not f:IsShown());T.char.bars=true
actions={}
C_Spell.GetSpellInfo=function() end
T.StartTraining();assert(not f:IsShown() and status:find("visible keypad key"))
actions[macro]={"macro",7};macroSpell=macro
T.StartTraining();assert(f:IsVisible() and f.nameText.text=="Spell12" and f.rim.all==face(base,9))
event("UPDATE_MACROS");assert(not f:IsVisible())
actions[macro]=nil
actions[a]={"spell",1}
T.StartTraining();assert(f.nameText.text=="Spell1" and f:IsVisible())
down("1");up("1");stats(1,0)
T.StopTraining();assert(not f:IsVisible() and not f.rim.all)
print("Training captures keyboard input, shuffles visible spells, checks exact modifiers and exits safely.")

-- Hard training starts unrevealed and scopes each delayed callback to one
-- draw. A single visible spell intentionally reuses the exact same cue.
local callbacks={}
C_Timer.After=function(delay,fn)
    assert(delay==0 or delay==3)
    callbacks[#callbacks+1]={delay,fn}
end
local function take(delay)
    local timer=assert(table.remove(callbacks,1))
    assert(timer[1]==delay)
    return timer[2]
end
local function hidden()
    assert(f:IsVisible() and f.icon:IsVisible() and f.nameText:IsVisible())
    assert(not f.hint:IsVisible() and not f.stats:IsVisible() and not f.stop:IsVisible())
    assert(not f.rim:IsVisible() and not f.rim.all and not f.scripts.OnUpdate)
end
local function revealed()
    assert(f.hint:IsVisible() and f.hint.text:find("Key 2",1,true))
    assert(f.rim.border:IsVisible() and f.rim.all==face(base,2) and f.stop:IsVisible())
end
T.OpenPanels()
trainingMode("Hard")
hidden();stats(0,0)
local delayed=take(3)
down("LSHIFT");up("LSHIFT");down("NUMLOCK");up("NUMLOCK")
hidden();stats(0,0)
down("1");down("1");delayed();hidden();stats(1,0)
up("1");hidden()
local previous=take(3)
down("1");up("1")
previous();hidden();stats(2,0)
local timeout=take(3)
timeout();revealed();stats(2,0)
down("1");up("1");hidden()
local afterMiss=take(3)
down("2");down("2");up("2");revealed();stats(3,1)
afterMiss();assert(f.hint.text:find("Try again",1,true))
down("3");up("3");revealed();stats(3,2)
down("1");up("1");hidden()
local afterStop=take(3)
down("ESCAPE");assert(not f:IsShown() and status:find("Hints 2"))
SlashCmdList.TARTARUSDECK("train hard")
take(0)();hidden()
afterStop();hidden()
local afterCombat=take(3)
combat=true;event("PLAYER_REGEN_DISABLED");combat=false
afterCombat();assert(not f:IsShown())
T.StartTraining();revealed();stats(0,0);T.StopTraining()
-- If the name and icon are identical, the prompt cannot distinguish the
-- duplicate. Either exact chord is a correct answer, even after a hint.
local second=T.Slot(T.Effective("wow",p,3,"Shift"))
actions[second]={"spell",1}
C_ActionBar.GetActionTexture=function() return 10001 end
T.StartTraining("hard");hidden()
local delayedDuplicate=take(3)
shift=true;down("2");up("2");stats(1,0)
shift=false;event("MODIFIER_STATE_CHANGED")
delayedDuplicate();hidden()
take(3)();revealed()
down("1");up("1");stats(2,0);hidden()
take(3)();shift=true;down("2");up("2");stats(3,0)
shift=false;event("MODIFIER_STATE_CHANGED")
T.StopTraining();take(3)();assert(not f:IsShown() and not next(f.events))
print("Hard training hides the answer, reveals once on a miss or timeout and accepts equivalent bindings.")

-- Highlight only follows the tile, even without a name, class, or keypad
-- binding. Use a non-keypad panel with mouse, wheel and click-only actions.
local targets={}
local fake=CreateFrame("Frame",nil,UIParent)
fake.buttonViews={}
local function tile(index,kind)
    local b=CreateFrame("Button",nil,fake)
    local command=T.barPrefixes[7]..index
    local slot=T.Slot(command)
    actions[slot]={kind or "spell",40000+index}
    fake.buttonViews[index]={entry={command=command},face=b}
    targets[b]=command
    return b
end
local mouse,wheel,unbound,other,pad=tile(1),tile(2),tile(3),tile(4),tile(7)
tile(5,"item");tile(6):Hide()
local clusters=T.EachCluster
function T.EachCluster() return ipairs({fake}) end
C_Spell.GetSpellName=fail
local over=false
function f.rim:IsMouseOver() return over end
function GetConvertedKeyOrButton(button)
    return ({LeftButton="BUTTON1",MiddleButton="BUTTON3"})[button]
end
function GetBindingAction(key,active)
    assert(active)
    return ({BUTTON3=targets[mouse],["SHIFT-MOUSEWHEELUP"]=targets[wheel],Q=targets[other],PAD1=targets[pad]})[key] or ""
end
T.OpenPanels()
trainingMode("Highlight only")
local function lit()
    assert(f:IsVisible() and not f.card:IsVisible() and not f.shade:IsVisible())
    assert(not f.nameText:IsVisible() and not f.stats:IsVisible() and not f.hint:IsVisible())
    assert(f.rim:IsVisible() and f.rim.border:IsVisible() and f.rim.all and #callbacks==0)
    return f.rim.all
end
local seen={}
for i=1,5 do
    local b=lit()
    assert(not seen[b]);seen[b]=true
    down("Z");down("Z");up("Z")
    f.scripts.OnMouseUp(f,"LeftButton")
    assert(lit()==b)
    if b==mouse then
        f.scripts.OnMouseDown(f,"MiddleButton")
        f.scripts.OnMouseUp(f,"MiddleButton")
    elseif b==wheel then
        shift=true;f.scripts.OnMouseWheel(f,1)
        shift=false;event("MODIFIER_STATE_CHANGED")
    elseif b==unbound then
        over=true;f.scripts.OnMouseUp(f,"LeftButton");over=false
    elseif b==pad then
        assert(f.padEnabled)
        f.scripts.OnGamePadButtonDown(f,"PAD1");f.scripts.OnGamePadButtonUp(f,"PAD1")
    elseif b==other then
        down("Q");up("Q")
    else error("Expected a visible spell tile") end
    assert(lit()~=b)
end
down("ESCAPE")
assert(not f:IsVisible() and status:find("Hits 5    Misses 10"))
SlashCmdList.TARTARUSDECK("train panels")
take(0)();lit();event("PLAYER_REGEN_DISABLED")
assert(not f:IsVisible() and not next(f.events))
T.EachCluster=clusters
print("Highlight only follows live mouse, wheel, keyboard and click-only spells without a prompt or timer.")
