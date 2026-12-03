-- Run from wow-tartarus-deck with Lua 5.1.
local T, active, ordinary = {}, {}, {A="STOPAUTORUN", F9="MULTIACTIONBAR1BUTTON6"}
local combat, reject, macroOnBar = false, false, true
local spellID, spellIcon = 58984, 132089
local macroName = "Meld & Stop"
local macro = "MACRO " .. macroName
local function noop() end
function InCombatLockdown() return combat end
function GetBindingAction(key, overrides) return (overrides and active[key]) or ordinary[key] or "" end
function ClearOverrideBindings() assert(not combat); active = {} end
function SetOverrideBinding(_, _, key, command) assert(not combat); active[key] = command end
function SetOverrideBindingMacro(owner, priority, key, name)
    if reject then reject = false; error("rejected macro binding") end
    SetOverrideBinding(owner, priority, key, "MACRO " .. name)
end
function GetMacroInfo(i)
    if i == 121 then return macroName, 134400 end
    if i == 1 then return "Account macro", 136042 end
end
function GetNumMacros() return 1, 1 end
function GetMacroIndexByName(name) return name == macroName and 121 or 0 end
function GetMacroSpell(i) if i == 121 then return spellID end end
function GetActionInfo(slot) if macroOnBar and slot == 66 then return "macro", spellID end end
function GetConvertedKeyOrButton(input) return input end
function IsKeyPressIgnoredForBinding(input) return input == "LSHIFT" end
local held = ""
function CreateKeyChordStringUsingMetaKeyState(input) return held .. input end
function GetBindingText(chord) return chord end
C_ActionBar = {
    GetActionText=function(slot) if macroOnBar and slot == 66 then return macroName end end,
    GetActionTexture=function(slot) if macroOnBar and slot == 66 then return spellIcon end end,
    GetActionBarPage=function() return 1 end,
}
C_Spell = {
    GetSpellInfo=function(spell) if spell == "Shadowmeld" or spell == spellID then return {name="Shadowmeld", iconID=spellIcon, spellID=spellID} end end,
    GetSpellTexture=function(id) assert(id == spellID); return spellIcon end,
    GetSpellCooldownDuration=function(id, ignoreGlobal) assert(id == spellID); return ignoreGlobal and "without GCD" or "Meld cooldown" end,
}
Constants = {MacroConsts={MAX_ACCOUNT_MACROS=120}}
Enum = {SpellBookSpellBank={Player=0}, SpellBookItemType={Spell=1}}
C_SpellBook = {
    GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {itemIndexOffset=3,numSpellBookItems=2} end,
    GetSpellBookItemInfo=function(slot, bank)
        assert(bank == 0)
        return {name=slot == 4 and "Shadowmeld" or "Passive", itemType=1, isPassive=slot == 5}
    end,
}

local widget = {}
for _, method in ipairs({"SetSize","SetWidth","SetPoint","SetAllPoints","SetColorTexture","SetTexCoord","SetAtlas",
    "SetJustifyH","SetJustifyV","SetMaxLines","SetWordWrap","SetWordWrap","SetDrawEdge","SetFrameLevel","SetAlpha","SetEnabled","SetScale",
    "ClearAllPoints","RegisterForClicks","RegisterForDrag","EnableKeyboard","EnableMouseWheel","SetPropagateKeyboardInput",
    "SetID","SetTextColor","EnableMouse"}) do widget[method] = noop end
function CreateFrame(_, _, parent)
    return setmetatable({parent=parent, scripts={}, shown=true, attributes={}}, {__index=widget})
end
function widget:CreateTexture() return CreateFrame(nil,nil,self) end
widget.CreateFontString = widget.CreateTexture
function widget:HookScript(event, fn)
    local prior=self.scripts[event]
    self.scripts[event]=function(...) if prior then prior(...) end; fn(...) end
end
function widget:SetScript(event, fn) self.scripts[event] = fn end
function widget:SetAttribute(key, value) assert(not combat); self.attributes[key] = value end
function widget:GetFrameLevel() return 1 end
function widget:GetParent() return self.parent end
function widget:IsVisible() return self.shown end
function widget:IsShown() return self.shown end
function widget:SetShown(value) self.shown = value end
function widget:Show() self.shown = true end
function widget:Hide()
    if self.shown and self.scripts.OnHide then self.scripts.OnHide(self) end
    self.shown = false
end
local textRegions = {}
function widget:SetText(text) self.text = text; textRegions[self] = true end
local function shownText(phrase)
    for region in pairs(textRegions) do
        if region.text and region.text:find(phrase,1,true) then return true end
    end
end
function widget:SetTexture(texture) self.texture = texture end
function widget:Clear() self.duration = nil end
function widget:SetCooldownFromDurationObject(duration) self.duration = duration end
for _, file in ipairs({"Layout","Zones","Bindings","Bars","NativeBars","MouseBindings","EditMode","Typography","ReminderGroups","Dynamic","SnapFlex"}) do
    assert(loadfile("TartarusDeck/" .. file .. ".lua"))("TartarusDeck",T)
