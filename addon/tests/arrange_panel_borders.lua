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
local function targets()
    local found,prior={}
    for _,p in ipairs(T.BorderPanelTargets()) do
        assert(not p.editPreview and not p.mouseDormant and not p.directionCircle and p:IsVisible())
        assert(not found[p.clusterKey]);found[p.clusterKey]=p
        assert(not prior or prior.clusterName<=p.clusterName)
        prior=p
    end
    return found
end
T.Refresh();T.ToggleArrangement()
local base,mouse=TartarusDeckNativeBase,TartarusDeckNativeMouse
assert(targets().NativeBase==base and targets().NativeMouse==mouse)
T.SetPanelBorderMode("off")
right(base)["Panel border"]["Always show"].click()
assert(T.ArrangingPanels() and base.border:IsShown() and base.borderReserve>0)
assert(right(base)["Panel border"]["Always show"].selected())
right(base)["Panel border"]["Hide"].click()
assert(not base.border:IsShown() and base.borderReserve==0 and base.handle:IsVisible())
right(base)["Panel border"]["Inherit"].click()
assert(T.GetPanelBorderPolicy(base.clusterKey)=="inherit")
local function detach(label)
    local m=items()
    T.MouseGroupMenu(m,mouse,mouse.buttonViews[1])
    m["Make independent mouse group"][label]()
end
detach("This row");detach("This column")
local row=_G.TartarusDeckNativeMouseGroupwow_mouse4_1
local col=_G.TartarusDeckNativeMouseGroupwow_mouse4_2
assert(targets()[row.clusterKey] and targets()[col.clusterKey])
assert(T.BorderPanelLabel(row):match("row, %d+ buttons"))
assert(T.BorderPanelLabel(col):match("column, %d+ buttons"))
local choices=right(row)
assert(choices["Return this group to Mouse"] and choices["Done arranging"])
choices["Panel border"]["Border only this mouse group"]()
local rk,keys=T.MouseBorderKeys(row)
assert(T.GetPanelBorderPolicy(rk)=="always" and row.border:IsShown())
for _,k in ipairs(keys) do if k~=rk then assert(T.GetPanelBorderPolicy(k)=="never") end end
assert(T.GetPanelBorderPolicy(base.clusterKey)=="inherit" and (not col.border or not col.border:IsShown()))
local old=right(row)["Panel border"]["Hide"]
T.char.mouseColumns=6;T.Refresh()
assert(not targets()[row.clusterKey] and T.GetPanelBorderPolicy(T.PanelBorderKey(mouse))=="inherit")
old.click();assert(T.GetPanelBorderPolicy(rk)=="always")
T.char.mouseColumns=4;T.Refresh()
local menuFromAppearance=items()
T.AppendPanelBorderMenu(menuFromAppearance,row)
assert(menuFromAppearance["Always show"].selected() and menuFromAppearance["Border only this mouse group"])
-- A rejoined group number can point to a different set of buttons on the same
-- pooled frame. Neither a radio nor a batch operation from its old menu applies.
local stale=right(row)["Panel border"]
right(row)["Return this group to Mouse"]()
detach("This row")
assert(row:IsVisible() and T.MouseBorderKeys(row)==rk)
local after=T.GetPanelBorderPolicy(rk)
stale["Always show"].click(); stale["Border only this mouse group"]()
assert(T.GetPanelBorderPolicy(rk)==after and after~="always")
right(row)["Panel border"]["Border only this mouse group"]()
right(row)["Done arranging"]()
assert(not T.ArrangingPanels())
T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor
local boxes={}
for _,b in ipairs(e.borderChecks) do if b.target then boxes[b.target.panel]=b end end
assert(not boxes[row].check:IsShown() and boxes[col].check:IsShown())
assert(e.borderRows.resting.width.enabled and e.borderRows.active.width.enabled)
boxes[row].scripts.OnClick(boxes[row]); assert(T.GetPanelBorderPolicy(rk)=="never" and not row.border:IsShown())
boxes[row].scripts.OnClick(boxes[row]); assert(T.GetPanelBorderPolicy(rk)=="always" and row.border:IsShown())
assert(T.Select("off",true));assert(#T.BorderPanelTargets()==0)
print("Direct panel border controls, visible-panel picker, scoped mouse row exclusivity, stale menus and Done passed.")

