local _, T = ...

local function isPole(id)
    if type(id) ~= "number" or id <= 0 or not C_Item or not C_Item.GetItemInfoInstant then return false end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
    return class == Enum.ItemClass.Weapon and subclass == Enum.ItemWeaponSubclass.Fishingpole
end

function T.FishingChoices()
    local choices, seen = {}, {}
    local sets = C_EquipmentSet
    if sets and sets.GetEquipmentSetIDs and sets.PickupEquipmentSet then
        for _, id in ipairs(sets.GetEquipmentSetIDs() or {}) do
            local name = sets.GetEquipmentSetInfo(id)
            if name then
                local items = sets.GetItemIDs and sets.GetItemIDs(id)
                local ignored = sets.GetIgnoredSlots and sets.GetIgnoredSlots(id)
                local pole = items and not (ignored and ignored[16]) and isPole(items[16])
                local fishing = pole or name:lower() == "fishing"
                choices[#choices+1] = {kind="equipmentset", id=id, name=name, priority=fishing and 1 or 3}
            end
        end
    end
    local function addPole(id)
        if not id or seen[id] then return end
        seen[id] = true
        if isPole(id) then
            local name = C_Item.GetItemNameByID(id)
            choices[#choices+1] = {kind="item", id=id, name=name or ("Fishing pole #"..id), priority=2}
        end
    end
    if C_Item and C_Item.PickupItem then
        if GetInventoryItemID then addPole(GetInventoryItemID("player",16)) end
        if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID then
            local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
            for bag=0,last do
                for cell=1,C_Container.GetContainerNumSlots(bag) do
                    addPole(C_Container.GetContainerItemID(bag,cell))
                end
            end
        end
    end
    table.sort(choices,function(a,b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return choices
end

function T.MouseFishingTarget(index)
    local _, _, command = T.MouseSlot(index,T.char.mouseColumns)
    return {index=index, profile=T.char.active, command=command, slot=T.Slot(command)}
end

local function matches(choice, kind, id)
    if kind ~= choice.kind then return false end
    if kind == "equipmentset" and id == choice.name then return true end
    return tonumber(id) == choice.id
end

-- Only a user click calls this, with the inventory choice and native mouse slot seen in the menu.
function T.PlaceFishingAction(target, choice)
    if InCombatLockdown() then return nil, "Set up fishing after combat." end
    local current = T.MouseFishingTarget(target.index)
    if not target.slot or current.profile ~= target.profile or current.command ~= target.command or current.slot ~= target.slot then
        return nil, "The mouse slot changed. Select it again."
    end
    if not GetCursorInfo or not PlaceAction or not ClearCursor then return nil, "WoW action placement is unavailable." end
    if GetCursorInfo() then return nil, "Clear your cursor, then choose your fishing gear again." end
    if C_ActionBar.HasAction(target.slot) or GetActionInfo(target.slot) then return nil, "That slot is occupied. Choose an empty mouse button." end

    local available = false
    for _, live in ipairs(T.FishingChoices()) do
        if live.kind == choice.kind and live.id == choice.id and (choice.kind == "item" or live.name == choice.name) then
            available = true
            break
        end
    end
    if not available then return nil, "That gear is no longer available. Open Fishing gear again." end

    local pickup = choice.kind == "item" and C_Item.PickupItem or C_EquipmentSet.PickupEquipmentSet
    local ok = pcall(pickup,choice.id)
    if not ok or not matches(choice,GetCursorInfo()) then
        if GetCursorInfo() then ClearCursor() end
        return nil, "WoW could not pick up the selected gear action."
    end
    if C_ActionBar.HasAction(target.slot) or GetActionInfo(target.slot) then
        ClearCursor()
        return nil, "That slot is occupied. Choose an empty mouse button."
    end
    ok = pcall(PlaceAction,target.slot)
    if matches(choice,GetCursorInfo()) then ClearCursor() end
    if not ok or not matches(choice,GetActionInfo(target.slot)) then return nil, "WoW could not confirm the gear action in that slot." end
    return true
end
