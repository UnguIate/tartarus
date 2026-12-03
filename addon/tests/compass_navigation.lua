local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateRadio=function(self,label,_,cb,val) self[label]=function() cb(val) end end}
    build(nil,menu)
end}
local function choose(button,value)
    assert(button:IsVisible() and button.enabled)
    button.scripts.OnClick(button,"LeftButton"); assert(menu[value],value)()
end
T.Refresh(); T.OpenPanels()
local e=TartarusDeckEditor
assert(not e.circleTiles and not e.borderRows and not e.stickOptions)
scene:Click("Compass")
assert(e.pages.Compass:IsVisible() and e.circleTiles and not e.borderRows)
assert(e.compassTabs.stick:IsVisible() and not e.compassTabs.pad:IsVisible())
assert(e.circleTiles.clean:IsVisible() and not e.circleTiles.wayfinder:IsVisible())
choose(e.circleMode,"Both")
scene:Click("Pointer only")
assert(e.circleTiles.wayfinder:IsVisible() and not e.circleTiles.clean:IsVisible())
assert(T.StickAngle.CircleTheme().id=="clean") -- browsing a collection alone never changes a saved HUD
scene:Click("Wayfinder")
assert(e.circleResponse:IsVisible() and not e.circleRays:IsVisible())
assert(e.circleMode.label:GetText()=="Markers · In use" and not e.circleOpacity:IsVisible())
choose(e.circleColour,"By quadrant")
choose(e.circleScale,"150%")
assert(T.char.circleColour=="quadrant" and T.StickAngle.CircleScale()==1.5)
scene:Click("Wisp"); assert(e.circleOpacity:IsVisible())
choose(e.circleOpacity,"0%"); assert(T.StickAngle.CircleDialOpacity()==0 and e.circleExample.plate:GetAlpha()==0)
local aim=e.circleExample:GetParent()
local x,y=aim:GetCenter()
function GetCursorPosition() return (x+50)*aim:GetEffectiveScale(),y*aim:GetEffectiveScale() end
aim.scripts.OnEnter(aim); aim.scripts.OnUpdate(aim,.02); aim.scripts.OnLeave(aim)
assert(e.aimX>.9 and e.aimY==0 and not aim.scripts.OnUpdate)
choose(e.circleMode,"Off"); assert(not T.StickAngle.CircleEnabled())
choose(e.circleMode,"In-use direction"); assert(T.StickAngle.CircleEnabled())
scene:Click("Minimal")
local minimal=0
for id,b in pairs(e.circleTiles) do
    if b:IsVisible() then minimal=minimal+1;assert(b.locations.Minimal and b.locations.Minimal<8) end
end
assert(minimal==8 and not e.circleNext:IsVisible() and not e.circleTiles.wisp:IsVisible())
local cardinal=e.circleTiles.cardinal.preview
local needle=e.circleTiles.needle.preview
scene:Click("Compass faces")
assert(e.circleNext:IsVisible() and not e.circlePrev.enabled and e.circleTiles.clean:IsVisible())
e.circleNext.scripts.OnClick(e.circleNext)
assert(e.circleTiles.cardinal:IsVisible() and e.circleTiles.cardinal.preview==cardinal and not e.circleTiles.needle:IsVisible() and not e.circleNext.enabled)
e.circlePrev.scripts.OnClick(e.circlePrev);assert(e.circleTiles.clean:IsVisible() and not e.circleTiles.cardinal:IsVisible())
scene:Click("Pointer only")
assert(e.circleTiles.needle:IsVisible() and e.circleTiles.needle.preview==needle and e.circleTiles.wayfinder:IsVisible())
for _,b in pairs(e.circleTiles) do
    if b:IsVisible() then assert(b.sampleX==0 and b.sampleY==.8 and b.preview.gallerySwatch) end
end
scene:Click("Minimal")
scene:Click("Chevron")
assert(e.circleBorder.label:GetText()=="Border · Default (no border)" and not e.circleOpacity:IsVisible())
for _,choice in ipairs({{"Thin ring","ring"},{"4 cardinal marks","cardinal"},{"8 compass marks","eight"}}) do
    choose(e.circleBorder,choice[1])
    assert(T.StickAngle.CircleBorder()==choice[2] and e.circleOpacity:IsVisible() and not e.circleRays:IsVisible())
    choose(e.circleOpacity,"50%")
    assert(T.StickAngle.CircleDialOpacity()==50)
