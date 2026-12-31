local _, T = ...
local S = {}
T.StickAngle = S

local cvar = "GamePadSingleActiveID"
local physical, corrected, ambiguous, suppressed, pending, leaving, failure
local lastProfile, lastMove, lastPreference
local synapseProfiles = {[1]="wow", [2]="sweetie", [3]="dpad"}
local reportedProfile, fourWay, lastClaim, published
local queuedProfile
local arrowKeys={"UP","DOWN","LEFT","RIGHT"}
S.arrowKeys=arrowKeys
local movementCommands={UP="MOVEFORWARD",DOWN="MOVEBACKWARD",LEFT="STRAFELEFT",RIGHT="STRAFERIGHT"}
local fallback, silentSince, recovered, watch, monitor
-- ViGEm uses the same identity as a normal Xbox 360 controller. A public
-- companion is recognized only within a pairing session confirmed by the user.
local pairing, retired
local standardCount, changingDevices, legacyVisible
local function pairedID()
    return pairing and pairing.confirmed and pairing.output
end

local function gamepadEnabled()
    return C_GamePad and (not C_GamePad.IsEnabled or C_GamePad.IsEnabled())
end

function S.FourWay()
    return fourWay and not ambiguous and corrected~=nil or false
end

function S.ArrowMode(id,p)
    if id~="wow" or not p or p.move~="Stick" or p.stickCorrection==false or not S.FourWay() or not gamepadEnabled() then return end
    local route=S.Route()
    if fallback and (route=="corrected" or route=="physical") then return "keys" end
    if route=="corrected" then return "virtual" end
end

function S.ClaimsArrows(id,p)
    return S.ArrowMode(id,p)=="virtual"
end

-- Send a mode preference, never input samples. The companion only translates
-- keys after both Deck and the current Synapse keymap select this movement path.
local function publishPreference()
    if not C_GamePad or not C_GamePad.GetConfig or not C_GamePad.SetConfig or not C_GamePad.ApplyConfigs or InCombatLockdown() then return end
    local p=T.db[T.char.active]
    local on=T.char.active=="wow" and p and p.move=="Stick" and p.stickCorrection~=false
    local ready=on and not leaving and S.ClaimsArrows(T.char.active,p) and T.DeckOverride
    if ready then
        for _,key in ipairs(arrowKeys) do
            if T.DeckOverride(key)~="TARTARUSDECK_FOURWAY" then ready=false; break end
        end
    end
    local value="TartarusDeckFourWay/"..(ready and "active" or on and "on" or "off")
    if value==published then return end
    pcall(function()
        local key={vendorID=0x1209,productID=0x000c}
        local name="Tartarus Deck four-way movement"
        local config=C_GamePad.GetConfig(key)
        if config and config.name~=name then return end
        if not config and not on or config and config.comment==value then published=value; return end
        config=config or {configID=key,name=name,rawButtonMappings={},rawAxisMappings={},axisConfigs={},stickConfigs={}}
        config.comment=value
        C_GamePad.SetConfig(config)
        C_GamePad.ApplyConfigs()
        published=value
    end)
end

function S.Profile()
    local p = T.char and T.db[T.char.active]
    return p and p.move == "Stick" and p or nil
end

local function selection()
    return tonumber(C_CVar.GetCVar(cvar)) or 0
end

local function setSelection(id)
    local ok = pcall(C_CVar.SetCVar, cvar, id)
    if ok and selection() == id then return true end
    failure = true
end

local function standardPad(state)
    return state and state.vendorID==0x045e and state.productID==0x028e
end

local function cancelPairing()
    retired=pairedID() or retired
    pairing=nil
end

local function deviceKind(state,id)
    if not state then return end
    if id and id==pairedID() and standardPad(state) then return "corrected" end
    if state.vendorID==0x1532 and state.productID==0x02eb then return "physical" end
    if state.vendorID==0x1209 and (state.productID==9 or state.productID==11 or synapseProfiles[state.productID]) then
        return "corrected"
    end
end

local function forgetSelection(char)
    char.stickOwner, char.stickPrevious, char.stickPreviousDevice = nil, nil, nil
end

local function release(retiredID)
    local char = T.char
    if char.stickOwner and selection() == char.stickOwner then
        local owner = C_GamePad.GetDeviceRawState(char.stickOwner)
        if not owner or deviceKind(owner,char.stickOwner) or (retiredID==char.stickOwner and standardPad(owner)) then
            local previous = char.stickPrevious or 0
            local saved = char.stickPreviousDevice
            if previous ~= 0 then
                local state = C_GamePad.GetDeviceRawState(previous)
                if not state or type(saved)~="table" or saved.vendor~=state.vendorID or saved.product~=state.productID then
                    previous = 0
                end
            end
            if not setSelection(previous) then return false end
        end
    end
    forgetSelection(char)
    return true
