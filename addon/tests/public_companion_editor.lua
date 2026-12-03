local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local devices={[3]={vendorID=0x1532,productID=0x2eb,rawAxes={0,-.7}}}
local xbox={vendorID=0x045e,productID=0x028e,rawAxes={0,-.7}}
local selected,now=0,10
function GetTime() return now end
C_Timer={After=function(_,f) f() end}
C_CVar={GetCVar=function() return tostring(selected) end,SetCVar=function(_,v) selected=v end}
C_GamePad={GetAllDeviceIDs=function() local ids={} for id in pairs(devices) do ids[#ids+1]=id end return ids end,
    GetDeviceRawState=function(id) return devices[id] end,IsEnabled=function() return true end}
local T=scene:Load()
local S=T.StickAngle
T.Say=function() end
T.db.followSynapse=false
S.Scan()
T.OpenAppearance("Labels & layout")
local editor=TartarusDeckEditor
assert(not editor.syncToggle:IsVisible(),"Public installs should not offer the legacy Synapse sync toggle")
T.OpenStickAngle()
local panel=editor.stickPanel
local function tick() panel.scripts.OnUpdate(panel,.05) end
local function visibleText(needle)
    for _,w in ipairs(scene.nodes) do
        if w.kind=="FontString" and w:IsVisible() and w:GetText():find(needle,1,true) then return true end
    end
end
tick()
assert(visibleText("Calibrate in Windows") and not visibleText("Helper output"))
-- A menu or slash command can start a pairing between rendering and clicking.
-- A button that still says Pair must never confirm that undisplayed request.
local oldBegin=scene:Button("Pair companion",panel)
S.Pair(); devices[9]=xbox; S.Scan()
assert(S.PairState()=="ready")
oldBegin.scripts.OnClick(oldBegin,"LeftButton")
assert(S.PairState()=="ready" and not S.Corrected(),"A stale Pair click attached a controller")
S.Unpair(); devices[9]=nil; S.Scan(); tick()
scene:Click("Pair companion",panel); tick()
assert(S.PairState()=="waiting" and visibleText("Enable steering"))
-- If output arrives between frame updates, the button still says Cancel.
-- Honouring that click must never confirm the newly detected controller.
local cancel=scene:Button("Cancel pairing",panel)
devices[9]=xbox; S.Scan()
assert(S.PairState()=="ready")
cancel.scripts.OnClick(cancel,"LeftButton")
assert(not S.PairState() and not S.Corrected(),"A stale Cancel click confirmed a virtual controller")
devices[9]=nil; S.Scan(); tick()
scene:Click("Pair companion",panel); tick()
devices[9]=xbox; S.Scan(); tick()
assert(visibleText("Confirm the new controller"))
scene:Click("Cancel pairing",panel); tick()
assert(not S.PairState() and not S.Corrected())
devices[9]=nil; S.Scan(); tick()
scene:Click("Pair companion",panel); tick()
devices[9]=xbox; S.Scan(); tick()
scene:Click("Confirm companion",panel); tick()
assert(S.PairState()=="paired" and visibleText("Disconnect steering"))
assert(scene:Button("Unpair companion",panel) and scene:Button("Use physical",panel))
-- Constant samples should not write text, move dots or restyle controls each tick.
for _=1,8 do tick() end
local updates=0
for _,w in ipairs(scene.nodes) do
    local parent=w
    while parent and parent~=panel do parent=parent.parent end
    if parent then
        for _,method in ipairs({"SetText","SetColorTexture","SetPoint"}) do
            local original=w[method]
            w[method]=function(self,...)
                updates=updates+1
                return original(self,...)
            end
        end
    end
end
for _=1,30 do tick() end
assert(updates==0,"Stable calibration panel performed "..updates.." unnecessary updates")
scene:Click("Unpair companion",panel);tick()
assert(not visibleText("Helper output"))
devices[9]=nil; devices[6]={vendorID=0x1209,productID=0x0009,rawAxes={0,-.7}}; S.Scan()
T.OpenAppearance("Labels & layout")
assert(editor.syncToggle:IsVisible(),"Legacy helper users need their sync setting")
devices[6]=nil; S.Scan(); T.UpdateEditor()
assert(not editor.syncToggle:IsVisible())
-- A player who explicitly enabled the old bridge can still switch it off offline.
T.db.followSynapse=true; T.UpdateEditor()
scene:Click("Synapse profile sync · On",editor)
assert(T.db.followSynapse==false and not editor.syncToggle:IsVisible())
print("Public pairing, stale cancel intent, idle redraw and legacy-only controls passed.")
