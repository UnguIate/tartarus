local _, T = ...
local defaults, full, withLeft, barSlots = {}, {}, {}, {}
for i, layer in ipairs(T.layers) do defaults[i] = {id=layer, layer=layer} end
for key = 1, 27 do full[key > 23 and key+1 or key] = key end
for i, key in ipairs(T.grid) do withLeft[math.floor((i-1)/5)*6+(i-1)%5+2] = key end
for i, key in ipairs(T.leftKeys) do withLeft[(i-1)*6+1] = key end
for i = 1, 12 do barSlots[i] = i end

local function copy(values)
    local result = {}
    for k,v in pairs(values) do result[k] = v end
    return result
end

local function integer(value, low, high)
    return type(value) == "number" and value >= low and value <= high and value == math.floor(value)
end

local thumbCells = {[24]="HyperShift", [29]="KeymapCycle", [30]="ProfileCycle"}
local fullThumbs=copy(full)
for pos,key in pairs(thumbCells) do fullThumbs[pos]=key end

local function sequence(start, count)
    local values={}
    for i=1,count do values[i]=start+i-1 end
    return values
end

local function validColumns(columns)
    if type(columns)~="table" or #columns<1 or #columns>12 then return end
    local previous=0
    for _,column in ipairs(columns) do
        if not integer(column,previous+1,12) then return end
        previous=column
    end
    return copy(columns)
end