end

function S.ReportedProfile()
    return reportedProfile
end

function S.ExpectProfile(id)
    if not T.char or (id~="wow" and id~="sweetie" and id~="dpad") then return end
    if id==reportedProfile then T.char.synapseHandoff=nil; return end
    -- A reload can briefly expose the old virtual pad while the Windows picker
    -- is still switching. Save the previous actual observation across that reload.
    T.char.synapseHandoff={target=id,previous=reportedProfile,expires=GetServerTime()+15}
end

local function cancelQueuedProfile()
    if queuedProfile and T.pending==queuedProfile and T.pendingQuiet then
        T.pending,T.pendingQuiet=nil,nil
        if T.UpdateProfileIndicator then T.UpdateProfileIndicator() end
    end
    queuedProfile=nil
end

local function observeProfile(reported)
    local char=T.char
    local handoff=char.synapseHandoff
    if handoff and (type(handoff)~="table" or type(handoff.expires)~="number" or
        GetServerTime()>=handoff.expires or handoff.target~=char.active) then
        char.synapseHandoff=nil
        handoff=nil
    end
    if reported==reportedProfile then return end
    reportedProfile=reported
    if not reported then
        cancelQueuedProfile()
    elseif char.active~="off" and T.db.followSynapse~=false then
        local hold=handoff and reported~=handoff.target and (not handoff.previous or reported==handoff.previous)
        if hold then
            handoff.previous=reported
        else
            char.synapseHandoff=nil
            if (T.pending or char.active)~=reported then
                T.Select(reported,true)
                queuedProfile=T.pendingQuiet and T.pending or nil
            end
        end
    end
    if T.UpdateSynapseStatus then T.UpdateSynapseStatus() end
end

local function scan(explicit)
    if not T.char or not C_GamePad or not C_CVar or leaving then return end
    local p, v, np, nv, reported, keys = nil, nil, 0, 0, nil, false
    local standardID, previousMatches
    local previous=T.char.stickPreviousDevice or (pairing and pairing.previousDevice)
    if type(previous)~="table" then previous=nil end
    standardCount,previousMatches=0,0
    local combined=C_GamePad.GetCombinedDeviceID and C_GamePad.GetCombinedDeviceID()
    for _, id in ipairs(C_GamePad.GetAllDeviceIDs() or {}) do
        local r = id~=combined and C_GamePad.GetDeviceRawState(id)
        if previous and r and r.vendorID==previous.vendor and r.productID==previous.product then
            previousMatches=previousMatches+1
        end
        local kind = deviceKind(r)
        if kind == "physical" then p, np = id, np+1
        elseif kind == "corrected" then
            keys=r.productID==0x000b
            v, nv, reported = id, nv+1, keys and "wow" or synapseProfiles[r.productID]
        elseif standardPad(r) then
            standardID,standardCount=id,standardCount+1
        end
    end
    if previousMatches>1 then previous.shared=true end
    changingDevices=nil
    if pairing then
        if np~=1 or p~=pairing.source or nv~=0 or standardCount>1 or not gamepadEnabled()
            or (pairing.output and pairing.output~=standardID)
            or (not pairing.confirmed and (GetTime()>=pairing.deadline or not S.Profile() or T.char.active~="wow")) then
            cancelPairing()
        elseif standardID then
            pairing.output=standardID
            if pairing.confirmed then v,nv=standardID,1 end
        end
    end
    if v~=corrected or keys~=fourWay then fallback,silentSince,recovered=nil,nil,nil end
    if p ~= physical or v ~= corrected then suppressed = nil end
    physical, corrected, ambiguous = p, v, np > 1 or nv > 1
    fourWay=keys
    -- A keyboard-only Synapse keymap can remove the physical XInput interface.
    -- The unique helper pad still reports the active profile independently.
    local observed=not ambiguous and reported or nil
    local profileChanged=observed~=reportedProfile
    observeProfile(observed)
    local legacy=S.HasLegacyCompanion()
    if legacyVisible~=legacy then
        legacyVisible=legacy
        -- observeProfile already refreshed the editor when it received a preset.
        if not profileChanged and T.UpdateSynapseStatus then T.UpdateSynapseStatus() end
    end
    if InCombatLockdown() then return end
    failure = nil
    local outstanding=T.char.stickPendingReturn or retired
    if outstanding then
        local owner=T.char.stickOwner
        if owner and (outstanding==true or owner==outstanding) and not release(outstanding) then return end
        retired,T.char.stickPendingReturn=nil,nil
    end
    local profile, char, current = S.Profile(), T.char, selection()
    if char.stickOwner then
        -- A slot number can survive a disconnect and become another controller.
        local other = current~=0 and current~=physical and current~=corrected and C_GamePad.GetDeviceRawState(current)
        if (other and not deviceKind(other,current)) or
            (current~=char.stickOwner and deviceKind(C_GamePad.GetDeviceRawState(char.stickOwner),char.stickOwner)) then
            suppressed = true
            forgetSelection(char)
        elseif current==corrected then
            char.stickOwner = current
        end
    end
    if explicit then suppressed = nil end
    if ambiguous or (not physical and not fourWay) or not profile or not gamepadEnabled() then release(); return end
    local target = corrected
    if profile.stickCorrection == false or (fallback and physical) then target=physical end
    if not target then release(); return end
    if current == target or suppressed then return end
    local previous=current
    if not char.stickOwner and current~=0 and current~=physical then
        if not C_GamePad.GetDeviceRawState(current) then previous=0
        elseif not explicit then return end
    end
    if setSelection(target) then
        if not char.stickOwner then
            local state = previous~=0 and C_GamePad.GetDeviceRawState(previous)
            char.stickPrevious = previous
            if pairing and previous==pairing.previous then
                char.stickPreviousDevice=pairing.previousDevice
            else
                char.stickPreviousDevice = state and {vendor=state.vendorID, product=state.productID} or nil
            end
        end
        char.stickOwner = target
    end
