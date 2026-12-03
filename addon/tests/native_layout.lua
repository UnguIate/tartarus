-- Run from wow-tartarus-deck with Lua 5.1: lua tests/native_layout.lua
local T = {}
function GetBindingAction() return "" end
function CreateFrame() return {} end
for _, name in ipairs({"Layout", "Bindings", "NativeBars"}) do
    assert(loadfile("TartarusDeck/" .. name .. ".lua"))("TartarusDeck", T)
end
local db = {}
T.InitProfiles(db)
local function count(t)
    local n = 0
    for _ in pairs(t) do n = n+1 end
    return n
end
local function checkMouse(plan)
    local bars = {{6,1,2}, {6,1,2}, {8,7,3}, {8,7,3}}
    assert(#plan.mouse == 12)
    for i, c in ipairs(plan.mouse) do
        local col, row = math.floor((i-1)/3), (i-1)%3
        assert(c.col == col and c.row == row and c.bar == bars[col+1][row+1])
        assert(c.index == (col%2 == 0 and 6 or 12))
        assert(plan.buttons[c.command] == c)
    end
end
-- Reshaping the Mouse cluster changes coordinates while retaining slot ownership and group order.
local reference = T.NativePlan("wow", db.wow).mouse
for _, cols in ipairs({2, 3, 4, 6}) do
    local plan = T.NativePlan("wow", db.wow, cols)
    local occupied = {}
    for i, cell in ipairs(plan.mouse) do
        assert(cell.command == reference[i].command and cell.label == reference[i].label and cell.guideKey == "Mouse"..i)
        assert(plan.buttons[cell.command] == cell)
        assert(cell.col >= 0 and cell.col < cols and cell.row >= 0 and cell.row < 12/cols)
        local index = cell.row*cols + cell.col
        assert(not occupied[index])
        occupied[index] = true
        if (i-1)%3 > 0 then
            local prior = plan.mouse[i-1]
            if cols == 2 or cols == 4 then assert(cell.col == prior.col and cell.row == prior.row+1)
            else assert(cell.row == prior.row and cell.col == prior.col+1) end
        end
    end
    assert(count(occupied) == 12 and count(plan.buttons) == 72)
end
for _, id in ipairs(T.profiles) do
    local plan = T.NativePlan(id, db[id])
    assert(count(plan.buttons) == 72)
    checkMouse(plan)
    for _, layer in ipairs(T.layers) do
        for j, c in ipairs(plan.zones[layer]) do assert(c.col == (j-1)%5 and c.row == math.floor((j-1)/5)) end
    end
    assert(#plan.zones.Base == 15 and #plan.zones.Alt == 15)
    assert(#plan.other == (id == "sweetie" and 4 or 0))
    assert(#plan.pad == (id == "dpad" and 4 or 0))
end
local p = db.wow
p.left = true
p.inputs[19] = "F9"
p.binds.Base[19] = "ACTIONBUTTON12"
p.binds.Shift[2] = "MULTIACTIONBAR4BUTTON12"
local plan = T.NativePlan("wow", p)
checkMouse(plan)
assert(count(plan.buttons) == 73 and #plan.other == 1)
assert(plan.zones.Shift[1].bar == 5 and plan.zones.Shift[1].index == 12)
assert(plan.zones.Base[19].alias == "Mouse B2" and not plan.zones.Base[19].bar)
assert(plan.other[1].command == "MULTIACTIONBAR5BUTTON7")
for _, layer in ipairs(T.layers) do
    assert(#plan.zones[layer] == 20)
    for i=1,5 do assert(plan.zones[layer][15+i].row == i-1 and plan.zones[layer][15+i].col == 0) end
end
print("Four five-wide zones, the twelve mouse slots, duplicate assignments and displaced native slots passed.")

local dragon = db.dpad
dragon.padLayers = {Shift=true, Alt=true}
dragon.binds.Shift.Up = "ACTIONBUTTON2"
local modified = T.NativePlan("dpad", dragon)
assert(modified.padLayers.Base == modified.pad and not modified.padLayers.Ctrl)
assert(modified.padLayers.Shift[1].command == "ACTIONBUTTON2" and modified.padLayers.Shift[1].mirror)
assert(modified.buttons.ACTIONBUTTON2 == modified.pad[1] and count(modified.buttons)==72)
for _,layer in ipairs({"Base", "Shift", "Alt"}) do
    local used = {}
    local cells = modified.padLayers[layer]
    assert(#cells == 4)
    for i,c in ipairs(cells) do
        local key=T.directions[i]
        assert(c.key==key and c.layer==layer and c.col==T.cross[key][1]-1 and c.row==T.cross[key][2])
        local position=c.row*3+c.col
        assert(not used[position] and c.col>=0 and c.col<3 and c.row>=0 and c.row<3)
        used[position]=true
        if layer~="Base" then assert(c.mirror and not c.bar) end
    end
end
dragon.binds.Base.HyperShift="ACTIONBUTTON2"
local thumb=T.NativePlan("dpad",dragon)
assert(#thumb.pad==4 and thumb.buttons.ACTIONBUTTON2==thumb.pad[1])
print("Four directional buttons keep their action slots independently of the thumb functions.")

-- Giving the three thumb controls their own panel must never take ownership of a stock slot.
for _, id in ipairs({"wow", "dpad"}) do
    local profile = db[id]
    local combined = T.NativePlan(id, profile)
    profile.thumbPanel = true
    local split = T.NativePlan(id, profile)
    assert(count(combined.buttons) == count(split.buttons))
    for command, entry in pairs(combined.buttons) do
        assert(split.buttons[command].label == entry.label)
    end
    if profile.pad then
        for layer, cells in pairs(split.padLayers) do
            assert(#cells == #T.directions)
            for i, cell in ipairs(cells) do
                local key = T.directions[i]
                assert(cell.key == key and cell.col == T.cross[key][1]-1 and cell.row == T.cross[key][2])
                assert(cell.command == combined.padLayers[layer][i].command)
            end
        end
    else
        assert(#split.pad == 0 and not next(split.padLayers.Base))
    end
end
print("Standalone thumb panels preserve native slots, analogue movement and the four directional D-pad actions.")
