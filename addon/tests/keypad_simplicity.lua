local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local combat,shift=false,false
function InCombatLockdown() return combat end
function IsShiftKeyDown() return shift end
function GetNumBindings() return 1 end
function GetBinding() return "TOGGLEWORLDMAP" end
function PlaceAction() error("Editing a binding moved a spell") end
function SetBinding() error("Editing a keypad binding wrote WoW bindings") end
T.Say=function() end
T.char.cleanMode=true
assert(T.Select("wow",true))
T.OpenPanels()
local e,p=TartarusDeckEditor,T.db.wow
local ui=e.panelEditor
local inspect=ui.inspector
local function click(b)
    assert(b:IsVisible() and b.enabled)
    b.scripts.OnClick(b,"LeftButton")
end
local function bindMap()
    click(e.assign)
    assert(e.picker:IsVisible() and inspect:IsVisible())
    e.picker.search:SetText("TOGGLEWORLDMAP")
    e.picker.search.scripts.OnTextChanged(e.picker.search)
    scene:Click(T.CommandName("TOGGLEWORLDMAP"),e.picker)
    assert(not e.picker:IsVisible() and inspect:IsVisible())
end
local function learn(input) e.capture.scripts.OnKeyDown(e.capture,input) end
assert(not e.pages.Keybindings and not e.tabs.Keybindings and not e.keyChooser)
local base=T.Effective("wow",p,9,"Base")
click(ui.listRows[2])
click(ui.grid.tiles[7])
assert(inspect:IsVisible() and inspect.key==9 and inspect.layer=="Shift")
assert(e.assign:IsVisible() and e.learn:IsVisible() and e.snap:IsVisible())
assert(not e.watch:IsVisible() and not e.thumbMenu:IsVisible())
bindMap()
assert(T.char.editorTab=="Panels" and p.binds.Shift[9]=="TOGGLEWORLDMAP")
assert(T.Effective("wow",p,9,"Base")==base)
click(e.learn)
local before=T.Input("wow",p,9)
learn(T.Input("wow",p,2))
assert(e.capture:IsVisible() and T.Input("wow",p,9)==before)
learn("F24")
assert(not e.capture:IsVisible() and inspect:IsVisible() and e.chord:GetText():find("F24"))
assert(T.DeckOverride("SHIFT-F24")=="TOGGLEWORLDMAP" and T.DeckOverride("F24")==base)
assert(not T.DeckOverride("SHIFT-"..before))
scene:Click("Done",inspect)
assert(ui.grid.tiles[7].command=="TOGGLEWORLDMAP" and ui.listRows[2]:IsVisible())

-- Hold to choose the Focus layer. Releasing while the picker is open must
-- leave the layer frozen, including the command applied to the learned key.
scene:Click("Focus")
shift=true
ui.focusPreview:Paint()
click(ui.focusPreview.main.cells[7])
click(e.assign)
shift=false
ui.focusPreview.scripts.OnEvent(ui.focusPreview,"MODIFIER_STATE_CHANGED")
assert(inspect.layer=="Shift" and ui.focusPreview.main.layer=="Base")
scene:Click("Use preset",e.picker)
assert(p.binds.Shift[9]==nil and T.DeckOverride("F24")==base)
click(e.learn)
learn("ESCAPE")
assert(T.Input("wow",p,9)=="F24" and inspect:IsVisible())
click(e.learn)
combat=true
learn("F23")
combat=false
assert(T.Input("wow",p,9)=="F24" and not e.capture:IsShown())
scene:Click("Done",inspect)

-- The Setup picker is only built on demand. Dismissals and preset changes
-- must not leave a stale input listener that can write to a different preset.
scene:Click("Setup")
assert(e.move:IsVisible() and e.specBindings:IsVisible() and not e.keyChooser)
click(e.otherKeys)
assert(e.keyChooser:IsVisible() and not e.caps.Up:IsVisible())
for i=1,27 do assert(e.caps[i]:IsVisible()) end
click(e.layers.Alt); click(e.caps[27])
assert(not e.keyChooser:IsVisible() and inspect.key==27 and inspect.layer=="Alt")
click(e.learn)
assert(T.Select("sweetie",true))
assert(not e.capture:IsShown() and not inspect:IsVisible())
learn("F23")
assert(T.db.sweetie.inputs[27]~="F23" and p.inputs[27]~="F23")
T.OpenThumbBinding("HyperShift","Base")
assert(e.thumbMenu:IsVisible())
local shared=T.BindingKey("sweetie",T.db.sweetie,"HyperShift")
assert(shared==25 and e.note:GetText():find(T.KeyName(shared),1,true))
scene:Click("Done",inspect)
T.OpenPanels()
scene:Click("Native zones")
click(ui.grid.tiles[1]); click(e.learn)
T.CloseEditor()
assert(not inspect:IsShown() and not e.capture:IsShown())
print("Panel binding edits, input learning, Focus layer capture, Setup and stale input protection passed.")