end

function S.Scan(explicit)
    scan(explicit)
    if not T.char or InCombatLockdown() then return end
    local claim=S.ArrowMode(T.char.active,T.db[T.char.active])
    if claim and not watch and C_Timer and C_Timer.NewTicker then
        watch=C_Timer.NewTicker(.1,monitor)
    elseif not claim and watch then
        watch:Cancel(); watch=nil
        fallback,silentSince,recovered=nil,nil,nil
    end
    if claim~=lastClaim then
        local previous=lastClaim
        -- On first login, an ordinary controller uses the already installed plan.
        if (claim or previous) and T.SyncBindingOverrides then
            if T.SyncBindingOverrides() then
                lastClaim=claim
                T.PrepareCombatProfiles()
            end
        else
            lastClaim=claim
        end
    end
    publishPreference()
end

function T.SyncStickProfile()
    local profile = T.db[T.char.active]
    local move, preference = profile and profile.move, profile and profile.stickCorrection
    if lastProfile ~= T.char.active or lastMove ~= move or lastPreference ~= preference then
        lastProfile, lastMove, lastPreference = T.char.active, move, preference
        suppressed = nil
        S.Scan()
    end
end

function S.Choose(useCorrection)
    local p = S.Profile()
    if not p or InCombatLockdown() then return end
    p.stickCorrection = useCorrection
    fallback,silentSince,recovered=nil,nil,nil
    lastPreference = useCorrection
    S.Scan(true)
end

function S.HasLegacyCompanion()
    return corrected~=nil and not pairedID() and corrected~=retired and not changingDevices and not ambiguous
end

function S.PairState()
    if pairedID() then return "paired" end
    if pairing then return pairing.output and "ready" or "waiting" end
end

function S.Pair()
    if InCombatLockdown() then return "Pair your companion after combat." end
    if not S.Profile() or T.char.active~="wow" then return "Select the Analog preset and analogue stick movement first." end
    if not gamepadEnabled() or not C_CVar then return "Enable gamepad input in WoW first." end
    local priorPairing=pairing
    S.Scan()
    if priorPairing and not pairing then return "Pairing expired or the controllers changed. Turn off steering in Windows, then start pairing again." end
    if retired or T.char.stickPendingReturn then return "WoW is still restoring the previous controller. Try pairing again shortly." end
    if pairedID() then return "The Windows companion is already paired." end
    if not physical or ambiguous or corrected then return "Pair with one physical Tartarus in analogue mode and Windows steering off." end
    if not pairing then
        if standardCount~=0 then return "Turn off steering in Windows and disconnect other Xbox 360 controllers before pairing." end
        local previous=selection()
        local prior=previous~=0 and C_GamePad.GetDeviceRawState(previous)
        pairing={source=physical,deadline=GetTime()+60,previous=previous,previousDevice=prior and {vendor=prior.vendorID,product=prior.productID} or nil}
        return "Choose Enable steering in Windows within 60 seconds, then confirm in WoW with /tartarus pair."
    end
    if not pairing.output then return "Choose Enable steering in the Windows companion, then confirm." end
    -- WoW may have selected the newly attached pad before confirmation.
    if selection()==pairing.output and not T.char.stickOwner then
        T.char.stickOwner,T.char.stickPrevious,T.char.stickPreviousDevice=pairing.output,pairing.previous,pairing.previousDevice
    end
    pairing.confirmed=true
    S.Choose(true)
    return "Windows companion paired. "..S.Status()
