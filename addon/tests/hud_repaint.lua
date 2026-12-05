local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local device=4
local raw={vendorID=0x1532,productID=0x2eb,rawAxes={0,-.7}}
local out={vendorID=0x1209,productID=9,rawAxes={.4,-.6}}
local ids={[4]=raw,[6]=out}
local selections=0
local mapped={sticks={{x=.4,y=.6,len=.72}},stickCount=1}
C_CVar={GetCVar=function() selections=selections+1;return tostring(device) end,SetCVar=function(_,v) device=v end}
C_GamePad={IsEnabled=function()return true end,GetAllDeviceIDs=function()return {4,6} end,
    GetDeviceRawState=function(id)return ids[id] end,GetDeviceMappedState=function()return mapped end,
    StickIndexToConfigName=function()return "Movement" end}
local T=scene:Load()
local S=T.StickAngle
T.char.stickCircle="both"
T.char.circleAtRest=true
T.Refresh()
local hud=TartarusDeckStickCompass
local dial=hud.dial
local writes,bearings=0,0
local function countChanges(region)
    for _,method in ipairs({"SetShown","SetPoint","SetSize","SetText","SetVertexColor","SetTexCoord","SetEndPoint"}) do
        local old=region[method]
        region[method]=function(self,...)
            writes=writes+1
            return old(self,...)
        end
    end
end
countChanges(dial);countChanges(dial.restDot)
for _,mark in ipairs(dial.markers) do
    countChanges(mark.ray);countChanges(mark.dot);countChanges(mark.text)
end
local angle=S.Angle
S.Angle=function(...) bearings=bearings+1;return angle(...) end
local function tick() hud.scripts.OnUpdate(hud,1/60) end
tick()
writes,bearings=0,0
for i=1,120 do tick() end
local steadyWrites,steadyBearings=writes,bearings
out.rawAxes[1]=-.3
tick()
assert(dial.out.nx<0 and writes>steadyWrites and dial.out.text:GetText():find("-",1,true))
-- Rendering shortcuts still honour a settings change while a vector stays put.
T.char.hideCircleLabels=true;T.SyncDirectionCircle()
assert(not dial.out.text:IsShown())
T.char.hideCircleLabels=nil;T.SyncDirectionCircle()
assert(dial.out.text:IsShown())
T.char.circleAtRest=nil;raw.rawAxes={0,0};out.rawAxes={0,0};tick()
assert(not dial:IsShown())
writes=0
for i=1,120 do tick() end
local hiddenWrites=writes
raw.rawAxes={0,-.001};tick()
assert(dial.raw.dot:IsVisible() and not dial.out.dot:IsVisible())
T.char.stickCircle="corrected";tick()
assert(not dial:IsVisible(),"A hidden physical marker must not wake the corrected-only HUD")
out.rawAxes={.001,0};tick()
assert(dial.out.dot:IsVisible() and dial.out.ray:IsVisible())
T.char.stickCircle="both"
out.rawAxes={.7,-.5};tick();assert(dial:IsShown() and dial.out.nx>0)
S.SetCircleTheme("needle");selections=0
for i=1,120 do tick() end
local pointerPolls=selections
assert(S.SetCircleAnimation("pulse"))
tick()
local glow=dial.out.fx
local firstAlpha=glow:GetAlpha()
tick()
assert(glow:IsVisible() and glow:GetAlpha()~=firstAlpha, "steady direction must still animate")
assert(S.SetCircleAnimation("off"))

local callbacks={}
C_Timer={After=function(_,fn) callbacks[#callbacks+1]=fn end}
local function drain()
    while #callbacks>0 do table.remove(callbacks,1)() end
end
local core
for _,f in ipairs(scene.nodes) do if f.events and f.events.ACTIONBAR_UPDATE_COOLDOWN then core=f;break end end
local function event(name) assert(core.events[name],name); core.scripts.OnEvent(core,name) end
T.OpenAppearance("Panel borders")
local editorPasses,previewDraws,barPaints,watchPaints=0,0,0,0
local update,draw,bars,watches=T.UpdateEditor,T.DrawClusterBorder,T.PaintBars,T.PaintWatches
T.UpdateEditor=function(...)editorPasses=editorPasses+1;return update(...) end
T.DrawClusterBorder=function(...)previewDraws=previewDraws+1;return draw(...) end
T.PaintBars=function(...)barPaints=barPaints+1;return bars(...) end
T.PaintWatches=function(...)watchPaints=watchPaints+1;return watches(...) end
for i=1,30 do
    event("ACTIONBAR_UPDATE_COOLDOWN");event("SPELL_UPDATE_COOLDOWN");drain()
end
print(("120 compass frames: %d stable visual writes, %d bearing calculations, %d hidden writes, %d pointer CVar reads. 30 paired cooldowns: %d editor passes, %d border drawings, %d HUD paints, %d watch paints.")
    :format(steadyWrites,steadyBearings,hiddenWrites,pointerPolls,editorPasses,previewDraws,barPaints,watchPaints))
assert(steadyWrites==0 and steadyBearings==0 and hiddenWrites==0 and pointerPolls==120)
assert(editorPasses==0 and previewDraws==0 and barPaints==30 and watchPaints==30)
event("PET_BAR_UPDATE_USABLE");event("SPELL_UPDATE_USES");event("SPELL_UPDATE_CHARGES");drain()
assert(editorPasses==0 and previewDraws==0 and barPaints==31 and watchPaints==31)
-- A real content change in the same burst must update the editor once in either order.
for _,pair in ipairs({{"SPELL_UPDATE_COOLDOWN","ACTIONBAR_SLOT_CHANGED"},{"ACTIONBAR_PAGE_CHANGED","SPELL_UPDATE_COOLDOWN"}}) do
    local before=editorPasses
    event(pair[1]);event(pair[2]);drain()
    assert(editorPasses==before+1)
end
print("Unchanged compass samples and cooldown-only events skip unrelated rendering.")

