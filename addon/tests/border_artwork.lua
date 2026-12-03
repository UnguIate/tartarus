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
        self[text]={choose=function() act(value) end}
    end
    return m
end
local menu
MenuUtil={CreateContextMenu=function(_,build) menu=items();build(nil,menu) end}
local function click(b)
    assert(b:IsVisible() and b.enabled,b.label and b.label.text)
    b.scripts.OnClick(b,"LeftButton")
end

-- Single-style saves keep the same resting and active artwork until independently edited.
T.char.borderStyle="Fantasy"
T.SetPanelBorderMode("all")
assert(T.GetBorderArtwork(nil,"resting")=="Fantasy" and T.GetBorderArtwork(nil,"active")=="Fantasy")
assert(T.GetBorderArtworkChoice(nil,"active")==nil)
T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor
local base,shift,mouse=TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckNativeMouse
local function choose(role,style) click(e.borderRows[role].artwork);menu[style].choose() end
choose("active","Sunforged")
assert(T.GetBorderArtwork(nil,"active")=="Sunforged" and T.GetBorderArtwork(nil,"resting")=="Fantasy")
click(e.artworkScope);menu[T.BorderPanelLabel(base)].choose()
click(e.usePanelArtwork);choose("active","Runic");choose("resting","Simple")
assert(e.artworkTarget.panel==base and T.GetBorderArtworkChoice(base.clusterKey,"resting")=="Simple")
assert(T.GetBorderArtworkChoice(base.clusterKey,"active")=="Runic" and T.GetBorderArtwork(shift.clusterKey,"active")=="Sunforged")
assert(T.GetBorderArtworkChoice(shift.clusterKey,"resting")==nil)
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f; break end end
local function hold(layer)
    driver:SetAttribute("state-tdzone",layer)
    driver.scripts.OnAttributeChanged(driver,"state-tdzone")
end
local function appearance(panel,style,finish)
    assert(panel.border:IsShown() and panel.border.style==style and panel.border.finish==finish,style)
    local other=panel.border==panel.primaryBorder and panel.preparedActiveBorder or panel.primaryBorder
    assert(other==panel.border or not other:IsShown(),"Only one rim should be shown")
end
local reserve=base.borderReserve
local count=#scene.nodes
InCombatLockdown=function() return true end
hold("Base");appearance(base,"Runic","Mint");appearance(shift,"Fantasy","Resting")
hold("Shift");appearance(base,"Simple","Resting");appearance(shift,"Sunforged","Gold")
assert(count==#scene.nodes and reserve==base.borderReserve and reserve==T.PanelBorderOutset(base.clusterKey,true))
T.SetBorderArtwork(base.clusterKey,"active","Verdant")
assert(T.GetBorderArtwork(base.clusterKey,"active")=="Runic")
InCombatLockdown=function() return false end
choose("active","Use panel default")
assert(T.GetBorderArtwork(base.clusterKey,"active")=="Sunforged" and T.GetBorderArtworkChoice(base.clusterKey,"resting")=="Simple")
T.SetPanelBorderPolicy(base.clusterKey,"never")
hold("Base");assert(not base.border:IsShown() and not base.preparedActiveBorder:IsShown())
T.SetPanelBorderPolicy(base.clusterKey,"inherit");hold("Base");appearance(base,"Sunforged","Mint")
click(e.artworkScope);menu["Panel defaults"].choose()
choose("active","Elaborate");choose("resting","Elaborate")
assert(T.GetBorderArtwork(nil,"active")=="Elaborate" and T.GetBorderArtwork(base.clusterKey,"active")=="Elaborate")
T.SetPanelBorderMode("active");hold("Base");assert(base.border.style=="Elaborate" and base.border:IsShown())
hold("Shift");assert(not base.border:IsShown() and not base.preparedActiveBorder:IsShown())
T.SetPanelBorderMode("off");assert(not shift.border:IsShown() and not shift.preparedActiveBorder:IsShown())

-- Detached groups keep their source artwork; rejoining frees the scoped override for reuse.
local mk=T.PanelBorderKey(mouse)
T.SetPanelBorderPolicy(mk,"always")
T.SetBorderArtwork(mk,"resting","Verdant")
local sub=items()
T.AppendPanelBorderMenu(sub,mouse);sub["Choose panel artwork…"]()
assert(e.artworkTarget.key==mk and not e.borderRows.active.artwork.enabled)
assert(e.borderHint.text:find("uses resting",1,true))
local roster=T.MouseGroupRoster()
assert(T.AssignMouseGroup(roster,{[roster.slots[1].command]=true},"new","Trinket"))
local group=TartarusDeckNativeMouseGroupwow_mouse4_1
local gk=T.PanelBorderKey(group)
assert(T.GetPanelBorderPolicy(gk)=="always" and group.border.style=="Verdant")
T.SetBorderArtwork(gk,"resting","Sentinel")
assert(group.border.style=="Sentinel" and mouse.border.style=="Verdant")
sub=items();T.MouseGroupMenu(sub,group,nil);sub["Return this group to Mouse"]()
assert(T.GetBorderArtworkChoice(gk,"resting")==nil and T.GetPanelBorderPolicy(gk)=="inherit")
T.char.mouseColumns=6;T.Refresh()
assert(T.PanelBorderKey(mouse)~=mk and T.GetBorderArtworkChoice(T.PanelBorderKey(mouse),"resting")==nil)
T.char.mouseColumns=4;T.Refresh()
assert(T.PanelBorderKey(mouse)==mk and mouse.border.style=="Verdant")
print("Independent artwork, role resets, utility group lifecycle and single-frame combat transitions passed.")

