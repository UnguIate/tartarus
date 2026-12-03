local _, T = ...

-- The stock manager supplies the preset layouts as well as account and character
-- layouts. C_EditMode.GetLayouts() alone omits presets but counts them in its indices.
local function manager()
    local m = EditModeManagerFrame
    if m and m.layoutInfo and m.GetActiveLayoutInfo and m:GetActiveLayoutInfo()
        and C_EditMode and C_EditMode.ConvertLayoutInfoToString and C_EditMode.ConvertStringToLayoutInfo then
        return m
    end
end

function T.CanSaveHUD()
    local m=manager()
    return m~=nil and not InCombatLockdown() and not m.overrideLayoutInfo and not m.layoutApplyInProgress
        and not T.editingBlizzard and not m:IsEditModeActive() and not m:HasActiveChanges()
end

-- Use a constant header so identical system positions compare equal after an
-- import, rename, or a switch between a builtin and a character-owned layout.
local function encode(info)
    if not info or type(info.systems) ~= "table" then return end
    return C_EditMode.ConvertLayoutInfoToString({
        layoutName = "Deck", layoutType = Enum.EditModeLayoutType.Character,
        systems = info.systems, interfaceStyle = info.interfaceStyle,
    })
end

local function chatWindowLimit()
    return Constants and Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatWindows or NUM_CHAT_WINDOWS or 0
end

local function undockedChat(id)
    local frame = _G["ChatFrame"..id]
    if not frame or frame==DEFAULT_CHAT_FRAME or frame.isTemporary or frame.isDocked then return end
    local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(id)
    -- A minimized floating window remains open in the settings. The underlying
    -- scrolling frame may currently be hidden.
    if name and name~="" and shown and not docked then return frame,name end
end

local function floatingChat()
    local windows = {}
    if not (GetChatWindowSavedPosition and GetChatWindowSavedDimensions and GetChatWindowInfo) then return windows end
    -- On Forever, ChatFrame1 is the EditMode ChatFrame system. Its dimensions
    -- and anchors already travel with the layout, including all its docked tabs.
    for id = 2, chatWindowLimit() do
        local frame,name = undockedChat(id)
        if frame then
            local point, x, y = GetChatWindowSavedPosition(id)
            local w, h = GetChatWindowSavedDimensions(id)
            if point and x and y and w and h and w > 0 and h > 0 then
                windows[id] = {name=name, point=point, x=x, y=y, width=w, height=h}
            end
        end
    end
    return windows
end

function T.CaptureSavedHUD()
    local m = manager()
    if not m then return nil, "WoW Edit Mode is unavailable. You can save the Deck panels on their own." end
    if not T.CanSaveHUD() then return nil, "Finish combat, close Edit Mode and wait for your regular HUD before saving." end
    local info = m:GetActiveLayoutInfo()
    local ok, encoded = pcall(encode, info)
    if not ok or type(encoded) ~= "string" or encoded == "" then
        return nil, "WoW could not export the current HUD. Save your changes in Edit Mode and try again."
    end
    return {data=encoded, name=info.layoutName or m:GetLayoutName(info), layoutType=info.layoutType,
        presetIndex=info.layoutType==Enum.EditModeLayoutType.Preset and info.layoutIndex or nil,
        interfaceStyle=info.interfaceStyle, chat=floatingChat()}
end

local function restoreChat(windows)
    if type(windows)~="table" or not (GetChatWindowInfo and SetChatWindowSavedPosition and SetChatWindowSavedDimensions and FCF_RestorePositionAndDimensions) then return end
    for id=2,chatWindowLimit() do
        local window=windows[id]
        local frame,name
        if type(window)=="table" then frame,name=undockedChat(id) end
        if frame and name==window.name and type(window.point)=="string" and type(window.x)=="number"
            and type(window.y)=="number" and type(window.width)=="number" and window.width>0 and type(window.height)=="number" and window.height>0 then
            SetChatWindowSavedPosition(id, window.point, window.x, window.y)
            SetChatWindowSavedDimensions(id, window.width, window.height)
            FCF_RestorePositionAndDimensions(frame)
        end
    end
end

local function sameName(a,b)
    if type(a)~="string" or type(b)~="string" then return false end
    if strcmputf8i then return strcmputf8i(a,b)==0 end
    return a:lower()==b:lower()
end