end

function S.Unpair()
    if InCombatLockdown() then return "Unpair your companion after combat." end
    cancelPairing()
    S.Scan()
    return "Pairing cleared. Choose Disconnect steering in the Windows companion."
end

function S.Follow(on)
    T.db.followSynapse = on
    T.char.synapseHandoff=nil
    if on then reportedProfile = nil; S.Scan() else cancelQueuedProfile() end
    if T.UpdateSynapseStatus then T.UpdateSynapseStatus() end
end

function S.SyncStatus()
    if T.db.followSynapse == false then return "Following Synapse is off." end
    if reportedProfile then return "Synapse reports the " .. T.names[reportedProfile] .. " preset." end
    return "Waiting for the Tartarus profile from Synapse."
end

function S.NeedsProfileSync()
    return T.db.followSynapse ~= false and T.names[T.char.active] ~= nil
        and T.char.active ~= "off" and T.char.active ~= reportedProfile
end

local markerNames={"TartarusDeckLinkA","TartarusDeckLinkB","TartarusDeckLinkPulse"}
local profileWords={wow=1,sweetie=2,dpad=3}

local function markerWord(api,guid)
    local word=0
    for i,name in ipairs(markerNames) do
        if not api.DoesAddOnExist(name) then return nil end
        local state=api.GetAddOnEnableState(name,guid)
        if type(state)~="number" then return nil end
        if state>0 then word=word+2^(i-1) end
    end
    return word
end

local function bitEnabled(word,i)
    return math.floor(word/2^(i-1))%2==1
end

local function writeMarkers(id)
    local api=C_AddOns
    if not api or not api.DoesAddOnExist or not api.GetAddOnEnableState or not api.SaveAddOns
        or not api.EnableAddOn or not api.DisableAddOn or not UnitGUID or (AddonList and AddonList:IsShown()) then return end
    local guid=UnitGUID("player")
    if not guid or guid=="" then return end
    local read,before=pcall(markerWord,api,guid)
    if not read or before==nil then return end
    local target=profileWords[id]
    -- Complementing a repeated request creates a new file transition for the listener.
    if before==target then target=7-target end
    local attemptedSave=false
    local ok=pcall(function()
        for i,name in ipairs(markerNames) do
            local on=bitEnabled(target,i)
            if bitEnabled(before,i)~=on then
                local write=on and api.EnableAddOn or api.DisableAddOn
                write(name,guid)
            end
        end
        assert(markerWord(api,guid)==target)
        attemptedSave=true
        assert(api.SaveAddOns()~=false)
    end)
    if ok then return "live" end

    -- A setter may fail after an earlier bit changed. Restore every affected
    -- bit independently; never publish an incomplete word as a second request.
    for i,name in ipairs(markerNames) do
        local on=bitEnabled(before,i)
        if on~=bitEnabled(target,i) then
            local restore=on and api.EnableAddOn or api.DisableAddOn
            pcall(restore,name,guid)
        end
    end
    local restored,word=pcall(markerWord,api,guid)
    if not restored or word~=before then return "failed" end
    if attemptedSave then
        local saved,result=pcall(api.SaveAddOns)
        if not saved or result==false then return "failed" end
    end
end

function S.RequestProfile(id, onlyIfChanged)
    if not T.db or T.db.followSynapse == false or InCombatLockdown() then return false end
    if not profileWords[id] then return false end
    if onlyIfChanged and reportedProfile == id then return false end
    local sent=writeMarkers(id)
    if sent=="failed" then return false,sent end
    if sent=="live" then
        S.ExpectProfile(id)
        return true,sent
    end
    local old = type(TartarusDeckProfileRequest) == "string" and tonumber(TartarusDeckProfileRequest:match("^(%d+):")) or 0
    local request = ("%d:%s"):format(math.max(GetServerTime(), (old or 0)+1), id)
    TartarusDeckProfileRequest = request
    S.ExpectProfile(id)
    if C_Log and C_Log.LogMessage then
        pcall(C_Log.LogMessage, "TartarusDeckProfile/v1 " .. request)
    end
    -- Store user-selected profile metadata in the gamepad config for this unused private test ID.
    -- Blizzard owns the serialization. The active input devices' axis and button maps stay separate.
    if C_GamePad and C_GamePad.GetConfig and C_GamePad.SetConfig then
        pcall(function()
            local key = {vendorID=0x1209, productID=0x000A}
            local cfg = C_GamePad.GetConfig(key)
            if cfg and cfg.name ~= "Tartarus Deck profile link" then return end
            cfg = cfg or {configID=key, name="Tartarus Deck profile link", rawButtonMappings={}, rawAxisMappings={}, axisConfigs={}, stickConfigs={}}
            cfg.comment = "TartarusDeckProfile/" .. request
            C_GamePad.SetConfig(cfg)
            C_GamePad.ApplyConfigs()
        end)
    end
    return true,"saved"
