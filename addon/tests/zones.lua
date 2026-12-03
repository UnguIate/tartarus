-- Run from the project root with Lua 5.1.
local T, combat = {}, false
function CreateFrame() return {} end
function InCombatLockdown() return combat end
function GetBindingAction() return "" end
for _, file in ipairs({"Layout","Zones","Bindings","NativeBars"}) do
    assert(loadfile("TartarusDeck/"..file..".lua"))("TartarusDeck",T)
end
T.char={active="wow",layout="native",clusterLayout={NativeBase={x=12,y=15,scale=1.25}}}
T.db={}; T.InitProfiles(T.db); T.InitZones(T.char)
T.Refresh=function() end
local p=T.db.wow
local function edit(i,op,a,b) assert(T.EditZone(i,op,a,b),op) end
local function cells(i) return T.ZoneGrid(T.Zones()[i],p) end
local function plan(all) return T.NativePlan("wow",p,4,T.char.nativeZones,all) end
local function sameMap(a,b)
    for k,v in pairs(a) do assert(b[k]==v,k) end
    for k,v in pairs(b) do assert(a[k]==v,k) end
end
assert(not T.char.nativeZones and #T.Zones()==4)
local orig=T.BuildPlan("wow",p)
local c,r,keys=cells(1)
assert(c==5 and r==3 and keys[11]==14)
p.left=true; c,r,keys=cells(1); assert(c==6 and r==5 and keys[25]==24); p.left=false
edit(1,"preset","full"); c,r,keys=cells(1)
assert(c==6 and r==5 and keys[23]==23 and not keys[24] and keys[28]==27)
local n=0; for i=1,c*r do if keys[i] then n=n+1 end end; assert(n==27)
edit(1,"resize",3,2); edit(1,"cell",1,14)
c,r,keys=cells(1); assert(c==3 and r==2 and keys[1]==14 and keys[4]==7 and not keys[14])
edit(1,"resize",6,5); c,r,keys=cells(1); assert(keys[14]==1 and keys[28]==27)
edit(1,"name","  Defensives "); assert(T.ZoneName(T.Zones()[1])=="Defensives")
assert(not T.EditZone(1,"source","Base") and not T.EditZone(1,"resize",6,5) and not T.EditZone(1,"cell",1,14))
edit(1,"undo"); assert(not T.Zones()[1].name)
edit(1,"name","Defensives")
edit(1,"duplicate"); local clone=T.Zones()[5].id
edit(5,"cell",1,nil); assert(select(3,cells(1))[1]==14 and not select(3,cells(5))[1])
edit(5,"add"); assert(T.Zones()[6].bar==4)
edit(6,"source",1); edit(6,"duplicate"); local barCopy=T.Zones()[7]
local native=plan()
assert(#native.zones[barCopy.id]==12 and native.zones[barCopy.id][1].direct=="ACTIONBUTTON1")
assert(native.zones[barCopy.id][1].mirror and native.zones[barCopy.id][1].alias)
assert(T.PrimaryZone("Base")=="Base" and native.zones[clone][1].key~=14)
sameMap(orig,T.BuildPlan("wow",p))
edit(1,"restore"); assert(not T.char.nativeZones and #T.Zones()==4)
edit(1,"undo"); assert(#T.Zones()==7 and T.Zones()[5].id==clone)
for i=#T.Zones(),2,-1 do edit(i,"remove") end
edit(1,"preset","blank"); edit(1,"resize",2,1); edit(1,"cell",2,14)
p.binds.Base[14]="STOPAUTORUN"
T.char.snapFlex={wow={Base={[14]={output="F9",command="MACRO Meld",display="SPELL Shadowmeld"}}}}
native=plan()
assert(native.zones.Base[1].col==1 and native.zones.Base[1].mirror and native.zones.Base[1].command=="SPELL Shadowmeld")
assert(#native.other==1 and #native.parked==59 and #native.mouse==12)
assert(#plan(true).other==60 and #plan(true).parked==0)
edit(1,"remove"); assert(#T.Zones()==0 and #plan().parked==60)
edit(1,"undo"); assert(#T.Zones()==1 and T.char.clusterLayout.NativeBase.scale==1.25)
combat=true; assert(not T.EditZone(1,"remove") and #T.Zones()==1); combat=false
assert(T.KeypadControlEnabled(p,27,"Ctrl") and not T.Assignment("wow",p,27,"Ctrl"))
p.binds.Ctrl[27]="ACTIONBUTTON4"; assert(T.Assignment("wow",p,27,"Ctrl")=="ACTIONBUTTON4")
local before=T.char.nativeZones
T.char.layout="dynamic"
T.SetSharedGrid("full")
c,r,keys=T.SharedGrid("dynamic",p); assert(c==6 and r==5 and keys[28]==27)
T.SetSharedGrid(nil,3,4)
c,r,keys=T.SharedGrid("dynamic",p); assert(c==3 and r==4 and keys[12]==21)
local dynamic=T.NativePlan("wow",p,4,T.DynamicGrids(p))
assert(#dynamic.zones.Ctrl==12 and dynamic.zones.Ctrl.cols==3)
assert(T.char.nativeZones==before)
local first=T.char.nativeZones[1].id
T.InitZones(T.char); assert(T.Zones()[1].id==first and T.char.gridShapes.dynamic.rows==4)
local malformed={nativeZones={{id="Base",shape="custom",cols=-4},{id="Base"},{id="Mouse"},{id="Zone2",bar=99}},gridShapes={compact={cols=99}}}
T.InitZones(malformed); assert(#malformed.nativeZones==2 and malformed.nativeZones[2].bar==nil and not malformed.gridShapes.compact)
print("Starter layouts, full keypad, cell swaps, arbitrary zone counts, action-bar mirrors, unplaced slots, undo, layers and saved settings passed.")
