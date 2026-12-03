local _, T = ...
local badges, entries = {}, {}
local visibility
local size, columns = 38, 6

function T.IsWatched(p, key, layer)
    return p.watches and p.watches[layer] and p.watches[layer][key]
end

function T.ToggleWatch(p, key, layer)
    if InCombatLockdown() then return end
    p.watches = p.watches or {}
    p.watches[layer] = p.watches[layer] or {}
    p.watches[layer][key] = not p.watches[layer][key] or nil
    if not p.watches[layer][key] and p.watchSlots then p.watchSlots[layer..tostring(key)]=nil end
    T.Refresh()
end

local function newBadge(panel)
    local b = CreateFrame("Frame", nil, panel)
    b:SetSize(size, size)
    b:SetMouseMotionEnabled(true)
    b:SetMouseClickEnabled(false)
    T.Fill(b, "BACKGROUND", 0.08, 0.10, 0.13)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(b)
    b.cooldown:SetDrawEdge(false)
    local legend = CreateFrame("Frame", nil, b)
    legend:SetPoint("BOTTOMLEFT")
    legend:SetPoint("BOTTOMRIGHT")
    legend:SetHeight(13)
    legend:SetFrameLevel(b.cooldown:GetFrameLevel()+2)
    T.Fill(legend, "BACKGROUND", 0.03, 0.04, 0.05, 0.86)
    b.chord = legend:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.chord:SetPoint("CENTER")
    b.count = legend:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -1)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.slot then GameTooltip:SetAction(self.slot)
        elseif self.spell then GameTooltip:SetSpellByID(self.spell) end
        GameTooltip:AddLine(T.layerNames[self.entry.layer] .. " · " .. self.entry.chord .. " · " .. T.KeyName(self.entry.key), 1, 0.84, 0.52)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function watchOnPanel(e,p,d,held,companion)
    if type(e.key)=="number" then
        return e.inGrid and (e.layer==held or companion and e.layer==d.static)
    elseif T.thumbNames[e.key] then
        return p.thumbPanel and e.layer==T.HeldLayer()
    end
    return p.pad and T.KeypadControlEnabled(p,e.key,e.layer) and e.layer==T.HeldLayer(p.padLayers)
end

function T.PaintWatches(stateOnly)
    if #entries == 0 then return end
    local p,d = T.db[T.char.active],T.char.dynamic
    local valid = p and (not T.combatLayoutProfile or T.combatLayoutProfile == T.char.active)
    local held,arranging,companion
    local titlesChanged=false
    for _,e in ipairs(entries) do
        local b=e.panel.badge
        if stateOnly and valid and not e.macroFace then
            if e.panel:IsShown() and (b.slot or b.spell or b.pet) then
                T.PaintFaceUsability(b,b.spell,b.pet,b.slot)
                if stateOnly~="usability" then T.SetFaceCooldown(b.cooldown,b.count,b.slot,b.spell,true,b.pet) end
            end
        else
            if not held then
                held=T.HeldLayer(T.DynamicLayers())
                arranging=T.ArrangingPanels()
                companion=d.mode=="split" or (d.mode=="rest" and (not InCombatLockdown() or not d.hideRest))
            end
            local texture,slot,spell,pet
            if valid and (arranging or not watchOnPanel(e,p,d,held,companion)) then
                texture,slot,spell,pet=T.FaceInfo(e.command,nil,e.release)
                e.macroFace=T.HasMacroFace(e.command,slot,e.release)
            else
                e.macroFace=false
            end
            local show=not not (valid and (arranging or (texture and (pet or spell or slot and C_ActionBar.HasAction(slot)))))
            if show then
                b.entry,b.slot,b.spell,b.pet=e,slot,spell,texture and pet
                b.icon:SetTexture(texture)
                T.PaintFaceUsability(b,spell,b.pet,slot)
                T.SetFaceCooldown(b.cooldown,b.count,slot,spell,true,b.pet)
            end
            if e.panel:IsShown()~=show then
                e.panel:SetShown(show)
                titlesChanged=true
            end
        end
    end
    if titlesChanged then T.PaintWatchTitles() end
end

