local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local S=T.StickAngle
T.db.followSynapse=true
local guid,combat,opened="Player-91-abc",false,false
local names={"TartarusDeckLinkA","TartarusDeckLinkB","TartarusDeckLinkPulse"}
local indices={}
for i,name in ipairs(names) do indices[name]=i end
local character={};local defaults={};local present={true,true,true}
local saves,edits,logs,configs=0,0,0,0
local failEdit,failedSave,silentFailure
local function code()
    local value=0
    for i=1,3 do
        local on=character[i]
        if on==nil then on=defaults[i] or false end
        if on then value=value+2^(i-1) end
    end
    return value
end
local function write(name,who,on)
    local i=assert(indices[name],"unrelated addon")
    assert(who==guid and who,"sets must affect only this character")
    edits=edits+1
    if name==failEdit then failEdit=nil; error("simulated failed bit") end
    if name==silentFailure then silentFailure=nil; return end
    character[i]=on
end
C_AddOns={
    DoesAddOnExist=function(name) return present[assert(indices[name])] end,
    GetAddOnEnableState=function(name,who)
        local i=assert(indices[name]);assert(who and who==guid,"GetAddOnEnableState(addon, player GUID)")
        local on=character[i]
        if on~=nil then return on and 1 or 0 end
        return defaults[i] and 2 or 0
    end,
    EnableAddOn=function(name,who) write(name,who,true) end,
    DisableAddOn=function(name,who) write(name,who,false) end,
    SaveAddOns=function()
        saves=saves+1
        if failedSave then failedSave=nil;error("simulated storage error") end
    end,
}
function UnitGUID(unit) assert(unit=="player");return guid end
function InCombatLockdown() return combat end
function GetServerTime() return 1796070000 end
AddonList={IsShown=function() return opened end}
C_Log={LogMessage=function() logs=logs+1 end}
C_GamePad={GetConfig=function() end,SetConfig=function() configs=configs+1 end,ApplyConfigs=function() end}
local function send(id,word)
    local previousSaves=saves
    local ok,how=S.RequestProfile(id)
    assert(ok and how=="live" and code()==word,id.." "..tostring(code()))
    assert(saves==previousSaves+1)
    assert(logs==0 and configs==0 and not TartarusDeckProfileRequest)
    assert(T.char.synapseHandoff and T.char.synapseHandoff.target==id)
end
send("wow",1);send("wow",6);send("wow",1)
send("sweetie",2);send("sweetie",5)
send("dpad",3);send("dpad",4)
-- An effective enabled state of All from the account still counts for this character.
character={};defaults={true,true,true}
local before=edits;send("sweetie",2);assert(edits==before+2)
-- Reload must not reissue a previously delivered command on the compatibility paths.
assert(loadfile("TartarusDeck/StickAngle.lua"))("TartarusDeck",T);S=T.StickAngle
assert(not TartarusDeckProfileRequest and T.char.synapseHandoff.target=="sweetie" and code()==2)
local committed=saves
combat=true;assert(not S.RequestProfile("wow"))
combat=false;T.db.followSynapse=false;assert(not S.RequestProfile("wow"))
T.db.followSynapse=true;assert(not S.RequestProfile("off"))
assert(saves==committed and not TartarusDeckProfileRequest)
-- Inbound observations select quietly and explicit same-state checks are a no-op.
C_GamePad.GetAllDeviceIDs=function() return {9} end
C_GamePad.GetDeviceRawState=function() return {vendorID=0x1209,productID=2} end
C_CVar={GetCVar=function() return "0" end}
S.Scan();assert(T.char.active=="sweetie" and not S.RequestProfile("sweetie",true))
assert(saves==committed and not TartarusDeckProfileRequest)
local function saved(id)
    local priorLogs,priorConfigs=logs,configs
    local ok,how=S.RequestProfile(id)
    assert(ok and how=="saved" and TartarusDeckProfileRequest:match(":"..id.."$"))
    assert(logs==priorLogs+1 and configs==priorConfigs+1)
end
local oldEdits=edits
opened=true;saved("wow");opened=false
present[3]=false;saved("wow");present[3]=true
local player=guid;guid=nil;saved("wow");guid=player
assert(edits==oldEdits and saves==committed)
-- A throwing or silently ignored setter rolls earlier changes back without saving a partial code.
character={};defaults={};failEdit=names[2];saved("dpad")
assert(code()==0 and saves==committed)
silentFailure=names[2];saved("dpad");assert(code()==0 and saves==committed)
-- A failed save restores the old word, then commits that restoration once.
failedSave=true;saved("dpad");assert(code()==0 and saves==committed+2)
print("Character marker words, repeats, no legacy replay, guards, read-back and partial failure rollback passed.")