local function resizeColumns(columns,count)
    local result=copy(columns)
    if count<#result then
        while #result>count do table.remove(result) end
    else
        -- Widen the five main columns towards the left before extending past the device.
        for column=1,12 do
            if #result>=count then break end
            local found=false
            for _,c in ipairs(result) do if c==column then found=true; break end end
            if not found then result[#result+1]=column end
        end
        table.sort(result)
    end
    return result
end

local function validKey(key,bar)
    return integer(key,1,bar and 12 or 27) or (not bar and T.thumbNames[key]~=nil)
end

local function keypadGrid(columns,rows,thumbs)
    local cells={}
    local source=thumbs and fullThumbs or full
    for row=1,rows do
        for i,column in ipairs(columns) do
            if column<=6 then cells[(row-1)*#columns+i]=source[(row-1)*6+column] end
        end
    end
    return #columns,rows,cells
end

-- The fifteen pages up through Blizzard Bar 8 include ordinary and class bonus slots.
local actionLimits={main=12,fixed=180,pet=10}
function T.ZoneActionLimit(kind) return actionLimits[kind] end
function T.ZoneActionSupported(kind)
    return actionLimits[kind]~=nil and (kind~="pet" or type(GetPetActionInfo)=="function")
end

local function validAction(action)
    return type(action)=="table" and actionLimits[action.kind] and integer(action.slot,1,actionLimits[action.kind])
end

function T.ZoneActionBinding(action)
    if not validAction(action) then return end
    local slot=action.slot
    if action.kind=="main" then return "ACTIONBUTTON"..slot end
    if action.kind=="pet" then return "BONUSACTIONBUTTON"..slot end
    local page=math.floor((slot-1)/12)+1
    for bar=2,#T.barPages do
        if T.barPages[bar]==page then return T.barPrefixes[bar]..((slot-1)%12+1) end
    end
    -- No native fixed binding for page one, page two or the class bonus pages.
    return ("CLICK TartarusDeckFixedSlot%d:LeftButton"):format(slot)
end

function T.ZoneActionCommand(zone,pos)
    return zone and zone.actions and T.ZoneActionBinding(zone.actions[pos])
end

function T.DirectActionSlot(command)
    if type(command)~="string" then return end
    local slot=tonumber(command:match("^CLICK TartarusDeckFixedSlot(%d+):LeftButton$"))
    if slot and integer(slot,1,actionLimits.fixed) then return slot end
end

function T.PetSlot(command)
    if type(command)~="string" then return end
    local slot=tonumber(command:match("^BONUSACTIONBUTTON(%d+)$"))
    if slot and integer(slot,1,actionLimits.pet) then return slot end
end

function T.ZoneActionFromCommand(command)
    local bar,index=T.BarInfo(command)
    if bar then
        return {kind=bar==1 and "main" or "fixed",slot=(T.barPages[bar]-1)*12+index}
    end
    local fixed=T.DirectActionSlot(command)
    if fixed then return {kind="fixed",slot=fixed} end
    local pet=T.PetSlot(command)
    if pet then return {kind="pet",slot=pet} end
end

-- The original frame IDs are also the saved position and border keys.
function T.Zones()
    return T.char and T.char.nativeZones or defaults
end

function T.ZoneName(zone)
    return zone.name or (zone.bar and ("Bar "..zone.bar)) or T.layerNames[zone.layer]
end

function T.ZoneGrid(zone, p)
    if zone.shape == "custom" then return zone.cols, zone.rows, zone.cells end
    if zone.bar then return 6, 2, barSlots end
    if zone.shape == "full" then return 6, 5, zone.thumbs and fullThumbs or full end
    if not zone.shape and p and p.left then return 6, 5, withLeft end
    return 5, 3, T.grid
end

function T.ZoneColumns(zone,p)
    if zone.columns then return zone.columns end
    local cols=T.ZoneGrid(zone,p)
    return sequence(not zone.bar and zone.shape~="custom" and cols==5 and 2 or 1,cols)
end

-- Save offscreen controls at physical coordinates, separately from the visible
-- row-major projection consumed by the renderer and binding editor.
local function reshape(zone,p,columns,rows)
    local oldCols,oldRows,oldCells=T.ZoneGrid(zone,p)
    local oldColumns=T.ZoneColumns(zone,p)
    local cells,actions=copy(zone.hiddenCells or {}),copy(zone.hiddenActions or {})
    if zone.shape~="custom" then
        for pos,key in pairs(zone.thumbs and fullThumbs or full) do
            cells[math.floor((pos-1)/6)*12+(pos-1)%6+1]=key
        end
    end
    for pos=1,oldCols*oldRows do
        local coord=math.floor((pos-1)/oldCols)*12+oldColumns[(pos-1)%oldCols+1]
        cells[coord]=oldCells[pos]
        actions[coord]=zone.actions and zone.actions[pos]
    end
    if zone.shape=="custom" and not zone.columns then
        -- Older versions could leave a packed tail beyond the visible height.
        -- Recover these controls at physical coordinates where space allows.
        local function free(i)
            if i<1 or i>144 or cells[i] or actions[i] then return false end
            return math.floor((i-1)/12)>=oldRows or (i-1)%12>=oldCols
        end
        for pos=oldCols*oldRows+1,144 do
            local key,action=oldCells[pos],zone.actions and zone.actions[pos]
            if key or action then
                local coord=math.floor((pos-1)/oldCols)*12+oldColumns[(pos-1)%oldCols+1]
                if type(key)=="number" then
                    local physical=key>23 and key+1 or key
                    coord=math.floor((physical-1)/6)*12+(physical-1)%6+1
                end
                if not free(coord) then
                    for i=1,144 do if free(i) then coord=i; break end end
                end
                if free(coord) then cells[coord],actions[coord]=key,action end
            end
        end
    end
    local visible,visibleActions={},{}
    for row=1,rows do
        for i,column in ipairs(columns) do
            local pos,coord=(row-1)*#columns+i,(row-1)*12+column
            visible[pos],visibleActions[pos]=cells[coord],actions[coord]
            cells[coord],actions[coord]=nil,nil
        end
    end
    zone.shape,zone.columns,zone.cols,zone.rows="custom",columns,#columns,rows
    zone.cells,zone.actions=visible,next(visibleActions) and visibleActions or nil
    zone.hiddenCells,zone.hiddenActions=next(cells) and cells or nil,next(actions) and actions or nil
end

function T.KeypadColumnMenu(menu,columns,change)
    local function choose(chosen) columns=chosen; change(chosen) end
    menu:CreateButton("Columns 1–5",function() choose(sequence(1,5)) end)
    menu:CreateButton("Columns 2–6",function() choose(sequence(2,5)) end)
    menu:CreateDivider()
    for column=1,6 do
        local function checked()
            for _,value in ipairs(columns) do if value==column then return true end end
            return false
        end
        menu:CreateCheckbox("Column "..column,checked,function()
            local result={}
            for _,value in ipairs(columns) do if value~=column then result[#result+1]=value end end
            if not checked() then result[#result+1]=column; table.sort(result) end
            if #result>0 then choose(result) end
        end)
    end
end

function T.PrimaryZone(layer)
    for _, zone in ipairs(T.Zones()) do
        if not zone.bar and zone.layer == layer then return zone.id end
    end
end

local function validName(text)
    if type(text) ~= "string" then return end
    text = text:gsub("[%c|]", ""):match("^%s*(.-)%s*$")
    return text ~= "" and text or nil
end

function T.InitZones(char)
    if type(char.gridShapes) ~= "table" then char.gridShapes = {} end
    for _, layout in ipairs({"compact", "dynamic"}) do
        local g = char.gridShapes[layout]
        if type(g) ~= "table" or (g.preset ~= "main" and g.preset ~= "full" and g.preset ~= "profile")
            or not integer(g.cols,1,12) or not integer(g.rows,1,12) then char.gridShapes[layout] = nil
        else
            g.columns=validColumns(g.columns)
            if g.columns and #g.columns~=g.cols then g.columns=nil end
            g.thumbs=g.thumbs==true or nil
        end
    end
    if type(char.nativeZones) ~= "table" then char.nativeZones = nil; return end
    local clean, seen = {}, {}
    for _, z in ipairs(char.nativeZones) do
        if type(z) == "table" and type(z.id) == "string" and (T.layerNames[z.id] or z.id:match("^Zone%d+$")) and not seen[z.id] then
            seen[z.id] = true
            local zone = {id=z.id, name=validName(z.name), layer=T.layerNames[z.layer] and z.layer or "Base"}
            zone.thumbs=z.thumbs==true or nil
            if integer(z.bar, 1, #T.barPrefixes) then zone.bar = z.bar end
            if type(z.actions)=="table" then
                for pos,action in pairs(z.actions) do
                    if integer(pos,1,144) and validAction(action) then
                        zone.actions=zone.actions or {}
                        zone.actions[pos]={kind=action.kind,slot=action.slot}
                    end
                end
            end
            if z.shape == "custom" and integer(z.cols,1,12) and integer(z.rows,1,12) and type(z.cells) == "table" then
                zone.shape, zone.cols, zone.rows, zone.cells = "custom", z.cols, z.rows, {}
                for pos, key in pairs(z.cells) do
                    if integer(pos, 1, 144) and validKey(key,zone.bar) then zone.cells[pos] = key end
                end
                zone.columns=validColumns(z.columns)
                if zone.columns and #zone.columns~=zone.cols then zone.columns=nil end
                if not zone.bar then
                    for pos,key in pairs(type(z.hiddenCells)=="table" and z.hiddenCells or {}) do
                        if integer(pos,1,144) and validKey(key) then
                            zone.hiddenCells=zone.hiddenCells or {}; zone.hiddenCells[pos]=key
                        end
                    end
                    if not zone.columns then
                        -- Recognise exact legacy key presets even when a cell has an
                        -- explicit action. Move that action with its original key.
                        for _,preset in ipairs({"full","main"}) do
                            local base=preset=="full" and full or T.grid
                            local matches=true
                            for pos=1,144 do if zone.cells[pos]~=base[pos] then matches=false; break end end
                            local limit=preset=="full" and 30 or 15
                            for pos in pairs(zone.actions or {}) do if pos>limit then matches=false; break end end
                            if matches then
                                local cols,rows=zone.cols,zone.rows
                                zone.shape,zone.cols,zone.rows,zone.cells=preset,nil,nil,nil
                                reshape(zone,nil,resizeColumns(T.ZoneColumns(zone),cols),rows)
                                break
                            end
                        end
                    end
                end
            elseif z.shape == "main" or z.shape == "full" then zone.shape = z.shape end
            if not zone.bar then
                for pos,action in pairs(type(z.hiddenActions)=="table" and z.hiddenActions or {}) do
                    if integer(pos,1,144) and validAction(action) then
                        zone.hiddenActions=zone.hiddenActions or {}; zone.hiddenActions[pos]={kind=action.kind,slot=action.slot}
                    end
                end
            end
            clean[#clean+1] = zone
        end
    end
    char.nativeZones = clean
end

function T.SharedColumns(layout,p)
    local shape=T.char.gridShapes and T.char.gridShapes[layout]
    if not shape then return T.ZoneColumns({},p) end
    if shape.columns then return shape.columns end
    local initial=T.ZoneColumns({shape=shape.preset~="profile" and shape.preset or nil},p)
    return resizeColumns(initial,shape.cols)
end

function T.SharedGrid(layout,p)
    local shape=T.char.gridShapes and T.char.gridShapes[layout]
    if not shape then return T.ZoneGrid({},p) end
    return keypadGrid(T.SharedColumns(layout,p),shape.rows,shape.thumbs)
end

function T.SetSharedGrid(operation,first,second)
    local layout=T.char.layout
    if InCombatLockdown() or T.char.active=="off" or layout~="dynamic" then return end
    T.char.gridShapes=T.char.gridShapes or {}
    local saved=T.char.gridShapes[layout] or {}
    local p=T.db[T.char.active]
    local _,rows=T.SharedGrid(layout,p)
    local columns=T.SharedColumns(layout,p)
    local thumbs,preset=saved.thumbs,saved.preset or "profile"
    if operation=="main" or operation=="full" then
        preset=operation
        columns=T.ZoneColumns({shape=preset})
        _,rows=T.ZoneGrid({shape=preset})
    elseif operation=="columns" then
        columns=validColumns(first)
        if not columns then return end
    elseif operation=="thumbs" then
        thumbs=first==true or nil
    else
        if not integer(first,1,12) or not integer(second,1,12) then return end
        columns,rows=resizeColumns(columns,first),second
    end
    T.char.gridShapes[layout]={preset=preset,cols=#columns,rows=rows,columns=columns,thumbs=thumbs}
    T.Refresh()
end

function T.DynamicGrids(p)
    if not (T.char.gridShapes and T.char.gridShapes.dynamic) then return end
    local cols, rows, cells = T.SharedGrid("dynamic",p)
    local zones = {}
    for i, layer in ipairs(T.layers) do
        zones[i] = {id=layer, layer=layer, shape="custom", cols=cols, rows=rows, cells=cells}
    end
    return zones
end

local history
function T.ClearZoneHistory() history = nil end
function T.ZoneUndoAvailable() return history ~= nil end

-- Only the selected zone changes. Keeping the preceding list makes a removal,
-- preset change or cell edit reversible without copying bindings or action slots.
function T.EditZone(index, operation, first, second)
    if InCombatLockdown() or T.char.active == "off" or T.char.layout ~= "native" then return end
    if operation == "undo" then
        if not history then return end
        T.char.nativeZones, T.char.zoneSelection = history.list, history.index
        history = nil
        T.Refresh()
        return true
    end
    local original = T.Zones()
    local list = copy(original)
    local zone = list[index] and copy(list[index])
    local p = T.db[T.char.active]
    local selected = index
    if operation == "restore" then
        if not T.char.nativeZones then return end
        list, selected = nil, 1
    elseif operation == "add" or operation == "duplicate" then
        if operation == "duplicate" and not zone then return end
        local used, ids = {}, {}
        for _, item in ipairs(list) do
            used[item.bar or item.layer] = true
            ids[item.id] = true
        end
        if operation == "add" then
            zone = {layer="Base"}
            for _, layer in ipairs(T.layers) do if not used[layer] then zone.layer=layer; break end end
            if used[zone.layer] then
                for _, bar in ipairs({4,5,1,2,3,6,7,8}) do if not used[bar] then zone.bar=bar; break end end
            end
        else
            zone.name = T.ZoneName(zone).." copy"
        end
        -- WoW frames live for the session. Reuse a vacated frame identity for
        -- a new zone and give the new zone its own placement and appearance.
        local n=1
        while ids["Zone"..n] do n=n+1 end
        zone.id = "Zone"..n
        local clusterKey = "Native"..zone.id
        if T.char.clusterLayout then T.char.clusterLayout[clusterKey] = nil end
        if T.char.clusterBorders then T.char.clusterBorders[clusterKey] = nil end
        if T.ClearPanelBorderPolicy then T.ClearPanelBorderPolicy(clusterKey) end
        if T.char.buttonEdits then T.ClearZoneButtonEdits(clusterKey) end
        selected = #list+1
        list[selected] = zone
    elseif not zone then return
    elseif operation == "remove" then
        table.remove(list,index)
        selected = math.min(index, #list)
    else
        list[index] = zone
        if operation == "name" then
            local name = validName(first)
            if name == zone.name or (not zone.name and name == T.ZoneName(zone)) then return end
            zone.name = name
        elseif operation == "source" then
            if T.layerNames[first] then
                if not zone.bar and zone.layer == first then return end
                if zone.bar then zone.columns,zone.hiddenCells,zone.thumbs=nil,nil,nil; zone.shape, zone.cells, zone.cols, zone.rows = nil, nil, nil, nil end
                zone.layer, zone.bar = first, nil
            elseif integer(first,1,#T.barPrefixes) then
                if zone.bar == first then return end
                if not zone.bar then zone.columns,zone.hiddenCells,zone.thumbs=nil,nil,nil; zone.shape, zone.cells, zone.cols, zone.rows = nil, nil, nil, nil end
                zone.layer, zone.bar = "Base", first
            else return end
            zone.actions,zone.hiddenActions=nil,nil
        elseif operation=="action" or operation=="actionRow" then
            local cols,rows=T.ZoneGrid(zone,p)
            local row=operation=="actionRow"
            local count=row and cols or 1
            if not integer(first,1,row and rows or cols*rows) then return end
            if second~=nil and (not validAction(second) or not T.ZoneActionSupported(second.kind)
                or second.slot+count-1>actionLimits[second.kind]) then return end
            local pos=row and (first-1)*cols+1 or first
            local actions=copy(zone.actions or {})
            local changed=false
            for offset=0,count-1 do
                local at=pos+offset
                local old=actions[at]
                if second then
                    local slot=second.slot+offset
                    if not old or old.kind~=second.kind or old.slot~=slot then
                        actions[at]={kind=second.kind,slot=slot}
                        changed=true
                    end
                elseif old then actions[at]=nil; changed=true end
            end
            if not changed then return end
            zone.actions=next(actions) and actions or nil
        elseif operation == "preset" then
            if first ~= "main" and first ~= "full" and first ~= "blank" then return end
            if zone.shape==first then return end
            if first=="blank" then
                if zone.shape=="custom" and not next(zone.cells) and not zone.actions and not zone.hiddenCells and not zone.hiddenActions then return end
                local cols,rows=T.ZoneGrid(zone,p)
                zone.columns=T.ZoneColumns(zone,p)
                zone.shape,zone.cols,zone.rows,zone.cells="custom",cols,rows,{}
                zone.thumbs,zone.actions,zone.hiddenCells,zone.hiddenActions=nil,nil,nil,nil
            else
                if not zone.bar and (zone.actions or zone.hiddenActions) then
                    -- Reset the key diagram while keeping explicit action sources at their physical locations.
                    local target={shape=first}
                    local _,rows=T.ZoneGrid(target,p)
                    reshape(zone,p,T.ZoneColumns(target,p),rows)
                end
                zone.shape,zone.cells,zone.cols,zone.rows=first,nil,nil,nil
                zone.columns,zone.hiddenCells=nil,nil
            end
        elseif operation=="resize" or operation=="columns" or operation=="thumbs" or operation=="cell" then
            local cols,rows,cells=T.ZoneGrid(zone,p)
            local columns=T.ZoneColumns(zone,p)
            if operation=="columns" then
                columns=validColumns(first)
                if zone.bar or not columns then return end
                reshape(zone,p,columns,rows)
            elseif operation=="resize" then
                if not integer(first,1,12) or not integer(second,1,12) or (first==cols and second==rows) then return end
                if zone.bar then
                    zone.shape,zone.cols,zone.rows,zone.cells="custom",first,second,copy(cells)
                else reshape(zone,p,resizeColumns(columns,first),second) end
            elseif operation=="thumbs" then
                if zone.bar or (first==true)==(zone.thumbs==true) then return end
                if zone.shape~="full" then
                    reshape(zone,p,columns,rows)
                    zone.hiddenCells=zone.hiddenCells or {}
                    for pos,key in pairs(thumbCells) do
                        local row,column=math.floor((pos-1)/6)+1,(pos-1)%6+1
                        local dest,idx=zone.hiddenCells,(row-1)*12+column
                        for i,c in ipairs(columns) do
                            if c==column and row<=rows then dest,idx=zone.cells,(row-1)*cols+i; break end
                        end
                        if first and not dest[idx] then
                            local already=false
                            for _,set in ipairs({zone.cells,zone.hiddenCells}) do
                                for _,value in pairs(set) do if value==key then already=true; break end end
                            end
                            if not already then dest[idx]=key end
                        elseif not first and dest[idx]==key then dest[idx]=nil end
                    end
                end
                zone.thumbs=first==true or nil
            else
                if not integer(first,1,cols*rows) or (second and not validKey(second,zone.bar)) then return end
                if not zone.bar then reshape(zone,p,columns,rows)
                else zone.shape,zone.cols,zone.rows,zone.cells="custom",cols,rows,copy(cells) end
                local explicit=zone.actions and zone.actions[first]
                if zone.cells[first] == second and not explicit then return end
                if explicit then
                    zone.actions=copy(zone.actions)
                    zone.actions[first]=nil
                    if not next(zone.actions) then zone.actions=nil end
                end
                if second then
                    for _,set in ipairs({zone.cells,zone.hiddenCells}) do
                        for slot,key in pairs(set) do
                            if key==second then set[slot]=zone.cells[first]; break end
                        end
                    end
                end
                zone.cells[first] = second
            end
        else return end
    end
    history = {list=T.char.nativeZones, index=index}
    T.char.nativeZones, T.char.zoneSelection = list, selected
    T.Refresh()
    return true
end
