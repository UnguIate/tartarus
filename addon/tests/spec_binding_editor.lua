local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local group=1
C_SpecializationInfo={GetActiveSpecGroup=function() return group end}
Enum={SpellBookSpellBank={Player=0},SpellBookItemType={Spell=1}}
Constants={MacroConsts={MAX_ACCOUNT_MACROS=120}}
function GetNumBindings() return 0 end
function GetNumMacros() return 1,0 end
function GetMacroInfo(index) if index==1 then return "Arms burst",123 end end
function GetMacroIndexByName(name) return name=="Arms burst" and 1 or 0 end
function GetMacroSpell() end
C_SpellBook={
    GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {itemIndexOffset=0,numSpellBookItems=1} end,
    GetSpellBookItemInfo=function() return {name=group==1 and "Shield Slam" or "Mortal Strike",itemType=1} end,
}
C_Spell.GetSpellInfo=function(name) return {name=name,spellID=100,iconID=101} end
C_Spell.GetSpellCooldownDuration=function() return {} end

local T=scene:Load()
T.char.bars=false
T.OpenPanels()
local editor=TartarusDeckEditor
scene:Click("Setup")
scene:Click("Spec bindings · Shared")
assert(editor.specBindings.label:GetText()=="Spec bindings · Primary")
T.OpenKeypadBinding(9,"Base")
local inspector=editor.panelEditor.inspector
assert(editor.pages.Panels:IsVisible() and inspector:IsVisible())
scene:Click("Choose binding",inspector)
scene:Click("Shield Slam   ·   Spell",editor.picker)
assert(inspector:IsVisible() and not editor.picker:IsVisible())
assert(T.DeckOverride("W")=="SPELL Shield Slam")

-- A delayed click from the previous talent group must not save into the new one.
scene:Click("Choose binding",inspector)
local oldRow=scene:Button("Shield Slam   ·   Spell",editor.picker)
group=2
assert(T.SyncSpecBindings())
assert(not editor.picker:IsShown() and not inspector:IsVisible())
oldRow.scripts.OnClick(oldRow)
assert(T.KeyBindings("wow",T.db.wow).Base[9]==nil)

scene:Click("Setup")
assert(editor.specBindings.label:GetText()=="Spec bindings · Secondary")
T.OpenKeypadBinding(9,"Base")
scene:Click("Choose binding",inspector)
local search=editor.picker.search
search:SetText("mortal")
search.scripts.OnTextChanged(search)
scene:Click("Mortal Strike   ·   Spell",editor.picker)
assert(T.DeckOverride("W")=="SPELL Mortal Strike")
scene:Click("Done",inspector)
T.OpenKeypadBinding(8,"Base",true)
scene:Click("Arms burst   ·   Saved macro",editor.picker)
assert(T.DeckOverride("Q")=="MACRO Arms burst")
group=1
assert(T.SyncSpecBindings())
assert(T.DeckOverride("W")=="SPELL Shield Slam" and T.DeckOverride("Q")~="MACRO Arms burst")
assert(T.db.wow.binds.Base[9]==nil)
print("The keypad editor saves learned spells and macros per talent group and rejects stale picks.")
