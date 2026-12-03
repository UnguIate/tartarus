local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
Enum={EditModeLayoutType={Preset=0,Account=1,Character=2},InputDeviceInterfaceType={Mkb=0,Gamepad=1}}
local style=0
InputUtil={GetCurrentInterfaceStyle=function() return style end}
Constants={ChatFrameConstants={MaxChatWindows=7}}
NUM_CHAT_WINDOWS=nil
local function systems(offset)
    local result={}
    -- Includes the primary chat anchor and its Edit Mode width/height,
    -- plus the class/player/utility systems that use the same export API.
    for i,id in ipairs({"Player","StanceBar","PossessActionBar","PetActionBar","SwingTimer","TotemActionBar",
        "MainBar","ChatFrame","MicroMenu","Bags"}) do
        result[i]={system=id,anchorInfo={point="BOTTOMLEFT",offsetX=offset+i},settings={{setting=1,value=10+i}}}
    end
    return result
end
local records={}
C_EditMode={
    IsValidLayoutName=function(name) return #name>0 and not name:find("!",1,true) end,
    ConvertLayoutInfoToString=function(info)
        assert(info.layoutType==2 and info.layoutName=="Deck")
        local parts={}
        for i,s in ipairs(info.systems) do parts[i]=s.system.."/"..s.anchorInfo.offsetX.."/"..s.settings[1].value end
        local key=table.concat(parts,";")
        records[key]=info.systems
        return key
    end,
    -- Keep the interface style separately as on old text formats that do not
    -- carry this optional field. Never mutate the original stock preset.
    ConvertStringToLayoutInfo=function(key)
        if records[key] then return {systems=records[key]} end
    end,
}
local m={layoutInfo={activeLayout=1,layouts={{layoutName="Modern",layoutType=0,interfaceStyle=0,systems=systems(0)},
    {layoutName="Deck 1",layoutType=1,systems=systems(100)}}}}
EditModeManagerFrame=m
function m:GetLayouts() return self.layoutInfo.layouts end
function m:GetActiveLayoutInfo() return self.overrideLayoutInfo or self:GetLayouts()[self.layoutInfo.activeLayout] end
function m:GetLayoutName(layout) return layout.layoutName end
function m:IsEditModeActive() return self.editing end
function m:HasActiveChanges() return self.dirty end
function m:AreLayoutsOfTypeMaxed(kind) assert(kind==2);return self.full end
local positions={}
local secondary={[2]={name="Combat Log",open=true,docked=true},[3]={name="Loot",open=true},[4]={name="Old",open=false},
    [5]={name="Whisper",open=true},[6]={name="Trade",open=true},[7]={name="Sales",open=true}}
DEFAULT_CHAT_FRAME=CreateFrame("Frame","ChatFrame1",UIParent)
for id,s in pairs(secondary) do
    local f=CreateFrame("Frame","ChatFrame"..id,UIParent)
    f.isDocked=s.docked;f.isTemporary=id==5;f.minimized=id==3
    if f.minimized then f:Hide() end
    positions[id]={point="BOTTOMLEFT",x=id/20,y=.1,width=330+id,height=180}
end
function GetChatWindowInfo(id)
    local s=secondary[id];assert(s,"The primary chat belongs to Edit Mode")
    return s.name,12,1,1,1,1,s.open,false,s.docked
end
function GetChatWindowSavedPosition(id) local p=positions[id];return p.point,p.x,p.y end
function GetChatWindowSavedDimensions(id) local p=positions[id];return p.width,p.height end
function SetChatWindowSavedPosition(id,point,x,y) local p=positions[id];p.point,p.x,p.y=point,x,y end
function SetChatWindowSavedDimensions(id,w,h) local p=positions[id];p.width,p.height=w,h end
function FCF_RestorePositionAndDimensions(f) assert(f~=DEFAULT_CHAT_FRAME);f.applied=(f.applied or 0)+1 end

T.Refresh()
local button=TartarusDeckNativeBase.cells[1].entry.button
local function stockChange(i)
    -- Stock grid can change only after the real Deck release of its native
    -- buttons. Its new stock point must survive the next Deck release.
    local bar=button.bar
    assert(button:GetParent()==bar)
    button:ClearAllPoints();button:SetPoint("TOPLEFT",bar,"TOPLEFT",i*101,-12)
end
function m:SelectLayout(i)
    self.selects=(self.selects or 0)+1
    if self.refuse then return end
    stockChange(i);self.layoutInfo.activeLayout=i
