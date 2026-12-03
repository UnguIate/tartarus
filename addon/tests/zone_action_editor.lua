local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local combat=false
function InCombatLockdown() return combat end
local menu
local function submenu()
    return {
        CreateTitle=function() end,
        CreateButton=function(self,label,run)
            local sub=submenu();self[label]=run or sub;return sub
        end,
        CreateRadio=function(self,label,_,run,val) self[label]=function() run(val) end end,
    }
end
MenuUtil={CreateContextMenu=function(_,build) menu=submenu();build(nil,menu) end}
local function copy(value)
    if type(value)~="table" then return value end
    local out={};for k,v in pairs(value) do out[k]=copy(v) end;return out
end
local function equal(a,b)
    if type(a)~="table" or type(b)~="table" then return a==b end
    for k,v in pairs(a) do if not equal(b[k],v) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function bindings()
    local result={}
    for _,id in ipairs({"wow","sweetie","dpad"}) do result[id]=copy(T.db[id].binds) end
    return result
end
local function click(button,which)
    assert(button:IsVisible() and button.enabled,button.label and button.label:GetText())
    button.scripts.OnClick(button,which or "LeftButton")
end
local function find(parent,prefix)
    for _,n in ipairs(scene.nodes) do
        if n.kind=="Button" and n.label and n:IsVisible() and n.label:GetText():sub(1,#prefix)==prefix then
            local up=n.parent
            while up and up~=parent do up=up.parent end
            if up then return n end
        end
    end
    error("Button missing: "..prefix)
end
local function textContains(parent,part)
    for _,n in ipairs(scene.nodes) do
        if n.kind=="FontString" and n:IsVisible() and (n:GetText() or ""):find(part,1,true) then
            local up=n.parent;while up and up~=parent do up=up.parent end
            if up then return true end
        end
    end
end
local installed,fault={},nil
function ClearOverrideBindings(owner) installed[owner]={} end
function SetOverrideBinding(owner,_,chord,command)
    installed[owner]=installed[owner] or {}
    installed[owner][chord]=command
    if fault and fault.chord==chord and fault.command==command then
        fault=nil
        error("Simulated rejection after a native override write")
    end
end
local changes,change=0,T.Change
T.Change=function(...)
    changes=changes+1
    return change(...)
end

assert(T.Select("wow",true));T.OpenPanels()
local e=TartarusDeckEditor
local ui=e.panelEditor
local w=ui.actionSources
click(ui.listRows[2]) -- Shift zone
local grid=ui.grid
assert(grid.zone.layer=="Shift" and not grid.zone.actions)
assert(not grid.tiles[1].sourceMark:IsShown() and grid.tiles[6].sourceMark:IsShown())
assert(grid.tiles[6].sourceDetail:find("follows stance",1,true))
assert(textContains(e,"follow"))
click(grid.tiles[8],"RightButton")
assert(w:IsVisible() and not ui.picker:IsShown())
assert(find(w,"Row 2 · column 3") and not find(w,"Pet bar").enabled)
local original=bindings()
local originalPlan=T.BuildPlan("wow",T.db.wow)
local function run(label) scene:Click(label,w) end
local function first(value) click(find(w,"First button · "));assert(menu[tostring(value)])() end
run("Whole row");run("Follow main bar");first(3)
local bind=find(w,"Bind keypad to panel")
assert(not bind.enabled)
run("Apply to panel")
assert(changes==0 and equal(bindings(),original) and equal(T.BuildPlan("wow",T.db.wow),originalPlan))
local rowKeys={8,9,10,11,12}
local zone=T.Zones()[2]
for n,key in ipairs(rowKeys) do
    assert(zone.actions[5+n].kind=="main" and zone.actions[5+n].slot==n+2)
    assert(grid.tiles[5+n].sourceDetail:find("button "..(n+2),1,true))
    local chord=T.Chord("Shift",T.Input("wow",T.db.wow,key))
    assert(T.DeckOverride(chord)==originalPlan[chord])
end
local expected=copy(original)
for n,key in ipairs(rowKeys) do expected.wow.Shift[key]="ACTIONBUTTON"..(n+2) end
local previousOverrides=copy(installed)
fault={chord=T.Chord("Shift",T.Input("wow",T.db.wow,10)),command="ACTIONBUTTON5"}
run("Bind keypad to panel")
assert(not fault and changes==1 and equal(bindings(),original) and equal(installed,previousOverrides))
assert(textContains(w,"rejected"))
run("Bind keypad to panel")
assert(changes==2 and equal(bindings(),expected))
for n,key in ipairs(rowKeys) do
    assert(T.DeckOverride(T.Chord("Shift",T.Input("wow",T.db.wow,key)))=="ACTIONBUTTON"..(n+2))
end
run("Zone default");run("Apply to panel")
assert(not T.Zones()[2].actions and equal(bindings(),expected))
assert(grid.tiles[8].sourceMark:IsShown()) -- the newly bound main source is now inherited
run("Done")
-- Leave the middle position without a physical key. Explicit panel actions still render in that cell.
click(grid.tiles[8]);scene:Click("Choose keypad key…",ui.inspector);scene:Click("Clear cell",ui.picker)
assert(grid.zone.shape=="custom" and not grid.keys[8])
click(grid.tiles[8]);scene:Click("Action source and row…",ui.inspector)
assert(w:IsVisible() and find(w,"Row 2 · column 3"))
function GetPetActionInfo(slot) return "Pet "..slot,70000+slot,false,false,false,false end
w:RefreshContext()
assert(find(w,"Pet bar").enabled)
run("Whole row");run("Pet bar");first(1);run("Apply to panel")
assert(changes==2 and equal(bindings(),expected))
assert(grid.tiles[8].sourceMark:IsShown() and grid.tiles[8].icon.texture==70003 and grid.tiles[8].label:GetText()=="#3")
assert(grid.tiles[8].sourceDetail:find("Pet bar · button 3",1,true))
for n,key in ipairs(rowKeys) do if n~=3 then expected.wow.Shift[key]="BONUSACTIONBUTTON"..n end end
run("Bind keypad to panel");assert(changes==3 and equal(bindings(),expected))
assert(expected.wow.Shift[10]=="ACTIONBUTTON5")
assert(textContains(w,"Bound 4 keys"))
run("Done")
-- A movement key in the middle of the row prevents every write, including the earlier ordinary keys.
assert(T.Select("sweetie",true))
click(ui.listRows[1])
click(grid.tiles[7],"RightButton");run("Whole row");run("Follow main bar");first(1)
local before=bindings()
local beforePlan=T.BuildPlan("sweetie",T.db.sweetie)
run("Apply to panel");assert(equal(before,bindings()))
assert(not T.EditReason("sweetie",T.db.sweetie,8,"Base") and T.EditReason("sweetie",T.db.sweetie,10,"Base"))
run("Bind keypad to panel")
assert(changes==3 and equal(before,bindings()) and equal(beforePlan,T.BuildPlan("sweetie",T.db.sweetie)))
assert(textContains(w,"movement layout uses this key"))
-- Combat between preview and commit leaves the rendered source and live bindings intact.
run("Fixed slot")
local apply=find(w,"Apply to panel")
assert(apply.enabled)
local savedActions=copy(T.Zones()[1].actions)
combat=true;w:RefreshContext()
assert(not apply.enabled and not bind.enabled)
apply.scripts.OnClick(apply,"LeftButton");bind.scripts.OnClick(bind,"LeftButton")
assert(equal(savedActions,T.Zones()[1].actions) and equal(bindings(),before) and changes==3)
combat=false;w:RefreshContext()
assert(apply.enabled)
click(find(w,"Page · "));assert(menu["Page 2"])()
first(2);run("Apply to panel")
for i=1,5 do
    local source=T.Zones()[1].actions[5+i]
    assert(source.kind=="fixed" and source.slot==13+i and not grid.tiles[5+i].sourceMark:IsShown())
end
assert(changes==3 and equal(bindings(),before));run("Done")
print("Zone source editor inherited markers, row assignment, explicit binding, pet actions, empty keys, reserved movement and combat guards passed.")