end

local function selectedRoute()
    if not C_CVar or ambiguous or changingDevices then return end
    local id=selection()
    if (retired and id==retired) or (T.char and T.char.stickPendingReturn and id==T.char.stickOwner) then return end
    if corrected and id==corrected then return "corrected",id end
    if physical and id==physical then return "physical",id end
    if id==0 then return "combined",id end
    return "other",id
end

function S.Route()
    local route=selectedRoute()
    return route
end

function S.Status()
    if not S.Profile() then return "Select a profile with Analogue stick movement." end
    if not C_GamePad or (C_GamePad.IsEnabled and not C_GamePad.IsEnabled()) then return "Gamepad input is off in WoW." end
    if ambiguous then return "Multiple matching controllers are connected." end
    if pairing and not pairing.confirmed then
        return pairing.output and "New controller found. Confirm the companion you just enabled." or "Choose Enable steering in the Windows companion."
    end
    if not physical and not S.FourWay() then return "Waiting for the physical Tartarus V2 Pro." end
    if failure then return "WoW could not change the active controller." end
    local route=S.Route()
    if S.ArrowMode(T.char.active,S.Profile())=="keys" then return "Using 4-way movement keys. Waiting for corrected stick output." end
    if not corrected then
        if route=="physical" then return "Using the physical stick. Windows helper offline." end
        return "Physical stick connected. Waiting for the Windows helper."
    end
    if route=="corrected" and S.FourWay() then
        if published~="TartarusDeckFourWay/active" then return "Four-way controller connected. Waiting for the movement bindings." end
        return "Using calibrated 4-way movement."
    end
    if route=="corrected" then return "Using the corrected controller." end
    if route=="physical" then return "Using the physical stick." end
    if route=="combined" then return "WoW input: combined controllers." end
    return "WoW is using another controller selection."
end

-- Both devices use the standard Xbox mapping in Forever's GamePadConfig_Default.json.
-- Read before WoW's per-axis dead zones. SDL reports the upward raw Y direction as negative.
local function stick(id,kind)
    if id and not ambiguous and not changingDevices then
        local state = C_GamePad.GetDeviceRawState(id)
        local axes = deviceKind(state,id)==kind and state.rawAxes
        if axes and type(axes[1]) == "number" and type(axes[2]) == "number" then return axes[1], -axes[2] end
    end
end

function S.Physical() return stick(physical,"physical") end
function S.Corrected() return stick(corrected,"corrected") end

local diagonal=1/math.sqrt(2)
-- WoW's named PAD buttons have fixed indices. The button state and the
-- player's bindings can change each sample, so cache only the index.
local padIndices={}
local function padDown(buttons,binding)
    if not buttons or not C_GamePad.ButtonBindingToIndex then return end
    local index=padIndices[binding]
    if index==nil then
        index=C_GamePad.ButtonBindingToIndex(binding)
        padIndices[binding]=index
    end
    return index and buttons[index+1]
end

local function digitalPressed(key,binding,buttons)
    return ((IsKeyDown and IsKeyDown(key,true)) or padDown(buttons,binding)) and 1 or 0
end

local function hatButtons()
    if physical and C_GamePad.GetDeviceMappedState and C_GamePad.ButtonBindingToIndex then
        local state=C_GamePad.GetDeviceMappedState(physical)
        return state and state.buttons
    end
end
local function digitalDirection(withHat,buttons)
    if withHat and buttons==nil then buttons=hatButtons() end
    -- The companion combines the keyboard and the controller hat per direction.
    -- The same switch reported twice must count once, and opposite switches cancel.
    local x=digitalPressed("RIGHT","PADDRIGHT",buttons)-digitalPressed("LEFT","PADDLEFT",buttons)
    local y=digitalPressed("UP","PADDUP",buttons)-digitalPressed("DOWN","PADDDOWN",buttons)
    if x~=0 and y~=0 then return x*diagonal,y*diagonal end
    return x,y
end