-- Blizzard's layout name box accepts 30 letters. Reserve room for the suffix
-- before truncating, so accented letters and other UTF-8 text stay intact.
local function availableName(m,layouts,wanted)
    if wanted~=nil then
        if type(wanted)~="string" or wanted:find("[%c|]") then return end
        wanted=wanted:match("^%s*(.-)%s*$")
        if wanted=="" then return end
    end
    for i=1,#layouts+1 do
        local name
        if wanted then
            local suffix=i==1 and "" or " "..i
            local letters={}
            for ch in wanted:gmatch("[^\128-\191][\128-\191]*") do
                if #letters==30-#suffix then break end
                letters[#letters+1]=ch
            end
            name=table.concat(letters):gsub("%s+$","")..suffix
        else name="Deck "..i end
        if not C_EditMode.IsValidLayoutName(name) then return end
        local used=false
        for _,layout in ipairs(layouts) do
            if sameName(layout.layoutName or m:GetLayoutName(layout),name) then used=true;break end
        end
        if not used then return name end
    end
end

local function ownedByAnother(hud,layout)
    if layout.layoutType~=Enum.EditModeLayoutType.Character then return false end
    for _,saved in pairs(T.char.savedLayouts or {}) do
        if type(saved)=="table" and type(saved.hud)=="table" and saved.hud~=hud and saved.hud.ownedName==layout.layoutName then return true end
    end
    return false
end

-- The stock manager adds presets to the front of its UI list. GetLayouts
-- returns only the editable layouts, but SetActiveLayout and the change
-- notifications use indices which include those presets.
local function nativePresets(m)
    if not (C_EditMode.GetLayouts and C_EditMode.SaveLayouts and C_EditMode.SetActiveLayout
        and C_EditMode.OnLayoutAdded and C_EditMode.OnLayoutDeleted) then return end
    local presets={}
    for _,layout in ipairs(m:GetLayouts()) do
        if layout.layoutType~=Enum.EditModeLayoutType.Preset then break end
        presets[#presets+1]=layout
    end
    return presets
end

local function readLayouts(m,presets)
    if not presets then return m:GetLayouts(),m.layoutInfo.activeLayout end
    local saved=C_EditMode.GetLayouts()
    if not saved or type(saved.layouts)~="table" or type(saved.activeLayout)~="number" then
        error("WoW's Edit Mode layout list is unavailable.",0)
    end
    local all={unpack(presets)}
    for _,layout in ipairs(saved.layouts) do all[#all+1]=layout end
    return all,saved.activeLayout,saved
end

local function copyLayoutList(saved,layouts)
    -- Stock import/delete writes the preset-inclusive manager list. Preserve
    -- the same indices and metadata without capturing every live HUD frame.
    local copy={}
    for k,v in pairs(saved) do copy[k]=v end
    copy.layouts={unpack(layouts)}
    return copy
end

local function selectLayout(m,presets,index)
    if presets then C_EditMode.SetActiveLayout(index) else m:SelectLayout(index) end
end

function T.PlanSavedHUD(hud,duplicateName)
    local m = manager()
    if not m then return nil, "WoW Edit Mode is unavailable. Turn off Restore WoW HUD to load just the Deck panels." end
    local blocked="Finish combat, close Edit Mode and wait for your regular HUD before changing layouts."
    if not T.CanSaveHUD() then return nil,blocked end
    local importError="WoW could not import this HUD. Turn off Restore WoW HUD to load the Deck panels."
    if type(hud)~="table" or type(hud.data)~="string" or hud.data=="" then return nil,importError end
    local data=hud.data
    local ok,info=pcall(C_EditMode.ConvertStringToLayoutInfo,data)
    if not ok or type(info)~="table" or type(info.systems)~="table" or not next(info.systems) then return nil,importError end
    local mkb,character=Enum.InputDeviceInterfaceType.Mkb,Enum.EditModeLayoutType.Character
    local savedStyle=hud.interfaceStyle or info.interfaceStyle or mkb
    local canonical=encode(info)
    local presets=nativePresets(m)
    local function matches(candidate)
        if candidate and (candidate.interfaceStyle or mkb)==savedStyle then
            local encoded=encode(candidate)
            return encoded~=nil and (encoded==data or encoded==canonical)
        end
    end
    local function resolve()
        if manager()~=m or not T.CanSaveHUD() then return nil,nil,blocked end
        local expected=InputUtil and InputUtil.GetCurrentInterfaceStyle and InputUtil.GetCurrentInterfaceStyle()
        if expected and expected~=savedStyle then
            return nil,nil,"This HUD uses a different WoW interface style. Switch interface styles or turn off Restore WoW HUD."
        end
        local layouts,active=readLayouts(m,presets)
        if duplicateName==nil then
            local name=hud.ownedName or hud.name
            local kind=hud.ownedName and character or hud.layoutType
            for i,layout in ipairs(layouts) do
                local named=name and (layout.layoutName==name or (not hud.ownedName and m:GetLayoutName(layout)==name))
                local preset=not hud.ownedName and hud.presetIndex and layout.layoutType==Enum.EditModeLayoutType.Preset and layout.layoutIndex==hud.presetIndex
                if (named or preset) and (kind==nil or layout.layoutType==kind) and matches(layout)
                    and (hud.ownedName or not ownedByAnother(hud,layout)) then return i end
            end
            -- A clone has its own working copy. Never substitute an identical
            -- sibling if the user moved its buttons or deleted/renamed it.
            if not hud.ownedName then
                if matches(layouts[active]) and not ownedByAnother(hud,layouts[active]) then return active end
                for i,layout in ipairs(layouts) do
                    if not ownedByAnother(hud,layout) and matches(layout) then return i end
                end
            end
        end
        if m:AreLayoutsOfTypeMaxed(character) then
            return nil,nil,"WoW's character layouts are full. Free a slot in Edit Mode before creating this HUD."
        end
        local wanted=duplicateName
        if wanted==nil then wanted=hud.ownedName end
        local name=availableName(m,layouts,wanted)
        if not name then return nil,nil,"WoW cannot use this layout name. Choose a different name." end
        return nil,name
    end
    local _,_,err=resolve()
    if err then return nil,err end
    return function()
        -- The caller can switch Deck presets between planning and applying.
        -- Recheck indices, occupancy, and the name before the first write.
        local index,name,reason=resolve()
        if reason then error(reason,0) end
        local beforeList,beforeIndex,saved=readLayouts(m,presets)
        local before=beforeList[beforeIndex]
        if not before then error("WoW could not read your active Edit Mode layout.",0) end
        local oldName,oldType,oldData=before.layoutName,before.layoutType,encode(before)
        local oldCount=#beforeList
        local oldChat=floatingChat()
        local stockChange=name or index~=beforeIndex
        local chatStarted=false
        local action="select the requested HUD"
        local function change()
            -- Give Blizzard its buttons while it rebuilds the selected grid.
            -- Deck reacquires them with the new stock anchors after readback.
            if stockChange then T.ReleaseNative() end
            if name then
                action="create the character HUD '"..name.."'"
                local fresh=C_EditMode.ConvertStringToLayoutInfo(data)
                if not fresh then error("WoW rejected the saved layout data.",0) end
                fresh.interfaceStyle=fresh.interfaceStyle or hud.interfaceStyle
                if presets then
                    local updated=copyLayoutList(saved,beforeList)
                    fresh.layoutType,fresh.layoutName=character,name
                    table.insert(updated.layouts,fresh)
                    C_EditMode.SaveLayouts(updated)
                    C_EditMode.OnLayoutAdded(#updated.layouts,true,true)
                else
                    m:MakeNewLayout(fresh,character,name,true)
                end
            elseif index~=beforeIndex then
                selectLayout(m,presets,index)
            end
            -- EDIT_MODE_LAYOUTS_UPDATED is synchronous. Verify both identity
            -- and contents before restoring chat or returning the new name.
            local after,activeIndex=readLayouts(m,presets)
            local active=after[activeIndex]
            if name then
                if not active or active.layoutName~=name or active.layoutType~=character or #after~=oldCount+1 then
                    error("WoW did not activate the new character layout.",0)
                end
            elseif activeIndex~=index then error("WoW kept a different layout active.",0) end
            if not matches(active) then error("The active HUD positions differ from the saved layout.",0) end
            if presets and (m.layoutApplyInProgress or m.layoutInfo.activeLayout~=activeIndex) then
                error("WoW saved the layout but did not finish applying it to the screen.",0)
            end
            action="restore the floating chat positions"
            chatStarted=true
            restoreChat(hud.chat)
            if stockChange then action="restore your Deck panels";T.Refresh() end
            return active.layoutName or m:GetLayoutName(active)
        end
        local function rollback()
            if not T.CanSaveHUD() then return false end
            if stockChange then T.ReleaseNative() end
            local oldIndex,added
            local layouts,activeIndex,current=readLayouts(m,presets)
            for i,layout in ipairs(layouts) do
                if layout.layoutName==oldName and layout.layoutType==oldType and encode(layout)==oldData then oldIndex=i end
                if name and layout.layoutName==name and layout.layoutType==character and matches(layout) then added=i end
            end
            if not oldIndex then return false end
            if activeIndex~=oldIndex then
                selectLayout(m,presets,oldIndex)
                layouts,activeIndex,current=readLayouts(m,presets)
                if activeIndex~=oldIndex then return false end
            end
            -- The candidate name was free immediately before the import.
            -- Only remove the single new slot when its type, name and contents
            -- all match our request and the previous layout is active again.
            if name and #layouts~=oldCount then
                if not added or #layouts~=oldCount+1 then return false end
                if presets then
                    local updated=copyLayoutList(current,layouts)
                    table.remove(updated.layouts,added)
                    C_EditMode.SaveLayouts(updated)
                    C_EditMode.OnLayoutDeleted(added)
                else m:DeleteLayout(added) end
                local remaining=readLayouts(m,presets)
                if #remaining~=oldCount then return false end
            end
            if m.layoutInfo.activeLayout~=oldIndex or m.layoutApplyInProgress then return false end
            if chatStarted then restoreChat(oldChat) end
            return true
        end
        local applied,actual=pcall(change)
        if applied and actual then return actual end
        local safe,restored=pcall(rollback)
        local deckRestored=not stockChange or pcall(T.Refresh)
        local message="WoW could not "..action.."."
        if not applied and type(actual)=="string" then message=message.." "..actual end
        if not safe or not restored or not deckRestored then message=message.." Check Edit Mode and chat before retrying." end
        error(message,0)
    end
end
