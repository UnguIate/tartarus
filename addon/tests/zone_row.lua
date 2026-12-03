-- Exercise layout changes from the same controls a player uses in the editor.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local message,menu
T.Say=function(text) message=text end
local function near(a,b) assert(math.abs(a-b)<0.00001,tostring(a).." differs from "..tostring(b)) end
local function click(b) b.scripts.OnClick(b,"LeftButton") end
MenuUtil={CreateContextMenu=function(_,build)
    menu={}
    function menu:CreateTitle() end
    menu.CreateDivider=menu.CreateTitle
    function menu:CreateButton(label,choose) self[label]=choose end
    function menu:CreateRadio(label,selected,choose,value) self[label]=function() choose(value) end end
    build(nil,menu)
end}
local function choose(b,label) click(b); assert(menu[label],label)() end
local function panel(key,preview) return _G["TartarusDeck"..(preview and "Preview" or "").."Native"..key] end
local function footprint(p)
    local dx,dy,w,h=T.ClusterExtents(p)
    return p.layoutX+dx*p.zoom,p.layoutY-dy*p.zoom,w*p.zoom,h*p.zoom
end
local function checkRow(order,wanted,preview)
    local outside=T.GetPanelBorderMode()=="off" and 0 or math.max(0,T.BorderOutset(math.max(T.GetBorderWidth("resting"),T.GetBorderWidth("active")),T.GetActiveZoneBorderGap()))
    local pixel=PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
    local firstTop,previous
    for _,id in ipairs(order) do
        local x,y,w=footprint(assert(panel(id,preview)))
        if previous then near((x-previous)/pixel-2*outside,wanted); near(y,firstTop) end
        assert(x-outside*pixel>=-UIParent:GetWidth()/2 and x+w+outside*pixel<=UIParent:GetWidth()/2)
        firstTop,previous=y,x+w
    end
end

-- Upgrade real choices including the old separate regular and active settings.
T.char={layout="native",activeZoneBorders={native="Gold"},activeZoneBorderWidths={native=2},activeZoneBorderGaps={native=0},
    clusterBorders={default={finish="Silver",width=1}}}
assert(T.GetPanelBorderMode()=="all" and T.GetActiveZoneColour()=="Gold")
assert(T.GetBorderWidth("resting")==2 and T.GetBorderWidth("active")==2 and T.GetActiveZoneBorderGap()==0)
T.char={layout="dynamic",panelModesVersion=1,activeZoneBorders={focusPanel="Violet"}}
assert(T.GetPanelBorderMode()=="active" and T.GetActiveZoneColour()=="Violet")
assert(T.GetBorderWidth("resting")==3 and T.GetBorderWidth("active")==3 and T.GetActiveZoneBorderGap()==4)
T.char={layout="native",clusterBorders={NativeShift={finish="Off"}}}; assert(T.GetPanelBorderMode()=="off")
T.char={layout="native",clusterBorders={NativeShift={finish="Silver",width=1},NativeAlt={finish="Gold",width=3}}}
assert(T.GetPanelBorderMode()=="all" and T.GetBorderWidth("resting")==3 and T.GetBorderWidth("active")==3)
T.char={layout="native",panelModesVersion=1}; T.InitPanelModes(T.char)
assert(not T.char.fourZoneStarter and not T.char.panelTitles)
T.char={active="wow",bars=true,mouseColumns=4}
T.InitZones(T.char); T.InitPanelModes(T.char)
assert(T.char.fourZoneStarter and T.char.panelTitles=="all")
assert(T.GetPanelBorderMode()=="active" and T.GetBorderWidth("resting")==2 and T.GetBorderWidth("active")==2 and T.GetActiveZoneBorderGap()==0)
PixelUtil.GetPixelToUIUnitFactor=function() return 0.8 end
UIParent:SetScale(0.85); UIParent:SetSize(620,650); T.Refresh()
assert(not T.nativeIssue and panel("Base").zoom<1)
checkRow(T.layers,8)
UIParent:SetSize(1440,900); T.Refresh()
checkRow(T.layers,8)
T.OpenPanels()
local e=TartarusDeckEditor.panelEditor
local order={"Shift","Base","Ctrl","Alt"}
local old={NativeShift={x=-475,y=85,scale=0.75},NativeBase={x=-225,y=102,scale=1.15},
    NativeCtrl={x=35,y=50,scale=0.8},NativeAlt={x=275,y=-95,scale=0.76}}
T.char.clusterLayout=old
-- Custom zone names and an additional unanchored duplicate stress automatic utility placement.
T.char.nativeZones={{id="Base",layer="Base"},{id="Shift",layer="Shift"},{id="Ctrl",layer="Ctrl"},
    {id="Alt",layer="Alt"},{id="Zone5",layer="Shift",name="Defensives"}}
T.db.wow.thumbPanel=true
T.Refresh()
local saved={}
for k,v in pairs(old) do saved[k]={x=v.x,y=v.y,scale=v.scale} end
local function geometry(p) return {p.layoutX,p.layoutY,p.zoom} end
local extras={[panel("Mouse")]=geometry(panel("Mouse")),[panel("Zone5")]=geometry(panel("Zone5")),
    [TartarusDeckThumbButtons]=geometry(TartarusDeckThumbButtons)}
local function checkExtras()
    for p,g in pairs(extras) do near(p.layoutX,g[1]); near(p.layoutY,g[2]); near(p.zoom,g[3]) end
end
click(e.align); checkRow(order,8); checkExtras()
for _,id in ipairs(order) do near(panel(id).zoom,saved["Native"..id].scale); near(panel(id).layoutY,102) end
choose(e.rowGap,"Undo row alignment"); checkExtras()
for k,v in pairs(saved) do near(old[k].x,v.x); near(old[k].y,v.y); near(old[k].scale,v.scale) end
assert(not old.NativeZone5 and not old.NativeMouse)
choose(e.rowGap,"0 px"); checkRow(order,0); checkExtras()
choose(e.rowGap,"24 px"); checkRow(order,24); checkExtras()
click(e.align); choose(e.rowGap,"Undo row alignment"); checkRow(order,0); checkExtras()
assert(T.ZoneRowGap()==0)
local inCombat=false
function InCombatLockdown() return inCombat end
inCombat=true; T.AlignZoneRow(32); checkRow(order,0); assert(T.ZoneRowGap()==0); inCombat=false
T.SetPanelBorderMode("all"); T.SetBorderStyle("Fantasy"); T.SetActiveZoneBorderGap(-8)
choose(e.rowGap,"2 px"); checkRow(order,2); checkExtras()
T.SetTitleGap(12)
for _,id in ipairs(order) do
    local p=panel(id); local title=p.layerTitles[1]
    local _,_,_,_,y=title:GetPoint(1)
    near(y*title:GetEffectiveScale()/PixelUtil.GetPixelToUIUnitFactor(),12)
end

EditModeManagerFrame=CreateFrame("Frame",nil,UIParent)
T.editingBlizzard=true; T.Refresh()
choose(e.rowGap,"16 px"); checkRow(order,16,true)
click(TartarusDeckEditUndo); checkRow(order,2,true); assert(T.ZoneRowGap()==2 and not T.char.rowGapUndo)
T.CloseEditPreviews(); T.editingBlizzard=false; T.Refresh(); checkRow(order,2); checkExtras()
T.SetLayout("focus")
assert(not e.align:IsShown() and not e.rowGap:IsShown())
print("Starter row, saved order, exact physical gaps, separate mouse and thumb anchors, migration, combat guards and undo passed.")
