local _,T=...
local watched=setmetatable({},{__mode="k"})
local macroCache={}
local events,pending
local slashNames={EQUIP="/equip",EQUIP_TO_SLOT="/equipslot",EQUIP_SET="/equipset",STOPMACRO="/stopmacro"}

local function public(v)
    return not issecretvalue or not issecretvalue(v)
end

local function setState(ref)
    local api=C_EquipmentSet
    if not api or not api.GetEquipmentSetInfo then return end
    local id=ref
    if type(ref)=="string" then
        if not api.GetEquipmentSetID then return end
        id=api.GetEquipmentSetID(ref)
    end
    if not public(id) or type(id)~="number" then return end
    local name,_,_,equipped,items=api.GetEquipmentSetInfo(id)
    if not public(name) or not public(equipped) or not public(items) or not name or items==0 then return end
    return equipped==true,name
end

local function equipCommand(op)
    if op=="/equip" or op=="/eq" or op=="/equipslot" or op=="/equipset" or op=="/stopmacro" then
        return op=="/eq" and "/equip" or op
    end
    -- WoW exposes localised slash aliases. Recognise only gear commands and
    -- stop conditions; never infer the effect of scripts, clicks or casts.
    for name,command in pairs(slashNames) do
        for i=1,8 do
            local alias=_G["SLASH_"..name..i]
            if not alias then break end
            if op==alias:lower() then return command end
        end
    end
end

