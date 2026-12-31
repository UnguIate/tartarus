local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
C_KeyBindings={GetBindingContextForAction=function() return 0 end}
Enum={BindingSet={Character=2}}
function GetCurrentBindingSet() return 2 end
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateDivider=function() end,
        CreateCheckbox=function(m,label,_,choose) m[label]=choose end,
        CreateButton=function(m,label,choose) m[label]=choose end}
    build(nil,menu)
end}
local function labelChoice(e,name)
    e.mouseLabels.scripts.OnClick(e.mouseLabels,"LeftButton")
    assert(menu[name],name)()
end
local function regions(b)
    for i,k in ipairs({"HotKey","Name","Count"}) do
        b[k]=b:CreateFontString(nil,"OVERLAY","GameFontNormal")
        b[k]:SetAlpha(i/4)
    end
end
local mouse,other=MultiBar5Button12,MultiBar5Button1
regions(mouse);regions(other)
local slot=mouse:CalculateAction()
C_ActionBar.HasAction=function(n) return n==slot end
C_ActionBar.GetActionTexture=function(n) if n==slot then return 132089 end end
function GetActionInfo(n) if n==slot then return "spell",58984 end end
C_Spell.GetSpellName=function(id) if id==58984 then return "Shadowmeld" end end
T.Refresh();T.OpenPanels()
local otherHotkey,otherName=other.HotKey:GetAlpha(),other.Name:GetAlpha()
local e=TartarusDeckEditor
scene:Click("Setup")
assert(e.dpad:IsVisible() and not e.mouseAdd:IsVisible())
scene:Click("Mouse",e.pages.Setup)
assert(not e.dpad:IsVisible())
assert(e.mouseAdd:IsVisible() and not e.mouseLabels:IsVisible() and not e.quickMouseBind:IsVisible())
scene:Click("More tools",e.pages.Setup)
assert(e.mouseLabels:IsVisible() and e.quickMouseBind:IsVisible())
local tile=e.mouseCaps[4]
tile.scripts.OnClick(tile,"LeftButton")
assert(e.mouseSlot:GetText()=="Bar 6 / Button 12" and e.mouseAction:GetText()=="Spell · Shadowmeld")
assert(e.mouseCurrent.label:GetText()=="Click only · no key bound" and tile.icon.texture==132089)
labelChoice(e,"Icons only")
assert(not tile.label:IsShown() and not tile.binding:IsShown() and tile.icon.texture==132089 and tile:IsVisible())
assert(mouse.HotKey:GetAlpha()==0 and mouse.Name:GetAlpha()==0 and mouse.Count:GetAlpha()==.75)
assert(other.Name:GetAlpha()==otherName and other.HotKey:GetAlpha()==otherHotkey)
local roster=T.MouseGroupRoster()
local ok=T.AssignMouseGroup(roster,{[select(3,T.MouseSlot(4,4))]=true},"new","Column")
assert(ok and mouse.Name:GetAlpha()==0 and mouse.HotKey:GetAlpha()==0)
labelChoice(e,"Macro names on mouse panels")
assert(mouse.Name:GetAlpha()==.5 and mouse.HotKey:GetAlpha()==0)
labelChoice(e,"Slot names and bindings in editor")
assert(tile.label:IsShown() and tile.binding:IsShown() and mouse.HotKey:GetAlpha()==0)
T.char.bars=false;T.Refresh()
assert(mouse.HotKey:GetAlpha()==.25 and mouse.Name:GetAlpha()==.5 and mouse.Count:GetAlpha()==.75)
function GetActionInfo(n) if n==slot then return "equipmentset",7 end end
C_TooltipInfo={GetAction=function(n) assert(n==slot);return {lines={{leftText="Shield"}}} end}
assert(T.MouseActionDescription(slot)=="Equipment set · Shield")
assert(T.MouseActionDescription(slot-1)=="Empty action slot")
print("Mouse editor captions, source action, click-only slot, independent native legends and macro names, cooldown-count isolation and exact restoration passed.")

