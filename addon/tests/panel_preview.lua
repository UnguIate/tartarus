local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local cursor,shift,combat,placed,message
function GetCursorInfo() return cursor end
function PlaceAction(slot) placed=slot; cursor=nil end
local picked
function PickupAction(slot) picked=slot; cursor="action" end
function IsShiftKeyDown() return shift end
function InCombatLockdown() return combat end
function GetNumBindings() return 0 end
T.Say=function(value) message=value end
C_ActionBar.GetActionTexture=function(slot) return 880000+slot end
assert(T.Select("wow",true))
T.OpenPanels()
local e=TartarusDeckEditor
local ui=e.panelEditor
local function click(b,which)
    assert(b:IsVisible() and b.enabled)
    b.scripts.OnClick(b,which or "LeftButton")
end
-- A normal click takes the common binding path, with row overrides available separately.
click(ui.listRows[2])
local cell=ui.grid.tiles[1]
local function countPlacement(b)
    local place, calls=b.SetPoint,0
    b.SetPoint=function(self,...) calls=calls+1; return place(self,...) end
    return function() return calls end
end
local nativePlacements=countPlacement(cell)
T.UpdateEditor()
assert(nativePlacements()==0)
ui.grid:SetWidth(ui.grid:GetWidth()+20); T.UpdateEditor()
assert(nativePlacements()==1)
click(cell)
assert(ui.inspector:IsVisible() and not ui.actionSources:IsVisible())
assert(e.assign:IsVisible() and e.learn:IsVisible() and T.char.editorTab=="Panels")
scene:Click("Choose binding",ui.inspector)
assert(e.picker:IsVisible() and e.picker.title:GetText():find("Key 2",1,true)
    and e.picker.title:GetText():find("Shift",1,true))
e.picker:Hide(); T.OpenPanels()
click(cell,"RightButton")
assert(ui.actionSources:IsVisible() and not ui.inspector:IsVisible())
scene:Click("Done",ui.actionSources)

-- An ability goes to the real slot on the current page without rebinding the physical key.
assert(T.EditZone(2,"action",1,{kind="main",slot=3}))
ActionButton3.slot=39
T.UpdateEditor()
local before=T.Effective("wow",T.db.wow,2,"Shift")
cell.scripts.OnDragStart(cell); assert(picked==39 and cursor=="action")
cursor="spell";cell.scripts.OnReceiveDrag(cell)
assert(placed==39 and T.Effective("wow",T.db.wow,2,"Shift")==before and not ui.inspector:IsVisible())
placed=nil; cursor="item"; combat=true; cell.scripts.OnReceiveDrag(cell)
assert(not placed and cursor=="item" and message:find("combat",1,true))
combat=false
assert(T.DropOnPanelPreview("ACTIONBUTTON3",true) and not placed and cursor=="item" and message:find("Snap Flex",1,true))
cursor=nil
click(cell); T.CloseEditor(); T.OpenPanels(); assert(not ui.inspector:IsVisible())

scene:Click("Focus")
local preview=ui.focusPreview
preview.scripts.OnShow(preview)
local main,extra=preview.main,preview.extra
local function check(box,layer)
    local cols,rows,keys=T.SharedGrid("dynamic",T.db.wow)
    assert(box.layer==layer)
    for i=1,cols*rows do
        local b=box.cells[i]
        if keys[i] then
            local cmd=T.FaceCommand("wow",T.db.wow,keys[i],layer)
            assert(b and b:IsVisible() and b.key==keys[i] and b.command==cmd)
            assert(b.icon.texture==T.FaceInfo(cmd))
        else assert(not b or not b:IsVisible()) end
    end
end
check(main,"Base"); assert(not extra:IsVisible())
local focusPlacements=countPlacement(main.cells[1])
preview:Paint()
assert(focusPlacements()==0)
assert(preview.events.MODIFIER_STATE_CHANGED)
local choices={}
MenuUtil={CreateContextMenu=function(_,build)
    build(nil,{CreateRadio=function(_,label,_,run,value) choices[label]=function() run(value) end end})
end}
scene:Click("Follow held modifier",preview)
choices.Ctrl();check(main,"Ctrl")
shift=true;preview.scripts.OnEvent(preview,"MODIFIER_STATE_CHANGED")
check(main,"Ctrl")
choices["Follow held modifier"]()
check(main,"Shift")
scene:Click("Shift"); check(main,"Base")
scene:Click("Shift"); check(main,"Shift")
T.char.dynamic.mode,T.char.dynamic.static="split","Ctrl"
T.UpdateEditor(); check(main,"Shift"); check(extra,"Ctrl")
assert(main:GetWidth()+extra:GetWidth()<=preview:GetWidth())
scene:Click("Full keypad")
scene:Click("Thumb keys · Off")
check(main,"Shift"); check(extra,"Ctrl")
assert(main.cells[24] and main.cells[24].key=="HyperShift" and main.cells[24]:IsVisible())
T.SetSharedGrid("columns",{1,3,6})
check(main,"Shift");check(extra,"Ctrl")
assert(not main.cells[24]:IsVisible())
local key=main.cells[2].key
local command=main.cells[2].command
assert(key==3 and T.Slot(command))
cursor="macro";click(main.cells[2]);assert(placed==T.Slot(command) and T.char.editorTab=="Panels")
shift=false;preview.scripts.OnEvent(preview,"MODIFIER_STATE_CHANGED")
check(main,"Base")
click(main.cells[2])
assert(T.char.editorTab=="Panels" and ui.inspector:IsVisible() and e.keyName:GetText()==T.KeyName(key))
assert(e.learn:IsVisible() and e.assign:IsVisible() and e.watch:IsVisible())
scene:Click("Done",ui.inspector)
click(extra.cells[2])
assert(ui.inspector.layer=="Ctrl" and e.chord:GetText():find("Ctrl"))
click(e.learn)
assert(e.capture:IsVisible())
e.capture.scripts.OnKeyDown(e.capture,"ESCAPE")
assert(not e.capture:IsVisible() and ui.inspector:IsVisible())
scene:Click("Done",ui.inspector)
preview.scripts.OnHide(preview); assert(not preview.events.MODIFIER_STATE_CHANGED)
print("Live Focus preview, cropped grids, fixed layers, binding editor and secure slot drops passed.")