-- Follow the Movement stick on WoW's selected device, including a combined or
-- external controller. A mapped, neutral stick is a valid sample after deadzone.
-- Only return readings from the selected endpoint if the mapped API is missing.
local movementNames={physical="Physical",corrected="Corrected",combined="Combined",other="Controller"}
local movementIndex
local function selectedStick(route,id)
    if route=="combined" then id=C_GamePad.GetCombinedDeviceID and C_GamePad.GetCombinedDeviceID() end
    if id and C_GamePad.GetDeviceMappedState and C_GamePad.StickIndexToConfigName then
        local state=C_GamePad.GetDeviceMappedState(id)
        local sticks=state and state.sticks
        if sticks then
            if not movementIndex or not sticks[movementIndex] then
                for i=1,state.stickCount or #sticks do
                    if C_GamePad.StickIndexToConfigName(i-1)=="Movement" then movementIndex=i; break end
                end
            end
            local v=sticks[movementIndex]
            if v and type(v.x)=="number" and type(v.y)=="number" then
                if v.len==0 then return 0,0,state.buttons end
                return v.x,v.y,state.buttons
            end
        end
    end
    if route=="physical" then return S.Physical() end
    if route=="corrected" then return S.Corrected() end
end

local function moves(key,dir)
    local chord=key
    if IsShiftKeyDown() then chord="SHIFT-"..chord end
    if IsControlKeyDown() then chord="CTRL-"..chord end
    if IsAltKeyDown() then chord="ALT-"..chord end
    local command=GetBindingAction(chord,true)
    if chord~=key and (not command or command=="") then command=GetBindingAction(key,true) end
    return command==movementCommands[dir] or (dir=="LEFT" and command=="TURNLEFT") or (dir=="RIGHT" and command=="TURNRIGHT")
end
local function boundArrow(key,pad,buttons)
    if IsKeyDown and IsKeyDown(key,true) and moves(key,key) then return 1 end
    return padDown(buttons,pad) and moves(pad,key) and 1 or 0
end

-- A selected virtual device can remain connected but silent. Restore the
-- four ordinary movement keys after sustained input with no matching output.
-- A centred stick is healthy. Switch back only after output and key release.
monitor=function()
    if leaving or InCombatLockdown() or not S.ArrowMode(T.char.active,T.db[T.char.active]) then silentSince=nil; return end
    local dx,dy=digitalDirection(true)
    local x,y=S.Corrected()
    local moving=x and x*x+y*y>.25
    if not moving and (dx~=0 or dy~=0) then
        x,y=selectedStick("corrected",corrected)
        moving=x and x*x+y*y>.25
    end
    if dx==0 and dy==0 then
        silentSince=nil
        if fallback and recovered and not moving then fallback,recovered=nil,nil; S.Scan() end
    elseif moving then
        silentSince=nil
        if fallback then recovered=true end
    elseif not fallback then
        local now=GetTime()
        silentSince=silentSince or now
        if now-silentSince>=.30 then fallback=true; S.Scan() end
    end
end

-- A four-way switch can move the character through ordinary keyboard bindings
-- while every controller Movement axis is centred. Report that observed direction
-- separately from a corrected sample. The saved calibration belongs to the bridge.
function S.MovementKeys(buttons)
    if not S.Profile() or T.char.active~="wow" or ambiguous then return end
    local x,y
    if S.FourWay() and T.DeckOverride and T.DeckOverride("UP")=="TARTARUSDECK_FOURWAY" then
        x,y=digitalDirection(true,buttons)
    else
        -- Stock four-way key output also works when the companion hasn't switched
        -- product yet. A key used for an ability must never become a HUD bearing.
        if buttons==nil then buttons=hatButtons() end
        x=boundArrow("RIGHT","PADDRIGHT",buttons)-boundArrow("LEFT","PADDLEFT",buttons)
        y=boundArrow("UP","PADDUP",buttons)-boundArrow("DOWN","PADDDOWN",buttons)
        if x~=0 and y~=0 then x,y=x*diagonal,y*diagonal end
    end
    if x~=0 or y~=0 then return x,y end
end

function S.ActiveMovement()
    local route,id=selectedRoute()
    if not route then return nil,nil,"Unavailable" end
    local x,y,buttons
    if gamepadEnabled() then x,y,buttons=selectedStick(route,id) end
    if route~="other" and (not x or x*x+y*y<=.01) then
        if route=="corrected" and S.FourWay() and gamepadEnabled() then
            -- Some four-way mappings expose the virtual left axes but no live
            -- Movement stick. A four-way report is full throw, far above drift.
            local cx,cy=S.Corrected()
            if cx and cx*cx+cy*cy>=.5 then return cx,cy,"4-way output" end
        end
        local dx,dy=S.MovementKeys(route=="physical" and buttons or nil)
        if dx then return dx,dy,"4-way input" end
    end
    return x,y,x and movementNames[route] or "Unavailable"
