local _, T = ...

T.profiles = { "wow", "sweetie", "dpad" }
T.names = { wow = "Analog", sweetie = "ESDF", dpad = "WASD", off = "Off" }
T.profileLabels = {wow="Analog preset", sweetie="ESDF preset", dpad="WASD preset", off="Off"}
T.layers = { "Base", "Shift", "Ctrl", "Alt" }
T.padModifiers = {"Shift", "Ctrl", "Alt"}
T.layerNames = { Base = "Native", Shift = "Shift", Ctrl = "Ctrl", Alt = "Alt" }
T.buttonSize = 38
T.grid = { 2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 14, 15, 16, 17, 18 }
T.directions = { "Up", "Left", "Down", "Right" }
T.thumbControls = {"HyperShift", "KeymapCycle", "ProfileCycle"}
T.eightDirections = {"Up", "Left", "Down", "Right", "UpLeft", "UpRight", "DownLeft", "DownRight"}
T.diagonals = {UpLeft="Northwest", UpRight="Northeast", DownLeft="Southwest", DownRight="Southeast"}
T.stickDirections = {unpack(T.eightDirections)}
T.stickDirections[#T.stickDirections+1] = "StickClick"
T.padControls = {unpack(T.stickDirections)}
for _, key in ipairs(T.thumbControls) do T.padControls[#T.padControls+1] = key end
T.thumbNames = {HyperShift="HyperShift", KeymapCycle="Keymap Cycle", ProfileCycle="Profile Cycle"}
T.padMarks = {StickClick="Click", Up="U", Left="L", Down="D", Right="R", UpLeft="NW", UpRight="NE", DownLeft="SW", DownRight="SE", HyperShift="HS", KeymapCycle="KM", ProfileCycle="PF"}
T.padColumns = 3
T.cross = {StickClick={2,1}, Up={2,0}, Left={1,1}, Down={2,2}, Right={3,1}, UpLeft={1,0}, UpRight={3,0}, DownLeft={1,2}, DownRight={3,2}, HyperShift={0,0}, KeymapCycle={0,1}, ProfileCycle={0,2}}

-- The stick and the three buttons beside it have independent placement and visibility.
local fourWithClick = {unpack(T.directions)}
fourWithClick[#fourWithClick+1] = "StickClick"
function T.IsDpadControl(key)
    return T.cross[key]~=nil and not T.thumbNames[key]
end

function T.PadLayout(profile)
    if profile.inputs and profile.inputs.StickClick then
        return profile.padWays==8 and T.stickDirections or fourWithClick, 3, 1
    end
    return profile.padWays==8 and T.eightDirections or T.directions, 3, 1
end

-- Centre all three round buttons on the same axis, including the larger HyperShift.
local thumbColumn={{0,0,1.5},{0.25,1.6,1},{0.25,2.7,1}}
function T.ThumbGeometry(index)
    if index then return unpack(thumbColumn[index]) end
    return 1.5,3.7
end

T.barPrefixes = { "ACTIONBUTTON", "MULTIACTIONBAR1BUTTON", "MULTIACTIONBAR2BUTTON",
    "MULTIACTIONBAR3BUTTON", "MULTIACTIONBAR4BUTTON", "MULTIACTIONBAR5BUTTON",
    "MULTIACTIONBAR6BUTTON", "MULTIACTIONBAR7BUTTON" }
T.barPages = { 1, 6, 5, 3, 4, 13, 14, 15 }
T.barFrames = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }

-- Physical numbering and factory output are from the V2 Pro guide. Differences are
-- from the three locally saved Synapse slot-1 keymaps. Only keystrokes are embedded.
local factory = { "`", "1", "2", "3", "4", "5", "TAB", "Q", "W", "E", "R", "T",
    "CAPSLOCK", "A", "S", "D", "F", "G", "LSHIFT", "Z", "X", "C", "V", "LCTRL", "B", "I", "SPACE" }
local outputs = {
    wow = { [1] = "ESCAPE", [13] = "TAB", [23] = "M", [25] = "NUMPADMULTIPLY", HyperShift = "B" },
    sweetie = { [10] = "UP", [15] = "LEFT", [16] = "DOWN", [17] = "RIGHT", [23] = "SPACE",
        HyperShift = "B", KeymapCycle = "ESCAPE" },
    dpad = { [1] = "ESCAPE", [13] = "TAB", [27] = "BUTTON5",
        Up = ",", Left = "NUMPADMINUS", Down = "NUMPADMULTIPLY", Right = ".",
        HyperShift = "SPACE", KeymapCycle = "M", ProfileCycle = "B" },
}
local movement = {
    WASD = { Up = 9, Left = 14, Down = 15, Right = 16 },
    ESDF = { Up = 10, Left = 15, Down = 16, Right = 17 },
}
local moveCommands = { Up = "MOVEFORWARD", Left = "STRAFELEFT", Down = "MOVEBACKWARD", Right = "STRAFERIGHT" }
T.moveLabels = { MOVEFORWARD = "Forward", STRAFELEFT = "Left", MOVEBACKWARD = "Back", STRAFERIGHT = "Right" }
T.leftKeys = { 1, 7, 13, 19, 24 }
T.leftColumn = { [1] = true, [7] = true, [13] = true, [19] = true, [24] = true }
T.modifiers = { LCTRL = true, RCTRL = true, CTRL = true, LSHIFT = true, RSHIFT = true, SHIFT = true,
    LALT = true, RALT = true, ALT = true, LMETA = true, RMETA = true }
local utility = { [20] = "SHAPESHIFTBUTTON1", [21] = "SHAPESHIFTBUTTON2", [22] = "SHAPESHIFTBUTTON3",
    [23] = "TOGGLEWORLDMAP", [25] = "TOGGLESHEATH", [26] = "TOGGLEPROFESSIONBOOK", [27] = "JUMP" }
local gridIndex = {}
for i, id in ipairs(T.grid) do gridIndex[id] = i end
T.gridIndex = gridIndex

-- Accessors shared by the ordinary and talent-group binding stores.
local function bindingStore()
    return T.ActiveSpecBindingStore and T.ActiveSpecBindingStore()
end

function T.KeyBindings(id, p)
    local store = bindingStore()
    return store and store.keys[id] or p.binds
end

function T.SpecSnapBindings(create)
    local owner = bindingStore() or T.char
    if not owner then return end
    if create then owner.snapFlex = owner.snapFlex or {} end
    return owner.snapFlex
end

function T.SpecThumbExtras(id, p, create)
    local store = bindingStore()
    if store then
        if create then store.thumbExtras[id] = store.thumbExtras[id] or {} end
        return store.thumbExtras[id]
    end
    if create then p.thumbMenuExtras = p.thumbMenuExtras or {} end
    return p.thumbMenuExtras
end

function T.InitProfiles(db)
    for _, id in ipairs(T.profiles) do
        local p = db[id] or {}
        db[id] = p
        p.inputs = p.inputs or {}
        p.binds = p.binds or {}
        for _, layer in ipairs(T.layers) do p.binds[layer] = p.binds[layer] or {} end
        p.move = p.move or ({ wow = "Stick", sweetie = "ESDF", dpad = "WASD" })[id]
        if p.pad == nil then p.pad = id == "dpad" end
        -- Before 1.23 the thumb buttons lived inside the D-pad when the separate panel was off.
        if not p.separateThumb then
            p.separatePadLayers = p.padLayers and next(p.padLayers) ~= nil or nil
            if p.pad and not p.thumbPanel then
                p.thumbPanel = true
            end
            p.separateThumb = true
        end
        p.padWays = p.padWays == 8 and 8 or 4
        p.padLayers = p.padLayers or {}
        if p.left == nil then p.left = false end
    end
end

-- Use the existing secure switching keypad for Focus. Existing account bindings and
-- custom native zones retain their identity across the layout upgrade.
function T.InitPanelModes(ch)
    ch.clusterLayout = ch.clusterLayout or {}
    local d = ch.dynamic or {}
    ch.dynamic = d
    if not ch.panelModesVersion then
        local old = d.mode
        if ch.layout == nil then
            if not next(ch.clusterLayout) and not ch.nativeZones and not ch.nativePositions then
                ch.fourZoneStarter=true
                ch.panelTitles=ch.panelTitles or "all"
            end
            ch.activeZoneBorders = ch.activeZoneBorders or {native="Layer colour"}
        elseif ch.layout == "compact" then
            ch.layout = "dynamic"
            old, d.static = "split", ch.second or "Shift"
            d.layers = {Shift=false, Ctrl=false, Alt=false}
            local placements = ch.clusterLayout
            for target,source in pairs({NativeDynamic="CompactBase",NativeStatic="CompactSecond",NativeDynamicPad="CompactPad"}) do
                local saved=placements[source]
                if saved then placements[target]={x=saved.x,y=saved.y,scale=saved.scale} end
            end
            local grid=ch.gridShapes and ch.gridShapes.compact
            if grid then ch.gridShapes.dynamic={cols=grid.cols,rows=grid.rows,preset=grid.preset} end
        elseif old == "focus" then
            d.layers = d.focusLayers or {Shift=true, Ctrl=true, Alt=true}
            local saved = ch.clusterLayout.NativeFocusCenter
            if saved then
                local base=ch.clusterLayout.NativeDynamic or {}
                ch.clusterLayout.NativeDynamic={x=saved.x or base.x,y=saved.y or base.y,scale=saved.scale or base.scale}
            end
            -- Stationary side panels with a travelling outline already behave like Native zones.
            local border=ch.activeZoneBorders and ch.activeZoneBorders.focus
            if ch.layout=="dynamic" and border then
                ch.layout="native"
                for _,field in ipairs({"activeZoneBorders","activeZoneBorderWidths","activeZoneBorderGaps"}) do
                    local choices=ch[field]
                    if choices and choices.native==nil then choices.native=choices.focus end
                end
                for _,layer in ipairs(T.layers) do
                    local zone=not ch.nativeZones and layer
                    for _,item in ipairs(ch.nativeZones or {}) do
                        if item.layer==layer and not item.bar then zone=item.id; break end
                    end
                    local anchor=ch.clusterLayout[layer=="Base" and "NativeDynamic" or "NativeFocus"..layer]
                    if zone and anchor and not ch.clusterLayout["Native"..zone] then
                        ch.clusterLayout["Native"..zone]={x=anchor.x,y=anchor.y,scale=anchor.scale}
                    end
                end
            end
        end
        d.mode = (old == "split" or old == "rest") and old or "single"
        for _,field in ipairs({"activeZoneBorders","activeZoneBorderWidths","activeZoneBorderGaps"}) do
            local choices=ch[field]
            if choices then choices.focusPanel=choices[old or "single"] end
        end
        -- A formerly combat-only main keypad is now the always-available Focus surface.
        d.combatOnly = nil
        ch.panelModesVersion = 1
    end
    ch.layout = ch.layout == "dynamic" and "dynamic" or "native"
    if d.mode ~= "split" and d.mode ~= "rest" then d.mode = "single" end
    if not T.layerNames[d.static] then d.static = "Alt" end
end

-- Synapse has already turned a D-pad direction into a key by the time WoW receives it.
-- Preserve ordinary learned inputs as the fallback for either D-pad width.
function T.PadInputMap(p,key)
    if not T.cross[key] or T.thumbNames[key] or key=="StickClick" then return end
    return p.padCalibration and p.padCalibration[p.padWays]
end

function T.Input(id, p, key)
    local map=T.PadInputMap(p,key)
    return (map and map[key]) or p.inputs[key] or outputs[id][key] or factory[key]
end

function T.IsMouseButton(input)
    return input and input:match("^BUTTON%d+$") ~= nil
end

-- Stick directions depend on D-pad mode. The three neighbouring function
-- buttons have their own Synapse outputs on every movement profile.
function T.KeypadControlEnabled(p, key, layer)
    if T.thumbNames[key] then return true end
    local base = not layer or layer == "Base"
    if type(key) == "number" then return key >= 1 and key <= 27 end
    if key=="StickClick" and not (p.inputs and p.inputs.StickClick) then return false end
    return T.cross[key] ~= nil and p.pad and (not T.diagonals[key] or p.padWays == 8) and (base or p.padLayers[layer])
end

function T.Chord(layer, input)
    if input then return layer == "Base" and input or layer:upper() .. "-" .. input end
end

-- The order here is also the display priority for combined modifiers.
function T.ModifierRule(enabled, value)
    local states = {}
    for _, layer in ipairs(T.padModifiers) do
        if not enabled or enabled[layer] then
            states[#states+1] = "[mod:" .. layer:lower() .. "] " .. value(layer)
        end
    end
    states[#states+1] = value("Base")
    return table.concat(states, "; ")
end

function T.LayerVisibility(wanted, enabled)
    return T.ModifierRule(enabled, function(layer) return layer == wanted and "show" or "hide" end)
end

function T.HeldLayer(enabled)
    if (not enabled or enabled.Shift) and IsShiftKeyDown() then return "Shift" end
    if (not enabled or enabled.Ctrl) and IsControlKeyDown() then return "Ctrl" end
    if (not enabled or enabled.Alt) and IsAltKeyDown() then return "Alt" end
    return "Base"
end

function T.DynamicLayers()
    local d = T.char.dynamic
    if d.layers then return d.layers end
    local enabled = {}
    for _, layer in ipairs(T.padModifiers) do enabled[layer] = d.mode == "single" or layer ~= d.static end
    return enabled
end

function T.KeyName(key)
    if type(key) == "number" then return "Key "..key end
    if key=="StickClick" then return "Stick click" end
    return T.thumbNames[key] or ("D-pad " .. (T.diagonals[key] or key):lower())
end

local short = { ESCAPE = "Esc", TAB = "Tab", LCTRL = "Ctrl", LSHIFT = "Shift", SPACE = "Space",
    CAPSLOCK = "Caps", NUMPADMULTIPLY = "Num *", NUMPADMINUS = "Num -", NUMPADPLUS = "Num +",
    BUTTON5 = "M5", BUTTON4 = "M4", UP = "Up", LEFT = "Left", DOWN = "Down", RIGHT = "Right" }
function T.Short(input)
    return short[input] or input or "?"
end

local modifierNames={SHIFT="Shift",CTRL="Ctrl",ALT="Alt",META="Meta"}
function T.ModifierKeyName(p,key,input)
    if not p or not p.showModifierNames or type(key)~="number" or not input then return end
    if T.modifiers[input] then return modifierNames[input:gsub("^[LR]","")] end
    if T.leftColumn[key] and (input=="TAB" or input=="ESCAPE" or input=="CAPSLOCK") then return T.Short(input) end
end

function T.ShortChord(layer, input, hidePrefix)
    local key = T.Short(input):gsub("^Num ", "N"):gsub("^Space$", "Spc")
    if layer == "Base" or hidePrefix then return key end
    return layer:sub(1,1).."-"..key
end

-- A label is presentation only. Binding plans always use the real Synapse output.
function T.KeypadLegend(p, key, layer, input, hidePrefix)
    if not p or (type(key) ~= "number" and not T.padMarks[key]) then return end
    local text = input
    if p.keyLabels == "physical" then
        if T.thumbNames[key] then return "" end
        text = T.padMarks[key] or tostring(key)
    elseif p.keyLabels == "offset" and input and input:match("^%d$") then
        text = tostring(tonumber(input) + (tonumber(p.numberOffset) or 1))
    end
    return text and T.ShortChord(layer or "Base", text, hidePrefix) or ""
end

function T.WithoutLayerModifier(key, layer)
    -- Match a whole modifier token anywhere in the chord, including before a literal minus key.
    local chord = ("-"..key):gsub("%-"..layer:upper().."%-", "-", 1)
    return chord:sub(2)
end

function T.BarInfo(command)
    if type(command) ~= "string" then return end
    local prefix, slot = command:match("^(.-)(%d+)$")
    slot = tonumber(slot)
    if not slot or slot < 1 or slot > 12 then return end
    for bar, name in ipairs(T.barPrefixes) do
        if prefix == name then return bar, slot end
    end
end

-- These rows use the action slots from the player's existing Forever bindings.
local rows = { Base = {6, 1, 2}, Shift = {6, 1, 2}, Ctrl = {8, 7, 3}, Alt = {8, 7, 3} }
T.rowBars = rows
local function gridCommand(key, layer)
    local i = gridIndex[key] - 1
    local bar = rows[layer][math.floor(i / 5) + 1]
    local start = (layer == "Shift" or layer == "Alt") and 7 or 1
    return T.barPrefixes[bar] .. (start + i % 5)
end
T.GridCommand = gridCommand

function T.MoveFor(p, key, input)
    local cluster = movement[p.move]
    if cluster then
        for dir, position in pairs(cluster) do
            if position == key or (T.thumbNames[key] and input == factory[position]) then
                return moveCommands[dir]
            end
        end
    end
end

function T.SharedJump(id, p)
    return T.Input(id, p, 23) == T.Input(id, p, 27)
end

function T.BindingKey(id, p, key)
    if key == 13 and T.Input(id, p, 7) == T.Input(id, p, 13) then return 7 end
    if key == 23 and T.SharedJump(id, p) then return 27 end
    if T.thumbNames[key] then
        local input = T.Input(id, p, key)
        if input then
            -- A thumb control sending an existing key must follow that key until relearned.
            for i=1,27 do
                if T.Input(id,p,i) == input then return T.BindingKey(id,p,i) end
            end
            for _, other in ipairs(T.padControls) do
                if other == key then break end
                if T.KeypadControlEnabled(p, other) and T.Input(id,p,other) == input then
                    return T.BindingKey(id,p,other)
                end
            end
        end
    end
    return key
end

local function hasSavedBinding(chord)
    local saved = chord and GetBindingAction(chord, false)
    return saved and saved ~= "" and saved ~= "NONE"
end

-- nil delegates the chord to the player's ordinary WoW keybinding.
function T.Assignment(id, p, key, layer)
    if not T.KeypadControlEnabled(p, key, layer) then return end
    local bindingKey = T.BindingKey(id, p, key)
    if T.thumbNames[key] and bindingKey ~= key then return T.Assignment(id,p,bindingKey,layer) end
    key = bindingKey
    local input = T.Input(id, p, key)
    if T.modifiers[input] then return end
    local custom = T.KeyBindings(id, p)[layer][key]
    -- A keypad emitting BUTTON5 and the physical mouse share one WoW binding.
    -- Presets can fill an unbound chord, while explicit Deck edits apply to both.
    if T.IsMouseButton(input) and (custom ~= nil or hasSavedBinding(T.Chord(layer, input))) then
        return custom or nil
    end
    if layer == "Base" then
        local move = T.MoveFor(p, key, input)
        if move then return move end
    end
    if custom == false then return end
    if custom then return custom end
    -- A thumb control with a learned keystroke inherits its ordinary WoW binding.
    if T.thumbNames[key] or T.diagonals[key] or key=="StickClick" then return end
    if type(key) == "string" then
        if layer ~= "Base" then
            if hasSavedBinding(T.Chord(layer, input)) then return end
            -- Provide twelve distinct, droppable slots for otherwise unbound chords.
            local first = ({Shift=0, Ctrl=4, Alt=8})[layer]
            for index, dir in ipairs(T.directions) do
                if key == dir then return T.barPrefixes[4] .. (first+index) end
            end
        end
        return gridCommand((movement[p.move] or movement.WASD)[key], "Base")
    elseif gridIndex[key] then
        return gridCommand(key, layer)
    elseif id == "sweetie" and key == 1 and layer == "Base" then
        return "TOGGLEGAMEMENU"
    elseif id == "sweetie" and key == 13 and layer == "Base" then
        return "TARGETNEARESTENEMY"
    end
    if layer == "Base" then return utility[key] end
end

function T.Effective(id, p, key, layer)
    local command = T.Assignment(id, p, key, layer)
    if command then return command end
    local chord = T.Chord(layer, T.Input(id, p, key))
    if chord then return GetBindingAction(chord, false) end
end

function T.SnapFor(id, key, layer)
    local profiles = T.SpecSnapBindings()
    local layers = profiles and profiles[id]
    return layers and layers[layer] and layers[layer][key]
end

function T.SnapRelease(snap)
    return snap.command or GetBindingAction(snap.output, false)
end

function T.FaceCommand(id, p, key, layer)
    local icons=p.thumbIcons and p.thumbIcons[layer]
    if (T.thumbNames[key] or key=="StickClick") and icons and icons[key] then return "MENUICON "..icons[key] end
    local snap = T.SnapFor(id, key, layer)
    if snap and snap.display ~= "press" then
        return snap.display or T.SnapRelease(snap)
    end
    local command=T.Effective(id,p,key,layer)
    if T.ExtraThumbMenu and (T.thumbNames[key] or key=="StickClick") and T.ExtraThumbMenu(id,p,key,layer,command) then
        return "MENUICON "..command
    end
    return command
end

-- A raw action-bar slot (including a mouse slot) only has a keypad legend if
-- that physical control actually triggers it. Prefer numbered keys and the base layer.
function T.KeypadSlotLegends(id, p)
    if p.keyLabels ~= "physical" then return end
    local slots = {}
    local function remember(command, key, layer)
        if T.BarInfo(command) and not slots[command] then slots[command] = {key=key, layer=layer} end
    end
    local function add(key, layer)
        local input = T.Input(id, p, key)
        if not input or T.modifiers[input] or not T.KeypadControlEnabled(p, key, layer) then return end
        remember(T.Effective(id, p, key, layer), key, layer)
        local snap = T.SnapFor(id, key, layer)
        if snap then remember(T.SnapRelease(snap), key, layer) end
    end
    for _, layer in ipairs(T.layers) do
        for key=1,27 do add(key, layer) end
    end
    for _, layer in ipairs(T.layers) do
        for _, key in ipairs(T.padControls) do add(key, layer) end
    end
    return slots
end

function T.AlternateMovement(p)
    local aliases = {}
    for dir, position in pairs(movement[p.move] or {}) do
        aliases[factory[position]] = moveCommands[dir]
    end
    return aliases
end

function T.EditReason(id, p, key, layer)
    local input = T.Input(id, p, key)
    if T.modifiers[input] then
        return "To use this modifier position for an ability, give it an ordinary key in Synapse, then use Learn input."
    end
    if type(key) == "string" then
        if not T.KeypadControlEnabled(p, key) then return "Choose a D-pad mode that includes this direction." end
        local other = T.BindingKey(id,p,key)
        if other ~= key then
            return T.KeyName(other).." also sends "..T.Short(input)..". For a separate binding, remap this thumb button in Synapse and use Learn input."
        end
        if not T.KeypadControlEnabled(p, key, layer) then return "Enable " .. layer .. " in D-pad modifiers to bind this direction." end
    elseif not T.KeypadControlEnabled(p, key, layer) then
        return "Select Native to edit this control."
    end
    if key == 23 and T.SharedJump(id, p) then
        return "Keys 23 and 27 both send " .. T.Short(T.Input(id, p, key)) .. ". To separate them, change one output in Synapse, then use Learn input."
    end
    if layer == "Base" and not T.IsMouseButton(input) and T.MoveFor(p, key, input) then
        return "The movement layout uses this key. Its modifier layers are available for actions."
    end
end
