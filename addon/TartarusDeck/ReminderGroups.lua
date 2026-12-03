local _, T = ...
local panels,groups={},{}
local snapPixels=5

local function unit() return PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale() end
local function tile(panel)
    return {panel=panel,left=panel.layoutX,top=-panel.layoutY,size=panel:GetWidth()*panel.zoom,zoom=panel.zoom}
end

function T.HasWatchPanels() return #panels>0 end
function T.GetWatchGroups() return groups end

-- Titles follow the visible part of a group as Focus changes layers. They are decorative,
-- live on the reminders themselves and never move a protected button during combat.
function T.PaintWatchTitles(restyle)
    if restyle then
        for _,p in ipairs(panels) do T.StylePanelTitle(p.watchTitle) end
    end
    for _,group in ipairs(groups) do
        local anchor,left,right,top
        local layers={}
        if T.char.showReminderTitles~=false then
            for _,p in ipairs(group) do
                if p:IsShown() then
                    anchor=anchor or p
                    local x,y=p.layoutX,p.layoutY+math.max(0,p.borderReserve or 0)*unit()
                    left=math.min(left or x,x)
                    right=math.max(right or x,x+p:GetWidth()*p.zoom)
                    top=math.max(top or y,y)
                    layers[p.watchLayer]=true
                end
            end
        end
        if group.anchor~=anchor and group.anchor then group.anchor.watchTitle:Hide() end
        group.anchor=anchor
        if anchor then
            local names={}
            for _,layer in ipairs(T.layers) do if layers[layer] then names[#names+1]=T.layerNames[layer] end end
            local text=table.concat(names," / ")
            local title=anchor.watchTitle
            if title.caption~=text then
                title:SetText(text)
                if #names==1 then title:SetTextColor(unpack(T.accent[anchor.watchLayer]))
                else title:SetTextColor(1,0.82,0.45) end
                title.caption=text
            end
            local y=top-anchor.layoutY+T.GetTitleGap()*unit()
            if title.zoom~=anchor.zoom then
                title:SetScale(1/anchor.zoom)
                title.zoom=anchor.zoom
            end
            T.PlacePanelTitle(title,anchor,right-left,left-anchor.layoutX,y)
            title:Show()
        end
    end
end

-- Only placed pins form groups. Fresh reminders have adjacent parking slots until first placed.
function T.RebuildWatchGroups()
    local remaining={}
    groups={}
    for _,p in ipairs(panels) do
        p.watchGroup=nil
        p.watchTitle:Hide()
        if T.char.clusterLayout[p.clusterKey] then remaining[#remaining+1]=tile(p) end
    end
    local tolerance=#remaining>1 and 0.75*unit()
    while #remaining>1 do
        local connected={table.remove(remaining)}
        local group={}
        local i=1
        while i<=#connected do
            local from=connected[i]
            group[#group+1]=from.panel
            for j=#remaining,1,-1 do
                local other=remaining[j]
                local layout=T.char.clusterLayout
                -- Older layouts contain positions only. Once edited, a free pin may
                -- sit flush against a group without joining it until explicitly snapped.
                local membership=layout[from.panel.clusterKey].watchGroup
                local edgeTolerance=tolerance
                if membership then
                    -- A subpixel gap in an older hand-aligned group grows with zoom.
                    edgeTolerance=edgeTolerance*math.min(from.zoom/(from.panel.minZoom or 0.5),
                        other.zoom/(other.panel.minZoom or 0.5))
                end
                if membership~=false and membership==layout[other.panel.clusterKey].watchGroup
                    and T.TouchingTiles(from,other,edgeTolerance) then
                    connected[#connected+1]=table.remove(remaining,j)
                end
            end
            i=i+1
        end
        if #group>1 then
            groups[#groups+1]=group
            for _,p in ipairs(group) do p.watchGroup=group end
        end
    end
    T.PaintWatchTitles()
    if T.RefreshWatchOutlines then T.RefreshWatchOutlines(groups) end
end

function T.SetWatchPanels(list)
    for _,p in ipairs(panels) do p.watchGroup=nil; p.watchTitle:Hide() end
    panels=list
    for _,p in ipairs(panels) do
        if not p.watchTitle then p.watchTitle=p:CreateFontString(nil,"OVERLAY","GameFontNormal") end
        T.StylePanelTitle(p.watchTitle)
    end
    T.RebuildWatchGroups()
end

function T.BeginWatchDrag(panel,pullSingle)
    local drag={members={},peers={},pullSingle=not not pullSingle}
    local group=not drag.pullSingle and T.char.dragReminderGroups~=false and panel.watchGroup
    if not group then drag.separating=panel.watchGroup end
    for _,p in ipairs(panels) do
        local t=tile(p)
        if p==panel or group and group==p.watchGroup then
            if p==panel then drag.grip=t end
            drag.members[#drag.members+1]=t
            drag.left=math.min(drag.left or t.left,t.left)
            drag.top=math.min(drag.top or t.top,t.top)
            drag.right=math.max(drag.right or t.left,t.left+t.size)
            drag.bottom=math.max(drag.bottom or t.top,t.top+t.size)
        elseif p:IsVisible() then drag.peers[#drag.peers+1]=t end
    end
    return drag
end

local function markMembership(panel,id)
    local key=panel.clusterKey
    local placement=T.char.clusterLayout[key]
    if placement and placement.watchGroup==id then return end
    if T.RememberPanelPlacement then T.RememberPanelPlacement(key) end
    if panel.editPreview then T.RememberEditChange(key,placement) end
    if not placement then
        T.SaveClusterPlacement(panel,panel.layoutX,panel.layoutY,panel.zoom)
        placement=T.char.clusterLayout[key]
    end
    placement.watchGroup=id
end

local function writeMembership(list)
    local id=false
    if #list>1 then
        local keys={}
        for i,p in ipairs(list) do keys[i]=p.clusterKey end
        table.sort(keys)
        id=table.concat(keys,"/")
    end
    for _,p in ipairs(list) do markMembership(p,id) end
end

local function storeMembers(drag,hit)
    if drag.membersStored and not hit then return end
    local members,seen={},{}
    local function add(panel)
        if seen[panel] then return end
        seen[panel]=true
        members[#members+1]=panel
    end
    for _,m in ipairs(drag.members) do add(m.panel) end
    for peer in pairs(hit or {}) do
        add(peer)
        for _,p in ipairs(peer.watchGroup or {}) do add(p) end
    end
    writeMembership(members)
    drag.membersStored=true
end

local function updateGeometry(drag)
    if drag.separating then
        local former=drag.separating
        drag.separating=nil
        T.RebuildWatchGroups()
        -- Removing a bridge can leave several runs behind. Give each its
        -- own identity, even when their current edges are close together.
        local stored={}
        for _,p in ipairs(former) do
            if p~=drag.grip.panel then
                local group=p.watchGroup
                if not group then markMembership(p,false)
                elseif not stored[group] then
                    writeMembership(group)
                    stored[group]=true
                end
            end
        end
    else
        T.PaintWatchTitles()
        local group=drag.grip.panel.watchGroup
        if group and T.UpdateWatchOutline then T.UpdateWatchOutline(group) end
    end
end

local function contacts(drag,dx,dy)
    local hit={}
    local tolerance=0.05*unit()
    for _,m in ipairs(drag.members) do
        local at={left=m.left+dx,top=m.top+dy,size=m.size}
        for _,peer in ipairs(drag.peers) do
            local w=math.min(at.left+at.size,peer.left+peer.size)-math.max(at.left,peer.left)
            local h=math.min(at.top+at.size,peer.top+peer.size)-math.max(at.top,peer.top)
            if w>tolerance and h>tolerance then return end
            if T.TouchingTiles(at,peer,tolerance) then hit[peer.panel]=true end
        end
    end
    return next(hit) and hit
end

function T.MoveWatchDrag(drag,dx,dy,finished)
    if not drag.left or InCombatLockdown() then return false end
    if not drag.moved then
        if dx==0 and dy==0 then return false end
        -- A Shift-click or a few pixels of pointer jitter keeps membership.
        if drag.pullSingle and dx*dx+dy*dy<(3*unit())^2 then return false end
    end
    if dx~=0 or dy~=0 then drag.moved=true end
    local sw,sh=UIParent:GetWidth()/2,UIParent:GetHeight()/2
    local function clamp(x,y)
        return math.max(-sw-drag.left,math.min(sw-drag.right,x)),math.max(-sh-drag.top,math.min(sh-drag.bottom,y))
    end
    dx,dy=clamp(dx,dy)
    local hit
    if not drag.pullSingle and T.char.snapReminders then
        local sx,sy=T.SnapButtonDrag(drag.members,drag.peers,dx,dy,snapPixels)
        if sx or sy then
            sx,sy=clamp(sx or dx,sy or dy)
            hit=contacts(drag,sx,sy)
            if hit then dx,dy=sx,sy end
        end
    end
    local changed=dx~=(drag.dx or 0) or dy~=(drag.dy or 0)
    if changed then
        for _,m in ipairs(drag.members) do
            T.SaveClusterPlacement(m.panel,m.left+dx,-(m.top+dy),m.zoom)
        end
        drag.dx,drag.dy=dx,dy
    end
    if changed or finished and hit and drag.moved then storeMembers(drag,finished and hit) end
    if changed then updateGeometry(drag) end
    return changed
end

-- Scale a snapshot about the corner opposite the grip. Apply one constrained
-- factor to both coordinates and sizes, even with unequal pins or an L-shaped group.
local function resizeAnchor(drag,corner)
    local leftGrip=corner=="TOPLEFT" or corner=="BOTTOMLEFT"
    local topGrip=corner=="TOPLEFT" or corner=="TOPRIGHT"
    return leftGrip and drag.right or drag.left,topGrip and drag.bottom or drag.top,leftGrip,topGrip
end

local function scaleGroup(drag,factor,corner)
    if not drag.left or InCombatLockdown() then return false end
    local ax,ay,leftGrip,topGrip=resizeAnchor(drag,corner)
    local sw,sh=UIParent:GetWidth()/2,UIParent:GetHeight()/2
    local minFactor=0
    local maxFactor=math.min((leftGrip and sw+ax or sw-ax)/(drag.right-drag.left),
        (topGrip and sh+ay or sh-ay)/(drag.bottom-drag.top))
    for _,m in ipairs(drag.members) do
        minFactor=math.max(minFactor,(m.panel.minZoom or 0.5)/m.zoom)
        maxFactor=math.min(maxFactor,(m.panel.maxZoom or 2)/m.zoom)
    end
    factor=math.max(minFactor,math.min(maxFactor,factor))
    if math.abs(factor-(drag.factor or 1))<0.000001 then return false end
    for _,m in ipairs(drag.members) do
        local p=m.panel
        T.SaveClusterPlacement(p,ax+(m.left-ax)*factor,-(ay+(m.top-ay)*factor),m.zoom*factor)
        T.PreparePanelBorder(p)
    end
    drag.factor=factor
    storeMembers(drag)
    updateGeometry(drag)
    return true
end

function T.ResizeWatchDrag(drag,dx,dy,corner)
    local grip=drag.grip
    if not grip then return false end
    local ax,ay,leftGrip,topGrip=resizeAnchor(drag,corner)
    local vx=(leftGrip and grip.left or grip.left+grip.size)-ax
    local vy=(topGrip and grip.top or grip.top+grip.size)-ay
    if corner=="GROUPBOTTOMRIGHT" then vx,vy=drag.right-ax,drag.bottom-ay end
    -- Project the cursor onto the grabbed pin's diagonal to the group pivot.
    return scaleGroup(drag,1+(dx*vx+dy*vy)/(vx*vx+vy*vy),corner)
end

function T.ScaleWatchByWheel(panel,delta,corner)
    if InCombatLockdown() or delta==0 then return false end
    local drag=T.BeginWatchDrag(panel)
    local zoom=(math.floor(panel.zoom*20+0.5)+delta)/20
    if not scaleGroup(drag,zoom/panel.zoom,corner) then return false end
    T.RebuildWatchGroups()
    return true
end

function T.AppendWatchOptions(menu)
    local function option(label,field,default)
        local function enabled() local v=T.char[field]; if v==nil then return default end; return v end
        menu:CreateCheckbox(label,enabled,function()
            if not InCombatLockdown() then T.char[field]=not enabled(); T.Refresh() end
        end)
    end
    option("Snap nearby reminders","snapReminders",false)
    option("Move and resize snapped reminders together","dragReminderGroups",true)
    option("Show group modifier titles","showReminderTitles",true)
    option("Hide modifier prefixes","hideReminderPrefixes",false)
end

function T.OpenWatchOptions(button,appendMenu)
    T.ContextMenu(button,function(_,menu)
        menu:CreateTitle("Cooldown reminders")
        T.AppendWatchOptions(menu)
        if type(appendMenu)=="function" then menu:CreateDivider(); appendMenu(menu) end
    end)
end
