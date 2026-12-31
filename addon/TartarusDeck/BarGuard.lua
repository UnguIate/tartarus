local _, T = ...

-- Native action slots belong to WoW. Keep a separate, explicitly approved
-- baseline per character and talent group, independent of Deck presets.
local groups = {"Primary", "Secondary"}
local entered, generation, settleAt, pendingCombat = false, 0, 0, false
local expectedGroup
local changed, watchAfter = nil, 0
local frame = CreateFrame("Frame")

local function public(value)
    return not issecretvalue or not issecretvalue(value)
end

local function identity()
    if not T.char or not UnitGUID then return end
    local guid = UnitGUID("player")
    local get = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup or GetActiveTalentGroup
    if not get or not public(guid) or not guid then return end
    local ok, group = pcall(get)
    if not ok or not public(group) or (group ~= 1 and group ~= 2) then return end
    if expectedGroup and group ~= expectedGroup then return end
    local store = T.char.barGuard
    if store and (store.version ~= 1 or store.owner ~= guid) then return end
    return group, store, guid
end

local function size(snapshot)
    local n = 0
    if snapshot then for _ in pairs(snapshot) do n = n + 1 end end
    return n
end

function T.BarGuardStatus()
    local group, store = identity()
    if not group then return "Action bars · Waiting for talents", false, false end
    local snapshot = store and store.groups[group]
    local auto = store and not store.paused or false
    local label = snapshot and (size(snapshot).." saved") or "No save"
    return groups[group].." · "..label.." · Auto "..(auto and "on" or "off"), snapshot ~= nil, auto
end