end
function m:MakeNewLayout(info,kind,name,imported)
    assert(imported and kind==2 and name~="")
    assert(info.interfaceStyle==0,"preserve source input UI across a text round-trip")
    self.adds=(self.adds or 0)+1
    info.layoutName,info.layoutType=name,kind
    table.insert(self:GetLayouts(),info)
    if self.failAfterAdd then error("client error adding layout") end
    self:SelectLayout(#self:GetLayouts())
end
function m:DeleteLayout(i)
    assert(m:GetLayouts()[i].layoutType==2 and i~=m.layoutInfo.activeLayout)
    local removed=table.remove(m:GetLayouts(),i)
    self.deleted=removed.layoutName
end

local hud=assert(T.CaptureSavedHUD())
assert(hud.interfaceStyle==0 and hud.layoutType==0 and hud.name=="Modern" and #records[hud.data]==10)
assert(hud.chat[3] and hud.chat[6] and hud.chat[7] and not hud.chat[2] and not hud.chat[4] and not hud.chat[5])
-- Closed, docked, replaced and out-of-range chat windows must survive a load.
secondary[6].name="New";secondary[7].docked=true
hud.chat[1]=hud.chat[3];hud.chat[99]=hud.chat[3]
positions[3].width=850;m.layoutInfo.activeLayout=2
assert(T.PlanSavedHUD(hud))()
assert(m.layoutInfo.activeLayout==1 and m.selects==1 and positions[3].width==333 and ChatFrame3.applied==1)
assert(not ChatFrame6.applied and not ChatFrame7.applied and button:GetParent()~=button.bar)
T.ReleaseNative()
assert(button:GetParent()==button.bar and select(4,button:GetPoint(1))==101)
T.Refresh()
assert(T.PlanSavedHUD(hud))();assert(m.selects==1 and ChatFrame3.applied==2)

m:GetLayouts()[1].systems=systems(200);m.full=true
assert(not T.PlanSavedHUD(hud));m.full=false
assert(T.PlanSavedHUD(hud))()
assert(m.adds==1 and m:GetActiveLayoutInfo().layoutName=="Deck 2" and #m:GetLayouts()==3 and m:GetLayouts()[1].systems[1].anchorInfo.offsetX==201)
assert(T.PlanSavedHUD(hud))();assert(m.adds==1)
style=1;assert(not T.PlanSavedHUD(hud));style=0
-- The text export can match across interface styles. Only select a stock
-- layout that the current interface's own dropdown would allow.
m:GetLayouts()[1]={layoutName="Pad HUD",layoutType=2,interfaceStyle=1,systems=records[hud.data]}
m.layoutInfo.activeLayout=1
assert(T.PlanSavedHUD(hud))();assert(m.layoutInfo.activeLayout==3 and m.adds==1)
assert(not T.PlanSavedHUD({data="bad"}))
m.layoutInfo.activeLayout=1;m.refuse=true
local apply=assert(T.PlanSavedHUD(hud));assert(not pcall(apply) and ChatFrame3.applied==5)
assert(button:GetParent()~=button.bar)
m.refuse=false
for _,flag in ipairs({"editing","dirty","layoutApplyInProgress","overrideLayoutInfo"}) do
    m[flag]=flag=="overrideLayoutInfo" and m:GetLayouts()[1] or true
    assert(not T.CanSaveHUD() and not T.CaptureSavedHUD() and not T.PlanSavedHUD(hud));m[flag]=nil
end

-- The source and copy are equal immediately after duplication. The selected
-- raw name and type, including a name-only legacy record, disambiguate them.
m.layoutInfo.layouts={{layoutName="Modern",layoutType=0,interfaceStyle=0,systems=records[hud.data]},
    {layoutName="Raid",layoutType=1,interfaceStyle=0,systems=records[hud.data]}}
m.layoutInfo.activeLayout=1
local function loadHUD(s,name)
    local op,err=T.PlanSavedHUD(s,name);assert(op,err);return op()
end
local function owner(name)
    return {data=hud.data,name=name,ownedName=name,layoutType=2,interfaceStyle=0,chat=hud.chat}
end
local cloneName=loadHUD(hud,"raid")
assert(cloneName=="raid 2" and m:GetActiveLayoutInfo().layoutName==cloneName and #m:GetLayouts()==3)
local clone=owner(cloneName)
T.char.savedLayouts={source={hud=hud},clone={hud=clone}}
assert(loadHUD(hud)=="Modern")
assert(loadHUD(clone)=="raid 2")
assert(loadHUD({name="Raid",data=hud.data})=="Raid")
m.full=true; local full,why=T.PlanSavedHUD(hud,"Fresh");assert(not full and why:find("full"))
assert(loadHUD(clone)=="raid 2");m.full=false

-- Recheck plans after another character layout consumes the proposed name.
local queued=assert(T.PlanSavedHUD(hud,"Heading"))
local priorCount=#m:GetLayouts()
m:GetLayouts()[priorCount+1]={layoutName="Heading",layoutType=2,systems=systems(315)}
assert(queued()=="Heading 2" and #m:GetLayouts()==priorCount+2)
m:GetLayouts()[3].systems=systems(832)
m.full=true;assert(not T.PlanSavedHUD(clone));m.full=false
local repaired=loadHUD(clone)
assert(repaired=="raid 2 2" and m:GetLayouts()[3].systems[1].anchorInfo.offsetX==833)
clone.ownedName,clone.name=repaired,repaired
assert(loadHUD(clone)==repaired)
assert(loadHUD(hud)=="Modern")
assert(loadHUD(owner("Deleted"))=="Deleted")
local beforeInvalid=#m:GetLayouts()
for _,invalid in ipairs({""," ","bad!","bad|name",string.char(2).."name"}) do
    local plan,err=T.PlanSavedHUD(hud,invalid)
    assert(not plan and err:find("name") and #m:GetLayouts()==beforeInvalid)
end
local letter=string.char(0xE7,0x8C,0xAB)
assert(loadHUD(hud,letter:rep(35))==letter:rep(30))
assert(loadHUD(hud,letter:rep(35))==letter:rep(28).." 2")

-- An unfinished add, rejected activation, a chat setter failure, and a Deck
-- reacquisition error can each occur after Blizzard has allocated the slot.
assert(loadHUD(hud)=="Modern")
local beforeRollback=#m:GetLayouts()
local function failed(expect,op)
    local ok,msg=pcall(op);assert(not ok and msg:find(expect,1,true),msg)
    assert(#m:GetLayouts()==beforeRollback and m:GetActiveLayoutInfo().layoutName=="Modern")
    assert(button:GetParent()~=button.bar)
end
m.failAfterAdd=true
failed("create the character HUD",assert(T.PlanSavedHUD(hud,"New HUD")));m.failAfterAdd=nil
assert(m.deleted=="New HUD" and m:GetLayouts()[3].layoutName=="raid 2")
m.refuse=true;failed("create the character HUD",assert(T.PlanSavedHUD(hud,"New HUD")));m.refuse=false
positions[3].width=638
local saveDimensions=SetChatWindowSavedDimensions
SetChatWindowSavedDimensions=function(...)
    SetChatWindowSavedDimensions=saveDimensions;saveDimensions(...);error("chat write failed")
end
failed("restore the floating chat positions",assert(T.PlanSavedHUD(hud,"New HUD")))
assert(positions[3].width==638)
local refresh=T.Refresh
T.Refresh=function() T.Refresh=refresh;error("refresh failed") end
failed("restore your Deck panels",assert(T.PlanSavedHUD(hud,"New HUD")))
assert(loadHUD(hud,"New HUD")=="New HUD")
-- Never delete an unexpected slot just because the operation count changed.
local make=m.MakeNewLayout
function m:MakeNewLayout(info,kind,name,imported)
    local unrelated={systems=systems(781),interfaceStyle=0}
    make(self,unrelated,kind,name,imported)
end
local mismatch,msg=pcall(assert(T.PlanSavedHUD(hud,"Changed elsewhere")))
assert(not mismatch and msg:find("Check Edit Mode") and #m:GetLayouts()==beforeRollback+2)
assert(m:GetLayouts()[#m:GetLayouts()].layoutName=="Changed elsewhere" and m:GetActiveLayoutInfo().layoutName=="New HUD")
m.MakeNewLayout=make
-- A deleted original's name may be the user's new Deck copy name. Its old
-- snapshot must not silently adopt the new, separately owned character HUD.
local missing={name="Original name",data=hud.data,layoutType=2,interfaceStyle=0}
local namedCopy=owner(loadHUD(missing,"Original name"))
T.char.savedLayouts.namedCopy={hud=namedCopy}
assert(namedCopy.ownedName=="Original name" and loadHUD(missing)~="Original name")
assert(loadHUD(namedCopy)=="Original name")
-- Reapplying the same plan decodes a separate native table on each call.
local repeated=assert(T.PlanSavedHUD(hud,"Parallel"))
assert(repeated()=="Parallel" and repeated()=="Parallel 2")
assert(m:GetLayouts()[#m:GetLayouts()-1].layoutName=="Parallel")
-- Some adapters supply a formatted legacy label; new saves and operation
-- readbacks keep the raw name. Nameless unrelated presets cannot break imports.
function m:GetLayoutName(layout) return layout.layoutName and ("Preset: "..layout.layoutName) end
assert(loadHUD({name="Preset: Modern",data=hud.data})=="Modern")
assert(T.CaptureSavedHUD().name=="Modern")
table.insert(m:GetLayouts(),{layoutIndex=8,layoutType=0,systems=systems(842)})
assert(loadHUD(hud,"Fresh after nameless preset")=="Fresh after nameless preset")
InCombatLockdown=function() return true end;assert(not T.CaptureSavedHUD() and not T.PlanSavedHUD(hud))
print("Stock HUD capture, source identity, fresh working HUDs, name limits, recovery, transaction rollback and native anchors passed.")
