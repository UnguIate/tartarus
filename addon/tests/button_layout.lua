local scene = assert(loadfile("tests/fixtures/ui.lua"))()
local T = scene:Load()
T.Say = function() end
local combat, x, y, cursorItem = false, 0, 0, nil
local actions, pending = {}, {}
function GetCursorPosition() return x,y end
function GetCursorInfo() return cursorItem end
function InCombatLockdown() return combat end
C_Timer = {After=function(_,fn) pending[#pending+1]=fn end}
C_ActionBar.HasAction=function(slot) return actions[slot] ~= nil end
C_ActionBar.GetActionTexture=function(slot) return actions[slot] end
function PlaceAction() error("Editing an appearance changed an action") end
SetBinding,PickupAction,SaveBindings=PlaceAction,PlaceAction,PlaceAction
local function drain()
    while #pending>0 do table.remove(pending,1)() end
end
local function event(name)
    for _,f in ipairs(scene.nodes) do
        if f.events and f.events[name] then f.scripts.OnEvent(f,name) end
    end
    drain()
end
local function near(a,b) assert(math.abs(a-b)<0.00001,a.." differs from "..b) end
local function menuTree()
    local menu={}
    function menu:CreateRadio(label,_,fn,value) self[label]=function() fn(value) end end
    function menu:CreateButton(label,fn) local branch=menuTree(); self[label]=fn or branch; return branch end
    function menu:CreateTitle() end
    menu.CreateDivider=menu.CreateTitle
    return menu
end
local menu
MenuUtil={CreateContextMenu=function(button,fn) menu=menuTree(); fn(button,menu) end}
local function click(button) button.scripts.OnClick(button,"LeftButton") end
local function choose(button,...)
    click(button)
    local option=menu
    for i=1,select("#",...) do option=assert(option[select(i,...)]) end
    option()
    drain()
end
local function item(panel,key,layer)
    for _,v in ipairs(panel.buttonViews) do
        if v.token==key and (not layer or v.entry.layer==layer) then return v,panel.buttonHandles and panel.buttonHandles[v.index] end
    end
    error("No button for "..tostring(key))
end
local function drag(handle,dx,dy)
    local scale=handle.panel:GetEffectiveScale()*T.buttonSize
    x,y=500,500
    handle.scripts.OnMouseDown(handle,"LeftButton")
    handle.scripts.OnDragStart(handle)
    x,y=x+dx*scale,y-dy*scale
    handle.scripts.OnDragStop(handle)
    handle.scripts.OnMouseUp(handle,"LeftButton")
end
local function edit()
    T.ToggleArrangement()
    click(TartarusDeckArrangeButtons)
end
local function selectOption(handle,...)
    handle.scripts.OnMouseDown(handle,"LeftButton")
    handle.scripts.OnMouseUp(handle,"LeftButton")
    choose(handle,...)
end

T.Refresh(); T.OpenPanels(); scene:Click("Appearance")
local editor=TartarusDeckEditor
click(editor.borderModes.all)
choose(editor.borderRows.resting.artwork,"Fantasy");choose(editor.borderRows.active.artwork,"Fantasy")
choose(editor.borderRows.active.colour,"Gold")
choose(editor.borderRows.active.width,"2 px")
local base,shift=TartarusDeckNativeBase,TartarusDeckNativeShift
for _,pair in ipairs({{"Small",32},{"Medium",44},{"Large",56},{"Grand",80}}) do
    choose(editor.cornerSize,pair[1])
    assert(T.FantasyCornerSize()==pair[1])
    local m=base.border
    local px=PixelUtil.GetPixelToUIUnitFactor()/m:GetEffectiveScale()
    local art=m.art
    local c=art.corners[1]
    near(c.clasp:GetWidth()/px,pair[2]/4)
    near((c.clasp:GetWidth()+c.horizontal:GetWidth())/px,math.min(pair[2],base:GetWidth()/(2*px)+m.outerPixels))
    near(art.rails[1]:GetHeight()/px,2)
    near(art.rails[2]:GetWidth()/px,2)
    near(m.outerPixels,T.GetActiveZoneBorderGap()+4)
end
choose(editor.borderRows.resting.artwork,"Simple"); assert(editor.cornerSize:IsVisible())
choose(editor.borderRows.resting.artwork,"Fantasy");choose(editor.borderRows.active.artwork,"Fantasy"); assert(T.FantasyCornerSize()=="Grand")
scene:Click("Labels & layout"); click(editor.tartarusLabels)
for n=1,27 do assert(T.KeypadLegend(T.db.wow,n,"Base",nil)==tostring(n)) end
assert(T.KeypadLegend(T.db.wow,9,"Shift",nil)=="S-9")
local first=item(base,2)
local slot=T.Slot(first.entry.command)
first.face:SetAlpha(0.83)
click(editor.hideUnused)
assert(item(base,2).face:GetAlpha()==0 and not item(base,2).face:IsMouseClickEnabled())
local inputDriver
for _, frame in ipairs(scene.nodes) do if frame:GetAttribute("_onstate-tdbuttoninput") then inputDriver=frame end end
assert(inputDriver and inputDriver:GetAttribute("count")>0)
for i=1,inputDriver:GetAttribute("count") do
    local _,explicit=inputDriver:GetFrameRef("target"..i):IsProtected()
    assert(explicit)
end
combat=true
local stateHandler=assert(loadstring("return function(self,stateid,newstate) "..inputDriver:GetAttribute("_onstate-tdbuttoninput").." end"))()
stateHandler(inputDriver,"tdbuttoninput","combat")
assert(item(base,2).face:IsMouseClickEnabled())
actions[slot]=123
event("ACTIONBAR_SLOT_CHANGED"); first=item(base,2)
assert(first.face:GetAlpha()==0.83 and first.face:IsMouseClickEnabled())
combat=false; T.Refresh(); first=item(base,2)
actions[slot]=nil; event("ACTIONBAR_SLOT_CHANGED")
cursorItem="spell"; event("CURSOR_CHANGED"); assert(first.face:GetAlpha()==0.83)
cursorItem=nil; event("CURSOR_CHANGED"); assert(first.face:GetAlpha()==0)
T.db.wow.binds.Base[17]="TOGGLEWORLDMAP"; T.Refresh()
assert(item(base,17).anchor:GetAlpha()==1)
T.db.wow.binds.Base[17]=nil; T.Refresh()
actions[slot]=123; event("ACTIONBAR_SLOT_CHANGED")

edit()
local v,h=item(base,2)
local initialX,initialY=base.layoutX,base.layoutY
selectOption(h,"Button size","150%")
v,h=item(base,2)
near(v.anchor:GetWidth(),1.5*T.buttonSize)
near(v.face:GetWidth()*v.face:GetEffectiveScale()/base:GetEffectiveScale(),1.5*T.buttonSize)
drag(h,-0.4,0.3)
v,h=item(base,2); near(v.col,-0.4); near(v.row,0.3)
near(item(shift,2).scale,1); near(item(base,3).col,1)
near(base.layoutX,initialX); near(base.layoutY,initialY)
selectOption(h,"Hide button")
v,h=item(base,2); assert(v.hidden and h:IsVisible() and h.hiddenMark:IsShown())
assert(not v.anchor:IsShown() and actions[slot]==123 and T.Slot(v.entry.command)==slot)
T.CloseArrangement()
assert(not h:IsVisible())
-- Rebuilding frames from copied SavedVariables must preserve the same logical position.
local function copy(value)
    if type(value)~="table" then return value end
    local out={}; for k,vv in pairs(value) do out[k]=copy(vv) end; return out
end
T.char=copy(T.char); T.Refresh()
v=item(base,2); assert(v.hidden); near(v.scale,1.5); near(v.col,-0.4)
edit()
choose(TartarusDeckArrange.reset,"Show hidden buttons","Native","Native · Key 2")
v,h=item(base,2); assert(not v.hidden and v.face:IsVisible()); near(v.col,-0.4)
h.scripts.OnMouseWheel(h,-1); v,h=item(base,2); near(v.scale,1.4)
h.scripts.OnClick(h,"RightButton"); v=item(base,2); near(v.col,0); near(v.scale,1.4)

local mouse=TartarusDeckNativeMouse
local mouseToken=mouse.buttonViews[1].token
v,h=item(mouse,mouseToken); selectOption(h,"Button size","75%")
v,h=item(mouse,mouseToken); drag(h,0.6,-0.5)
v=item(mouse,mouseToken); near(v.col,0.6); near(v.row,-0.5); near(v.scale,0.75)
T.CloseArrangement()
-- Different presets and layout pages retain their own button settings.
T.char.active="sweetie"; T.Refresh(); near(item(base,2).scale,1)
T.char.active="wow"; T.SetLayout("focus")
local focus=TartarusDeckNativeDynamic
v=item(focus,2,"Shift"); T.EditButtonView(v,"scale",1.25)
v=item(focus,2,"Shift"); near(v.scale,1.25)
near(v.face:GetWidth()*v.face:GetEffectiveScale(), T.buttonSize*focus:GetEffectiveScale()*1.25)
assert(item(focus,2,"Base").scale==1)
T.char.dynamic.mode="rest"; T.char.dynamic.static="Alt"; T.Refresh()
local rest=TartarusDeckNativeStatic
v=item(rest,2,"Alt"); T.EditButtonView(v,"position",-2.25,-1)
v=item(rest,2,"Alt"); T.EditButtonView(v,"scale",1.5)
v=item(rest,2,"Alt"); assert(v.anchor.restShield.all==v.anchor and v.anchor.restShield:GetParent()==v.anchor)
assert(v.anchor.restShield:GetAttribute("rule-visibility")=="[combat] show; hide")
T.db.wow.thumbPanel=true; T.Refresh()
local thumb=TartarusDeckThumbButtons
v=item(thumb,"HyperShift","Base"); T.EditButtonView(v,"position",1.25,0.5)
v=item(thumb,"HyperShift","Base"); near(v.col,1.25); near(v.row,0.5)
-- A missing Blizzard container activates the backup action buttons through the public layout path.
local stock=MultiBar5Button1.container
MultiBar5Button1.container=nil;T.SetLayout("native")
assert(T.nativeIssue)
v=item(TartarusDeckCompactBase,2); T.EditButtonView(v,"hidden",true)
assert(not item(TartarusDeckCompactBase,2).anchor:IsShown())
T.char.active="dpad"; T.db.dpad.pad=true; T.Refresh()
v=item(TartarusDeckCompactPad,"Up","Base"); T.EditButtonView(v,"scale",2)
assert(item(TartarusDeckCompactPad,"Up","Base").anchor:GetScale()==2)
MultiBar5Button1.container=stock
T.char.active="wow"; T.char.layout="native"; T.Refresh()
assert(not T.nativeIssue)
v=item(base,2); near(v.scale,1.4)
combat=true; T.EditButtonView(v,"scale",2); near(v.scale,1.4)
local old=T.FantasyCornerSize(); T.SetFantasyCornerSize("Small"); assert(old==T.FantasyCornerSize())
combat=false; T.char.bars=false; T.Refresh()
assert(not base:IsShown() and v.face:GetAlpha()==0.83)
print("Corner sizes, labels, slot changes, keyboard and mouse geometry, hidden recovery, secure pages and saved settings passed.")
