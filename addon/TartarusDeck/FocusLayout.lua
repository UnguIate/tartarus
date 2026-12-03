local _, T = ...

local function snapshot(p)
    return p and {x=p.x, y=p.y, scale=p.scale} or false
end

-- Recomputing the centre of the same row can introduce subpixel round-off.
local function sameCoordinate(a,b)
    return a==b or (a and b and math.abs(a-b)<0.000001)
end

local function samePosition(a,b)
    return a and b and sameCoordinate(a.x,b.x) and sameCoordinate(a.y,b.y) and sameCoordinate(a.scale,b.scale)
end

T.zoneRowGaps={0,2,4,6,8,12,16,24,32}
function T.ZoneRowGap() return T.char.zoneRowGap or 8 end

local function zoneRowRim(key,pixel)
    -- Starter rows use layer IDs; the Arrange command supplies full cluster keys.
    key=T.layerNames[key] and "Native"..key or key
    return T.PanelBorderOutset(key,true)*pixel
end

-- Work in UIParent coordinates. The requested gap is measured between the outside
-- edges, reserving room for a focus rim even while that rim is hidden.
function T.ZoneRowPositions(items,gap,centre,top)
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local pixel=PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
    local spacing=gap*pixel
    local reserved=(#items-1)*spacing
    for _,item in ipairs(items) do
        item.rim=zoneRowRim(item.key,pixel)
        reserved=reserved+2*item.rim
    end
    local available=sw-8-reserved
    local function span(factor)
        local total=0
        for _,item in ipairs(items) do total=total+item.w*math.max(item.minZoom,item.zoom*factor) end
        return total
    end
    if span(0)>available then return end
    local factor=1
    if span(1)>available then
        local lo,hi=0,1
        for i=1,24 do
            local mid=(lo+hi)/2
            if span(mid)<=available then lo=mid else hi=mid end
        end
        factor=lo
    end
    local width=span(factor)+reserved
    local x=math.max(-sw/2+4,math.min(sw/2-4-width,centre-width/2))
    local above,below=0,0
    for _,item in ipairs(items) do
        item.scale=math.max(item.minZoom,item.zoom*factor)
        above=math.max(above,item.rim)
        below=math.max(below,item.h*item.scale+item.rim)
    end
    if above+below>sh then return end
    top=math.min(sh/2-above,math.max(-sh/2+below,top))
    local pos={}
    for _,item in ipairs(items) do
        pos[item.key]={x+item.rim-item.dx*item.scale,top+item.dy*item.scale,item.scale}
        x=x+item.w*item.scale+spacing+2*item.rim
    end
    return pos
end

function T.AlignZoneRow(gap)
    if InCombatLockdown() or T.char.layout~="native" or not T.char.bars or T.char.active=="off" or T.nativeIssue then return end
    local valid=false
    for _,v in ipairs(T.zoneRowGaps) do if v==gap then valid=true; break end end
    if not valid then return end
    local prefix=T.editingBlizzard and "TartarusDeckPreviewNative" or "TartarusDeckNative"
    local items,left,right,top={},math.huge,-math.huge,nil
    local pixel=PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
    for i,layer in ipairs(T.layers) do
        local key=T.PrimaryZone(layer)
        local panel=key and _G[prefix..key]
        if panel and panel.zoom and panel:IsVisible() then
            local dx,dy,w,h=T.ClusterExtents(panel)
            local x=panel.layoutX+dx*panel.zoom
            local rim=zoneRowRim(panel.clusterKey,pixel)
            left,right=math.min(left,x-rim),math.max(right,x+w*panel.zoom+rim)
            local y=panel.layoutY-dy*panel.zoom
            if not top or layer=="Base" then top=y end
            items[#items+1]={key=panel.clusterKey,order=i,x=x,zoom=panel.zoom,minZoom=panel.minZoom or 0.5,dx=dx,dy=dy,w=w,h=h}
        end
    end
    if #items<2 then T.Say("Show at least two modifier zones to line them up."); return end
    table.sort(items,function(a,b) if a.x==b.x then return a.order<b.order end return a.x<b.x end)
    local pos=T.ZoneRowPositions(items,gap,(left+right)/2,top)
    if not pos then T.Say("These zones do not fit in one row. Reduce the gap or the size of the grids."); return end
    local saved,undo=T.char.clusterLayout,{}
    for _,item in ipairs(items) do
        local pt=pos[item.key]
        local after={x=pt[1],y=pt[2],scale=pt[3]}
        if not samePosition(saved[item.key],after) then
            undo[item.key]={before=snapshot(saved[item.key]),after=snapshot(after)}
            if T.editingBlizzard then T.RememberEditChange(item.key,saved[item.key]) end
            saved[item.key]=after
        end
    end
    if next(undo) or gap~=T.ZoneRowGap() then
        if T.editingBlizzard then T.RememberEditRowGap() end
        T.KeepRowNeighbours(undo)
        T.char.autoArrangeUndo, T.char.rowGapUndo=undo,{before=T.ZoneRowGap(),after=gap}
    end
    T.char.zoneRowGap=gap
    T.Refresh()
end

local function readingOrder(items)
    table.sort(items, function(a,b)
        if a.oldTop == b.oldTop then return a.key < b.key end
        return a.oldTop > b.oldTop
    end)
    local bands = {}
    for _, item in ipairs(items) do
        local band = bands[#bands]
        local first = band and band[1]
        local overlap = first and item.oldTop-math.max(first.oldTop-first.oldHeight, item.oldTop-item.oldHeight)
        if not first or overlap < math.min(first.oldHeight,item.oldHeight)*0.5 then
            band = {}; bands[#bands+1] = band
        end
        band[#band+1] = item
    end
    for _, band in ipairs(bands) do
        table.sort(band,function(a,b)
            if a.oldLeft == b.oldLeft then return a.key < b.key end
            return a.oldLeft < b.oldLeft
        end)
    end
    return bands
end

local function packRows(bands, size, screenWidth)
    local rows, height = {}, 0
    for _, band in ipairs(bands) do
        local row
        for _, item in ipairs(band) do
            item.zoom = size*item.factor
            local width = item.w*item.zoom
            if not row or row.width+width > screenWidth+0.00001 then
                row = {width=0,height=0,title=0}
                rows[#rows+1] = row
            end
            item.row, item.left = row, row.width
            row[#row+1] = item
            row.width = row.width+width
            row.height = math.max(row.height,item.h*item.zoom)
            row.title = math.max(row.title,item.title)
        end
    end
    for _, row in ipairs(rows) do
        row.top = height+row.title
        height = row.top+row.height
    end
    return rows, height
end

function T.IsArrangementKeypad(panel)
    return panel and panel.arrangeKeypad==true
end

-- Preserve the player's reading order and the main keypad's anchor. Pack
-- equal-height rows against one another, allowing space for visible titles.
function T.AutoArrangePanels(panels,matchWidth)
    if InCombatLockdown() then return end
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local items,anchor={},nil
    local lower, upper = 0, math.huge
    for _, p in ipairs(panels) do
        if T.IsArrangementKeypad(p) and not p.editPreview and p.zoom and p:IsVisible() then
            local left,top,w,h = T.ClusterExtents(p)
            local factor = matchWidth and 1/p:GetWidth() or 1
            local item = {panel=p, key=p.clusterKey, factor=factor, w=w, h=h,
                dx=left,dy=top, oldLeft=p.layoutX+left*p.zoom,
                oldTop=p.layoutY-top*p.zoom, oldHeight=h*p.zoom, title=0}
            for _, title in ipairs(p.layerTitles or {}) do
                if title:IsShown() then
                    item.title=math.max(item.title,title:GetStringHeight()+(title.gap or 3))
                end
            end
            items[#items+1] = item
            if not anchor or p.clusterKey=="NativeBase" or p.clusterKey=="NativeDynamic" or p.clusterKey=="CompactBase" then anchor=item end
            lower = math.max(lower, (p.minZoom or 0.5)/factor)
            upper = math.min(upper, math.min(p.maxZoom or 2,sw/w,sh/h)/factor)
        end
    end
    if #items < 2 then T.Say("Show at least two keypads to arrange them."); return end
    if lower > upper then T.Say("These panels cannot share that width at their allowed scales. Choose Match button sizes."); return end
    local bands = readingOrder(items)
    local size = math.max(lower,math.min(upper, anchor.panel.zoom/anchor.factor))
    local rows,height = packRows(bands,size,sw)
    if height > sh then
        local _, minimum = packRows(bands,lower,sw)
        if minimum > sh then T.Say("The visible rows do not fit on screen at their minimum sizes."); return end
        local lo,hi = lower,size
        for i=1,18 do
            local mid=(lo+hi)/2
            local _,h=packRows(bands,mid,sw)
            if h<=sh then lo=mid else hi=mid end
        end
        rows,height=packRows(bands,lo,sw)
    end
    local top = math.max(height-sh/2, math.min(sh/2, anchor.panel.layoutY-anchor.dy*anchor.zoom+anchor.row.top))
    local origin = math.max(-sw/2,math.min(sw/2-anchor.row.width, anchor.panel.layoutX+anchor.dx*anchor.zoom-anchor.left))
    local saved, undo, changed = T.char.clusterLayout, {}, false
    for _, row in ipairs(rows) do
        local x = origin
        if row ~= anchor.row then
            local wanted = row[1].oldLeft
            for _, peer in ipairs(anchor.row) do
                local edge = origin+peer.left
                if math.abs(edge-wanted) < math.abs(x-wanted) then x=edge end
            end
            x = math.max(-sw/2, math.min(sw/2-row.width,x))
        end
        for _, item in ipairs(row) do
            local p, old = item.panel, saved[item.key]
            local after=T.CopyPanelPlacement(old) or {}
            after.x,after.y,after.scale=x+item.left-item.dx*item.zoom,top-row.top+item.dy*item.zoom,item.zoom
            undo[item.key]={before=T.CopyPanelPlacement(old) or false,after=after}
            changed = changed or math.abs(after.x-p.layoutX)>0.00001 or math.abs(after.y-p.layoutY)>0.00001 or math.abs(after.scale-p.zoom)>0.00001
        end
    end
    if not changed then return end
    for _,item in ipairs(items) do T.HoldPanelNeighbours(item.panel,undo) end
    for key,entry in pairs(undo) do saved[key]=T.CopyPanelPlacement(entry.after) end
    T.FinishPanelNeighbours()
    T.char.autoArrangeUndo, T.char.rowGapUndo = undo, nil
    T.Refresh()
end

function T.UndoAutoArrange()
    if InCombatLockdown() or not T.char.autoArrangeUndo then return end
    if T.char.autoArrangeUndo.mouseStrip then return T.UndoMouseStrip(T.char.autoArrangeUndo.mouseStrip) end
    if T.char.autoArrangeUndo.mousePull then return T.UndoMousePull(T.char.autoArrangeUndo.mousePull) end
    for key, entry in pairs(T.char.autoArrangeUndo) do
        local current, after = T.char.clusterLayout[key], entry.after
        if T.SamePanelPlacement(current,after) then
            T.char.clusterLayout[key] = T.CopyPanelPlacement(entry.before) or nil
        end
    end
    local gap=T.char.rowGapUndo
    if gap and T.ZoneRowGap()==gap.after then T.char.zoneRowGap=gap.before end
    T.char.autoArrangeUndo,T.char.rowGapUndo=nil,nil
    T.Refresh()
end

local layouts = {native="Native zones", focus="Focus"}

function T.CopyArrangement()
    if InCombatLockdown() then return "Copy panel arrangements after combat." end
    local native = T.char.layout == "native"
    if not native and T.char.layout ~= "dynamic" then return "Choose Native zones or Focus first." end
    local p = T.db[T.char.active]
    if not p or not T.char.bars or T.nativeIssue then return "Enable the action panels before copying." end
    local prefix = T.editingBlizzard and "TartarusDeckPreviewNative" or "TartarusDeckNative"
    local target = native and "focus" or "native"
    local undo = {target=target, before={}, copied={}}
    local layers = {"Base"}
    local d=T.char.dynamic
    if (d.mode=="split" or d.mode=="rest") and d.static~="Base" then layers[#layers+1]=d.static end
    if p.pad then layers[#layers+1] = "Pad" end
    local saved = T.char.clusterLayout
    local matched = false
    for _, layer in ipairs(layers) do
        local zoneID = layer == "Pad" and layer or T.PrimaryZone(layer)
        if zoneID then
            matched = true
            local focusName = layer == "Base" and "Dynamic" or layer == "Pad" and "DynamicPad" or "Static"
            local source = _G[prefix..(native and zoneID or focusName)]
            if not source or not source.zoom or not source:IsVisible() then return "Show the source panels before copying." end
            local key = native and ("Native"..focusName) or ("Native"..zoneID)
            local pos = {x=source.layoutX, y=source.layoutY, scale=source.zoom}
            if not samePosition(saved[key], pos) then undo.before[key], undo.copied[key] = snapshot(saved[key]), pos end
        end
    end
    if not matched then return "Add a keypad layer zone to copy its placement." end
    if not next(undo.copied) then return "The two arrangements already match." end
    for key, pos in pairs(undo.copied) do
        if T.editingBlizzard then T.RememberEditChange(key, saved[key]) end
        saved[key] = snapshot(pos)
    end
    T.char.arrangementUndo = undo
    return "Copied positions and sizes to "..layouts[target].."."
end

function T.UndoArrangementCopy()
    if InCombatLockdown() then return "Restore panel arrangements after combat." end
    local undo = T.char.arrangementUndo
    if not undo then return "There is no arrangement copy to undo." end
    local saved = T.char.clusterLayout
    local kept = false
    for key, pos in pairs(undo.copied) do
        if samePosition(saved[key],pos) then
            if T.editingBlizzard then T.RememberEditChange(key,saved[key]) end
            saved[key] = snapshot(undo.before[key]) or nil
        else kept = true end
    end
    T.char.arrangementUndo = nil
    T.Refresh()
    return "Undid the copy to "..layouts[undo.target].."."..(kept and " Kept panels you moved afterwards." or "")
end
