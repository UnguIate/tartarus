local _, T = ...
local panels = {}
local controller, standalone, drag, buttonDrag

function T.EachCluster() return ipairs(panels) end

local function titlePosition(n)
    n=tonumber(n)
    if not n or n~=n then return end
    return math.max(-100, math.min(100, math.floor(n+.5)))
end

function T.GetTitlePosition()
    return titlePosition(T.char.titlePosition) or 0
end

-- All dimensions are in the title's own unzoomed UI units. A nil left offset
-- centres the span on its anchor. Reminder groups and previews pass an offset
-- relative to their anchor's top-left to describe the whole visible group.
function T.PlacePanelTitle(title,anchor,width,left,gap)
    local length=math.min(math.max(1,width),math.max(1,math.ceil(title:GetUnboundedStringWidth())))
    if title.titleWidth~=length then
        title:SetWidth(length)
        title:SetWordWrap(false)
        title:SetMaxLines(1)
        title.titleWidth=length
    end
    local x=(width-length)*T.GetTitlePosition()/200
    local point="TOP"
    if left then point="TOPLEFT"; x=x+left+width/2 end
    if title.titleAnchor~=anchor or title.titlePoint~=point or title.titleX~=x or title.gap~=gap then
        title:SetPoint("BOTTOM",anchor,point,x,gap)
        title.titleAnchor,title.titlePoint,title.titleX,title.gap=anchor,point,x,gap
    end
end

local function placeTitle(panel,title)
    local pixel=PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
    local gap=((panel.borderReserve or 0)+T.GetTitleGap())*pixel
    T.PlacePanelTitle(title,title.anchorPage,panel:GetWidth()*panel.zoom,nil,gap)
end

function T.PositionClusterTitles(panel)
    if not panel.layerTitles then return end
    for _,title in ipairs(panel.layerTitles) do placeTitle(panel,title) end
end

function T.RefreshPanelTitles()
    for _,panel in ipairs(panels) do
        for _,title in ipairs(panel.layerTitles or {}) do
            T.StylePanelTitle(title)
            placeTitle(panel,title)
        end
    end
    if T.PaintWatchTitles then T.PaintWatchTitles(true) end
end

function T.SetTitlePosition(value)
    local n=titlePosition(value)
    if InCombatLockdown() or not n or n==T.GetTitlePosition() then return end
    T.char.titlePosition=n
    T.RefreshPanelTitles()
    T.UpdateEditor()
end

function T.RefreshClusterBorders()
    for _, panel in ipairs(panels) do
        if panel.zoom then T.PreparePanelBorder(panel) end
    end
end

local function caption(panel)
    if panel.handle then
        local name = panel.editPreview and ("Tartarus · " .. panel.clusterName) or panel.clusterName
        panel.handle.label:SetText(panel.pinShortcut or ("%s  %d%%"):format(name, math.floor(panel.zoom*100 + 0.5)))
    end
end

