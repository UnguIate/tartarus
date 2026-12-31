-- Exercise the thumb editor and the hardware binding plan with a client-specific menu.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local registered={
    {"OPENALLBAGS","BINDING_HEADER_INTERFACE"},{"TOGGLECHARACTER0","BINDING_HEADER_INTERFACE"},
    {"TOGGLEQUESTLOG","BINDING_HEADER_INTERFACE"},{"TOGGLEWORLDMAP","BINDING_HEADER_INTERFACE"},
    {"TOGGLEFUTUREPANEL","Interface panels"},{"OPENCUSTOMBROWSER","BINDING_HEADER_MISC"},
}
BINDING_HEADER_INTERFACE="Interface panels"
BINDING_NAME_TOGGLEFUTUREPANEL="New journal"
BINDING_NAME_OPENCUSTOMBROWSER="Scenario browser"
BINDING_NAME_TOGGLEWORLDMAP="World Map"
function GetNumBindings() return #registered end
function GetBinding(i) return unpack(registered[i]) end
MicroMenu=CreateFrame("Frame",nil,UIParent)
local micro=CreateFrame("Button","ExtraMicroButton",MicroMenu)
local normal=micro:CreateTexture(); normal:SetAtlas("UI-Extra-Journal")
micro.layoutIndex,micro.tooltipText=19,"Extra journal (F1)"
function micro:IsObjectType(t) return t=="Button" end
function micro:GetNormalTexture() return normal end
function MicroMenu:GetChildren() return micro end
function SetPortraitTexture(region,unit) region:SetTexture("portrait/"..unit) end
local runs={}
function RunBinding(command) runs[#runs+1]=command end
function KeybindFrames_InQuickKeybindMode() return false end
local opened=false
SettingsPanel={Open=function() opened=true end}
local T=scene:Load()
T.db.wow.thumbPanel=true
T.Refresh(); T.OpenPanels(); scene:Click("Setup")
local e,p=TartarusDeckEditor,T.db.wow
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={}
    function menu:CreateTitle() end
    function menu:CreateDivider() end
    function menu:CreateButton(label,select) self[label]=select end
    function menu:CreateRadio(label,isSelected,select,value) self[label]=function() select(value) end end
    menu.CreateCheckbox=menu.CreateRadio
    build(nil,menu)
end}
local function click(b) assert(b:IsVisible() and b.enabled); b.scripts.OnClick(b,"LeftButton") end
local function setup()
    if e.panelEditor.inspector:IsVisible() then scene:Click("Done",e.panelEditor.inspector) end
    if T.char.editorTab~="Setup" then scene:Click("Setup") end
    assert(e.dpad:IsVisible())
end
local function choose(b,name)
    if b==e.dpad then setup() end
    click(b); assert(menu[name],name)()
end
local function selectControl(control,layer)
    setup()
    click(e.otherKeys); click(e.layers[layer]); click(e.caps[control])
    assert(not e.keyChooser:IsVisible() and e.panelEditor.inspector:IsVisible() and e.thumbMenu:IsVisible())
end
local function checkStickClick(visible)
    click(e.otherKeys)
    assert(e.keyChooser:IsVisible() and (not not e.caps.StickClick:IsVisible())==visible)
    e.keyChooser:Hide()
end
local function search(title,picker)
    local field=picker.search
    field:SetText(title); field.scripts.OnTextChanged(field)
    scene:Click(title,picker)
end
local function browse(title,all)
    choose(e.thumbMenu,"Browse all WoW menus…")
    if all then scene:Click("All bindings",e.picker) end
    search(title,e.picker)
end
local function typeKey(value) e.capture.scripts.OnKeyDown(e.capture,value) end
local function learn(control,output)
    selectControl(control,"Base"); click(e.learn); typeKey(output); assert(not e.capture:IsVisible())
end
local function plan() local result,why=T.BuildPlan("wow",p); return assert(result,why) end

-- Base quick set also prepares buttons which Synapse doesn't supply an output for yet.
selectControl("HyperShift","Base")
choose(e.thumbMenu,"Set HS to Bags, KM to Character, PF to Quest Log")
assert(plan().B=="OPENALLBAGS" and not T.Input("wow",p,"KeymapCycle"))
assert(T.Effective("wow",p,"KeymapCycle","Base")=="TOGGLECHARACTER0")
local panel=TartarusDeckThumbButtons
assert(panel.pages.Base.mirrors[2].icon.texture=="portrait/player")
learn("KeymapCycle","F10"); learn("ProfileCycle","F11")
assert(plan().F10=="TOGGLECHARACTER0" and plan().F11=="TOGGLEQUESTLOG")

-- Every thumb has four independent bindings. Include an unfamiliar Interface command,
-- an uncategorised one, and a micro-menu which WoW exposes only as a button.
selectControl("HyperShift","Shift"); browse("New journal")
selectControl("HyperShift","Ctrl"); browse("Scenario browser",true)
selectControl("HyperShift","Alt"); browse("Extra journal")
for _,key in ipairs({"KeymapCycle","ProfileCycle"}) do
    selectControl(key,"Shift"); choose(e.thumbMenu,"Quest Log")
    selectControl(key,"Ctrl"); browse("World Map")
    selectControl(key,"Alt"); browse("Settings")
end
local clickExtra="CLICK ExtraMicroButton:LeftButton"
local mapped=plan()
assert(mapped.B=="OPENALLBAGS" and mapped["SHIFT-B"]=="TOGGLEFUTUREPANEL")
assert(mapped["CTRL-B"]=="OPENCUSTOMBROWSER" and mapped["ALT-B"]==clickExtra)
for _,output in ipairs({"F10","F11"}) do
    assert(mapped["SHIFT-"..output]=="TOGGLEQUESTLOG" and mapped["CTRL-"..output]=="TOGGLEWORLDMAP")
    assert(mapped["ALT-"..output]=="TARTARUSDECK_MENU_SETTINGS")
