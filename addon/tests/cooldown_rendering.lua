local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local held="Base"
function IsShiftKeyDown() return held=="Shift" end
local textures,types={},{}
local counters={faces=0,icons=0,titles=0,cooldowns=0,charges=0}
local revision=1
C_ActionBar.GetActionTexture=function(slot) return textures[slot] end
C_ActionBar.HasAction=function(slot) return textures[slot]~=nil end
C_ActionBar.GetActionDisplayCount=function() return tostring(revision) end
C_ActionBar.GetActionCooldownDuration=function(slot,ignoreGCD)
    counters.cooldowns=counters.cooldowns+1
    return {slot=slot,rev=revision,ignoreGCD=ignoreGCD}
end
C_ActionBar.GetActionChargeDuration=function(slot)
    counters.charges=counters.charges+1;return {slot=slot,rev=revision}
end
function GetActionInfo(slot) return types[slot] or "spell",slot end
local methods=getmetatable(UIParent).__index
local setTexture=methods.SetTexture
function methods:SetTexture(...)
    counters.icons=counters.icons+1;return setTexture(self,...)
end
function methods:SetCooldownFromDurationObject(value) assert(value);self.timer=value end
function methods:Clear() self.timer=nil end
local faceInfo,watchTitles=T.FaceInfo,T.PaintWatchTitles
T.FaceInfo=function(...) counters.faces=counters.faces+1;return faceInfo(...) end
T.PaintWatchTitles=function(...) counters.titles=counters.titles+1;return watchTitles(...) end
for slot=1,180 do textures[slot]=70000+slot end
T.InitPanelModes(T.char)
local p=T.db.wow
p.thumbPanel=true;p.inputs.HyperShift="F8";p.inputs.KeymapCycle="F9"
p.binds.Base.HyperShift="ACTIONBUTTON5";p.binds.Base.KeymapCycle="OPENALLBAGS"
p.watches={Shift={[2]=true,[3]=true},Ctrl={[4]=true}}
T.SetLayout("focus");T.Refresh()
local thumb=TartarusDeckThumbButtons.pages.Base.mirrors[1]
local pin=TartarusDeckWatchwowShift2
assert(thumb:IsVisible() and thumb.cooldown.timer and thumb.chargeCooldown.timer)
assert(pin:IsVisible() and pin.badge.cooldown.timer)
local queue={}
C_Timer={After=function(_,fn) queue[#queue+1]=fn end}
local function fire(name)
    for _,f in ipairs(scene.nodes) do
        if f.events and f.events[name] then f.scripts.OnEvent(f,name) end
    end
end
local function flush()
    while #queue>0 do table.remove(queue,1)() end
end
for k in pairs(counters) do counters[k]=0 end
for i=1,30 do revision=i;fire("ACTIONBAR_UPDATE_COOLDOWN");fire("SPELL_UPDATE_COOLDOWN");flush() end
print(("30 cooldown batches: %d face resolutions, %d texture writes, %d title passes, %d action timers, %d charge timers."):format(
    counters.faces,counters.icons,counters.titles,counters.cooldowns,counters.charges))
assert(thumb.count:GetText()=="30" and thumb.cooldown.timer.rev==30 and thumb.chargeCooldown.timer.rev==30)
assert(pin.badge.count:GetText()=="30" and pin.badge.cooldown.timer.rev==30 and pin.badge.cooldown.timer.ignoreGCD)
assert(counters.faces==0 and counters.icons==0 and counters.titles==0)
-- Resource changes can fire on successive frames. Stable spell/slot artwork
-- needs a tint update, while durations and counts stay valid until a timer event.
local usable,power=false,true
C_ActionBar.IsUsableAction=function() return usable,power end
local oldTimer,oldCharge=thumb.cooldown.timer,thumb.chargeCooldown.timer
counters.cooldowns,counters.charges=0,0
for i=1,30 do
    fire("SPELL_UPDATE_USABLE");fire("ACTIONBAR_UPDATE_USABLE");fire("PET_BAR_UPDATE_USABLE");flush()
end
assert(thumb.icon.tint[3]==1 and thumb.icon.tint[1]==.5 and pin.badge.icon.tint[1]==.5)
assert(counters.cooldowns==0 and counters.charges==0,("30 usability batches reread %d cooldowns and %d charges"):format(counters.cooldowns,counters.charges))
assert(thumb.cooldown.timer==oldTimer and thumb.chargeCooldown.timer==oldCharge)
usable,power=true,false
for _,events in ipairs({{"SPELL_UPDATE_USABLE","SPELL_UPDATE_COOLDOWN"},{"SPELL_UPDATE_CHARGES","ACTIONBAR_UPDATE_USABLE"}}) do
    revision=revision+1
    fire(events[1]);fire(events[2]);flush()
    assert(thumb.cooldown.timer.rev==revision and thumb.chargeCooldown.timer.rev==revision and pin.badge.cooldown.timer.rev==revision)
end
print("30 usability-only batches updated tints without any cooldown or charge lookups; mixed batches updated both.")
-- A content change arriving with a cooldown notification updates every affected surface.
local thumbSlot,pinSlot=thumb.cooldown.timer.slot,pin.badge.slot
textures[thumbSlot],textures[pinSlot]=90003,nil
fire("ACTIONBAR_SLOT_CHANGED");fire("SPELL_UPDATE_COOLDOWN");flush()
assert(thumb.icon.texture==90003 and not pin:IsVisible())
textures[pinSlot]=88001
fire("ACTIONBAR_SLOT_CHANGED");flush();assert(pin:IsVisible() and pin.badge.icon.texture==88001)
-- Paged/conditional macro icons keep the client's dynamic faces on timer events.
textures[thumbSlot],types[thumbSlot]=88005,"macro"
fire("ACTIONBAR_SLOT_CHANGED");flush()
textures[thumbSlot]=88006;fire("SPELL_UPDATE_COOLDOWN");flush()
assert(thumb.icon.texture==88006)
held="Shift";fire("MODIFIER_STATE_CHANGED");flush();assert(not pin:IsVisible())
held="Base";fire("MODIFIER_STATE_CHANGED");flush();assert(pin:IsVisible())
-- A pinned macro can lose or gain its icon on a cooldown event alone.
types[pinSlot],textures[pinSlot]="macro",nil
fire("ACTIONBAR_SLOT_CHANGED");flush();assert(not pin:IsVisible())
textures[pinSlot]=88007
fire("SPELL_UPDATE_COOLDOWN");flush();assert(pin:IsVisible() and pin.badge.icon.texture==88007)
textures[pinSlot]=nil
fire("SPELL_UPDATE_COOLDOWN");flush();assert(not pin:IsVisible())
print("Public cooldown dispatch, charge and count updates, mixed slot changes, macro transitions and reminder layers passed.")

-- Directly bound spells and their pinned reminders use Blizzard's spell state
-- even when no copy of the spell is on an action bar.
local spellID = 12294
local usable, lowPower, spellCount = false, true, "2"
local recharge
C_Spell.GetSpellInfo=function(name)
    if name=="Mortal Strike" then return {name=name,spellID=spellID,iconID=132355} end
end
C_Spell.IsSpellUsable=function(id) assert(id==spellID); return usable,lowPower end
C_Spell.GetSpellCooldownDuration=function(id,ignoreGCD)
    assert(id==spellID); return {spell=id,ignoreGCD=ignoreGCD}
end
C_Spell.GetSpellDisplayCount=function(id) assert(id==spellID);return spellCount end
C_Spell.GetSpellChargeDuration=function(id) assert(id==spellID);return recharge end
p.binds.Base[9]="SPELL Mortal Strike"
p.binds.Shift[2]="SPELL Mortal Strike"
p.binds.Base.HyperShift="SPELL Mortal Strike"
T.Refresh()
local direct
for _,node in ipairs(scene.nodes) do
    if node.key==9 and node.layer=="Base" and node.command=="SPELL Mortal Strike" and node:IsVisible() then direct=node;break end
end
assert(direct and direct.chargeCooldown and pin:IsVisible())
local function checkTint(r,g,b)
    for _,face in ipairs({direct,thumb,pin.badge}) do
        local tint=face.icon.tint
        assert(tint[1]==r and tint[2]==g and tint[3]==b)
    end
end
checkTint(0.5,0.5,1)
assert(direct.cooldown.timer.spell==spellID and not direct.cooldown.timer.ignoreGCD)
assert(pin.badge.cooldown.timer.spell==spellID and pin.badge.cooldown.timer.ignoreGCD)
assert(direct.count:GetText()=="2" and not direct.chargeCooldown.timer)
lowPower=false
fire("SPELL_UPDATE_USABLE");flush();checkTint(0.4,0.4,0.4)
usable=true
fire("ACTIONBAR_UPDATE_USABLE");flush();checkTint(1,1,1)
spellCount,recharge="1",{spell=spellID}
fire("SPELL_UPDATE_CHARGES");flush()
assert(direct.chargeCooldown.timer==recharge and direct.count:GetText()=="1")
assert(pin.badge.count:GetText()=="1")
usable,lowPower=false,true
fire("SPELL_UPDATE_USABLE");flush();checkTint(0.5,0.5,1)
p.binds.Base.HyperShift="ACTIONBUTTON5"
p.binds.Shift[2]=nil
types[pinSlot],textures[pinSlot]="spell",88008
T.Refresh()
for _,face in ipairs({thumb,pin.badge}) do
    local tint=face.icon.tint
    assert(tint[1]==1 and tint[2]==1 and tint[3]==1)
end
assert(thumb.chargeCooldown.timer.slot==thumbSlot and pin.badge.cooldown.timer.slot==pinSlot)
print("Direct spell usability, key and reminder cooldowns, charges and reused icon state passed.")

-- Action-slot mirrors and their reminders follow the slot's own usable state.
local slotUsable,slotPower=false,true
C_ActionBar.IsUsableAction=function() return slotUsable,slotPower end
local function slotTints(r,g,b)
    for _,face in ipairs({thumb,pin.badge}) do
        local tint=face.icon.tint
        assert(tint[1]==r and tint[2]==g and tint[3]==b)
    end
end
fire("ACTIONBAR_UPDATE_USABLE");flush();slotTints(.5,.5,1)
slotPower=false
fire("ACTIONBAR_UPDATE_USABLE");flush();slotTints(.4,.4,.4)
local restricted={}
issecretvalue=function(v) return rawequal(v,restricted) end
slotUsable=restricted
fire("ACTIONBAR_UPDATE_USABLE");flush();slotTints(1,1,1)
issecretvalue=nil
slotUsable=true
C_ActionBar.GetActionCooldownDuration=function() end
C_ActionBar.GetActionChargeDuration=function() end
fire("ACTIONBAR_UPDATE_COOLDOWN");flush()
assert(not thumb.cooldown.timer and not thumb.chargeCooldown.timer and not pin.badge.cooldown.timer)
C_ActionBar.GetActionCooldownDuration=nil
C_ActionBar.GetActionCooldown=function() end
thumb.cooldown.timer={}
fire("SPELL_UPDATE_COOLDOWN");flush()
assert(not thumb.cooldown.timer)
print("Action-slot usability, restricted results and clearing expired cooldowns passed.")


-- A named macro outside an action slot can resolve to a charged spell too.
GetMacroIndexByName=function(name) return name=="Strike charges" and 42 or 0 end
GetMacroInfo=function(index) if index==42 then return "Strike charges",132355 end end
local macroSpell=spellID
GetMacroSpell=function(index) if index==42 then return macroSpell end end
p.binds.Base[9]="MACRO Strike charges";T.Refresh()
for _,node in ipairs(scene.nodes) do
    if node.key==9 and node.layer=="Base" and node.command=="MACRO Strike charges" and node:IsVisible() then direct=node;break end
end
assert(direct.command=="MACRO Strike charges" and direct.chargeCooldown.timer==recharge)
macroSpell=nil
fire("SPELL_UPDATE_USABLE");flush()
assert(not direct.chargeCooldown.timer,"changed macro retained the previous spell recharge")
