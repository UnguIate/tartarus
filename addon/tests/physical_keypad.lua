local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local p=T.db.wow
p.keyLabels="physical"
local function grid() return select(3,T.ZoneGrid(T.Zones()[1],p)) end
local function edit(op,a,b) assert(T.EditZone(1,op,a,b),op) end
local function checkRow(keys,width,row,expected)
    for i=1,width do assert(keys[(row-1)*width+i]==expected[i],"row "..row.." col "..i) end
end
local menu
MenuUtil={CreateContextMenu=function(owner,build)
    menu={CreateDivider=function() end,CreateButton=function(m,text,cb) m[text]=cb end,
        CreateCheckbox=function(m,text,checked,cb) m[text]={checked=checked,click=cb} end}
    build(owner,menu)
end}
T.Refresh();T.OpenPanels()
local e=TartarusDeckEditor
scene:Click("Full keypad");scene:Click("Key columns…");menu["Columns 2–6"]()
checkRow(grid(),5,1,{2,3,4,5,6})
checkRow(grid(),5,2,{8,9,10,11,12})
checkRow(grid(),5,3,{14,15,16,17,18})
checkRow(grid(),5,4,{20,21,22,23,nil})
checkRow(grid(),5,5,{25,26,27,nil,nil})
scene:Click("Thumb keys · Off")
assert(grid()[20]=="HyperShift" and grid()[24]=="KeymapCycle" and grid()[25]=="ProfileCycle")
p.binds.Shift.HyperShift="ACTIONBUTTON9"
edit("duplicate")
assert(T.EditZone(5,"source","Shift"))
local plan=T.NativePlan("wow",p,4,T.Zones())
local found=false
for _,cell in ipairs(plan.zones[T.Zones()[5].id]) do
    if cell.key=="HyperShift" then assert(cell.command=="ACTIONBUTTON9" and cell.row==3 and cell.col==4); found=true end
end
assert(found)
-- Keep the source on a cropped key through logout and through a resize in both axes.
edit("cell",7,18);edit("action",7,{kind="main",slot=9})
edit("columns",{2,5,6})
checkRow(grid(),3,2,{8,11,12})
assert(not T.Zones()[1].actions)
T.InitZones(T.char);edit("columns",{2,3,4,5,6})
assert(grid()[7]==18 and T.Zones()[1].actions[7].slot==9)
edit("resize",5,1);edit("resize",5,5)
assert(grid()[7]==18 and T.Zones()[1].actions[7].slot==9 and grid()[20]=="HyperShift")
-- Untouched legacy presets were saved with the full raw list regardless of width.
local full={};for i=1,27 do full[i>23 and i+1 or i]=i end
local legacy={nativeZones={{id="Base",shape="custom",cols=5,rows=5,cells=full,actions={[7]={kind="main",slot=5}}}}}
T.InitZones(legacy)
local _,_,fixed=T.ZoneGrid(legacy.nativeZones[1],p)
assert(legacy.nativeZones[1].actions[6].slot==5 and not legacy.nativeZones[1].actions[7]);checkRow(fixed,5,2,{7,8,9,10,11});checkRow(fixed,5,5,{24,25,26,27,nil})
local before=T.BuildPlan("wow",p)
edit("columns",{1,2,3,4,5,6})
scene:Click("Setup");scene:Click("Modifier names · Off");scene:Click("Other keys…")
assert(e.caps[19].tartarusModifierName:GetText()=="Shift" and e.caps[24].tartarusModifierName:GetText()=="Ctrl")
assert(e.caps[1].tartarusModifierName:GetText()=="Esc" and e.caps[1].label:GetText()=="1")
assert(not e.caps[3].tartarusModifierName)
for _,key in ipairs({2,23,27}) do
    local b=e.caps[key]
    assert(b.tartarusBezel.sliceMargins[1]==5 and b.tartarusBezel.sliceMargins[3]==5)
    local points=b.tartarusIconPoints
    assert(math.abs((b:GetWidth()-2*points.x)-(b:GetHeight()-2*points.y))<0.01)
end
local hud
for _,cell in ipairs(TartarusDeckNativeBase.cells) do
    if cell.entry and cell.entry.key==19 then hud=cell end
end
assert(hud and hud.tartarusModifierName:IsShown() and hud.tartarusModifierName:GetText()=="Shift")
e.keyChooser:Hide();scene:Click("Modifier names · On");scene:Click("Other keys…")
assert(not hud.tartarusModifierName:IsShown() and not e.caps[19].tartarusModifierName:IsShown())
e.keyChooser:Hide()
local after=T.BuildPlan("wow",p)
for k,v in pairs(before) do assert(after[k]==v) end
for k,v in pairs(after) do assert(before[k]==v) end
scene:Click("Panels");scene:Click("Focus")
T.SetSharedGrid("full");T.SetSharedGrid("columns",{1,3,6});T.SetSharedGrid("thumbs",true)
local c,r,focused=T.SharedGrid("dynamic",p)
assert(c==3 and r==5 and focused[3]==6 and focused[6]==12 and focused[12]=="HyperShift" and focused[15]=="ProfileCycle")
print("Physical keypad, cropped sources, thumb inputs, modifier names and wide rims passed.")
