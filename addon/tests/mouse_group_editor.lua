local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateButton=function(self,label,cb) self[label]=cb end}
    build(nil,menu)
end}
C_KeyBindings={GetBindingContextForAction=function() return 1 end}
Enum={BindingSet={Character=1}}
function GetCurrentBindingSet() return 1 end
local combat=false
function InCombatLockdown() return combat end
function SetBinding() error("selection edited a binding") end
function PlaceAction() error("selection moved an action") end
local function click(b)
    assert(b:IsVisible() and b.enabled~=false)
    b.scripts.OnClick(b,"LeftButton")
end
local function entry(b,label)
    click(b); return assert(menu[label],label)
end
local function has(r,i,id) assert(r.slots[i].group==id) end

T.Refresh(); T.OpenPanels()
local e=TartarusDeckEditor
scene:Click("Setup"); scene:Click("Mouse",e.pages.Setup)
scene:Click("Manage groups…")
local f=e.groupEditor
assert(f:IsVisible() and not f.create.enabled and not f.dissolve.enabled)
scene:Click("Pick on panels")
local picker=f.hudPicker
assert(picker:IsVisible() and picker:IsMouseClickEnabled() and e:GetAlpha()==0)
local commands={}
for i=1,5 do
    local b,slot=picker.cells[i],f.roster.slots[i]
    commands[i]=slot.command
    assert(b:IsVisible() and b.all==slot.view.anchor and not b.attrs.type)
    if i<5 then click(b) end
end
assert(picker.counter:GetText()=="Pick mouse buttons · 4 selected" and not T.char.mouseGroups)
picker.cells[1].scripts.OnClick(picker.cells[1],"MiddleButton")
assert(picker.counter:GetText()=="Pick mouse buttons · 4 selected")
scene:Click("Use selection",picker)
assert(e:GetAlpha()==1 and not picker:IsVisible() and f.create.enabled and f.slots[4].check:IsShown())
scene:Click("Pick on panels"); click(picker.cells[1]); picker.scripts.OnKeyDown(picker,"ESCAPE")
assert(f.selected[commands[1]] and e:GetAlpha()==1 and not picker.draft)
f.name:SetText("Top row")
click(f.create)
for i=1,4 do has(f.roster,i,1) end
assert(f.slots[1].membership:GetText()=="Top row" and f.rename.enabled and f.dissolve.enabled)
click(f.clear); click(f.slots[5]); click(f.slots[6]); f.name:SetText("Side column"); click(f.create)
has(f.roster,5,2)
entry(f.selectGroup,"Top row  ·  4")()
entry(f.add,"Side column  ·  2")()
for i=1,6 do has(f.roster,i,2) end
assert(not f.roster.groups[1] and not f.rename.enabled)
click(f.clear); click(f.slots[2]); click(f.remove); has(f.roster,2,0)
entry(f.selectGroup,"Side column  ·  5")()
f.name:SetText("Middle buttons"); click(f.rename)
assert(f.slots[1].membership:GetText()=="Middle buttons")
entry(f.dissolve,"Middle buttons  ·  5")()
assert(not T.char.mouseGroups and not f.dissolve.enabled)
click(f.done)
assert(e:IsVisible() and not f:IsVisible() and not T.ArrangingPanels())

-- A slot clicked through its Move buttons menu is already selected.
T.ToggleArrangement(true,true)
local handle=TartarusDeckNativeMouse.buttonHandles[1]
-- Go through the toolbar first to check return to the same arrangement mode.
click(TartarusDeckArrange.groups)
assert(f:IsVisible() and not T.ArrangingPanels()); click(f.done)
assert(T.MovingButtons() and not e:IsVisible())
local function getMenu()
    local m={}
    function m:CreateTitle() end
    function m:CreateRadio() end
    function m:CreateDivider() end
    function m:CreateButton(label,cb) local sub=getMenu(); self[label]=cb or sub; return sub end
    return m
end
MenuUtil.CreateContextMenu=function(_,build) menu=getMenu(); build(nil,menu) end
click(handle); menu["Manage groups from this button…"]()
assert(f.selected[commands[1]] and not T.ArrangingPanels())
scene:Click("Pick on panels")
T.char.active="sweetie"; T.Refresh()
assert(not f:IsShown() and not picker:IsVisible() and not picker.draft and e:GetAlpha()==1)
T.OpenMouseGroupEditor(); scene:Click("Pick on panels")
combat=true; picker.scripts.OnEvent(picker,"PLAYER_REGEN_DISABLED")
assert(not picker:IsVisible() and e:GetAlpha()==1)
T.CloseEditor()
assert(not picker:IsVisible() and e:GetAlpha()==1)
print("HUD selection, cancel, membership editing, merge, rename, dissolve, Arrange return and scope cleanup passed.")