end
T.Refresh, T.Say, T.DrawFingerGuide = noop, noop, noop
T.db, T.char = {}, {active="off"}
T.InitProfiles(T.db)
local p = T.db.wow
p.binds.Base[14] = false  -- Existing WoW Stop Autorun binding.
assert(T.Select("wow"))
local choices = {}
T.AddSnapChoices(function(cmd) choices[cmd] = true end)
assert(choices[macro] and choices["MACRO Account macro"] and choices["SPELL Shadowmeld"] and not choices["SPELL Passive"])

-- Open the actual editor, record the two emitted inputs, import the occupied mouse
-- slot's macro, choose an independent icon, and commit through the UI's Save button.
local controls, modals, picker = {}, {}, {}
local control = T.Control
function T.Control(parent, label, ...)
    local b = control(parent, label, ...)
    controls[label] = b
    return b
end
local function modal(parent)
    local frame = CreateFrame(nil,nil,parent)
    local panel = CreateFrame(nil,nil,frame)
    frame:Hide()
    modals[#modals+1] = frame
    return frame, panel
end
local function makePicker()
    picker.Hide = noop
    function picker:Choose(_, forIcon, accept) self.forIcon, self.accept = forIcon, accept end
    return picker
end
local function click(label) local b=assert(controls[label]); b.scripts.OnClick(b) end
local editor = T.MakeSnapEditor(CreateFrame(),modal,makePicker)
editor:Start("wow", p, 14, "Base")
click("Record…")
local record = modals[2]
record.scripts.OnKeyDown(record, "A")
assert(record:IsVisible() and not T.SnapFor("wow",14,"Base"))
record.scripts.OnKeyDown(record, "F9")
assert(not record:IsVisible())
click("Choose icon…")
assert(picker.forIcon); picker.accept("SPELL Shadowmeld")
click("Save")
local saved = assert(T.SnapFor("wow",14,"Base"))
assert(saved.output == "F9" and saved.command == macro and saved.display == "SPELL Shadowmeld")
assert(GetBindingAction("A",true) == "STOPAUTORUN" and active.F9 == macro)

-- Empty and unbind the old mouse slot. Both the direct macro and its displayed
-- cooldown still work. Changing the icon never changes the secure click target.
macroOnBar, ordinary.F9 = false, nil
local zones = T.NativePlan("wow",p)
assert(#zones.mouse == 12 and zones.mouse[3].command == "MULTIACTIONBAR1BUTTON6")
assert(zones.zones.Base[11].mirror and zones.zones.Base[11].command == "SPELL Shadowmeld")
assert(T.SnapRelease(saved) == macro and active.F9 == macro)
local parent = CreateFrame()
local function tile()
    return T.ShowMirror(parent,1,"wow",p,14,"Base",0,0)
end
local b = tile()
assert(b.hotkey.text == "A" and not b.number and b.icon.texture == spellIcon and b.cooldown.duration == "Meld cooldown")
p.keyLabels="physical"; b=tile()
assert(b.hotkey.text=="14" and not b.number and b.icon.texture==spellIcon and b.cooldown.duration=="Meld cooldown")
p.keyLabels="offset"; p.numberOffset=1; b=tile()
assert(b.hotkey.text=="A" and not b.number)
p.keyLabels=nil
assert(b.attributes["*type1"] == "macro" and b.attributes["*macro1"] == macroName)
local preview = CreateFrame(); preview.used, preview.cells = 0, {}
widget.EnableMouse = noop
assert(T.EditPreviewCell(preview,0,0,38,zones.zones.Base[11].command,"A").icon.texture == spellIcon)
local function store(display, command, output)
    return T.SaveSnap("wow",14,"Base",{output=output or "F9",command=command,display=display})
end
assert(store(nil,macro)); b = tile()
assert(b.icon.texture == spellIcon and b.cooldown.duration == "Meld cooldown")
assert(store("ICON 777",macro)); b = tile()
assert(b.icon.texture == 777 and b.cooldown.duration == "Meld cooldown" and b.attributes["*macro1"] == macroName)
assert(store("press",macro)); b = tile()
assert(not b.icon.texture and b.mark.text == "Stop\nrun" and active.F9 == macro)
assert(store(nil,"SPELL Shadowmeld")); b = tile()
assert(b.attributes["*spell1"] == "Shadowmeld" and not b.attributes["*macro1"] and T.CommandName(active.F9) == "Spell · Shadowmeld")
assert(store(nil,macro))
-- A canceled icon edit does not mutate the previously saved object.
editor:Start("wow", p, 14, "Base"); click("Press action"); click("Cancel")
assert(T.SnapFor("wow",14,"Base").display == nil)
assert(not store(nil,macro,"A") and not store(nil,macro,"Q") and active.F9 == macro)
assert(T.SaveSnap("wow",14,"Shift",{output="SHIFT-F9",command="SPELL Shadowmeld"}))
assert(T.CommandName(active["SHIFT-F9"]) == "Spell · Shadowmeld" and active.F9 == macro)
assert(not T.SaveSnap("wow",15,"Base",{output="F9",command="SPELL Shadowmeld"}))
local watchFrame
T.char.dynamic = {mode="single"}
T.char.clusterLayout = {}
T.ArrangingPanels=function() return false end
p.watches = {Shift={[14]=true}}
TartarusDeckNativeDynamic = {layoutX=0,layoutY=0}
RegisterStateDriver, T.PositionCluster = noop, noop
function T.NewCluster() watchFrame = CreateFrame(); return watchFrame end
widget.SetMouseMotionEnabled, widget.SetMouseClickEnabled, widget.SetHeight = noop, noop, noop
function widget:GetWidth() return 38 end
function widget:GetHeight() return 38 end
function IsShiftKeyDown() return held == "SHIFT-" end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
T.LayoutWatches(true)
local badge = watchFrame.badge
assert(watchFrame:IsVisible() and badge.icon.texture == spellIcon and badge.cooldown.duration == "without GCD")
held = "SHIFT-"; T.PaintWatches(); assert(not watchFrame:IsVisible()); held = ""
T.LayoutWatches(false)
combat = true
assert(not T.SaveSnap("wow",14,"Base",nil) and active.F9 == macro)
T.PaintBars()
combat = false
reject = true
assert(not store(nil,macro,"F10") and active.F9 == macro and not active.F10)
assert(T.Select("sweetie") and not active.F9)
assert(T.Select("wow") and active.F9 == macro)
assert(T.Select("off") and not active.F9 and T.Select("wow"))
assert(T.SaveSnap("wow",14,"Base",nil) and not active.F9)
assert(not T.NativePlan("wow",p).zones.Base[11].mirror)
ordinary.F10 = "JUMP"
assert(store(nil,nil,"F10") and not active.F10 and T.FaceCommand("wow",p,14,"Base") == "JUMP")

-- Picking the shortcut configured in Synapse is an alternative to recording.
-- The UI shows the physical key's current action before anything is saved.
local menuItems
MenuUtil = {CreateContextMenu = function(_, build)
    menuItems = {}
    local menu = {CreateTitle=noop, CreateDivider=noop}
    function menu:CreateRadio(label, selected, choose, value)
        menuItems[value] = {label=label, selected=selected, choose=choose}
    end
    build(nil, menu)
end}
ordinary.NUMLOCK = "MULTIACTIONBAR5BUTTON12"
assert(T.SaveSnap("wow",14,"Base",nil))
editor:Start("wow", p, 14, "Base")
assert(shownText("record or pick that shortcut once"))
click("Pick key…")
assert(not menuItems.F10.selected("F10") and menuItems.F9.label=="F9 · Unbound")
assert(menuItems.NUMLOCK.label=="NUMLOCK · Bar 6 / Button 12")
menuItems.NUMLOCK.choose("NUMLOCK")
assert(shownText("both use its saved WoW binding") and not record:IsVisible())
click("Choose…"); picker.accept("SPELL Shadowmeld")
assert(shownText("Pressing NUMLOCK directly also uses Shadowmeld while this profile is active."))
assert(shownText("Saved WoW binding · Bar 6 / Button 12"))
assert(not active.NUMLOCK)
click("Save")
assert(T.SnapFor("wow",14,"Base").output=="NUMLOCK" and T.CommandName(GetBindingAction("NUMLOCK",true))=="Spell · Shadowmeld")
assert(GetBindingAction("NUMLOCK",false)=="MULTIACTIONBAR5BUTTON12")
editor:Start("wow", p, 14, "Base")
click("Pick key…"); assert(menuItems.NUMLOCK.selected("NUMLOCK"))
click("Save"); assert(T.CommandName(active.NUMLOCK)=="Spell · Shadowmeld")
editor:Start("wow", p, 14, "Base")
click("Pick key…"); menuItems.F10.choose("F10"); click("Cancel")
assert(T.CommandName(active.NUMLOCK)=="Spell · Shadowmeld" and not active.F10)
editor:Start("wow", p, 14, "Base")
click("Use current WoW binding")
macroOnBar, ordinary.F9 = true, "MULTIACTIONBAR1BUTTON6"
click("Pick key…"); menuItems.F9.choose("F9"); click("Save")
assert(not T.SnapFor("wow",14,"Base").command and not active.F9 and not active.NUMLOCK)
assert(GetBindingAction("NUMLOCK",true)=="MULTIACTIONBAR5BUTTON12")
print("Snap Flex capture and key picker, saved binding fallback, direct macro, artwork, cooldown, mouse slot reuse, layers, combat and rollback passed.")