end
TartarusDeck_OpenGamePanel("SETTINGS"); assert(opened)
local alt=panel.pages.Alt.mirrors[1]
assert(alt.icon:GetAtlas()=="UI-Extra-Journal" and alt.attrs["*type1"]=="click" and alt.attrs["*clickbutton1"]==micro)
alt.scripts.PostClick(alt,"LeftButton",false); assert(#runs==0) -- only the secure click runs
selectControl("HyperShift","Base"); choose(e.thumbMenu,"Set HS to Bags, KM to Character, PF to Quest Log")
assert(plan()["ALT-B"]==clickExtra and plan()["SHIFT-F10"]=="TOGGLEQUESTLOG")
local b=panel.pages.Shift.mirrors[1]
local inCombat=false
function InCombatLockdown() return inCombat end
inCombat=true
assert(b.command=="TOGGLEFUTUREPANEL" and b.icon:IsShown())
b.scripts.PostClick(b,"LeftButton",true); b.scripts.PostClick(b,"LeftButton",false)
assert(#runs==1 and runs[1]==b.command)
local other=panel.pages.Ctrl.mirrors[1]
other.scripts.PostClick(other,"LeftButton",false)
assert(runs[2]=="OPENCUSTOMBROWSER" and other.icon.texture==T.MenuIcon(nil,true))
inCombat=false
setup()
b.scripts.OnMouseUp(b,"RightButton")
assert(e.panelEditor.inspector:IsVisible() and e.keyName:GetText()=="HyperShift" and e.chord:GetText():find("Shift"))
choose(e.thumbMenu,"Choose icon only…"); search("Extra journal",e.picker)
assert(b.icon:GetAtlas()=="UI-Extra-Journal" and plan()["SHIFT-B"]=="TOGGLEFUTUREPANEL")
choose(e.thumbMenu,"Use matching icon"); assert(not b.icon:GetAtlas() and not p.thumbIcons)
assert(math.abs(b.icon.texCoord[1]-.06)<.00001)
-- Artwork overrides must retain slot cooldowns.
C_ActionBar.GetActionTexture=function() return 987654 end
assert(T.BindThumbMenu("wow","HyperShift","Shift","ACTIONBUTTON2"))
T.SetThumbIcon("wow","HyperShift","Shift","TOGGLEQUESTLOG")
local art,slot=T.FaceInfo(b.face,2,b.command)
assert(art==T.MenuIcon("TOGGLEQUESTLOG") and slot==2 and b.icon.texture==art)
choose(e.thumbMenu,"Use WoW binding"); assert(not plan()["SHIFT-B"])
T.SetThumbIcon("wow","HyperShift","Shift",nil)

-- The centre appears only when learned, in 4-way and 8-way, and can be independently modified.
choose(e.dpad,"4-way D-pad")
checkStickClick(false); assert(#T.PadLayout(p)==4)
choose(e.dpad,"Learn stick click…"); typeKey("Q")
assert(e.capture:IsVisible() and not p.inputs.StickClick)
typeKey("F12")
assert(not e.capture:IsVisible() and not e.keyChooser:IsVisible() and #T.PadLayout(p)==5)
checkStickClick(true)
selectControl("StickClick","Base"); choose(e.thumbMenu,"Character")
local pad=TartarusDeckNativePad
assert(pad.pages.Base.cells[5].entry.key=="StickClick")
assert(pad.pages.Base.cells[5].entry.col==1 and pad.pages.Base.cells[5].entry.row==1)
for _,layer in ipairs({"Shift","Ctrl","Alt"}) do
    selectControl("StickClick",layer)
    choose(e.thumbMenu,"Enable "..layer.." on this D-pad")
    browse("New journal")
    assert(plan()[T.Chord(layer,"F12")]=="TOGGLEFUTUREPANEL")
end
choose(e.dpad,"8-way D-pad"); assert(#T.PadLayout(p)==9 and pad.pages.Base.cells[9].entry.key=="StickClick")
choose(e.dpad,"Off"); checkStickClick(false); assert(not plan().F12 and plan().F10=="TOGGLECHARACTER0")
choose(e.dpad,"4-way D-pad"); assert(plan().F12=="TOGGLECHARACTER0" and plan()["CTRL-F12"]=="TOGGLEFUTUREPANEL")
choose(e.dpad,"Disable stick click")
checkStickClick(false); assert(not p.inputs.StickClick and not plan()["ALT-F12"])
assert(not T.db.dpad.binds.Base.StickClick and not T.db.sweetie.binds.Base.HyperShift)
print("Thumb menus on twelve chords, menu discovery and icons, optional stick click and its four layers passed.")

-- Forever's native binding and a previously saved micro-button click both
-- open the same Group Finder from the thumb panel.
local finder = CreateFrame("Button","LFDMicroButton",MicroMenu)
finder.layoutIndex, finder.tooltipText = 5, "Group Finder"
function finder:IsObjectType(t) return t=="Button" end
function MicroMenu:GetChildren() return micro, finder end
registered[#registered+1] = {"TOGGLEGROUPFINDER","BINDING_HEADER_INTERFACE"}
T.RefreshMenuCatalog()
assert(T.MenuFrame("TOGGLEGROUPFINDER")==finder)
assert(T.MenuFrame("CLICK LFDMicroButton:LeftButton")==finder)
assert(T.MenuIcon("TOGGLEGROUPFINDER")=="Interface\\Icons\\INV_Misc_GroupLooking")