-- A title belongs to the page that owns its actions. WoW switches both together in combat.
function T.LayerTitle(panel, page, layer, side, pad, label)
    local mode = T.char.panelTitles
    local title = page.layerTitle
    if not layer or not (mode == "all" or (mode == "sides" and side)) then
        if title then title:Hide() end
        return
    end
    if not title then
        title = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title.anchorPage = page
        page.layerTitle = title
        panel.layerTitles = panel.layerTitles or {}
        panel.layerTitles[#panel.layerTitles+1] = title
    end
    title:SetScale(1/panel.zoom)
    title:SetText(label or (pad and ("D-pad · "..T.layerNames[layer]) or T.layerNames[layer]))
    T.StylePanelTitle(title)
    placeTitle(panel,title)
    title:SetTextColor(unpack(T.accent[layer]))
    title:Show()
end

local gesture, wheelRun

function T.CopyPanelPlacement(saved)
    if not saved then return false end
    local copy={}
    for k,v in pairs(saved) do copy[k]=v end
    return copy
end

function T.SamePanelPlacement(a,b)
    if not a or not b then return not a and not b end
    for k,v in pairs(a) do if b[k]~=v then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end

local function beginGesture(panel)
    wheelRun=nil
    gesture={layout=T.char.clusterLayout,changes={},held={},preview=panel.editPreview}
end

function T.RememberPanelPlacement(key)
    if gesture and not gesture.preview and gesture.layout==T.char.clusterLayout and not gesture.changes[key] then
        gesture.changes[key]={before=T.CopyPanelPlacement(gesture.layout[key])}
    end
end

local function finishGesture()
    if not gesture then return end
    if gesture.layout==T.char.clusterLayout then
        if T.FinishPanelNeighbours then T.FinishPanelNeighbours() end
        for key,change in pairs(gesture.changes) do
            local saved=gesture.layout[key]
            if T.SamePanelPlacement(change.before,saved) then gesture.changes[key]=nil
            else change.after=T.CopyPanelPlacement(saved) end
        end
        if next(gesture.changes) then
            T.char.autoArrangeUndo=gesture.changes
            T.char.rowGapUndo=nil
        elseif gesture.wheelRun then
            T.char.autoArrangeUndo=gesture.wheelRun.previousUndo
            T.char.rowGapUndo=gesture.wheelRun.previousRowGap
        end
    end
    gesture=nil
end

local function savePosition(panel)
    local key = panel.clusterKey
    local saved = T.char.clusterLayout[key]
    T.RememberPanelPlacement(key)
    if panel.editPreview then T.RememberEditChange(key, saved) end
    saved = saved or {}
    saved.x, saved.y, saved.scale = panel.layoutX, panel.layoutY, panel.zoom
    T.char.clusterLayout[key] = saved
end

-- Utility panels can have an automatic home beside a keypad. Pin that home during
-- row alignment so moving the keypad never pulls a mouse row or thumb panel with it.
function T.KeepRowNeighbours(undo)
    local saved=T.char.clusterLayout
    for _,panel in ipairs(panels) do
        local key=panel.clusterKey
        if panel.layoutX and panel:IsVisible() and (not not panel.editPreview)==(not not T.editingBlizzard)
            and not undo[key] and not saved[key] then
            local home={x=panel.layoutX,y=panel.layoutY,scale=panel.zoom}
            undo[key]={before=false,after={x=home.x,y=home.y,scale=home.scale}}
            if panel.editPreview then T.RememberEditChange(key,nil) end
            saved[key]=home
        end
    end
end

function T.ClusterExtents(panel)
    if panel.utilityCells and panel.utilityCells.mouseGroup then
        local x,y,w,h=T.MouseGroupBounds(panel)
        if x then return x,y,w,h end
    end
    local left, top, right, bottom = 0, 0, panel:GetWidth(), panel:GetHeight()
    for _, entry in ipairs(panel.buttonViews or panel.utilityCells or {}) do
        local x,y = entry.col*T.buttonSize, entry.row*T.buttonSize
        local side = T.buttonSize*(entry.scale or 1)
        left, top = math.min(left,x), math.min(top,y)
        right, bottom = math.max(right,x+side), math.max(bottom,y+side)
    end
    return left, top, right-left, bottom-top
end

-- Store the top-left corner in UIParent units. Both dragging and scaling then
-- have the same pivot, even for Blizzard buttons that keep a different parent.
local function place(panel, x, y, scale, remember, resizeFrom, direct)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local left, top, w, h = T.ClusterExtents(panel)
    scale = math.min(math.max(panel.minZoom or 0.5, scale), panel.maxZoom or 2, sw/w, sh/h)
    -- The grip sits on the visible group. Keep its top-left in screen space
    -- when the group's original grid origin is somewhere else.
    if resizeFrom and panel.utilityCells and panel.utilityHandleAnchor then
        local _,_,_,ox,oy=panel.utilityHandleAnchor:GetPoint(1)
        x=x+ox*(resizeFrom-scale)
        y=y+oy*(resizeFrom-scale)
    end
    x = math.max(-sw/2-left*scale, math.min(x, sw/2-(left+w)*scale))
    y = math.min(sh/2+top*scale, math.max(y, -sh/2+(top+h)*scale))
    local resized = panel.zoom ~= scale
    if not resized and x == panel.layoutX and y == panel.layoutY then return end
    if direct and gesture and not gesture.held[panel] and T.HoldPanelNeighbours then
        gesture.held[panel]=true
        T.HoldPanelNeighbours(panel)
    end
    panel.layoutX, panel.layoutY, panel.zoom = x, y, scale
    if resized then
        panel:SetScale(scale)
        for _,outline in ipairs(panel.mouseArrangeOutlines or {}) do
            if outline:IsShown() then outline:SetScale(scale);outline.corner:SetScale(1/scale) end
        end
    end
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", UIParent, "CENTER", x/scale, y/scale)
    if resized then
        if panel.onScale then panel:onScale() end
        if panel.layerTitles then
            for _, title in ipairs(panel.layerTitles) do title:SetScale(1/scale) end
            T.PositionClusterTitles(panel)
        end
        if remember then T.PreparePanelBorder(panel) end
        caption(panel)
    end
    if remember then savePosition(panel) end
end

function T.SaveClusterPlacement(panel, x, y, scale)
    place(panel, x, y, scale)
    savePosition(panel)
end

function T.PositionCluster(panel, w, h, x, y, scale)
    panel:SetSize(w, h)
    local saved = T.char.clusterLayout[panel.clusterKey]
    if saved then x, y, scale = saved.x or x, saved.y or y, saved.scale or scale end
    place(panel, x, y, scale or 1)
    caption(panel)
end

local function setMouseDropTarget(state,outline,label)
    local old=state.dropOutline
    if outline then
        label=label or "Drop to join"
        if outline.dropText~=label then
            outline.dropLabel:SetText(label)
            outline.dropText=label
        end
    end
    if old==outline then return end
    if old then
        old.dropTarget=nil
        old.dropLabel:Hide()
        for _,edge in ipairs(old.edges) do edge:SetColorTexture(.38,.96,.80,.98) end
    end
    state.dropOutline=outline
    if outline then
        outline.dropTarget=true
        outline.dropLabel:Show()
        for _,edge in ipairs(outline.edges) do edge:SetColorTexture(1,.78,.18,1) end
    end
end

-- Shading lives on the Arrange hit frames, independent of the stock action buttons.
local function shadePreviewSource(state,tiles)
    if not tiles and not state.shaded then return end
    local moved={}
    for _,tile in ipairs(tiles or {}) do moved[tile.command]=true end
    for _,hit in ipairs(state.sourceOutline.members) do
        local show=hit.view and moved[hit.view.entry.command]
        if show and not hit.shade then hit.shade=T.Fill(hit,"OVERLAY",.02,.04,.05,.80) end
        if hit.shade then hit.shade:SetShown(show==true) end
    end
    state.shaded=tiles~=nil
end

local function stopDrag(owner)
    if owner and owner ~= controller then return end
    if drag and drag.mouseEdit then
        setMouseDropTarget(drag,nil)
        shadePreviewSource(drag,nil)
        if standalone.ghost then standalone.ghost:Hide() end
    end
    drag,wheelRun = nil,nil
    controller:SetScript("OnUpdate", nil)
    finishGesture()
end

local function cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x/scale, y/scale
end

local function endButtonDrag()
    buttonDrag = nil
    if standalone and standalone.ghost then standalone.ghost:Hide() end
end

-- Older arrangements store positions, not links. Allow a small hand-set gap
-- along a shared edge, but don't join corners or distant buttons on the same row.
function T.TouchingTiles(a, b, tolerance)
    local size = math.min(a.size, b.size)
    local overlapX = math.min(a.left+a.size, b.left+b.size) - math.max(a.left, b.left)
    local overlapY = math.min(a.top+a.size, b.top+b.size) - math.max(a.top, b.top)
    tolerance=tolerance or size/8
    return (math.abs(overlapX) <= tolerance and overlapY >= size/2)
        or (math.abs(overlapY) <= tolerance and overlapX >= size/2)
end

local function startButtonDrag(handle, x, y)
    local members, peers = {}, {}
    local scale = UIParent:GetEffectiveScale()
    for _, panel in ipairs(panels) do
        if panel.buttonViews and panel:IsVisible() and not panel.editPreview then
            local pitch = T.buttonSize * panel:GetEffectiveScale() / scale
            for i, v in ipairs(panel.buttonViews) do
                if (not v.page or v.page:IsVisible()) and (handle.view.utility and v.utility or panel == handle.panel) then
                    local tile = {panel=panel, view=v, scope=v.utility and panel.utilityCells.scope, index=i, command=v.entry.command,
                        col=v.col, row=v.row, pitch=pitch, size=pitch*v.scale, left=panel.layoutX+v.col*pitch, top=-panel.layoutY+v.row*pitch}
                    if v == handle.view then members[1] = tile
                    elseif not v.hidden or (T.char.dragButtonGroups and not handle.view.hidden and
                        panel==handle.panel and panel.utilityCells and panel.utilityCells.mouseGroup) then
                        peers[#peers+1] = tile
                    end
                end
            end
        end
    end
    if not members[1] then return end
    if handle.view.utility and not handle.view.hidden and T.char.dragButtonGroups then
        local head = 1
        while head <= #members do
            for i = #peers, 1, -1 do
                local other=peers[i]
                local owner=handle.panel.utilityCells.mouseGroup
                local explicit=owner and handle.panel==other.panel
                local nearby=not owner and not other.panel.utilityCells.mouseGroup and T.TouchingTiles(members[head],other)
                if explicit or nearby then
                    members[#members+1]=table.remove(peers,i)
                end
            end
            head = head+1
        end
    end
    local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
    for _, m in ipairs(members) do
        left, top = math.min(left, m.left), math.min(top, m.top)
        right, bottom = math.max(right, m.left+m.size), math.max(bottom, m.top+m.size)
    end
    return {members=members, peers=peers, x=x, y=y, left=left, top=top, right=right, bottom=bottom}
end

local function buttonDropOffset(d)
    local x, y = cursor()
    local dx, dy = x-d.x, d.y-y
    local peerX, peerY
    if T.char.snapButtons then
        peerX, peerY = T.SnapButtonDrag(d.members, d.peers, dx, dy)
    end
    if T.char.snapButtonGrid then
        local m = d.members[1]
        dx = (math.floor(m.col+dx/m.pitch+0.5)-m.col)*m.pitch
        dy = (math.floor(m.row+dy/m.pitch+0.5)-m.row)*m.pitch
    end
    local sw, sh = UIParent:GetWidth()/2, UIParent:GetHeight()/2
    return math.max(-sw-d.left, math.min(peerX or dx, sw-d.right)),
        math.max(-sh-d.top, math.min(peerY or dy, sh-d.bottom))
end

local function paintButtonDrag(ghost)
    if not buttonDrag or InCombatLockdown() then endButtonDrag(); return end
    local m = buttonDrag.members[1]
    local dx, dy = buttonDropOffset(buttonDrag)
    ghost:ClearAllPoints()
    ghost:SetPoint("TOPLEFT", UIParent, "CENTER", m.left+dx, -m.top-dy)
end

local function ghostTile(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:EnableMouse(false)
    T.Fill(frame, "BACKGROUND", 0.18, 0.49, 0.40, 0.9)
    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetPoint("TOPLEFT", 2, -2)
    frame.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    frame.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    return frame
end

local function drawArrangeOutline(frame)
    local function edge(first,last,horizontal)
        local line=frame:CreateTexture(nil,"OVERLAY")
        line:SetColorTexture(.38,.96,.80,.98)
        line:SetPoint(first,frame,first)
        line:SetPoint(last,frame,last)
        if horizontal then line:SetHeight(2) else line:SetWidth(2) end
        return line
    end
    return {edge("TOPLEFT","TOPRIGHT",true),edge("BOTTOMLEFT","BOTTOMRIGHT",true),
        edge("TOPLEFT","BOTTOMLEFT",false),edge("TOPRIGHT","BOTTOMRIGHT",false)}
end

local function showDragGhost(members,manual)
    local ghost = standalone.ghost
    if not ghost then
        ghost = ghostTile(standalone)
        ghost:SetFrameLevel(standalone:GetFrameLevel()+40)
        ghost.tiles = {ghost}
        ghost.landing=CreateFrame("Frame",nil,ghost)
        ghost.landing:SetAllPoints(ghost)
        ghost.landing:EnableMouse(false)
        for _,edge in ipairs(drawArrangeOutline(ghost.landing)) do edge:SetColorTexture(1,.78,.18,1) end
        standalone.ghost = ghost
    end
    ghost.landing:Hide()
    ghost:SetScale(1)
    if manual then ghost:SetScript("OnUpdate",nil) else ghost:SetScript("OnUpdate",paintButtonDrag) end
    for i, m in ipairs(members) do
        local tile = ghost.tiles[i] or ghostTile(ghost)
        ghost.tiles[i] = tile
        tile.command=m.command
        tile:SetSize(m.size, m.size)
        if i > 1 then
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", ghost, "TOPLEFT", m.left-members[1].left, members[1].top-m.top)
        end
        local texture = T.FaceInfo(m.command)
        tile.icon:SetTexture(texture)
        tile:Show()
    end
    for i = #members+1, #ghost.tiles do ghost.tiles[i]:Hide() end
    if not manual then paintButtonDrag(ghost) end
    return ghost
end

local function makeButtonHandle(parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForDrag("LeftButton")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    T.Fill(b, "HIGHLIGHT", 0.37, 0.88, 0.71, 0.36)
    local grip = b:CreateTexture(nil,"OVERLAY")
    grip:SetSize(7, 2)
    grip:SetPoint("TOPLEFT", 3, -3)
    grip:SetColorTexture(0.45, 0.94, 0.76, 0.95)
    b.hiddenMark = T.StyleUIText(b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"))
    b.hiddenMark:SetPoint("CENTER")
    b.hiddenMark:SetText("Hidden")
    b.hiddenShade = T.Fill(b,"BACKGROUND",0.25,0.12,0.12,0.82)
    b:EnableMouseWheel(true)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.entry.label)
        GameTooltip:AddLine(T.CommandName(self.entry.command), 1, 1, 1)
        GameTooltip:AddLine(("Size %d%%"):format(math.floor((self.view.userScale or self.view.scale)*100+0.5)))
        GameTooltip:AddLine("Drag to move. Scroll to resize. Click for visibility and size.", 0.65, 0.84, 0.78)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnMouseDown", function(self, which)
        if which == "LeftButton" then self.dragged = nil; self.grabX, self.grabY = cursor() end
    end)
    b:SetScript("OnMouseUp", function(self, which)
        if which == "LeftButton" then self.grabX, self.grabY = nil, nil end
    end)
    b:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        self.dragged = true
        GameTooltip:Hide()
        local x,y = self.grabX, self.grabY
        if not x then x,y = cursor() end
        self.grabX, self.grabY = nil, nil
        buttonDrag = startButtonDrag(self, x, y)
        if buttonDrag then showDragGhost(buttonDrag.members) end
    end)
    b:SetScript("OnDragStop", function(self)
        local d = buttonDrag
        if not d then return end
        endButtonDrag()
        local first = d.members[1]
        if InCombatLockdown() or not self:IsVisible() or self.view ~= first.view
            or (first.view.page and not first.view.page:IsVisible()) then return end
        local dx, dy = buttonDropOffset(d)
        if first.view.utility then T.MoveUtilityGroup(d.members, dx, dy)
        elseif dx ~= 0 or dy ~= 0 then T.EditButtonView(first.view,"position",first.col+dx/first.pitch,first.row+dy/first.pitch) end
    end)
    b:SetScript("OnMouseWheel", function(self, delta)
        if buttonDrag or InCombatLockdown() then return end
        local size = math.min(2, math.max(0.5, (math.floor((self.view.userScale or self.view.scale)*100+0.5)+10*delta)/100))
        if size ~= (self.view.userScale or self.view.scale) then T.EditButtonView(self.view, "scale", size) end
    end)
    b:SetScript("OnClick", function(self, which)
        if InCombatLockdown() then return end
        local view, e = self.view, self.entry
        local function resetPosition() T.EditButtonView(view, "position", e.homeCol or e.col, e.homeRow or e.row) end
        if which == "RightButton" then
            resetPosition()
        elseif not self.dragged then
            T.ContextMenu(self,function(_,menu)
                menu:CreateTitle(e.label)
                menu:CreateButton(view.hidden and "Show button" or "Hide button",function()
                    T.EditButtonView(view,"hidden",not view.hidden)
                end)
                local sizes = menu:CreateButton("Button size")
                for _, percent in ipairs({50,75,100,125,150,175,200}) do
                    sizes:CreateRadio(percent.."%", function(v) return (view.userScale or view.scale) == v end,
                        function(v) T.EditButtonView(view,"scale",v) end, percent/100)
                end
                menu:CreateButton("Restore position",resetPosition)
                if view.utility then
                    T.MouseGroupMenu(menu,view.panel,view)
                    if view.panel.clusterKey=="NativeMouse" or view.panel.utilityCells.mouseGroup then
                        menu:CreateButton("Manage groups from this button…",function()
                            if self.view==view and self:IsVisible() then T.OpenMouseGroupEditor(e.command) end
                        end)
                    end
                end
            end)
        end
    end)
    return b
end

local function buttonHandles(panel, enabled)
    if not enabled and not panel.buttonHandles then return end
    local handles = panel.buttonHandles or {}
    panel.buttonHandles = handles
    local entries = enabled and panel.buttonViews or {}
    for i, view in ipairs(entries) do
        local b = handles[i] or makeButtonHandle(standalone)
        handles[i] = b
        b.panel, b.view, b.entry = panel, view, view.entry
        b:ClearAllPoints()
        b:SetAllPoints(view.anchor)
        local empty = T.char.hideUnused and view.empty
        b.hiddenMark:SetText(view.hidden and "Hidden" or "Empty")
        b.hiddenMark:SetShown(view.hidden or empty)
        b.hiddenShade:SetShown(view.hidden or empty)
        if view.hidden then b.hiddenShade:SetColorTexture(0.25,0.12,0.12,0.82)
        elseif empty then b.hiddenShade:SetColorTexture(0.07,0.13,0.15,0.65) end
        b:SetShown(not view.page or view.page:IsVisible())
    end
    for i=#entries+1,#handles do handles[i]:Hide() end
end

-- A resize gesture keeps the original anchor and relative size of each keypad.
-- Only an explicit arrange command may pack them into rows.
local function resizeTargets(panel)
    local targets={minimum=0,maximum=math.huge,source=panel.zoom}
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local function add(p)
        local _,_,w,h=T.ClusterExtents(p)
        targets.minimum=math.max(targets.minimum,(p.minZoom or .5)/p.zoom)
        targets.maximum=math.min(targets.maximum,(p.maxZoom or 2)/p.zoom,sw/(w*p.zoom),sh/(h*p.zoom))
        targets[#targets+1]={panel=p,x=p.layoutX,y=p.layoutY,scale=p.zoom}
    end
    add(panel)
    if not panel.editPreview and T.char.linkPanelSizes and T.IsArrangementKeypad and T.IsArrangementKeypad(panel) then
        for _,p in ipairs(panels) do
            if p~=panel and not p.editPreview and p.zoom and p:IsVisible() and T.IsArrangementKeypad(p) then add(p) end
        end
    end
    return targets
end

local function resizeTo(targets,zoom)
    local factor=math.min(targets.maximum,math.max(targets.minimum,zoom/targets.source))
    if math.abs(factor-(targets.factor or 1))<.000001 then return end
    for _,m in ipairs(targets) do
        place(m.panel,m.x,m.y,m.scale*factor,true,m.scale,true)
    end
    targets.factor=factor
end

-- Consecutive wheel ticks are one resize. Reusing the first anchors lets a
-- player reverse the wheel at a screen edge and return to the same position.
local function continuingWheel(panel,now)
    local run=wheelRun
    if not run or run.panel~=panel or not now or now-run.time>.45 or run.layout~=T.char.clusterLayout
        or run.undo~=T.char.autoArrangeUndo or run.preset~=T.char.active or run.mode~=T.char.layout
        or run.link~=T.char.linkPanelSizes or run.group~=T.char.dragReminderGroups then return end
    for key,change in pairs(run.undo) do
        if not T.SamePanelPlacement(run.layout[key],change.after) then return end
    end
    return run
end

-- Only a visible button or its narrow fringe can receive a drop. The empty
-- rectangle between distant members of a named group remains usable space.
local function mouseDropTargets(source,cursorX,cursorY)
    local cx,cy=UIParent:GetCenter()
    local x,y=cursorX-cx,cursorY-cy
    local fringe=6*PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
    local best,gap,distance=nil,fringe*fringe,math.huge
    local member,sourceGap,sourceDistance=nil,math.huge,math.huge
    for _,panel in ipairs(panels) do
        if panel.mouseArrangeOutlines and panel:IsVisible() then
            local pitch=panel.zoom*T.buttonSize
            for _,outline in ipairs(panel.mouseArrangeOutlines) do
                if outline:IsVisible() then
                    for _,view in ipairs(outline.views) do
                        local left,top=panel.layoutX+view.col*pitch,panel.layoutY-view.row*pitch
                        local size=view.scale*pitch
                        local rx,ry=x-left,top-y
                        local gx,gy=math.max(0,-rx,rx-size),math.max(0,-ry,ry-size)
                        local outside=gx*gx+gy*gy
                        local center=(rx-size/2)^2+(ry-size/2)^2
                        if outline==source then
                            if outside<=size*size and (outside<sourceGap or (outside==sourceGap and center<sourceDistance)) then
                                member,sourceGap,sourceDistance=view,outside,center
                            end
                        elseif outside<=gap then
                            if outside<gap or center<=distance then
                                best,gap,distance=outline,outside,center
                            end
                        end
                    end
                end
            end
        end
    end
    if sourceGap==0 and gap>0 then best=nil end
    return best,member,x,y
end

local function samePreview(a,b)
    if a==b then return true end
    if not a or #a~=#b then return false end
    for i,t in ipairs(b) do
        local p=a[i]
        if p.command~=t.command or p.left~=t.left or p.top~=t.top or p.size~=t.size then return false end
    end
    return true
end

local function updateMouseEdit(state,dx,dy,finished)
    local edit=state.mouseEdit
    local factor=1
    if state.resize then
        local w,h=edit.width,edit.height
        factor=1+(dx*w-dy*h)/(w*w+h*h)
        dx,dy=0,0
    end
    if not state.started then
        local jitter=3*PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
        if state.resize and math.abs(factor-1)*math.max(edit.width,edit.height)<jitter
            or not state.resize and dx*dx+dy*dy<jitter*jitter then
            if finished then stopDrag() end
            return
        end
        state.started=true
    end
    local outline,drop,blocked
    if edit.pull then
        local hit,member,x,y=mouseDropTargets(state.sourceOutline,state.cursorX+dx,state.cursorY+dy)
        outline=hit or state.sourceOutline
        if hit then
            drop=T.MouseJoinDrop(edit,hit.views,dx,dy)
            blocked=not drop
        elseif member then
            drop,blocked=T.MouseReorderDrop(edit,outline.views,member,x,y)
        end
        local label
        if drop and drop.kind=="reshape" then label=drop.axis=="row" and "Drop for a row" or "Drop for a column"
        elseif drop and drop.kind=="reorder" then label=("Insert at %d of %d"):format(drop.index,drop.count)
        elseif drop and drop.kind=="swap" then label="Drop to swap" end
        setMouseDropTarget(state,drop and drop.kind~="stay" and outline or nil,label)
    end
    if drop then dx,dy=drop.dx,drop.dy
    else dx,dy,factor=T.ClampMouseComponent(edit,dx,dy,factor) end
    if finished then
        stopDrag()
        if blocked=="blocked" then
            T.Say("There isn't room for that arrangement. Try the other end or direction.")
        elseif blocked then
            T.Say("This group cannot accept the button here. Try another group or drop in empty space.")
        elseif not drop or drop.kind~="stay" then
            T.CommitMouseComponent(edit,dx,dy,factor,drop)
        end
        return
    end
    local projected=drop and drop.kind~="stay" and drop.tiles or nil
    local tiles=projected or state.tiles
    if not samePreview(state.shownTiles,tiles) or (state.shaded==true)~=(projected~=nil) then
        state.ghost=showDragGhost(tiles,true)
        state.shownTiles=tiles
        shadePreviewSource(state,projected)
        state.ghost.landing:SetShown(projected~=nil)
    end
    local first=state.tiles[1]
    local left=edit.left+dx+(first.left-edit.left)*factor
    local top=edit.top+dy+(-first.top-edit.top)*factor
    if projected then left,top=projected[1].left,-projected[1].top end
    state.ghost:SetScale(factor)
    state.ghost:SetPoint("TOPLEFT",UIParent,"CENTER",left/factor,top/factor)
end

local function moveWithCursor(released)
    if not drag then return end
    if InCombatLockdown() then controller:Hide(); return end
    if gesture and gesture.layout~=T.char.clusterLayout then stopDrag(); return end
    local x, y = cursor()
    local dx, dy = x-drag.cursorX, y-drag.cursorY
    local panel = drag.panel
    local finished = released == true or not IsMouseButtonDown("LeftButton")
    if not finished and dx==drag.lastX and dy==drag.lastY then return end
    drag.lastX,drag.lastY=dx,dy
    if drag.mouseEdit then
        updateMouseEdit(drag,dx,dy,finished)
        return
    end
    if drag.watch then
        if drag.resize then T.ResizeWatchDrag(drag.watch,dx,-dy,drag.groupGrip and "GROUPBOTTOMRIGHT" or "BOTTOMRIGHT")
        elseif dx~=0 or dy~=0 or drag.watch.moved then T.MoveWatchDrag(drag.watch,dx,-dy,finished) end
    elseif drag.resize then
        local w,h=drag.width,drag.height
        resizeTo(drag.targets,drag.scale+(dx*w-dy*h)/(w*w+h*h))
    else
        x, y = drag.x + dx, drag.y + dy
        if (panel.editPreview or T.char.snapPanels) and (dx ~= 0 or dy ~= 0) then
            x, y = T.SnapEditCluster(panel, x, y, finished, not panel.editPreview and panels or nil)
        end
        place(panel, x, y, drag.scale, true, nil, true)
    end
    if finished then
        if panel.watchLayer then T.RebuildWatchGroups() end
        stopDrag()
    end
end

local function borderTarget(panel)
    return T.char and T.char.active~="off" and panel.zoom and panel:IsVisible()
        and T.CanSetPanelBorderPolicy(panel)
end

function T.BorderPanelLabel(panel)
    local list=panel.utilityCells
    if not list or not list.mouseGroup then return panel.clusterName end
    local count,left,right,top,bottom,sample=0
    for _,view in ipairs(panel.buttonViews or {}) do
        if not view.hidden and not (T.char.hideUnused and view.empty) then
            count=count+1
            left=math.min(left or view.col,view.col); right=math.max(right or view.col,view.col)
            top=math.min(top or view.row,view.row); bottom=math.max(bottom or view.row,view.row)
            if not sample and view.entry.command then
                local command=view.entry.command
                local context=C_KeyBindings and C_KeyBindings.GetBindingContextForAction(command)
                local chord=GetBindingKey(command,nil,context)
                if chord then sample=T.MouseKeyName(chord,true) end
            end
        end
    end
    if count==0 then return panel.clusterName end
    local shape=count>1 and (bottom-top<=.15 and "row" or right-left<=.15 and "column")
    local detail=(shape and shape..", " or "")..count..(count==1 and " button" or " buttons")
    return panel.clusterName.." · "..detail..(sample and " · "..sample or "")
end

function T.BorderPanelTargets()
    local targets={}
    for _,panel in ipairs(panels) do
        if not panel.editPreview and borderTarget(panel) then targets[#targets+1]=panel end
    end
    table.sort(targets,function(a,b)
        if a.clusterName==b.clusterName then return a.clusterKey<b.clusterKey end
        return a.clusterName<b.clusterName
    end)
    return targets
end

function T.CapturePanelBorderTarget(panel)
    if not borderTarget(panel) then return end
    local key,profile=T.PanelBorderKey(panel),T.char.active
    local list=panel.utilityCells
    local group=list and list.mouseGroup
    local function membership()
        local groups=group and T.char.mouseGroups and T.char.mouseGroups[list.mouseScope]
        return groups and groups[group]
    end
    local original=membership()
    local function current()
        return not InCombatLockdown() and T.char.active==profile and borderTarget(panel) and T.PanelBorderKey(panel)==key
            and (not group or original and membership()==original)
    end
    return {key=key,panel=panel,current=current}
end

function T.AppendPanelBorderMenu(menu,panel)
    local target=T.CapturePanelBorderTarget(panel)
    if not target then return end
    local key,current=target.key,target.current
    for _,option in ipairs({{"Inherit","inherit"},{"Always show","always"},{"Hide","never"}}) do
        menu:CreateRadio(option[1],function(id) return T.GetPanelBorderPolicy(key)==id end,function(id)
            if current() then T.SetPanelBorderPolicy(key,id) end
        end,option[2])
    end
    if panel.utilityCells and panel.utilityCells.mouseGroup then
        menu:CreateDivider()
        menu:CreateButton("Border only this mouse group",function()
            if not current() then return end
            local selected,keys=T.MouseBorderKeys(panel)
            if selected==key then T.SetOnlyPanelBorderPolicy(selected,keys) end
        end)
    end
    menu:CreateDivider()
    menu:CreateButton("Choose panel artwork…",function()
        if current() then T.OpenPanelBorderArtwork(target) end
    end)
end

local function startPanelDrag(panel,button,resize,groupGrip)
    if InCombatLockdown() then controller:Hide(); return end
    if button ~= "LeftButton" or drag then return end
    beginGesture(panel)
    local x, y = cursor()
    drag = {panel = panel, cursorX = x, cursorY = y, x = panel.layoutX, y = panel.layoutY,
        scale = panel.zoom, resize = resize, groupGrip = groupGrip}
    if panel.watchLayer then
        local pull=not resize and panel.watchGroup and T.ArrangingPanels() and IsShiftKeyDown()
        drag.watch=T.BeginWatchDrag(panel,pull)
    elseif drag.resize then
        local anchor=panel.utilityCells and panel.utilityHandleAnchor or panel
        drag.width,drag.height=anchor:GetWidth(),anchor:GetHeight()
        drag.targets=resizeTargets(panel)
    end
    controller:SetScript("OnUpdate", moveWithCursor)
end

local function wheelPanel(panel,delta)
    if InCombatLockdown() then controller:Hide(); return end
    if drag or delta==0 then return end
    local now=GetTime and GetTime()
    local run=continuingWheel(panel,now)
    beginGesture(panel)
    if run then
        gesture.wheelRun=run
        for key,change in pairs(run.undo) do gesture.changes[key]={before=change.before} end
    else
        run={panel=panel,layout=gesture.layout,preset=T.char.active,mode=T.char.layout,
            link=T.char.linkPanelSizes,group=T.char.dragReminderGroups,
            previousUndo=T.char.autoArrangeUndo,previousRowGap=T.char.rowGapUndo}
        if not panel.watchLayer then run.targets=resizeTargets(panel) end
    end
    if panel.watchLayer then
        T.ScaleWatchByWheel(panel,delta,"BOTTOMRIGHT")
    else
        resizeTo(run.targets,(math.floor(panel.zoom*20+.5)+delta)/20)
    end
    finishGesture()
    local undo=T.char.autoArrangeUndo
    if now and not panel.editPreview and undo and undo~=run.previousUndo then
        run.time,run.undo=now,undo
        wheelRun=run
    end
end

local function resizeGrip(parent,size)
    local corner=CreateFrame("Button",nil,parent)
    corner:SetSize(size,size)
    corner:EnableMouse(true)
    corner:SetPoint("BOTTOMRIGHT")
    corner:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    corner:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    corner:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    return corner
end

local function openPanelMenu(panel,owner,view)
    if InCombatLockdown() or not owner:IsVisible() then return end
    local function menuActions(menu)
        if view then
            for _,axis in ipairs({"row","column"}) do
                local strip=T.MouseStripCandidate(view,axis)
                if strip then
                    menu:CreateButton(("Group this %s of %d buttons"):format(axis,strip.count),function()
                        local ok,reason=T.GroupMouseStrip(strip)
                        if not ok and reason then T.Say(reason) end
                    end)
                end
            end
        end
        if borderTarget(panel) then
            local border=menu:CreateButton("Panel border")
            T.AppendPanelBorderMenu(border,panel)
        end
        if not panel.editPreview and panel.utilityCells and
            (panel.clusterKey=="NativeMouse" or panel.utilityCells.mouseGroup) then
            T.MouseGroupMenu(menu,panel)
        end
        if panel.editPreview then
            menu:CreateButton("Hide Tartarus clusters",T.ToggleEditPreviews)
        else
            menu:CreateButton("Done arranging",function() controller:Hide() end)
        end
    end
    if panel.watchLayer then
        T.OpenWatchOptions(owner,menuActions)
    else
        T.ContextMenu(owner,function(_,menu)
            menu:CreateTitle(T.BorderPanelLabel(panel))
            menuActions(menu)
        end)
    end
end

-- Only the grip accepts clicks. In an L-shaped group the empty part of the
-- outline can overlap another panel that the player still needs to reach.
local outlinePool={}
local function watchAtCursor(group)
    local x,y=cursor()
    local cx,cy=UIParent:GetCenter()
    x,y=x-cx,y-cy
    for _,p in ipairs(group) do
        if x>=p.layoutX and x<=p.layoutX+p:GetWidth()*p.zoom
            and y<=p.layoutY and y>=p.layoutY-p:GetHeight()*p.zoom then return p end
    end
end

local function makeWatchOutline()
    local frame=CreateFrame("Frame",nil,standalone)
    frame:EnableMouse(false)
    frame:SetFrameLevel(standalone:GetFrameLevel()+8)
    drawArrangeOutline(frame)
    local corner=resizeGrip(frame,16)
    frame.corner=corner
    corner:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine("Resize reminder group")
        GameTooltip:AddLine("Drag this corner or scroll to resize the whole group.",1,1,1)
        GameTooltip:Show()
    end)
    corner:SetScript("OnLeave",function() GameTooltip:Hide() end)
    corner:SetScript("OnMouseDown",function(self,button)
        if not frame.group or not self:IsVisible() or button~="LeftButton" then return end
        if IsShiftKeyDown() then
            -- At minimum zoom the grip can cover most of the last reminder.
            -- A Shift-drag over that icon still takes it out of the group.
            local p=watchAtCursor(frame.group)
            if p then startPanelDrag(p,button,false,false); return end
        end
        startPanelDrag(frame.group[1],button,true,true)
    end)
    corner:SetScript("OnMouseUp",function(self,button)
        if button=="LeftButton" and drag then moveWithCursor(true)
        elseif button=="RightButton" and frame.group and self:IsVisible() and not InCombatLockdown() then
            local p=watchAtCursor(frame.group)
            if p then openPanelMenu(p,self) else T.OpenWatchOptions(self) end
        end
    end)
    corner:EnableMouseWheel(true)
    corner:SetScript("OnMouseWheel",function(self,delta)
        if frame.group and self:IsVisible() then wheelPanel(frame.group[1],delta) end
    end)
    return frame
end

function T.UpdateWatchOutline(group)
    local outline=group and group.arrangeOutline
    if not outline then return end
    local left,top,right,bottom
    for _,p in ipairs(group) do
        left=math.min(left or p.layoutX,p.layoutX)
        top=math.max(top or p.layoutY,p.layoutY)
        local r,b=p.layoutX+p:GetWidth()*p.zoom,p.layoutY-p:GetHeight()*p.zoom
        right=math.max(right or r,r)
        bottom=math.min(bottom or b,b)
    end
    outline:SetPoint("TOPLEFT",UIParent,"CENTER",left,top)
    outline:SetSize(right-left,top-bottom)
end

function T.RefreshWatchOutlines(groups)
    for _,outline in ipairs(outlinePool) do
        local old=outline.group
        if old then
            old.arrangeOutline=nil
            for _,p in ipairs(old) do if p.handle then p.handle.corner:Show() end end
            outline.group=nil
        end
    end
    local used=0
    if controller and controller==standalone and controller:IsVisible() and not controller.buttonsMode
        and T.char.dragReminderGroups~=false and not T.editingBlizzard and not InCombatLockdown() then
        for _,group in ipairs(groups or T.GetWatchGroups()) do
            local visible=true
            for _,p in ipairs(group) do
                if not p.handle or not p.handle:IsVisible() or not p:IsVisible() then visible=false;break end
            end
            if visible then
                used=used+1
                local outline=outlinePool[used] or makeWatchOutline()
                outlinePool[used]=outline
                outline.group,group.arrangeOutline=group,outline
                for _,p in ipairs(group) do p.handle.corner:Hide() end
                T.UpdateWatchOutline(group)
                outline:Show()
            end
        end
    end
    for i=used+1,#outlinePool do outlinePool[i]:Hide() end
end

local function startMouseOutline(outline,view,button,resize)
    if button~="LeftButton" or drag or not outline:IsVisible() or InCombatLockdown() then return end
    local panel=outline.panel
    local views=outline.views
    local edit=view and IsShiftKeyDown() and T.BeginMousePull(view)
    if edit then
        resize=false
        views={view}
    elseif outline.partial then
        edit=T.BeginMouseComponent(panel,views)
    end
    if not edit then
        if not outline.partial then startPanelDrag(panel,button,resize) end
        return
    end
    local tiles={}
    local pitch=panel.zoom*T.buttonSize
    for _,v in ipairs(views) do
        tiles[#tiles+1]={command=v.entry.command,left=panel.layoutX+v.col*pitch,
            top=-panel.layoutY+v.row*pitch,size=v.scale*pitch}
    end
    local x,y=cursor()
    wheelRun=nil
    drag={panel=panel,mouseEdit=edit,sourceOutline=outline,tiles=tiles,cursorX=x,cursorY=y,resize=resize}
    GameTooltip:Hide()
    controller:SetScript("OnUpdate",moveWithCursor)
end

local function mouseViewAtGrip(outline)
    local x,y=cursor()
    local cx,cy=UIParent:GetCenter()
    local p=outline.panel
    local pitch=p.zoom*T.buttonSize
    x,y=(x-cx-p.layoutX)/pitch,(p.layoutY-(y-cy))/pitch
    for _,v in ipairs(outline.views) do
        if x>=v.col and x<=v.col+v.scale and y>=v.row and y<=v.row+v.scale then return v end
    end
end

local function wireMouseTarget(target,outline,grip)
    target:EnableMouse(true)
    target:EnableMouseWheel(true)
    target:SetScript("OnEnter",function(self)
        if drag then return end
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine(outline.panel.clusterName)
        GameTooltip:AddLine(grip and "Drag this corner to resize the group." or "Shift-drag onto a button to reorder or join its group. Drop in empty space to pull it out.",1,1,1,true)
        if not grip then GameTooltip:AddLine("To turn a row into a column, drag just above or below either end while holding Shift.",1,1,1,true) end
        GameTooltip:Show()
    end)
    target:SetScript("OnLeave",function() GameTooltip:Hide() end)
    target:SetScript("OnMouseDown",function(self,which)
        if not self:IsVisible() then return end
        local view=self.view
        if grip and IsShiftKeyDown() then view=mouseViewAtGrip(outline) end
        startMouseOutline(outline,view,which,grip)
    end)
    target:SetScript("OnMouseUp",function(self,which)
        if which=="LeftButton" and drag then moveWithCursor(true)
        elseif which=="RightButton" then openPanelMenu(outline.panel,self,self.view or mouseViewAtGrip(outline)) end
    end)
    target:SetScript("OnMouseWheel",function(self,delta)
        if drag or delta==0 or not self:IsVisible() or InCombatLockdown() then return end
        local panel=outline.panel
        if not outline.partial then wheelPanel(panel,delta);return end
        local edit=T.BeginMouseComponent(panel,outline.views)
        if edit then
            local factor=(math.floor(panel.zoom*20+.5)+delta)/(20*panel.zoom)
            T.CommitMouseComponent(edit,0,0,factor)
        end
    end)
end

local function hideMouseOutlines(panel,first)
    local frames=panel.mouseArrangeOutlines
    if not frames then return end
    for i=first or 1,#frames do
        if drag and drag.mouseEdit and frames[i]:IsShown() then
            drag.lastX=nil
            if drag.dropOutline==frames[i] then setMouseDropTarget(drag,nil) end
        end
        frames[i]:Hide()
    end
end

local function syncMouseOutlines(panel)
    if drag and drag.mouseEdit then
        drag.lastX=nil
        if drag.dropOutline and drag.dropOutline.panel==panel then setMouseDropTarget(drag,nil) end
    end
    local sets=T.MouseArrangeSets(panel)
    local frames=panel.mouseArrangeOutlines or {}
    panel.mouseArrangeOutlines=frames
    for i,views in ipairs(sets) do
        local f=frames[i]
        if not f then
            f=CreateFrame("Frame",nil,standalone)
            f.panel,f.members=panel,{}
            f:EnableMouse(false)
            f:SetFrameLevel(standalone:GetFrameLevel()+8)
            f.edges=drawArrangeOutline(f)
            f.dropLabel=T.StyleUIText(f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"))
            f.dropLabel:SetPoint("BOTTOM",f,"TOP",0,2)
            f.dropLabel:Hide()
            f.corner=resizeGrip(f,16)
            f.corner:SetFrameLevel(f:GetFrameLevel()+2)
            wireMouseTarget(f.corner,f,true)
            frames[i]=f
        end
        f.views,f.partial=views,#sets>1
        local left,top,w,h=T.MouseGroupBounds(panel,views)
        f:SetScale(panel.zoom)
        f:SetPoint("TOPLEFT",panel,"TOPLEFT",left,-top)
        f:SetSize(w,h)
        f.corner:SetScale(1/panel.zoom)
        for j,v in ipairs(views) do
            local hit=f.members[j]
            if not hit then
                hit=CreateFrame("Frame",nil,f)
                wireMouseTarget(hit,f,false)
                f.members[j]=hit
            end
            hit.view=v
            hit:ClearAllPoints()
            hit:SetAllPoints(v.anchor)
            hit:Show()
        end
        for j=#views+1,#f.members do f.members[j].view=nil;f.members[j]:Hide() end
        f:Show()
    end
    hideMouseOutlines(panel,#sets+1)
end

local function isMousePanel(panel)
    return panel.utilityCells and (panel.clusterKey=="NativeMouse" or panel.utilityCells.mouseGroup)
end

function T.MouseArrangeVisibilityChanged(panel)
    if not isMousePanel(panel) or not T.ArrangingPanels() or T.MovingButtons() or T.editingBlizzard
        or InCombatLockdown() or not panel.handle or not panel:IsVisible() then return end
    if drag and drag.panel==panel then stopDrag() end
    T.AnchorUtilityHandle(panel,panel.handle)
    syncMouseOutlines(panel)
end

local function makeHandle(panel)
    -- Only the unprotected handles depend on the panels. Closing this controller
    -- during combat never changes the geometry or visibility of an action button.
    local handle = CreateFrame("Frame", nil, controller)
    handle:SetAllPoints(panel)
    handle:EnableMouse(true)
    if panel.editPreview then
        handle:SetFrameLevel(panel:GetFrameLevel() + 5)
        T.Fill(handle, "ARTWORK", 0.10, 0.36, 0.55, 0.40)
    else T.Fill(handle, "ARTWORK", 0.035, 0.09, 0.11, 0.56) end
    handle.label = T.StyleUIText(handle:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    handle.label:SetPoint("CENTER")
    panel.handle = handle
    caption(panel)

    local corner=resizeGrip(handle,panel.pinShortcut and 10 or 20)
    handle.corner=corner
    local function describe(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine(T.BorderPanelLabel(panel))
        local group=panel.watchGroup
        if group and group.arrangeOutline then
            GameTooltip:AddLine(("%d reminders · Drag to move the group. Shift-drag to pull this reminder out."):format(#group),1,1,1)
        elseif self==corner then
            local linked=T.char.linkPanelSizes and not panel.editPreview and T.IsArrangementKeypad and T.IsArrangementKeypad(panel)
            GameTooltip:AddLine(linked and "Drag to resize linked keypads." or "Drag to resize this panel.",1,1,1)
        end
        if self==handle then
            GameTooltip:AddLine(panel.watchLayer and "Right-click for reminder and panel options." or "Right-click for panel options.",1,1,1)
        end
        GameTooltip:Show()
    end
    handle:SetScript("OnEnter",describe)
    handle:SetScript("OnLeave",function() GameTooltip:Hide() end)
    corner:SetScript("OnEnter",describe)
    corner:SetScript("OnLeave",function() GameTooltip:Hide() end)
    local function start(self,button)
        if self:IsVisible() then startPanelDrag(panel,button,self==corner) end
    end
    local function finish(_,button)
        if button=="RightButton" then openPanelMenu(panel,handle)
        elseif button=="LeftButton" and drag then moveWithCursor(true) end
    end
    local function wheel(_,delta) wheelPanel(panel,delta) end
    for _, target in ipairs({handle, corner}) do
        target:SetScript("OnMouseDown", start)
        target:SetScript("OnMouseUp", finish)
        target:EnableMouseWheel(true)
        target:SetScript("OnMouseWheel", wheel)
    end
    return handle
end

function T.NewCluster(parent, key, label, editPreview)
    local panel = CreateFrame("Frame", "TartarusDeck" .. (editPreview and "Preview" or "") .. key, parent)
    panel.clusterKey, panel.clusterName = key, label
    panel.editPreview = editPreview == true
    panel:SetFrameStrata(editPreview and "HIGH" or "MEDIUM")
    panel:SetScript("OnShow", function()
        if panel.zoom and controller and controller:IsVisible() and not InCombatLockdown()
            and panel.editPreview == (T.editingBlizzard == true) then
            local handle = panel.handle or makeHandle(panel)
            local mouse=not panel.editPreview and isMousePanel(panel)
            handle:SetShown(not mouse and not panel.mouseDormant and not T.MovingButtons())
            if mouse and not panel.mouseDormant and not T.MovingButtons() then syncMouseOutlines(panel) end
            if panel.watchGroup and T.ArrangingPanels() and not T.MovingButtons() then T.RefreshWatchOutlines() end
        end
    end)
    panel:SetScript("OnHide", function()
        if drag and (drag.panel==panel or drag.watch and not drag.watch.pullSingle
            and panel.watchGroup and panel.watchGroup==drag.panel.watchGroup) then stopDrag() end
        if buttonDrag then
            for _, m in ipairs(buttonDrag.members) do
                if m.panel == panel then endButtonDrag(); break end
            end
        end
        buttonHandles(panel, false)
        if panel.handle then panel.handle:Hide() end
        hideMouseOutlines(panel)
        if panel.watchGroup and panel.watchGroup.arrangeOutline then T.RefreshWatchOutlines() end
    end)
    panels[#panels+1] = panel
    return panel
end

function T.CloseArrangement()
    if controller and controller:IsShown() then controller:Hide() end
end

function T.ArrangingPanels()
    return standalone and standalone:IsShown()
end

function T.MovingButtons()
    return T.ArrangingPanels() and standalone.buttonsMode
end

function T.ArrangeMouseLayout(editButtons)
    if not T.CanArrangeMouseGroups() then return end
    if T.ArrangingPanels() then
        endButtonDrag()
        standalone.buttonsMode=editButtons or nil
        T.SyncArrangement()
        T.RefreshButtonVisibility()
    else T.ToggleArrangement(true,editButtons) end
end

local handlesPending
function T.QueueButtonHandles()
    if handlesPending or not T.MovingButtons() or InCombatLockdown() then return end
    handlesPending = true
    C_Timer.After(0, function()
        handlesPending = nil
        if T.MovingButtons() and not InCombatLockdown() then T.SyncArrangement() end
    end)
end

function T.UseArrangementHost(host)
    if controller ~= host then
        T.CloseArrangement()
        controller = host
        controller:SetScript("OnHide", function(self)
            stopDrag(self)
            if self == standalone then
                T.RefreshWatchOutlines({})
                endButtonDrag()
                self.buttonsMode = nil
                T.RefreshButtonVisibility()
                if T.PaintWatches then T.PaintWatches() end
            end
        end)
    end
    controller:Show()
    if T.PaintWatches then T.PaintWatches() end
end

function T.SyncArrangement()
    wheelRun=nil
    if not controller or not controller:IsVisible() then return end
    local any, editable, utilities = false, false, false
    local buttonsMode = standalone and controller == standalone and standalone.buttonsMode
    for _, panel in ipairs(panels) do
        if panel:IsVisible() and panel.zoom and panel.editPreview == (T.editingBlizzard == true) then
            local handle = panel.handle or makeHandle(panel)
            local show=not buttonsMode and not panel.mouseDormant
            if show and panel.utilityCells then show=T.AnchorUtilityHandle(panel,handle) end
            if show and not panel.editPreview and isMousePanel(panel) then
                handle:Hide()
                syncMouseOutlines(panel)
            else
                hideMouseOutlines(panel)
                handle:SetShown(show)
            end
            if panel.buttonViews then editable = true end
            if panel.utilityCells then utilities = true end
            buttonHandles(panel, buttonsMode and panel.buttonViews)
            any = true
        else
            if panel.handle then panel.handle:Hide() end
            hideMouseOutlines(panel)
            buttonHandles(panel, false)
        end
    end
    if controller == standalone then
        if buttonsMode and drag then stopDrag() end
        T.RefreshWatchOutlines()
        local canGroup=utilities and T.CanArrangeMouseGroups()
        standalone.groups:SetShown(canGroup)
        standalone.mode:ClearAllPoints()
        standalone.mode:SetPoint("RIGHT",canGroup and standalone.groups or standalone.done,"LEFT",-5,0)
        standalone.mode:SetShown(editable or buttonsMode)
        standalone.mode:SetText(buttonsMode and "Move panels" or "Move buttons")
        standalone.reset:SetShown(buttonsMode)
        standalone.snapButtons:SetShown(buttonsMode)
        standalone.snapButtonGrid:SetShown(buttonsMode)
        standalone.dragGroups:SetShown(buttonsMode and utilities)
        if buttonsMode then
            standalone.snapButtons:SetText(T.char.snapButtons and "Snap to buttons · On" or "Snap to buttons · Off")
            standalone.snapButtonGrid:SetText(T.char.snapButtonGrid and "Snap to grid · On" or "Snap to grid · Off")
            standalone.dragGroups:SetText(T.char.dragButtonGroups and "Drag groups · On" or "Drag groups · Off")
        end
        standalone.auto:SetShown(not buttonsMode)
        standalone.auto:ClearAllPoints()
        standalone.auto:SetPoint("RIGHT", editable and standalone.mode or standalone.done, "LEFT", -5, 0)
        local width=buttonsMode and (utilities and 790 or 645) or editable and 664 or 542
        width=width+(canGroup and 119 or 0)
        standalone.bar:SetSize(width,42)
        standalone.bar:SetScale(math.min(1,(UIParent:GetWidth()-12)/width))
        standalone.hint:SetShown(not buttonsMode)
        standalone.buttonHint:SetShown(buttonsMode)
    end
    if not any then controller:Hide() end
end

function T.ToggleArrangement(fromEditor, editButtons)
    if T.editingBlizzard then T.ToggleEditPreviews(); return end
    if controller and controller:IsShown() then controller:Hide(); return end
    if InCombatLockdown() then T.Say("Arrange the action bars after combat."); return end
    if T.char.active=="off" or not (T.char.bars or (T.StickAngle and T.StickAngle.CircleEnabled())) then
        T.Say("Enable the action bars or direction circle to arrange them.")
        return
    end
    if not standalone then
        standalone = CreateFrame("Frame", "TartarusDeckArrange", UIParent)
        standalone:SetFrameStrata("DIALOG")
        standalone:SetAllPoints(UIParent)
        standalone:EnableMouse(false)
        local bar = CreateFrame("Frame", nil, standalone)
        standalone.bar = bar
        bar:SetSize(408, 42)
        bar:SetPoint("TOP", UIParent, "TOP", 0, -26)
        bar:SetFrameLevel(standalone:GetFrameLevel()+30)
        T.Fill(bar, "BACKGROUND", 0.05, 0.08, 0.10, 0.96)
        local hint = T.StyleUIText(bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
        standalone.hint = hint
        hint:SetPoint("LEFT", 12, 0)
        hint:SetText("Drag · Scroll to resize · Right-click for options")
        local info = CreateFrame("Frame", nil, bar)
        info:SetPoint("TOP",bar,"BOTTOM",0,0)
        info:SetSize(580,24)
        T.Fill(info,"BACKGROUND",0.05,0.08,0.10,0.96)
        local detail = T.StyleUIText(info:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"))
        detail:SetPoint("CENTER")
        detail:SetText("Drag to move · Scroll to resize · Click to hide or show · Right-click to restore position")
        info:Hide()
        standalone.buttonHint = info
        local done = T.StyleUIButton(CreateFrame("Button", "TartarusDeckArrangeDone", bar, "UIPanelButtonTemplate"))
        standalone.done = done
        done:SetSize(132, 28)
        done:SetPoint("RIGHT", -7, 0)
        done:SetText("Done arranging")
        done:SetScript("OnClick", function()
            standalone:Hide()
            if standalone.fromEditor and not InCombatLockdown() then T.OpenEditor() end
        end)
        local groups=T.StyleUIButton(CreateFrame("Button","TartarusDeckArrangeMouseGroups",bar,"UIPanelButtonTemplate"))
        groups:SetSize(114,28); groups:SetPoint("RIGHT",done,"LEFT",-5,0)
        groups:SetText("Mouse groups…")
        groups:SetScript("OnClick",function() T.OpenMouseGroupEditor() end)
        standalone.groups=groups
        local mode = T.StyleUIButton(CreateFrame("Button", "TartarusDeckArrangeButtons", bar, "UIPanelButtonTemplate"))
        mode:SetSize(114,28)
        mode:SetPoint("RIGHT", done, "LEFT", -5, 0)
        mode:SetScript("OnClick", function()
            if InCombatLockdown() then return end
            endButtonDrag()
            standalone.buttonsMode = not standalone.buttonsMode
            T.SyncArrangement()
            T.RefreshButtonVisibility()
        end)
        standalone.mode = mode
        local auto = T.StyleUIButton(CreateFrame("Button","TartarusDeckArrangeAuto",bar,"UIPanelButtonTemplate"))
        auto:SetSize(114,28)
        auto:SetPoint("RIGHT",mode,"LEFT",-5,0)
        auto:SetText("Layout tools")
        auto:SetScript("OnClick",function(self)
            T.ContextMenu(self,function(_,menu)
                local keypadCount=0
                for _,panel in ipairs(panels) do
                    if panel:IsVisible() and not panel.editPreview and T.IsArrangementKeypad(panel) then keypadCount=keypadCount+1 end
                end
                menu:CreateTitle("Dragging and resizing")
                menu:CreateCheckbox("Snap panels while dragging",function() return T.char.snapPanels end,function()
                    if not InCombatLockdown() then T.char.snapPanels = not T.char.snapPanels or nil end
                end)
                if keypadCount>1 then
                    menu:CreateCheckbox("Link keypad sizes",function() return T.char.linkPanelSizes end,function()
                        if not InCombatLockdown() then T.char.linkPanelSizes = not T.char.linkPanelSizes or nil end
                    end)
                end
                if T.HasWatchPanels() then T.AppendWatchOptions(menu:CreateButton("Cooldown reminders")) end
                if T.CanArrangeMouseGroups() then
                    local mouse=menu:CreateButton("Mouse groups")
                    mouse:CreateButton("Manage groups…",function() T.OpenMouseGroupEditor() end)
                    T.MouseGroupArrangeMenu(mouse)
                end
                if keypadCount>1 or T.char.autoArrangeUndo then menu:CreateDivider() end
                if keypadCount>1 then
                    local arrange=menu:CreateButton("Arrange keypads once")
                    if T.char.layout=="native" then
                        arrange:CreateButton("Line up modifier zones",function() T.AlignZoneRow(T.ZoneRowGap()) end)
                    end
                    arrange:CreateButton("Pack with matching button sizes",function() T.AutoArrangePanels(panels,false) end)
                    arrange:CreateButton("Pack with matching panel widths",function() T.AutoArrangePanels(panels,true) end)
                end
                if T.char.autoArrangeUndo then menu:CreateButton("Undo last arrangement",T.UndoAutoArrange) end
            end)
        end)
        standalone.auto = auto
        local reset = T.StyleUIButton(CreateFrame("Button", nil, bar, "UIPanelButtonTemplate"))
        reset:SetSize(74,28)
        reset:SetPoint("RIGHT",mode,"LEFT",-5,0)
        reset:SetText("Reset…")
        reset:SetScript("OnClick", function(self)
            T.ContextMenu(self,function(_,menu)
                menu:CreateTitle("Restore button positions")
                for _, panel in ipairs(panels) do
                    if panel:IsVisible() and panel.buttonViews and not panel.editPreview then
                        menu:CreateButton(panel.clusterName,function() T.ResetButtonPositions(panel) end)
                    end
                end
                local hidden
                for _, panel in ipairs(panels) do
                    if panel:IsVisible() and not panel.editPreview then
                        local section
                        for _, view in ipairs(panel.buttonViews or {}) do
                            if view.hidden then
                                if not hidden then
                                    menu:CreateDivider()
                                    hidden = menu:CreateButton("Show hidden buttons")
                                end
                                section = section or hidden:CreateButton(panel.clusterName)
                                local e = view.entry
                                local label = e.layer and (T.layerNames[e.layer].." · "..(e.key and T.KeyName(e.key) or e.label)) or e.label
                                section:CreateButton(label,function() T.EditButtonView(view,"hidden",false) end)
                            end
                        end
                    end
                end
            end)
        end)
        standalone.reset = reset
        local function arrangeToggle(name, setting, anchor, width, tip)
            local button = T.StyleUIButton(CreateFrame("Button", name, bar, "UIPanelButtonTemplate"))
            button:SetSize(width, 28)
            button:SetPoint("RIGHT", anchor, "LEFT", -5, 0)
            button:SetScript("OnClick", function()
                if InCombatLockdown() then return end
                T.char[setting] = not T.char[setting] or nil
                T.SyncArrangement()
            end)
            button:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine(tip, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
            return button
        end
        standalone.snapButtonGrid = arrangeToggle("TartarusDeckArrangeSnapGrid", "snapButtonGrid", reset, 134,
            "Snap the dragged button to its panel grid. Nearby buttons take priority when both options are on.")
        standalone.snapButtons = arrangeToggle("TartarusDeckArrangeSnapButtons", "snapButtons", standalone.snapButtonGrid, 154,
            "Line up with a nearby button, including buttons placed between grid positions.")
        standalone.dragGroups = arrangeToggle("TartarusDeckArrangeDragGroups", "dragButtonGroups", standalone.snapButtons, 140,
            "Move touching Mouse and Other slots buttons together. Switch off to drag one at a time.")
        UISpecialFrames[#UISpecialFrames+1] = "TartarusDeckArrange"
    end
    standalone.fromEditor = fromEditor == true
    standalone.buttonsMode = editButtons or nil
    T.CloseEditor()
    GameTooltip:Hide()
    T.UseArrangementHost(standalone)
    T.SyncArrangement()
    if controller:IsShown() then
        T.Say("Drag a cluster to move it. Drag its lower-right corner or scroll to resize. Click Done arranging or press Escape to finish.")
    end
end
