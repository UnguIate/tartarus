local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local function near(a,b) assert(math.abs(a-b)<.0001, tostring(a).." / "..tostring(b)) end
local function click(b)
    assert(b:IsVisible() and b.enabled,b.label:GetText()); b.scripts.OnClick(b,"LeftButton")
end
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateRadio=function(self,label,_,fn,value) self[label]=function() fn(value) end end}
    build(nil,menu)
end}
local function choose(button,value) click(button);assert(menu[value],value)() end
T.char.panelBorder={mode="all",colour="Gold",width=3,gap=2}
T.char.borderStyle="Simple";T.char.panelTitles="all"
assert(T.GetBorderWidth("resting")==3 and T.GetBorderWidth("active")==3)
T.Refresh();T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor
local base,shift,mouse=TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckNativeMouse
local function checkLine(panel,rim,value)
    local unit=PixelUtil.GetPixelToUIUnitFactor()/panel:GetEffectiveScale()
    local rails=T.BorderHasCorners(rim.style) and rim.art.rails or rim.edges
    near(rails[1]:GetHeight(),value*unit);near(rails[2]:GetWidth(),value*unit)
end
local function activePanelWidth(panel,w) assert(panel.border:IsShown());checkLine(panel,panel.border,w) end
assert(base.border==base.primaryBorder and not base.useActiveBorder)
choose(e.borderRows.active.width,"5 px");assert(T.char.panelBorder.width==3 and T.GetBorderWidth("resting")==3)
choose(e.borderRows.resting.width,"1 px");assert(T.GetBorderWidth("active")==5)
assert(e.borderRows.resting.width.label:GetText()=="1 px" and e.borderRows.active.width.label:GetText()=="5 px")
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f;break end end
local function hold(state) driver:SetAttribute("state-tdzone",state);driver.scripts.OnAttributeChanged(driver,"state-tdzone") end
hold("Base")
assert(base.useActiveBorder and shift.useActiveBorder)
activePanelWidth(base,5);activePanelWidth(shift,1)
assert(base.borderReserve==7 and shift.borderReserve==7 and T.PanelBorderOutset(base.clusterKey,true)==7)
local titleY=select(5,base.layerTitles[1]:GetPoint(1))
local count=#scene.nodes
InCombatLockdown=function() return true end
hold("Shift");activePanelWidth(shift,5);activePanelWidth(base,1)
assert(#scene.nodes==count and base.border==base.primaryBorder and not base.preparedActiveBorder:IsShown())
assert(not shift.primaryBorder:IsShown() and select(5,base.layerTitles[1]:GetPoint(1))==titleY)
assert(not T.SetBorderWidth("active",2) and T.GetBorderWidth("active")==5)
InCombatLockdown=function() return false end
activePanelWidth(mouse,1)
assert(T.PanelBorderOutset(T.PanelBorderKey(mouse),false)==3)
local items={}
for _,p in ipairs({base,shift}) do items[#items+1]={key=p.clusterKey,w=100,h=60,dx=0,dy=0,zoom=1,minZoom=.5} end
local points=assert(T.ZoneRowPositions(items,8,0,0))
local pixel=PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
near(points[shift.clusterKey][1]-points[base.clusterKey][1]-100,(7+8+7)*pixel)
T.SetPanelBorderMode("active");hold("Base");activePanelWidth(base,5);assert(not shift.border:IsShown())
T.SetPanelBorderPolicy(shift.clusterKey,"always");hold("Base");activePanelWidth(shift,1)
T.SetPanelBorderPolicy(base.clusterKey,"never");assert(not base.border:IsShown() and T.PanelBorderOutset(base.clusterKey,true)==0)
T.SetBorderArtwork(shift.clusterKey,"active","Fantasy");hold("Shift");activePanelWidth(shift,5)
assert(shift.border.style=="Fantasy" and shift.borderReserve==9)
T.SetPanelBorderPolicy(base.clusterKey,"inherit");T.SetPanelBorderMode("all")
-- Both live samples retain their own style and physical width.
local rows=e.borderRows
for _,style in ipairs(T.borderStyles) do
    choose(rows.resting.artwork,style)
    assert(rows.resting.sample.border.style==style and rows.active.sample.border.style=="Simple")
    checkLine(rows.resting.sample,rows.resting.sample.border,1)
    checkLine(rows.active.sample,rows.active.sample.border,5)
end
choose(rows.active.artwork,"Flint");choose(rows.active.width,"4 px")
choose(rows.resting.artwork,"Paws")
assert(rows.active.sample.border.style=="Flint" and rows.resting.sample.border.style=="Paws")
assert(T.GetBorderWidth("resting")==1 and T.GetBorderWidth("active")==4)
T.SetBorderWidth("active",3); T.SetBorderWidth("resting",3)
assert(T.char.panelBorder.width==3 and not T.char.panelBorder.activeWidth and not T.char.panelBorder.restingWidth)
assert(T.GetBorderWidth("active")==3 and T.GetBorderWidth("resting")==3)
print("Independent physical widths, legacy saves, combat transitions, utility visibility, title/row reserves and paged previews passed.")