end

function S.Rotate(x, y, degrees)
    local radians = math.rad(degrees)
    local c, s = math.cos(radians), math.sin(radians)
    local cx, cy = x*c - y*s, x*s + y*c
    local scale = math.max(1, math.abs(cx), math.abs(cy))
    return cx/scale, cy/scale
end

function S.Angle(x, y)
    return math.deg(math.atan2(x, y))
end

-- In four-way mode Synapse emits direction keys in place of continuous axes.
-- Keep a calculated preview distinct from the corrected controller's real output.
function S.Directions(forHUD)
    local x,y=S.Physical()
    local ox,oy=S.Corrected()
    if not S.Profile() or T.char.active~="wow" or ambiguous then return x,y,ox,oy end
    local digital=S.FourWay()
    if not digital and ((x and x*x+y*y>.01) or (ox and ox*ox+oy*oy>.01)) then return x,y,ox,oy end
    if forHUD then
        local dx,dy
        if S.Route()~="other" then dx,dy=S.MovementKeys() end
        if dx then
            if not ox or ox*ox+oy*oy<=.01 then return dx,dy,dx,dy,"keys" end
            return dx,dy,ox,oy,"digital"
        end
        return x,y,ox,oy
    end
    local dx,dy=digitalDirection(digital)
    if digital then return dx,dy,ox,oy,"digital" end
    if dx~=0 or dy~=0 then
        local angle=S.LastRequest()
        local px,py
        if angle then px,py=S.Rotate(dx,dy,angle) end
        return dx,dy,px,py,"preview"
    end
    return x,y,ox,oy
end

function S.MeasuredOffset(x,y,ox,oy)
    if not x or not ox or x*x+y*y<=.25 or ox*ox+oy*oy<=.25 then return end
    return S.Angle(x*oy-y*ox,x*ox+y*oy)
end

function S.Observe(sample, x, y, dt)
    local len = math.sqrt(x*x + y*y)
    if not sample.centered then sample.centered = len < 0.25; return end
    if len < 0.55 then sample.x, sample.elapsed = nil, nil; return end
    x, y = x/len, y/len
    if not sample.x or sample.x*x + sample.y*y < 0.996194698 then
        sample.x, sample.y, sample.sumX, sample.sumY, sample.elapsed = x, y, 0, 0, 0
    end
    -- A single long frame must never count as a sustained hold.
    dt = math.min(dt, 0.06)
    sample.sumX, sample.sumY = sample.sumX+x*dt, sample.sumY+y*dt
    sample.elapsed = sample.elapsed + dt
    if sample.elapsed >= 0.55 then return S.Angle(sample.sumX, sample.sumY) end
end

function S.LastRequest()
    if type(TartarusDeckForwardRequest) ~= "string" then return end
    local seq, tenths = TartarusDeckForwardRequest:match("^(%d+):(%-?%d+)$")
    if tenths and math.abs(tonumber(tenths)) <= 1800 then return tonumber(tenths)/10, tonumber(seq) end
end

function S.Save(value)
    if not S.Profile() or InCombatLockdown() or not value or value ~= value or math.abs(value) > 180 then return false end
    local _, prior = S.LastRequest()
    local sequence = math.max(GetServerTime(), (prior or 0)+1)
    TartarusDeckForwardRequest = ("%d:%d"):format(sequence, math.floor(value*10+0.5))
    return true
end

