local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
Enum={ItemClass={Weapon=2},ItemWeaponSubclass={Fishingpole=20},BindingSet={Character=2}}
C_KeyBindings={GetBindingContextForAction=function() return 0 end}
function GetCurrentBindingSet() return 2 end
local combat,cursor,actions,gear=false,nil,{},{}
local bag={12225,12225,100}
local worn=100
local sets={[0]="Weekend",[5]="Shield"}
local poleName="Blump Family Fishing Pole"
local writes,placements,clears=0,0,0
local existingBinding
function GetBindingAction(k) return k=="SHIFT-BUTTON3" and existingBinding or "" end
function SetBinding() writes=writes+1;error("Gear setup changed a binding") end
function InCombatLockdown() return combat end
function GetCursorInfo() if cursor then return unpack(cursor) end end
function ClearCursor() clears=clears+1;cursor=nil end
function GetActionInfo(s) if actions[s] then return unpack(actions[s]) end end
function PlaceAction(s)
    assert(not combat and cursor and not actions[s])
    placements=placements+1;actions[s],cursor=cursor,nil
end
C_Spell.GetSpellName=function() return "Test" end
C_ActionBar.HasAction=function(s) return actions[s]~=nil end
C_ActionBar.GetActionTexture=function(s) if actions[s] then return 17 end end
C_Item={
    GetItemInfoInstant=function(id) return id,"","","",17,2,id==12225 and 20 or 1 end,
    GetItemNameByID=function(id) if id==12225 then return poleName end end,
    IsEquippableItem=function() return true end,
    IsEquippedItem=function(id) return id==worn end,
    PickupItem=function(id) cursor={"item",id} end
}
function GetInventoryItemID(_,slot) if slot==16 then return worn end end
C_Container={GetContainerNumSlots=function(b) return b==0 and #bag or 0 end,
    GetContainerItemID=function(_,c) return bag[c] end}
C_EquipmentSet={
    GetEquipmentSetIDs=function() local out={};for id in pairs(sets) do out[#out+1]=id end;return out end,
    GetEquipmentSetInfo=function(id) if sets[id] then return sets[id],42,id,gear[id] or false,2 end end,
    GetEquipmentSetID=function(name) for id,n in pairs(sets) do if n==name then return id end end end,
    GetItemIDs=function(id) return {[16]=id==0 and 12225 or 100} end,
    PickupEquipmentSet=function(id) cursor={"equipmentset",sets[id]} end
}
local menu
local function makeMenu()
    return {CreateTitle=function() end,CreateButton=function(self,label,run)
        local sub=makeMenu();sub.run=run;self[label]=sub;return sub
    end}
end
MenuUtil={CreateContextMenu=function(_,build) menu=makeMenu();build(nil,menu) end}
local function click(b) b.scripts.OnClick(b,"LeftButton") end
local choices=T.FishingChoices()
assert(#choices==3 and choices[1].id==0 and choices[2].id==12225 and choices[3].id==5)
local target=T.MouseFishingTarget(4)
assert(target.command=="MULTIACTIONBAR5BUTTON12")
local slot=target.slot
local original,other={[1]="spell",[2]=123},T.MouseFishingTarget(1).slot
actions[other]=original
T.Refresh();T.OpenPanels()
local e=TartarusDeckEditor
scene:Click("Setup");scene:Click("Mouse",e.pages.Setup)
assert(not e.mouseFishing:IsVisible() and not e.mouseShiftClick:IsVisible())
scene:Click("More tools",e.pages.Setup)
click(e.mouseFishing)
menu["Select an empty mouse slot"]["Shift 1"].run()
assert(e.selectedMouseIndex==4)
click(e.mouseFishing)
assert(menu["Other saved equipment sets"]["Set · Shield"])
local addPole=menu["Pole · "..poleName].run
-- A menu captures the selected native slot and revalidates all source data on click.
click(e.mouseCaps[5]);addPole();assert(placements==0)
click(e.mouseCaps[4])
cursor={"spell",999};addPole();assert(placements==0 and cursor[2]==999 and clears==0);cursor=nil
combat=true;addPole();assert(placements==0);combat=false
T.char.active="sweetie";addPole();assert(placements==0);T.char.active="wow"
actions[slot]=original;addPole();assert(placements==0 and actions[slot]==original);actions[slot]=nil
bag={100};addPole();assert(placements==0)
bag={12225};addPole()
assert(placements==1 and actions[slot][1]=="item" and actions[slot][2]==12225 and actions[other]==original)
assert(worn==100 and writes==0 and e.mouseAction:GetText():find("Inactive",1,true))
worn=12225;T.RefreshEquipmentDetail()
assert(e.mouseAction:GetText():find("Equipped",1,true))
assert(T.PaintEquipmentIndicator(e.mouseCaps[4],slot))
assert(e.mouseCaps[4].tartarusEquipped:IsShown())
-- Review shortcut is optional. Neither placing gear nor opening the binding prompt changes a binding.
click(e.mouseShiftClick);assert(e.mouseCapture:IsShown() and e.mouseCapture.chord=="SHIFT-BUTTON3" and writes==0)
e.mouseCapture.apply.scripts.OnMouseDown(e.mouseCapture.apply,"LeftButton")
assert(e.mouseCapture.chord=="SHIFT-BUTTON3" and writes==0)
T.char.active="sweetie"; T.UpdateEditor()
assert(not e.mouseCapture:IsVisible())
e.mouseCapture.apply.scripts.OnClick(e.mouseCapture.apply)
assert(writes==0)
T.char.active="wow"; T.UpdateEditor()
existingBinding="TOGGLEWORLDMAP";click(e.mouseShiftClick);assert(not e.mouseCapture:IsShown() and writes==0)
-- Existing set names and the real equipment state work, including native ID zero.
actions[slot]=nil;click(e.mouseFishing)
local addSet=menu["Set · Weekend"].run
sets[0]="Renamed";addSet();assert(placements==1)
sets[0]="Weekend";addSet();assert(placements==2 and actions[slot][1]=="equipmentset" and actions[slot][2]=="Weekend")
gear[0]=true;T.RefreshEquipmentDetail();assert(e.mouseAction:GetText()=="Equipment set · Weekend · Equipped")
-- Occupation after pickup (e.g. hook) is caught before placement; failed placement only clears our gear cursor.
actions[slot]=nil
local pickup=C_Item.PickupItem
C_Item.PickupItem=function(id) pickup(id);actions[slot]=original end
addPole();assert(placements==2 and actions[slot]==original and cursor==nil)
actions[slot]=nil;C_Item.PickupItem=pickup
local place=PlaceAction
function PlaceAction() error("Declined") end
addPole();assert(placements==2 and not actions[slot] and not cursor)
PlaceAction=place
-- Nothing is created from the FishFry macro cache, bank, or an unrelated set.
bag={100};worn=100;sets={[5]="Shield"}
local empty=T.FishingChoices()
assert(#empty==1 and empty[1].priority==3)
assert(writes==0)
print("Fishing set/pole placement, Shift 1, equipped state, binding review and occupied/combat/stale/cursor guards passed.")
