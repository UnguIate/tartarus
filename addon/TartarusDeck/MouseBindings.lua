local _, T = ...

local function keysFor(command, context)
    return {GetBindingKey(command, nil, context)}
end

function T.MouseBindings(index)
    local _, _, command = T.MouseSlot(index, T.char.mouseColumns)
    local context = C_KeyBindings.GetBindingContextForAction(command)
    return keysFor(command, context), command, context
end

function T.MouseKeyName(chord, compact)
    if not chord then return "Unbound" end
    local label = GetBindingText(chord, compact and 1 or nil)
    return label and label ~= "" and label or chord
end

local actionTypes={spell="Spell",macro="Macro",item="Item",equipmentset="Equipment set",
    flyout="Flyout",companion="Companion",summonpet="Pet",summonmount="Mount"}

function T.MouseActionDescription(slot)
    if not slot or not C_ActionBar.HasAction(slot) then return "Empty action slot" end
    local kind=GetActionInfo(slot)
    local name=T.SlotName(slot)
    if not name and C_TooltipInfo and C_TooltipInfo.GetAction then
        local tip=C_TooltipInfo.GetAction(slot)
        local line=tip and tip.lines and tip.lines[1]
        local text=line and line.leftText
        if not (issecretvalue and issecretvalue(text)) and type(text)=="string" then name=text end
    end
    local label=actionTypes[kind]
    if name and name~="" then return label and (label.." · "..name) or name end
    return label or "Occupied action slot"
end

local function owner(chord, overrides, context)
    local command = GetBindingAction(chord, overrides, context)
    if command and command ~= "" and command ~= "NONE" then return command end
end

function T.MouseOwners(chord, context)
    local saved = owner(chord, false, context)
    local active = owner(chord, true, context)
    return saved, (active ~= saved and active or nil) or T.DeckOverride(chord)
end

local function sameKeys(a, b)
    if #a ~= #b then return false end
    for i, key in ipairs(a) do if b[i] ~= key then return false end end
    return true
end

-- Preserve the slot's primary hotkey and any additional bindings WoW returns.
local function writeKeys(command, context, wanted)
    local current = keysFor(command, context)
    local prefix = 0
    while current[prefix+1] and current[prefix+1] == wanted[prefix+1] do prefix = prefix+1 end
    for i = #current, prefix+1, -1 do
        SetBinding(current[i], nil, context)
        if owner(current[i], false, context) == command then return false end
    end
    for i = prefix+1, #wanted do
        if not SetBinding(wanted[i], command, context) then return false end
    end
    return sameKeys(keysFor(command, context), wanted)
end

function T.EditMouseBinding(index, old, chord, expectedOwner, bindingSet)
    if InCombatLockdown() then return nil, "Edit mouse bindings after combat." end
    if bindingSet ~= GetCurrentBindingSet() then return nil, "The WoW binding set changed. Reopen this binding." end
    local original, command, context = T.MouseBindings(index)
    local wanted, found = {}, false
    for _, key in ipairs(original) do
        if key == old then
            found = true
            if chord then wanted[#wanted+1] = chord end
        else wanted[#wanted+1] = key end
    end
    if old and not found then return nil, "This binding changed. Select it again." end
    if not old and not chord then return nil, "Press the input to bind." end
    if chord == old then return true end
    local displaced, previous
    if chord then
        displaced = owner(chord, false, context)
        if displaced ~= expectedOwner then return nil, "That input's binding changed. Press it again to review." end
        if displaced == command then return nil, "That input is already bound to this slot." end
        if displaced then previous = keysFor(displaced, context) end
        if not old then wanted[#wanted+1] = chord end
    end

    local saving = false
    local function commit()
        if not writeKeys(command, context, wanted) then return false end
        if not T.SyncBindingOverrides() then return false end
        saving = true
        return SaveBindings(bindingSet) ~= false
    end
    local ok, applied = pcall(commit)
    if ok and applied then return true end
    local function restore()
        local restored = writeKeys(command, context, original)
        if displaced then restored = writeKeys(displaced, context, previous) and restored end
        restored = T.SyncBindingOverrides() and restored
        if saving and restored then restored = SaveBindings(bindingSet) ~= false end
        return restored
    end
    local recovered, restored = pcall(restore)
    return nil, recovered and restored and "WoW declined the edit. The previous bindings are restored."
        or "WoW could not restore every binding. Review this slot in WoW's Keybindings."
end
