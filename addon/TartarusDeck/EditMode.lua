local _, T = ...
local host, toggle, undo
local previews, prior = {}, {}
local priorRowGap
local generation, hidden = 0, false

-- Blizzard edits the original buttons in their stock bars. These mouse-free
-- previews share the real clusters' geometry and per-character storage keys.
function T.EditPreviewCluster(key, name)
    local panel = previews[key]
    if not panel then
        panel = T.NewCluster(host, key, name, true)
        panel.cells = {}
        previews[key] = panel
    end
    panel.clusterName, panel.generation, panel.used = name, generation, 0
    panel:Show()
    return panel
end

function T.EditPreviewCell(panel, x, y, size, command, label, clearBackground)
    local i = panel.used + 1
    panel.used = i
    local cell = panel.cells[i]
    if not cell then
        cell = CreateFrame("Frame", nil, panel)
        cell:EnableMouse(false)
        cell.background = T.Fill(cell, "BACKGROUND", 0.09, 0.13, 0.17, 0.85)
        cell.icon = cell:CreateTexture(nil, "ARTWORK")
        cell.icon:SetAllPoints()
        cell.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        cell.label = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.label:SetPoint("CENTER")
        panel.cells[i] = cell
    end
    cell.background:SetShown(not clearBackground)
    cell:SetSize(size, size)
    cell:ClearAllPoints()
    cell:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
    local texture, slot = T.FaceInfo(command)
    T.SetFaceTexture(cell.icon,texture,command)
    cell.label:SetText(not texture and not slot and label or "")
    cell:Show()
    return cell
end

function T.RememberEditChange(key, saved)
    if prior[key] ~= nil then return end
    prior[key] = T.CopyPanelPlacement(saved)
    if undo then undo:SetEnabled(true) end
end

function T.RememberEditRowGap()
    if priorRowGap==nil then priorRowGap=T.char.zoneRowGap or false end
end

local function undoChanges()
    if InCombatLockdown() then return end
    for key, saved in pairs(prior) do T.char.clusterLayout[key] = saved or nil end
    if priorRowGap~=nil then
        T.char.zoneRowGap=priorRowGap or nil
        priorRowGap=nil
        if T.char.rowGapUndo then T.char.autoArrangeUndo,T.char.rowGapUndo=nil,nil end
    end
    prior = {}
    T.Refresh()
end

function T.ToggleEditPreviews()
    if InCombatLockdown() or not T.editingBlizzard or not T.char.bars or T.char.active == "off" then return end
    hidden = not hidden
    T.Refresh()
end

local function editButton(name, label, anchor, point, callback)
    local b = T.StyleUIButton(CreateFrame("Button", name, EditModeManagerFrame, "UIPanelButtonTemplate"))
    b.ignoreInLayout = true
    b:SetSize(158, 24)
    b:SetPoint("TOPLEFT", anchor, point, 4, point == "BOTTOMLEFT" and -3 or 0)
    b:SetText(label)
    b:SetScript("OnClick", callback)
    return b
end

function T.PrepareEditPreviews(enabled)
    if enabled and not host then
        host = CreateFrame("Frame", "TartarusDeckEditMode", EditModeManagerFrame)
        host.ignoreInLayout = true
        host:SetAllPoints(UIParent)
        host:SetFrameStrata("HIGH")
        host:EnableMouse(false)
        toggle = editButton("TartarusDeckEditToggle", "", EditModeManagerFrame, "BOTTOMLEFT", T.ToggleEditPreviews)
        undo = editButton("TartarusDeckEditUndo", "Undo cluster changes", toggle, "TOPRIGHT", undoChanges)
        toggle:SetScript("OnEnter", function(b)
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Tartarus clusters")
            GameTooltip:AddLine("Drag to move. Drag the lower-right corner or scroll to resize.", 1, 1, 1)
            GameTooltip:AddLine("Turn on Snap to line up neighboring clusters as you drag.", 1, 1, 1)
            GameTooltip:AddLine("Cluster changes save to this character as you go.", 1, 1, 1)
            GameTooltip:Show()
        end)
        toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    if not host then return false end
    toggle:SetShown(enabled)
    undo:SetShown(enabled)
    undo:SetEnabled(next(prior) ~= nil)
    toggle:SetText(hidden and "Show Tartarus clusters" or "Hide Tartarus clusters")
    if not enabled or hidden then host:Hide(); return false end
    generation = generation + 1
    host:SetScale(UIParent:GetEffectiveScale() / EditModeManagerFrame:GetEffectiveScale())
    T.UseArrangementHost(host)
    return true
end

function T.FinishEditPreviews()
    for _, panel in pairs(previews) do
        if panel.generation == generation then
            for i = panel.used+1, #panel.cells do panel.cells[i]:Hide() end
        else panel:Hide() end
    end
end

function T.CloseEditPreviews()
    if host then host:Hide(); toggle:Hide(); undo:Hide() end
    hidden, prior, priorRowGap = false, {}, nil
