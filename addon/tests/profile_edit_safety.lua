local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local combat=true
function InCombatLockdown() return combat end
function GetNumBindings() return 0 end
local timers={}
C_Timer={After=function(_,fn) timers[#timers+1]=fn end}
local T=scene:Load()
T.Say=function() end
TartarusDeckCharacter={active="dpad",bars=false}
TartarusDeckDB={}

-- A second reload in the same fight should retain the last requested preset,
-- even though neither login can install the bindings until combat ends.
scene:Login()
assert(T.char.active=="off" and T.pending=="dpad")
T.Select("sweetie",true)
scene:Login()
assert(T.char.active=="off" and T.pending=="sweetie")
combat=false
for _,f in ipairs(scene.nodes) do
    if f.events and f.events.UPDATE_BINDINGS then f.scripts.OnEvent(f,"PLAYER_REGEN_ENABLED") end
end
while #timers>0 do table.remove(timers,1)() end
assert(T.char.active=="sweetie" and not T.char.resumePreset and T.DeckOverride("E")=="MOVEFORWARD")

local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={}
    function menu:CreateTitle() end
    function menu:CreateDivider() end
    function menu:CreateButton(label,fn) self[label]=fn end
    function menu:CreateRadio(label,_,fn,value) self[label]=function() fn(value) end end
    menu.CreateCheckbox=menu.CreateRadio
    build(nil,menu)
end}
T.OpenPanels();scene:Click("Setup")
local editor=TartarusDeckEditor
local function click(b) assert(b:IsVisible() and b.enabled); b.scripts.OnClick(b,"LeftButton") end
local function incoming(id) assert(T.Select(id,true)) end
incoming("dpad")
assert(editor.dpad:IsVisible() and not editor.panelEditor.inspector:IsVisible())
click(editor.dpad)
local learn=assert(menu["Learn stick click…"])
click(editor.padLayers)
local shift=assert(menu.Shift)
click(editor.move)
local movement=assert(menu.ESDF)
T.OpenKeypadBinding(2,"Base")
assert(editor.pages.Panels:IsVisible() and editor.panelEditor.inspector:IsVisible())
click(editor.assign)
assert(editor.picker:IsShown())
local picker=editor.picker
local nextPage=scene:Button("Next",picker)
local function search(text)
    picker.search:SetText(text)
    picker.search.scripts.OnTextChanged(picker.search)
end
click(nextPage)
scene:Click("Previous",picker)
search("no-matching-WoW-command")
assert(not nextPage:IsVisible())
local empty
for _,node in ipairs(scene.nodes) do
    if node.text=="No matches. Try a different name." then empty=node; break end
end
assert(empty and empty:IsVisible())
search("")
assert(nextPage:IsVisible() and not empty:IsVisible())
local ordinary=scene:Button("Use WoW binding",editor.picker)
incoming("wow")
assert(not editor.picker:IsShown() and not editor.picker.items and not editor.panelEditor.inspector:IsVisible())
-- Exercise saved callbacks even if the menu backend has already closed its menu.
ordinary.scripts.OnClick(ordinary,"LeftButton")
shift();movement();learn()
assert(T.db.wow.move=="Stick" and T.db.dpad.move=="WASD")
assert(not T.db.dpad.padLayers.Shift and not T.db.wow.padLayers.Shift)
assert(T.db.wow.binds.Base[2]==nil and T.db.dpad.binds.Base[2]==nil and not editor.capture:IsShown())
T.OpenKeypadBinding(2,"Base")
click(editor.assign);scene:Click("Use WoW binding",editor.picker)
assert(editor.panelEditor.inspector:IsVisible() and not editor.picker:IsVisible())
assert(T.db.wow.binds.Base[2]==false and T.db.dpad.binds.Base[2]==nil)
print("Repeated combat reloads preserve preset intent and stale binding menus cannot edit a different preset.")