end
choose(e.circleBorder,"None");assert(not e.circleOpacity:IsVisible())
scene:Click("Needle");assert(T.StickAngle.CircleTheme().id=="needle")
choose(e.circleBorder,"4 cardinal marks");assert(T.StickAngle.CircleBorder()=="cardinal" and e.circleOpacity:IsVisible())
choose(e.circleOpacity,"75%")
choose(e.circleResponse,"Grow with strength");assert(T.StickAngle.CircleResponse()=="scale")
choose(e.circleResponse,"Travel with strength");assert(T.StickAngle.CircleResponse()=="travel")
choose(e.circleAnimation,"Pulse");assert(aim.scripts.OnUpdate)
local elapsed=0
local animate=e.circleExample.Animate
e.circleExample.Animate=function(self,dt) elapsed=elapsed+dt;return animate(self,dt) end
aim.scripts.OnUpdate(aim,.02);assert(elapsed>0)
function GetCursorPosition() return x*aim:GetEffectiveScale(),y*aim:GetEffectiveScale() end
aim.scripts.OnEnter(aim);aim.scripts.OnUpdate(aim,.02)
assert(e.aimX==0 and e.aimY==0 and e.circleSampleInfo:GetText()=="Preview · Centre · 0%")
function GetCursorPosition() return (x+26.5)*aim:GetEffectiveScale(),y*aim:GetEffectiveScale() end
aim.scripts.OnUpdate(aim,.02)
assert(e.circleSampleInfo:GetText()=="Preview · Right · 50%")
aim.scripts.OnLeave(aim);assert(aim.scripts.OnUpdate)
choose(e.circleAnimation,"Shimmer");assert(T.StickAngle.CircleAnimation()=="shimmer")
choose(e.circleBorder,"None");assert(not e.circleOpacity:IsVisible())
scene:Click("Keybindings");assert(not aim.scripts.OnUpdate)
scene:Click("Compass");assert(aim.scripts.OnUpdate and e.circleTiles.needle:IsVisible())
choose(e.circleAnimation,"Off");assert(not aim.scripts.OnUpdate)
choose(e.circleBorder,"Default (no border)")
scene:Click("Show labels · On",e.pages.Compass); scene:Click("Show at rest · Off",e.pages.Compass)
assert(T.char.hideCircleLabels and T.char.circleAtRest)
scene:Click("Compass faces"); scene:Click("Arcane astrolabe")
assert(not e.circleResponse:IsVisible() and e.circleRays:IsVisible() and e.circleOpacity:IsVisible())
scene:Click("Centre lines · On");assert(not T.StickAngle.CircleRays() and e.circleTiles.clean.lastRays==false)
scene:Click("Minimal");scene:Click("Chevron")
assert(not e.circleRays:IsVisible() and e.circleResponse:IsVisible())
scene:Click("Compass faces");scene:Click("Arcane astrolabe")
assert(e.circleRays.label:GetText()=="Centre lines · Off")
for _,name in ipairs({"Thin ring","4 cardinal marks","8 compass marks","Style artwork"}) do
    choose(e.circleBorder,name);assert(e.circleOpacity:IsVisible())
end
scene:Click("Centre lines · Off");assert(T.StickAngle.CircleRays())
choose(e.circleMode,"Physical"); assert(T.char.stickCircle=="physical")
scene:Click("Appearance"); assert(not e.compassDisplay:IsVisible() and e.borderRows)
scene:Click("All panels"); choose(e.borderRows.resting.artwork,"Verdant")
assert(T.GetBorderStyle()=="Verdant" and e.borderRows.resting.sample.border.style=="Verdant")
scene:Click("Labels & layout"); assert(e.mouseGroups:IsVisible() and not e.borderRows.resting.artwork:IsVisible())
TartarusDeck_Command("compass"); assert(e.pages.Compass:IsVisible())
assert(T.Select("dpad",true)); assert(e.compassTabs.pad:IsVisible() and not e.compassTabs.stick:IsVisible() and not e.circleMode.enabled)
assert(T.Select("wow",true)); assert(T.SetPadWays(T.db.wow,4))
assert(e.compassTabs.pad:IsVisible() and e.compassTabs.stick:IsVisible())
scene:Click("Keybindings"); assert(not e.compassDisplay:IsVisible() and not e.stickOptions)
print("Top-level compass route, gallery collections, single-pointer controls, direct aiming, appearance and profile availability passed.")

