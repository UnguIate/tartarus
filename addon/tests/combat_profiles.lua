-- Exercise the shipped secure click snippets, key dispatch and real Core events.
local scene = assert(loadfile("tests/fixtures/ui.lua"))()
local methods = getmetatable(UIParent).__index
local combat, secure, writes = false, false, 0
local rejectOnce
local saved = {W="MOVEFORWARD", BUTTON5="ACTIONBUTTON12", F1="TARTARUSDECK_SWAP",
    F2="TARTARUSDECK_SWEETIE", F3="TARTARUSDECK_OFF", F4="TARTARUSDECK_WOW"}
local owners, timers = {}, {}
function InCombatLockdown() return combat end
C_Timer = {After=function(_, callback) timers[#timers+1] = callback end}
function GetBindingKey(command)
    local keys = {}
    for key, value in pairs(saved) do if value == command then keys[#keys+1] = key end end
    return unpack(keys)
end
function GetBindingAction(key, overrides)
    if overrides then
        local best
        for _, bindings in pairs(owners) do
            local entry = bindings[key]
            if entry and (not best or entry.priority > best.priority or
                (entry.priority == best.priority and entry.order > best.order)) then best = entry end
        end
        if best then return best.action end
    end
    return saved[key] or ""
end
local function allowed() assert(not combat or secure, "insecure protected write during combat") end
function ClearOverrideBindings(owner)
    allowed()
    writes, owners[owner] = writes + 1, {}
end
function SetOverrideBinding(owner, priority, key, action)
    allowed()
    if action==rejectOnce then rejectOnce=nil; error("temporary binding rejection") end
    assert(action ~= "REJECTED", "invalid binding")
    writes = writes + 1
    owners[owner][key] = {priority=priority and 1 or 0, order=writes, action=action}
end
function SetOverrideBindingClick(owner, priority, key, name, button)
    SetOverrideBinding(owner, priority, key, "CLICK "..name..":"..button)
end
function SetOverrideBindingMacro(owner, priority, key, name)
    SetOverrideBinding(owner, priority, key, "MACRO "..name)
end
function SetOverrideBindingSpell(owner, priority, key, name)
    SetOverrideBinding(owner, priority, key, "SPELL "..name)
end
function SetBinding() error("changed saved WoW bindings") end
SaveBindings = SetBinding
methods.ClearBindings, methods.SetBinding = ClearOverrideBindings, SetOverrideBinding
methods.SetBindingMacro, methods.SetBindingSpell = SetOverrideBindingMacro, SetOverrideBindingSpell
for _, method in ipairs({"SetAttribute", "SetFrameRef", "SetPoint", "ClearAllPoints", "SetSize", "SetShown"}) do
    local original = methods[method]
    methods[method] = function(self, ...)
        if self.template and self.template:match("Secure") then allowed() end
        return original(self, ...)
    end
end
local restricted = {strmatch=string.match, SecureCmdOptionParse=function(rule)
    assert(rule == "[combat] yes; no")
    return combat and "yes" or "no"
end}
local function run(frame, attr, args, ...)
    local loader = assert(loadstring("return function(" .. args .. ")\n" .. assert(frame:GetAttribute(attr)) .. "\nend"))
    return setfenv(loader, restricted)()(frame, ...)
end
function methods:RunAttribute(attr, ...) return run(self, attr, "self,...", ...) end
function methods:CallMethod(name, ...)
    assert(secure)
    secure = false
    self[name](self, ...)
    secure = true
end
local function click(frame, mouse, down)
    assert(frame.template=="SecureHandlerClickTemplate" and frame:IsVisible())
    secure = true
    run(frame, "_onclick", "self,button,down", mouse or "LeftButton", down or false)
    secure = false
    if frame.scripts.OnClick then frame.scripts.OnClick(frame,mouse or "LeftButton") end
end
local function press(key)
    local name = GetBindingAction(key, true):match("^CLICK (%w+):LeftButton$")
    click(assert(_G[assert(name, "shortcut did not resolve to a secure click: "..key)]))
end
local function event(name)
    for _, f in ipairs(scene.nodes) do
        if f.events and f.events[name] then f.scripts.OnEvent(f, name) end
    end
    while #timers > 0 do table.remove(timers, 1)() end
end
Minimap = CreateFrame("Frame", "Minimap", UIParent)
local T = scene:Load()
local messages, outbound = {}, {}
T.Say = function(msg) messages[#messages+1] = msg end
T.StickAngle.RequestProfile = function(id)
    assert(not combat, "started the hardware profile picker in combat")
    outbound[#outbound+1] = id
end
local macro = "Run Away 'Now'"
TartarusDeckCharacter = {active="wow", alternate="dpad", bars=false, snapFlex={
    sweetie={Shift={[2]={output="NUMLOCK", command="SPELL Shadowmeld"}}}}}
TartarusDeckDB = {sweetie={binds={Ctrl={[3]="MACRO "..macro}}}, wow={binds={Alt={[2]="TARTARUSDECK_SWAP"}}}}
scene:Login()
local menu, picker = assert(TartarusDeckMinimapButton), assert(TartarusDeckProfilePicker)
local controller = TartarusDeckProfileSwap:GetFrameRef("controller")
local function choose(id)
    assert(picker:IsVisible())
    for _, f in ipairs(scene.nodes) do
        if f.parent == picker and f:GetAttribute("choice") == id then click(f); return end
    end
    error("missing preset: " .. id)
end
local function active(id)
    assert(controller:GetAttribute("active")==id and T.char.active==id and not T.pending)
    local plan = id=="off" and {} or assert(T.BuildPlan(id, T.db[id]))
    local actual = assert(owners[controller])
    for key, action in pairs(plan) do
        assert(T.DeckOverride(key) == action)
        local bound = assert(actual[key], key).action
        if action:match("^SPELL ") then
            local name = assert(bound:match("^CLICK (%w+):LeftButton$"))
            assert("SPELL ".._G[name]:GetAttribute("*spell1")==action)
        else
            assert(bound == (T.profileClickActions[action] or action), key)
        end
    end
    for key in pairs(actual) do assert(plan[key], "old profile binding leaked: "..key) end
end
active("wow")
assert(not picker:IsVisible() and GetBindingAction("W",true) ~= "MOVEFORWARD")
-- The menu must use the secure right-click picker, leaving its profile
-- buttons available if combat starts between opening and choosing a mode.
local originalTraining,choices,started=T.StartTraining
MenuUtil={CreateContextMenu=function(owner,build)
    assert(owner:IsVisible() and picker:IsVisible() and not combat)
    choices={}
    function choices:CreateButton(name,fn) self[name]=fn end
    build(owner,choices)
end}
T.StartTraining=function(mode)
    assert(not combat and not picker:IsVisible() and not TartarusDeckEditor)
    started=mode or "guided"
end
local priorWrites=writes
for label,mode in pairs({["Highlight only"]="panels",Guided="guided",Hard="hard"}) do
    click(menu,"RightButton")
    local train=scene:Click("Training",picker)
    assert(train.parent.attrs["rule-visibility"]=="[combat] hide; show")
    assert(train:GetHeight()==25 and train.parent:GetHeight()>=54)
    assert(not TartarusDeckEditor and picker:IsVisible())
    assert(choices[label])()
    assert(started==mode and not picker:IsShown() and writes==priorWrites)
    started=nil
end
click(menu,"RightButton")
scene:Click("Training",picker)
click(menu,"RightButton")
choices.Hard()
assert(not started and not picker:IsShown())
click(menu,"RightButton")
local training=scene:Click("Training",picker)
combat = true
event("PLAYER_REGEN_DISABLED")
training.scripts.OnClick(training,"LeftButton")
choices["Highlight only"]()
assert(not started and picker:IsVisible() and writes==priorWrites)
T.StartTraining=originalTraining
choose("dpad") -- The picker can already be open when combat starts.
active("dpad")
assert(not picker:IsVisible() and GetBindingAction("W",true)=="MOVEFORWARD" and GetBindingAction(",",true)~="")
assert(GetBindingAction("BUTTON5",true)=="ACTIONBUTTON12" and #outbound==0)
click(menu)
choose("sweetie")
active("sweetie")
assert(GetBindingAction("E",true)=="MOVEFORWARD" and GetBindingAction("UP",true)=="MOVEFORWARD")
assert(T.CommandName(GetBindingAction("NUMLOCK",true))=="Spell · Shadowmeld" and GetBindingAction("CTRL-2",true)=="MACRO "..macro)
local target = _G[GetBindingAction("NUMLOCK",true):match("^CLICK (%w+):LeftButton$")]
local savedCallback, edges = T.SpellBindingPressed, {}
T.SpellBindingPressed = function(chord, spell, down)
    assert(combat and chord=="NUMLOCK" and spell=="Shadowmeld")
    edges[#edges+1]=down and "down" or "up"
end
target.scripts.PostClick(target,"LeftButton",true)
target.scripts.PostClick(target,"LeftButton",false)
assert(table.concat(edges,"/")=="down/up")
T.SpellBindingPressed = savedCallback
T.Select("dpad",true) -- A device notification cannot drive a secure click.
assert(T.pending=="dpad" and T.char.active=="sweetie" and #outbound==0)
press("F1")
active("wow") -- Swap uses the real active preset and cancels the stale request.
press("ALT-1") -- Profile command assigned inside a Deck preset.
active("sweetie")
press("F3")
active("off")
assert(not T.DeckOverride("W") and GetBindingAction("W",true)=="MOVEFORWARD" and GetBindingAction("NUMLOCK",true)=="")
press("F1")
active("wow")
T.Select("dpad",true)
click(menu,"RightButton")
choose("dpad")
active("dpad")
combat = false
event("PLAYER_REGEN_ENABLED")
active("dpad")
assert(#outbound==0, "echoed a confirmed Synapse notification")

-- Changing a shortcut must work on the next pull, including while it
-- overlaps with an ability. Repeated binding events must settle.
saved.F1, saved["1"] = nil, "TARTARUSDECK_SWAP"
event("UPDATE_BINDINGS")
local before = writes
event("UPDATE_BINDINGS")
assert(before == writes and GetBindingAction("F1",true)=="")
combat = true
event("PLAYER_REGEN_DISABLED")
press("1"); active("wow")
press("1"); active("dpad")
press("F2"); active("sweetie")
local prior = writes
click(TartarusDeckProfileSwap,"LeftButton",true)
assert(writes == prior and T.char.active=="sweetie")
combat = false
event("PLAYER_REGEN_ENABLED")
assert(#outbound==1 and outbound[1]=="sweetie" and not T.combatLayoutProfile)

-- An invalid inactive preset leaves the current movement, abilities and
-- shortcut owner intact. After correction the same target works again.
T.db.dpad.binds.Base[2] = "REJECTED"
T.Refresh()
combat = true
event("PLAYER_REGEN_DISABLED")
prior = writes
click(TartarusDeckProfileWASD)
active("sweetie")
assert(prior==writes and messages[#messages]:find("could not activate",1,true))
combat = false
event("PLAYER_REGEN_ENABLED")
T.db.dpad.binds.Base[2] = "ACTIONBUTTON12"
T.Refresh()
combat = true
event("PLAYER_REGEN_DISABLED")
click(TartarusDeckProfileWASD)
active("dpad")
assert(T.DeckOverride("1")=="ACTIONBUTTON12")
TartarusDeck_Command("esdf")
assert(T.pending=="sweetie" and T.char.active=="dpad")
combat = false
event("PLAYER_REGEN_ENABLED")
active("sweetie")
-- An earlier failed preparation cannot keep a preset permanently unavailable
-- after the same assignments succeed in WoW's ordinary binding path.
T.db.dpad.binds.Base[2],rejectOnce="ACTIONBUTTON11","ACTIONBUTTON11"
T.Refresh()
assert(not controller:GetAttribute("dpad-count") and not rejectOnce)
assert(T.Select("dpad",true)); active("dpad")
local stable=writes
assert(T.Select("dpad",true)); assert(writes==stable)
combat=true
event("PLAYER_REGEN_DISABLED")
press("F2"); active("sweetie")
click(TartarusDeckProfileWASD); active("dpad")
assert(T.DeckOverride("1")=="ACTIONBUTTON11")
print("Combat shortcuts and movement, Snap Flex, Off, Synapse confirmation, combat exit and recovery of rejected bindings passed.")
