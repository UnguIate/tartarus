local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local function items()
    local m={}
    function m:CreateTitle() end
    function m:CreateDivider() end
    function m:CreateButton(text,act)
        local sub=items()
        self[text]=act or sub
        return sub
    end
    function m:CreateRadio(text,selected,act,value)
        self[text]={selected=function() return selected(value) end,click=function() act(value) end}
    end
    return m
end
local menu
MenuUtil={CreateContextMenu=function(_,build) menu=items();build(nil,menu) end}
local function right(panel)
    local hit=panel.handle
    if panel.utilityCells and panel.utilityCells.mouseGroup then
        hit=assert(panel.mouseArrangeOutlines[1].members[1])
    end
    assert(panel:IsVisible() and hit:IsVisible())
    hit.scripts.OnMouseUp(hit,"RightButton")
    return menu
end
T.Refresh();T.ToggleArrangement()
local base,mouse=TartarusDeckNativeBase,TartarusDeckNativeMouse
T.SetPanelBorderMode("all")
assert(T.ArrangingPanels() and base.border:IsShown() and base.borderReserve>0)
assert(not right(base)["Panel border"] and not mouse.border)
local function detach(label)
    local m=items()
    T.MouseGroupMenu(m,mouse,mouse.buttonViews[1])
    m["Make independent mouse group"][label]()
end
detach("This row");detach("This column")
local row=_G.TartarusDeckNativeMouseGroupwow_mouse4_1
local col=_G.TartarusDeckNativeMouseGroupwow_mouse4_2
assert(row:IsVisible() and col:IsVisible())
local choices=right(row)
assert(choices["Return this group to Mouse"] and choices["Done arranging"])
assert(not choices["Panel border"] and not row.border and not col.border)
T.char.mouseColumns=6;T.Refresh()
assert(not row:IsVisible() and not col:IsVisible() and not mouse.border)
T.char.mouseColumns=4;T.Refresh()
right(row)["Return this group to Mouse"]()
detach("This row")
assert(row:IsVisible() and not row.border and not right(row)["Panel border"])
right(row)["Done arranging"]()
assert(not T.ArrangingPanels())
assert(T.Select("off",true) and not base.border:IsShown())
print("Arrange menus leave zone styling in Appearance while preserving group and Done actions.")