-- Do not follow the currently visible stance or temporary vehicle/possess
-- page. Forever Warriors use the three bonus pages after the six base pages.
local function slots()
    local _, class = UnitClass("player")
    if not class then return end
    local pages = {1,3,4,5,6,13,14,15}
    if class == "WARRIOR" then
        for page=7,9 do pages[#pages+1] = page end
    end
    local list = {}
    for _, page in ipairs(pages) do
        for button=1,12 do list[#list+1] = (page-1)*12 + button end
    end
    return list
end

local function ready()
    if not entered or GetTime() < settleAt then return "Wait for the new bars to settle." end
    if InCombatLockdown() then return "Wait until combat ends." end
    if T.editingBlizzard then return "Close Edit Mode first." end
    if not GetCursorInfo or GetCursorInfo() then return "Clear your cursor first." end
    for _, field in ipairs({"HasVehicleActionBar","HasOverrideActionBar","HasTempShapeshiftActionBar","IsPossessBarVisible"}) do
        local test = C_ActionBar and C_ActionBar[field]
        if test then
            local ok, temporary = pcall(test)
            if not ok or not public(temporary) or temporary then return "Wait for your regular action bars." end
        end
    end
end

local function hasAction(slot)
    local check = C_ActionBar and C_ActionBar.HasAction or HasAction
    if not check then return true end -- never assume an unreadable slot is empty
    local present = check(slot)
    return not public(present) or present or GetActionInfo(slot) ~= nil
end

local function macroIndex(name)
    if not name or not GetNumMacros or not GetMacroInfo then return end
    local account, character = GetNumMacros()
    local limit = Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS or 120
    local found
    for i=1,account+character do
        local index = i <= account and i or limit+i-account
        if GetMacroInfo(index) == name then
            if found then return end -- do not guess between duplicate names
            found = index
        end
    end
    return found
end

local function action(slot)
    local kind, id, sub = GetActionInfo(slot)
    if not public(kind) or not public(id) or not public(sub) then return false end
    if not kind then
        if hasAction(slot) then return false end
        return nil
    end
    if kind == "macro" then
        -- A spell macro can return the spell ID instead of the macro index.
        local name = C_ActionBar and C_ActionBar.GetActionText and C_ActionBar.GetActionText(slot)
        if not public(name) then return false end
        if (not name or name == "") and not sub and GetMacroInfo and id then name = GetMacroInfo(id) end
        if name and name ~= "" then return {kind=kind, name=name} end
    elseif kind == "equipmentset" then
        local name = id
        if type(id) == "number" and C_EquipmentSet then name = C_EquipmentSet.GetEquipmentSetInfo(id) end
        if type(name) == "string" then return {kind=kind, name=name} end
    elseif (kind == "spell" or kind == "item") and type(id) == "number" and id > 0 then
        local name
        if kind == "spell" and C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(id) end
        if kind == "item" and C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(id) end
        if not public(name) then return false end
        return {kind=kind, id=id, name=name}
    end
    return false -- unsupported, still occupied
end

local function same(a,b)
    if not a or not b then return a == b end
    if a.kind ~= b.kind then return false end
    if a.id and b.id then return a.id == b.id end
    return a.name and a.name == b.name
end

local function scan()
    local list = slots()
    if not list then return end
    local bars, skipped = {}, 0
    for _, slot in ipairs(list) do
        local a = action(slot)
        if a == false then skipped = skipped + 1 end
        bars[slot] = a
    end
    return bars, skipped
end

local function unchanged(a,b)
    if not a or not b then return false end
    for slot,v in pairs(a) do if not same(v,b[slot]) then return false end end
    for slot in pairs(b) do if a[slot] == nil then return false end end
    return true
end

local function resolve(a)
    if a.kind == "spell" then
        local id = a.id
        if not id and a.name and C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(a.name)
            if info and info.name == a.name then id = info.spellID end
        end
        local known = C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
        if id and known and known(id) then return C_Spell and C_Spell.PickupSpell or PickupSpell, id end
    elseif a.kind == "item" and C_Item then
        local count = C_Item.GetItemCount or GetItemCount
        local id = a.id
        if not id and a.name and C_Item.GetItemInfoInstant and C_Item.GetItemNameByID then
            id = C_Item.GetItemInfoInstant(a.name)
            if not id or C_Item.GetItemNameByID(id) ~= a.name then return end
        end
        if id and count and (count(id) or 0) > 0 then return C_Item.PickupItem, id end
    elseif a.kind == "macro" then
        return PickupMacro, macroIndex(a.name)
    elseif a.kind == "equipmentset" and C_EquipmentSet and C_EquipmentSet.GetEquipmentSetID then
        local id = C_EquipmentSet.GetEquipmentSetID(a.name)
        if id and C_EquipmentSet.GetEquipmentSetInfo(id) == a.name then return C_EquipmentSet.PickupEquipmentSet,id end
    end
end

local function current(group, store, serial)
    local active, owner = identity()
    return entered and serial == generation and group == active and store == owner and not InCombatLockdown()
end

-- No PickupAction, casts, equipment changes or binding writes. Only place
-- an identified cursor payload into a slot still empty immediately before use.
local function fill(slot, a, group, store, serial)
    local pickup, id = resolve(a)
    if not pickup or not id or not PlaceAction or not ClearCursor or ready()
        or not current(group,store,serial) or hasAction(slot) then return false end
    local function ours()
        local kind, ref, _, spell = GetCursorInfo()
        if kind ~= a.kind then return false end
        if kind == "spell" then return spell == id end
        return ref == id or (kind == "equipmentset" and ref == a.name)
    end
    local picked = pcall(pickup,id)
    if not ours() then return false end
    local ok, placed = pcall(function()
        if not picked or not current(group,store,serial) or hasAction(slot) or not ours() then return false end
        PlaceAction(slot)
        return same(a,action(slot))
    end)
    if ours() then ClearCursor() end
    return ok and placed
end

local function compare(snapshot, bars)
    local missing, conflicts, matched = {}, 0, 0
    for _,slot in ipairs(slots()) do
        local saved = snapshot[slot]
        if saved then
            if bars[slot] == nil then missing[#missing+1] = slot
            elseif same(saved,bars[slot]) then matched = matched + 1
            else conflicts = conflicts + 1 end
        end
    end
    return missing, conflicts, matched
end

local function restore(group, store, bars, mode)
    local snapshot = store.groups[group]
    local gaps, conflicts, matches = compare(snapshot,bars)
    local auto = mode == "auto"
    local label = groups[group].." bars · "
    if mode == "check" then
        return label..#gaps.." missing, "..conflicts.." different, "..matches.." matched."
    end
    if auto and (matches == 0 or conflicts > matches) then
        return label.."Too few matching actions for automatic repair. Check your spec and use /tdbars restore."
    end
    if auto and #gaps == 0 then return end
    local filled, serial = 0, generation
    for _,slot in ipairs(gaps) do
        if not current(group,store,serial) or (auto and store.paused) or GetCursorInfo() then break end
        local ok, success = pcall(fill,slot,snapshot[slot],group,store,serial)
        if ok and success then filled = filled + 1 end
    end
    local result = label.."Restored "..filled.." of "..#gaps.." missing actions."
    if conflicts > 0 then result = result.." Left "..conflicts.." changed slots alone." end
    if filled < #gaps then result = result.." Check the remaining slots or retry /tdbars restore." end
    return result
end

local function command(cmd)
    local group, store, guid = identity()
    if cmd == "" or cmd == "status" then
        return T.BarGuardStatus()..". /tdbars save, check, restore, replace, undo, on or off."
    end
    if not group then return "Wait for WoW to identify your character and talent group." end
    if cmd == "off" or cmd == "on" then
        if not store then return "Save bars first with /tdbars save." end
        store.paused = cmd == "off"
        return "Automatic bar recovery "..(store.paused and "off." or "on.")
    end
    local reason = ready()
    if reason then return reason end
    local snapshot = store and store.groups[group]
    if cmd == "undo" then
        if not store or not store.previous or not store.previous[group] then return "No previous save for this group." end
        store.groups[group], store.previous[group] = store.previous[group], snapshot
        return groups[group].." · Reverted the saved copy. Use /tdbars restore to fill missing slots."
    end
    if cmd == "save" and snapshot then return "Already protected. Use /tdbars replace to approve the current bars." end
    if cmd ~= "save" and cmd ~= "replace" and cmd ~= "check" and cmd ~= "restore" then
        return "Use /tdbars for the list of commands."
    end
    local bars, skipped = scan()
    if not bars then return "Wait until your action bars have loaded." end
    if cmd == "save" or cmd == "replace" then
        local saved = {}
        for slot,a in pairs(bars) do if a then saved[slot] = a end end
        if not next(saved) then return "No supported actions found. Your saved bars are unchanged." end
        if not store then store = {version=1, owner=guid, groups={}} end
        store.previous = store.previous or {}
        store.previous[group], store.groups[group] = snapshot, saved
        T.char.barGuard = store
        local msg = groups[group].." · Saved "..size(saved).." actions."
        if skipped > 0 then msg = msg.." Skipped "..skipped.." unsupported slots." end
        return msg..(store.paused and " Auto recovery remains off." or " Auto recovery on.").." /reload to keep this save on disk."
    end
    if not snapshot then return "No saved bars for "..groups[group]..". Use /tdbars save when ready." end
    return restore(group,store,bars,cmd)
end

function T.BarGuardCommand(cmd)
    local ok, text = pcall(command,(cmd or ""):lower():match("^%s*(.-)%s*$"))
    if not ok then text = "WoW could not read or place an action. Check your bars and try again out of combat." end
    T.Say(text)
    return text
end

if SlashCmdList then
    SLASH_TARTARUSBARGUARD1 = "/tdbars"
    SlashCmdList.TARTARUSBARGUARD = T.BarGuardCommand
end

-- Two matching reads after each transition. Never promote live data on an
-- event, and never use a single action slot edit as a reason to restore.
local function schedule()
    generation = generation + 1
    local serial, prior, priorGroup = generation
    changed = nil
    pendingCombat = false
    settleAt = GetTime and GetTime()+2 or 0
    watchAfter = settleAt+5
    if not T.char or not T.char.barGuard or T.char.barGuard.paused then return end
    local attempts = 0
    local function check()
        if serial ~= generation or not entered then return end
        if InCombatLockdown() then pendingCombat = true; return end
        attempts = attempts + 1
        local group, store = identity()
        if store and (store.paused or not store.groups[group]) then return end
        if group and store and not ready() then
            local ok, bars = pcall(scan)
            if ok and bars and next(bars) then
                if group == priorGroup and unchanged(prior,bars) then
                    local success, message = pcall(restore,group,store,bars,"auto")
                    if not success then T.Say("Automatic bar recovery stopped. Check /tdbars status.")
                    elseif message then T.Say(message) end
                    return
                end
                prior, priorGroup = bars, group
            else prior = nil end
        else prior = nil end
        if attempts < 6 then C_Timer.After(1,check) end
    end
    C_Timer.After(2,check)
end

-- Some wipes occur well after a loading screen. Watch for a short burst
-- of distinct lost spells. Ignore item use, single edits and cursor drags.
-- A zero slot is a general refresh, not evidence of three separate losses.
local function changedSlot(slot)
    if not entered or not T.char or not T.char.barGuard or T.char.barGuard.paused
        or not public(slot) or not slot or slot == 0 or GetTime() < watchAfter
        or InCombatLockdown() or T.editingBlizzard or GetCursorInfo() then return end
    local group, store = identity()
    local saved = store and store.groups[group]
    if not saved or not saved[slot] or saved[slot].kind ~= "spell" or hasAction(slot) then return end
    if not changed then
        local batch, serial = {}, generation
        changed = batch
        C_Timer.After(0.8,function()
            if changed ~= batch then return end
            changed = nil
            if size(batch) < 3 or not current(group,store,serial) or store.paused or ready() then return end
            local lost = 0
            for s in pairs(batch) do if not hasAction(s) then lost = lost+1 end end
            if lost >= 3 then schedule() end
        end)
    end
    changed[slot] = true
end

frame:SetScript("OnEvent",function(_,event,group)
    if event == "ACTIONBAR_SLOT_CHANGED" then
        changedSlot(group)
    elseif event == "PLAYER_LEAVING_WORLD" then
        entered, pendingCombat, generation = false, false, generation+1
    elseif event == "PLAYER_ENTERING_WORLD" then
        frame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
        expectedGroup = nil
        entered = true
        schedule()
    elseif entered and event == "ACTIVE_TALENT_GROUP_CHANGED" then
        expectedGroup = (group == 1 or group == 2) and group or nil
        schedule()
    elseif entered and event == "PLAYER_REGEN_ENABLED" and pendingCombat then
        schedule()
    end
end)
for _, event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","ACTIVE_TALENT_GROUP_CHANGED","PLAYER_REGEN_ENABLED"}) do
    frame:RegisterEvent(event)
end