end

local function snapGridAxis(origin, span, spacing, range)
    local best = 0
    for i = 0, 2 do
        local at = origin + i*span/2
        local delta = math.floor(at/spacing + 0.5)*spacing - at
        if math.abs(delta) <= range then best, range = delta, math.abs(delta) end
    end
    return origin + best
end

local function consider(axis, target, crossDistance, range)
    local delta = target - axis.origin
    if math.abs(delta) > range or target < -axis.limit or target + axis.size > axis.limit then return end
    -- Prefer the physically closest neighbor when multiple clusters offer a line.
    local distance = delta*delta + crossDistance*crossDistance
    if not axis.target or distance < axis.distance or (distance == axis.distance and target < axis.target) then
        axis.target, axis.distance = target, distance
    end
end

local function matchPeer(axis, start, size, crossGap, range)
    local crossDistance = math.max(0, crossGap)
    if crossGap >= -range then
        -- Align leading edges, centers or trailing edges across a deliberate gap.
        consider(axis, start, crossDistance, range)
        consider(axis, start + (size-axis.size)/2, crossDistance, range)
        consider(axis, start + size-axis.size, crossDistance, range)
    end
    if crossGap <= range then
        -- Opposite edges can touch when the perpendicular spans overlap or almost meet.
        consider(axis, start - axis.size, crossDistance, range)
        consider(axis, start + size, crossDistance, range)
    end
end

local function matchRectangle(horizontal, vertical, left, top, width, height, range, reach)
    local x, y = horizontal.origin, vertical.origin
    local gapX = math.max(left - (x + horizontal.size), x - (left + width))
    local gapY = math.max(top - (y + vertical.size), y - (top + height))
    if reach and (gapX > reach or gapY > reach) then return end
    matchPeer(horizontal, left, width, gapY, range)
    matchPeer(vertical, top, height, gapX, range)
end

-- One translation for the whole selection, including buttons from differently scaled panels.
function T.SnapButtonDrag(members, peers, dx, dy, nearPixels)
    local sw, sh = UIParent:GetWidth()/2, UIParent:GetHeight()/2
    local rangeInUIUnits = (nearPixels or 8) * PixelUtil.GetPixelToUIUnitFactor() / UIParent:GetEffectiveScale()
    local bestX, bestY, scoreX, scoreY
    for _, m in ipairs(members) do
        local horizontal = {origin=m.left+dx, size=m.size, limit=sw}
        local vertical = {origin=m.top+dy, size=m.size, limit=sh}
        for _, peer in ipairs(peers) do
            local range = math.min(rangeInUIUnits, math.min(m.size, peer.size)/4)
            matchRectangle(horizontal, vertical, peer.left, peer.top, peer.size, peer.size, range, nearPixels and range or math.max(m.size, peer.size))
        end
        if horizontal.target and (not scoreX or horizontal.distance < scoreX) then
            bestX, scoreX = horizontal.target-m.left, horizontal.distance
        end
        if vertical.target and (not scoreY or vertical.distance < scoreY) then
            bestY, scoreY = vertical.target-m.top, vertical.distance
        end
    end
    return bestX, bestY
end

function T.SnapEditCluster(panel, x, y, released, livePanels)
    local manager = EditModeManagerFrame
    if not livePanels and not manager:IsSnapEnabled() then return x, y end
    local rootScale = UIParent:GetEffectiveScale()
    local range = (EditModeMagnetismManager and EditModeMagnetismManager.magnetismRange or 8) / rootScale
    -- Measure rightward and downward in UIParent units, including each cluster's zoom.
    local horizontal = {origin = x, size = panel:GetWidth()*panel.zoom, limit = UIParent:GetWidth()/2}
    local vertical = {origin = -y, size = panel:GetHeight()*panel.zoom, limit = UIParent:GetHeight()/2}
    for _, peer in pairs(livePanels or previews) do
        local current = livePanels and not peer.editPreview or not livePanels and peer.generation == generation
        if peer ~= panel and not peer.mouseDormant and current and peer:IsVisible() and peer.zoom then
            matchRectangle(horizontal, vertical, peer.layoutX, -peer.layoutY,
                peer:GetWidth()*peer.zoom, peer:GetHeight()*peer.zoom, range)
        end
    end

    local grid = not livePanels and manager.Grid
    -- On drop, use the grid only on axes that have no matching peer.
    if released ~= false and grid and grid:IsVisible() and grid.gridSpacing and grid.gridSpacing > 0 then
        local spacing = grid.gridSpacing * grid:GetEffectiveScale() / rootScale
        if not horizontal.target then x = snapGridAxis(x, horizontal.size, spacing, range) end
        if not vertical.target then y = snapGridAxis(y, -vertical.size, spacing, range) end
    end
    return horizontal.target or x, vertical.target and -vertical.target or y
end
