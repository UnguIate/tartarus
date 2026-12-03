local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local menu
local function entries()
    local m={}
    function m:CreateTitle() end
    function m:CreateDivider() end
    function m:CreateButton(label,fn)
        local sub=entries()
        self[label]=fn or sub
        return sub
    end
    function m:CreateCheckbox(label,selected,change)
        self[label]={selected=selected,toggle=change}
    end
    return m
end
MenuUtil={CreateContextMenu=function(owner,build) menu=entries();build(owner,menu) end}
local function show()
    local b=TartarusDeckArrange.auto
    assert(b:IsVisible() and b:GetText()=="Layout tools")
    b.scripts.OnClick(b)
    return menu
end
T.Refresh(); T.ToggleArrangement()
local native=show()
assert(native["Link keypad sizes"] and native["Mouse groups"]["Manage groups…"])
local arrange=native["Arrange keypads once"]
assert(arrange["Line up modifier zones"] and arrange["Pack with matching button sizes"] and arrange["Pack with matching panel widths"])
assert(not native["Cooldown reminders"])
T.CloseArrangement(); T.SetLayout("focus")
T.ToggleWatch(T.db.wow,2,"Shift")
T.ToggleArrangement()
local focus=show()
-- One focus keypad has no peers to resize or pack. Its pinned icons have their own controls.
assert(not focus["Link keypad sizes"] and not focus["Arrange keypads once"])
local group=focus["Cooldown reminders"]["Move and resize snapped reminders together"]
local panelSnap=focus["Snap panels while dragging"]
local oldSnap,oldLink=panelSnap.selected(),T.char.linkPanelSizes
assert(group.selected())
group.toggle()
assert(not group.selected() and panelSnap.selected()==oldSnap and T.char.linkPanelSizes==oldLink)
focus["Cooldown reminders"]["Snap nearby reminders"].toggle()
assert(T.char.snapReminders and T.char.snapPanels==oldSnap and not group.selected())
panelSnap.toggle()
assert(not not panelSnap.selected()==not oldSnap and T.char.snapReminders and not group.selected())
print("Native and Focus layout tools expose relevant actions and independent reminder settings.")