local function readGearMacro(body)
    local gear={}
    for line in body:gmatch("[^\r\n]+") do
        line=line:match("^%s*(.-)%s*$")
        if line~="" and line:sub(1,1)~="#" then
            local op,arg=line:match("^(%S+)%s*(.*)$")
            op=equipCommand(op:lower())
            if not op then return end
            if op=="/stopmacro" and arg=="" then break end
            if op~="/stopmacro" then
                -- A condition guards a destination. Multiple alternative
                -- destinations do not describe a single equipment loadout.
                if arg:find(";",1,true) then return end
                while arg:sub(1,1)=="[" do
                    local rest=arg:match("^%b[]%s*(.*)$")
                    if not rest then return end
                    arg=rest
                end
                if arg=="" then return end
                if op=="/equipset" then
                    if gear.name and gear.name~=arg then return end
                    gear.name=arg
                else
                    local slot
                    if op=="/equipslot" then
                        slot,arg=arg:match("^(%d+)%s+(.+)$")
                        slot=tonumber(slot)
                        if not slot or slot<1 or slot>19 then return end
                    end
                    local item=tonumber(arg:match("^item:(%d+)") or arg:match("|Hitem:(%d+)") or arg:match("^(%d+)$")) or arg
                    gear[#gear+1]={item=item,slot=slot}
                end
            end
        end
    end
    if gear.name or #gear>0 then return gear end
end

local function macroGear(slot,id)
    if not GetMacroInfo then return end
    local label=C_ActionBar.GetActionText and C_ActionBar.GetActionText(slot)
    if not public(label) then return end
    local name,_,body=GetMacroInfo(id)
    if not public(name) or not public(body) then return end
    if label and label~="" and label~=name then
        local index=GetMacroIndexByName and GetMacroIndexByName(label)
        if not public(index) or not index or index<=0 then return end
        id=index
        name,_,body=GetMacroInfo(id)
        if not public(name) or name~=label or not public(body) then return end
    end
    if not name or type(body)~="string" then return end
    local cached=macroCache[id]
    if not cached or cached.body~=body then
        cached={body=body,gear=readGearMacro(body)}
        macroCache[id]=cached
    end
    return cached.gear,name
end

local function itemState(item,slot)
    if not C_Item then return end
    if not slot then
        if not C_Item.IsEquippableItem or not C_Item.IsEquippedItem then return end
        local wearable=C_Item.IsEquippableItem(item)
        if not public(wearable) or not wearable then return end
        local equipped=C_Item.IsEquippedItem(item)
        if public(equipped) then return equipped==true end
    elseif GetInventoryItemID then
        local wanted=type(item)=="number" and item or C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(item)
        if not public(wanted) or not wanted then return end
        local equipped=GetInventoryItemID("player",slot)
        if public(equipped) then return equipped==wanted end
    end
end

-- Return nil for unrecognised actions. Equipped always reflects WoW's set
-- state or the actual worn items, including changes made outside this addon.
function T.EquipmentState(slot)
    if not public(slot) or not slot then return end
    local kind,ref=GetActionInfo(slot)
    if not public(kind) or not public(ref) or ref==nil then return end
    if kind=="equipmentset" then return setState(ref) end
    if kind=="item" then
        local worn=itemState(ref)
        if worn~=nil then
            local name=C_Item.GetItemNameByID and C_Item.GetItemNameByID(ref)
            return worn,public(name) and name or nil
        end
    elseif kind=="macro" then
        local gear,name=macroGear(slot,ref)
        if not gear then return end
        local worn=true
        if gear.name then
            worn,name=setState(gear.name)
            if worn==nil then return end
        end
        for _,part in ipairs(gear) do
            local match=itemState(part.item,part.slot)
            if match==nil then return end
            worn=worn and match
        end
        return worn,name
    end
end

local function badge(host)
    local frame=CreateFrame("Frame",nil,host)
    frame:EnableMouse(false); frame:SetAllPoints(host)
    local edge=frame:CreateTexture(nil,"OVERLAY")
    edge:SetPoint("BOTTOMLEFT",2,1); edge:SetPoint("BOTTOMRIGHT",-2,1); edge:SetHeight(2)
    edge:SetColorTexture(.32,.96,.57)
    local disk=frame:CreateTexture(nil,"OVERLAY")
    disk:SetPoint("BOTTOMLEFT",2,2); disk:SetSize(13,13)
    disk:SetTexture("Interface\\AddOns\\TartarusDeck\\RoundButtonMask")
    disk:SetVertexColor(.045,.18,.105,.98)
    local tick=frame:CreateTexture(nil,"OVERLAY",nil,1)
    tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    tick:SetVertexColor(.48,1,.65); tick:SetSize(16,16); tick:SetPoint("CENTER",disk,"CENTER")
    frame:Hide()
    host.tartarusEquipped=frame
    return frame
end

local function showEquipped(host,equipped)
    local frame=host.tartarusEquipped
    if equipped then
        frame=frame or badge(host)
        if not InCombatLockdown() then
            local level=host:GetFrameLevel()+4
            if frame:GetFrameLevel()~=level then frame:SetFrameLevel(level) end
        end
        if not frame:IsShown() then frame:Show() end
    elseif frame and frame:IsShown() then
        frame:Hide()
    end
end

local function observe()
    if events then return end
    events=CreateFrame("Frame")
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","EQUIPMENT_SETS_CHANGED","EQUIPMENT_SWAP_FINISHED",
        "BAG_UPDATE_DELAYED","ITEM_DATA_LOAD_RESULT","UPDATE_MACROS","ACTIONBAR_SLOT_CHANGED","ACTIONBAR_PAGE_CHANGED",
        "UPDATE_SHAPESHIFT_FORM","UPDATE_BONUS_ACTIONBAR","UPDATE_OVERRIDE_ACTIONBAR","UPDATE_VEHICLE_ACTIONBAR"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent",function(_,event,changed)
        local queued=pending
        if queued==true then return end
        if event=="ACTIONBAR_SLOT_CHANGED" and public(changed) and type(changed)=="number" and changed>0 then
            pending=pending or {}
            pending[changed]=true
        else
            pending=true
        end
        if queued then return end
        C_Timer.After(0,function()
            local dirty=pending
            pending=nil
            -- A slot can appear on a native button, several panels and the editor.
            -- Resolve each slot against the current equipment once per event burst.
            local equippedBySlot={}
            for host,watch in pairs(watched) do
                local slot=watch.slot
                if watch.command then slot=T.Slot(watch.command) end
                if not public(slot) then slot=nil end
                if dirty==true or slot~=watch.slot or dirty[slot] then
                    watch.slot=slot
                    local equipped=false
                    if slot then
                        equipped=equippedBySlot[slot]
                        if equipped==nil then
                            equipped=T.EquipmentState(slot)==true
                            equippedBySlot[slot]=equipped
                        end
                    end
                    showEquipped(host,equipped)
                end
            end
            if T.RefreshEquipmentDetail then T.RefreshEquipmentDetail() end
        end)
    end)
end

function T.PaintEquipmentIndicator(host,slot,command)
    if not public(slot) or not slot then
        watched[host]=nil
        showEquipped(host,false)
        return
    end
    observe()
    local watch=watched[host] or {}
    watch.slot,watch.command=slot,command
    watched[host]=watch
    local equipped,name=T.EquipmentState(slot)
    showEquipped(host,equipped==true)
    return equipped,name
end