local frame = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD","GAME_PAD_CONNECTED","GAME_PAD_DISCONNECTED","GAME_PAD_ACTIVE_CHANGED",
        "PLAYER_REGEN_ENABLED","CVAR_UPDATE","PLAYER_LOGOUT"}) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, name)
    if not T.char then return end
    if event == "PLAYER_LOGOUT" then
        leaving = true
        if C_GamePad and C_CVar then
            local char=T.char
            local owner=char.stickOwner
            if owner and selection()==owner then
                local public=pairedID() or retired
                local pendingReturn=char.stickPendingReturn or (public==owner and owner) or true
                if InCombatLockdown() or not release(pendingReturn) then
                    -- Only the owed restore survives reload. Pairing consent expires.
                    char.stickPendingReturn=pendingReturn
                    if type(char.stickPreviousDevice)=="table" and char.stickPreviousDevice.shared then
                        char.stickPrevious,char.stickPreviousDevice=0,nil
                    end
                else
                    char.stickPendingReturn=nil
                end
            else
                forgetSelection(char)
                char.stickPendingReturn=nil
            end
            publishPreference()
        end
        return
    end
    -- This event carries no device ID. Invalidate immediately so a replacement
    -- controller reusing the same numeric slot cannot inherit the pairing.
    if event=="GAME_PAD_CONNECTED" or event=="GAME_PAD_DISCONNECTED" then changingDevices=true end
    if event=="GAME_PAD_DISCONNECTED" then
        local previous=T.char.stickPreviousDevice
        -- These events carry no instance ID. If two indistinguishable devices
        -- were present, a surviving model in the same slot cannot prove identity.
        if type(previous)=="table" and previous.shared then T.char.stickPrevious,T.char.stickPreviousDevice=0,nil end
        cancelPairing()
    end
    if event=="CVAR_UPDATE" then
        local key=type(name)=="string" and name:lower():gsub("_","")
        if key~=cvar:lower() and key~="gamepadenable" then return end
    end
    if not pending then
        pending = true
        C_Timer.After(0.15, function() pending = false; S.Scan() end)
    end
end)

-- Switching Synapse modes can replace a virtual controller in the same WoW
-- device slot. Reconcile the product and handshake even when no hotplug fires.
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1,function()
        if not leaving and T.char and (T.db.followSynapse~=false or S.Profile() and not InCombatLockdown()) then S.Scan() end
    end)
end

SLASH_TARTARUSDECKANGLE1 = "/tangle"
SlashCmdList.TARTARUSDECKANGLE = function(input)
    local cmd = (input or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "on" or cmd == "off" then S.Choose(cmd == "on") else S.Scan() end
    T.Say(S.Status() .. "  /tartarus stick opens calibration.")
end

-- The Movement Face Angle tooltip defines two camera-relative targets while a
-- gamepad supplies movement: face camera-forward or face the movement vector.
-- Neither the player's world heading nor a centred stick gives the camera yaw.
local gamepadMovement={Physical=true,Corrected=true,Combined=true,Controller=true,["4-way output"]=true}
local function readable(value)
    return not issecretvalue or not issecretvalue(value)
end
local function finite(value)
    return readable(value) and type(value)=="number" and math.abs(value)<math.huge
end
local function setting(key)
    local get=C_CVar and C_CVar.GetCVar or GetCVar
    local value=get and get(key)
    if readable(value) then
        local number=tonumber(value)
        if number and math.abs(number)<math.huge then return number end
    end
end

local function readFacingPolicy()
    if setting("GamePadTankTurnSpeed")~=0 then return end
    local combat=UnitAffectingCombat("player")
    if not readable(combat) or type(combat)~="boolean" then return end
    if not combat then
        local glide= C_PlayerInfo.GetGlidingInfo()
        local swim,mount=IsSwimming("player"),IsMounted()
        if not readable(glide) or not readable(swim) or not readable(mount) then return end
        local overrideKey
        if glide then overrideKey="GamePadFaceMovementFreeFlying"
        elseif swim then overrideKey="GamePadFaceMovementSwimming" end
        if overrideKey then
            local enabled=setting(overrideKey)
            if enabled==nil then return end
            if enabled==1 then return 0,0 end
        end
        if mount and not glide then
            local enabled=setting("GamePadFaceMovementMount")
            if enabled==nil then return end
            if enabled==1 then return 0,0 end
        end
    end
    local angle=setting(combat and "GamePadFaceMovementMaxAngleCombat" or "GamePadFaceMovementMaxAngle")
    local backpedal=setting("GamePadBackPedalThreshold")
    if angle and angle>=0 and angle<=180 and backpedal and backpedal>=0 and backpedal<=1 then
        return angle,backpedal*backpedal
    end
end

local policyTime,faceAngle,backpedalSquared
function S.CameraFacingTarget(x,y,source)
    if not gamepadMovement[source] or not finite(x) or not finite(y) or (x==0 and y==0) then return end
    -- A left-button camera orbit can rotate the view independently of the
    -- movement policy. Suppress the target for the duration of that gesture.
    if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then return end
    local now=GetTime()
    if not policyTime or now<policyTime or now-policyTime>=.15 then
        policyTime=now
        local ok,angle,threshold=pcall(readFacingPolicy)
        faceAngle,backpedalSquared=ok and angle or nil,threshold
    end
    if faceAngle==nil then return end
    local strength=x*x+y*y
    if faceAngle==180 or (faceAngle~=0 and math.abs(S.Angle(x,y))<=faceAngle+1e-6)
        or (y<0 and strength<backpedalSquared) then return 0,1 end
    local length=math.sqrt(strength)
    return x/length,y/length
end