-- The parking origin is separate from placed reminders. Recording individual
-- positions would incorrectly make adjacent unplaced reminders a snapped group.
function T.HoldReminderParking(main,undo)
    local id=T.char.active
    local p=T.db[id]
    local key="WatchParking"..id
    local positions=T.char.clusterLayout
    if not p or not p.watches or positions.DynamicWatch or positions[key] then return end
    local pending=false
    for _,layer in ipairs(T.layers) do
        for control,on in pairs(p.watches[layer] or {}) do
            if on and not positions["Watch"..id..layer..tostring(control)] then pending=true;break end
        end
        if pending then break end
    end
    if not pending then return end
    if main.editPreview then T.RememberEditChange(key,nil) end
    T.RememberPanelPlacement(key)
    local home={x=main.layoutX,y=main.layoutY+size+12,scale=1}
    positions[key]=home
    if undo then undo[key]={before=false,after={x=home.x,y=home.y,scale=1}} end
end

function T.LayoutWatches(enabled, preview)
    for _,e in ipairs(entries) do e.panel:Hide() end
    entries={}
    T.SetWatchPanels({})
    local activePanels={}
    local id,p = T.char.active,T.db[T.char.active]
    if not enabled or not p or not p.watches then return end
    local main=_G["TartarusDeck"..(preview and "Preview" or "").."NativeDynamic"]
    if not main or not main.layoutX then return end
    local inGrid={}
    local c,r,keys=T.SharedGrid("dynamic",p)
    for i=1,c*r do if keys[i] then inGrid[keys[i]]=true end end
    -- Stable default parking places also work before a player drags their first pin.
    local slots=p.watchSlots or {}
    p.watchSlots=slots
    local taken={}
    for _,n in pairs(slots) do taken[n]=true end
    local old=T.char.clusterLayout.DynamicWatch
    local zoom=old and old.scale or 1
    local home=old or T.char.clusterLayout["WatchParking"..id]
    local x=home and home.x or main.layoutX
    local y=home and home.y or main.layoutY+size*zoom+12
    local available=1
    local function add(key,layer)
        if not T.IsWatched(p,key,layer) then return end
        local token=layer..tostring(key)
        local n=slots[token]
        if not n then
            while taken[available] do available=available+1 end
            n=available; slots[token]=n; taken[n]=true
        end
        local cluster="Watch"..id..token
        local label=T.layerNames[layer].." · "..T.KeyName(key)
        local panel
        if preview then panel=T.EditPreviewCluster(cluster,label)
        else
            panel=badges[cluster]
            if not panel then
                if not visibility then
                    visibility=CreateFrame("Frame",nil,UIParent)
                    RegisterStateDriver(visibility,"visibility","[petbattle][overridebar][vehicleui][possessbar] hide; show")
                end
                panel=T.NewCluster(visibility,cluster,label)
                panel.badge=newBadge(panel)
                panel.badge:SetPoint("TOPLEFT")
                badges[cluster]=panel
            end
        end
        local raw=T.Input(id,p,key)
        local short=T.KeypadLegend(p,key,layer,raw,T.char.hideReminderPrefixes) or T.ShortChord(layer,raw,T.char.hideReminderPrefixes)
        panel.watchLayer=layer
        activePanels[#activePanels+1]=panel
        panel.pinShortcut, panel.borderKey=short,"DynamicWatch"
        local pitch=size*zoom
        T.PositionCluster(panel,size,size,x+((n-1)%columns)*pitch,y+math.floor((n-1)/columns)*pitch*(old and -1 or 1),zoom)
        local command=T.FaceCommand(id,p,key,layer)
        if preview then
            local b=T.EditPreviewCell(panel,0,0,size,command,short)
            T.ShowKeypadLegend(b,short)
        else
            local snap=T.SnapFor(id,key,layer)
            panel.badge.chord:SetText(short)
            panel.badge.chord:SetTextColor(unpack(T.accent[layer]))
            entries[#entries+1]={key=key,layer=layer,command=command,release=snap and T.SnapRelease(snap) or T.Effective(id,p,key,layer),
                inGrid=inGrid[key],panel=panel,short=short,chord=T.ShortChord(layer,raw)}
        end
    end
    for _,layer in ipairs(T.layers) do
        for key=1,27 do add(key,layer) end
        for _,key in ipairs(T.padControls) do
            if T.KeypadControlEnabled(p,key,layer) then add(key,layer) end
        end
    end
    T.SetWatchPanels(activePanels)
    if not preview then T.PaintWatches() end
end
