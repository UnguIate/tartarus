local _, T = ...

-- Keep the game texture as the source of truth. The optional local library
-- resolves only the icon IDs it actually installed.
function T.DeckIcon(texture)
    if T.char and T.char.cleanMode and TartarusDeckHD_Icon then
        return TartarusDeckHD_Icon(texture)
    end
    return texture
end

-- Blizzard can repaint an individual icon when a stance or macro changes.
-- A released button has no entry here, so the post-hook becomes a no-op.
local active, hooked = {}, {}
local function afterTexture(icon, texture)
    local state = active[icon]
    if not state or state.writing then return end
    state.source = nil
    if issecretvalue and issecretvalue(texture) then return end
    local hd = T.DeckIcon(texture)
    if hd == texture then return end
    state.source, state.writing = texture, true
    if icon:SetTexture(hd)==false then icon:SetTexture(texture); state.source=nil end
    state.writing = nil
end

local function cover(state, region, owner)
    if not region then return end
    local p = {width=region:GetWidth(), height=region:GetHeight()}
    for i=1,region:GetNumPoints() do p[i]={region:GetPoint(i)} end
    state.points[region]=p
    region:ClearAllPoints()
    region:SetAllPoints(owner)
end

local function dimLegend(button)
    if not button.tartarusCleanSkin or not button.tartarusLegend then return end
    local shown=button.icon:IsShown()
    local texture=button.icon:GetTexture()
    if issecretvalue and (issecretvalue(shown) or issecretvalue(texture)) then return end
    button.tartarusLegend:SetAlpha(shown and texture and .94 or .28)
end

local function flatten(button)
    local state = button.tartarusCleanSkin
    if not state then return end
    for texture in pairs(state.muted) do texture:SetAlpha(0) end
    for texture, feedback in pairs(state.feedback) do
        feedback.atlas=texture:GetAtlas() or feedback.atlas
        texture:SetColorTexture(unpack(feedback.colour))
    end
end

local pressed, hover, checked = {0,0,0,.32}, {1,1,1,.16}, {1,.83,.35,.24}
local function feedback(state, button, texture, colour)
    if not texture or texture==button.icon then return end
    local atlas=texture:GetAtlas()
    if atlas then
        state.feedback[texture]={atlas=atlas,colour=colour}
        cover(state,texture,button)
    else
        state.muted[texture]=texture:GetAlpha()
    end
end

-- Only touch artwork on the stock buttons handed to the Deck. Preserve the
-- underlying action, scripts, cooldown timers, usability tint and proc alerts.
function T.SkinNativeButton(button, enabled)
    local icon, state = button.icon, button.tartarusCleanSkin
    if not enabled then
        if not state then return end
        if button.tartarusLegend then button.tartarusLegend:SetAlpha(1) end
        button.tartarusCleanSkin=nil
        active[icon]=nil
        if state.source~=nil then icon:SetTexture(state.source) end
        if state.mask then icon:AddMaskTexture(state.mask) end
        icon:SetTexCoord(unpack(state.crop))
        for texture,alpha in pairs(state.muted) do texture:SetAlpha(alpha) end
        for texture,fx in pairs(state.feedback) do texture:SetAtlas(fx.atlas) end
        for region,p in pairs(state.points) do
            region:ClearAllPoints()
            region:SetSize(p.width,p.height)
            for _,pt in ipairs(p) do region:SetPoint(unpack(pt)) end
        end
        button.tartarusCleanBack:Hide()
        return
    end
    if not icon then return end
    if state then dimLegend(button); return end
    state={crop={icon:GetTexCoord()},muted={},feedback={},points={}}
    button.tartarusCleanSkin=state
    if not button.tartarusCleanBack then
        local back=button:CreateTexture(nil,"BACKGROUND",nil,-8)
        back:SetColorTexture(.025,.035,.05,.58)
        back:SetAllPoints(button)
        button.tartarusCleanBack=back
    end
    button.tartarusCleanBack:Show()
    for _,name in ipairs({"NormalTexture","SlotArt","SlotBackground","Border"}) do
        local region=button[name]
        if region and region~=icon then state.muted[region]=region:GetAlpha() end
    end
    feedback(state,button,button.PushedTexture,pressed)
    feedback(state,button,button.HighlightTexture,hover)
    feedback(state,button,button.CheckedTexture,checked)
    if button.IconMask then
        for i=1,icon:GetNumMaskTextures() do
            if icon:GetMaskTexture(i)==button.IconMask then
                state.mask=button.IconMask
                icon:RemoveMaskTexture(state.mask)
                break
            end
        end
    end
    cover(state,icon,button)
    cover(state,button.cooldown,icon)
    cover(state,button.chargeCooldown,icon)
    cover(state,button.lossOfControlCooldown,icon)
    icon:SetTexCoord(.08,.92,.08,.92)
    if not hooked[icon] then
        if button.UpdateButtonArt then hooksecurefunc(button,"UpdateButtonArt",flatten) end
        if button.Update then hooksecurefunc(button,"Update",dimLegend) end
        hooksecurefunc(icon,"SetTexture",afterTexture)
        hooked[icon]=true
    end
    active[icon]=state
    afterTexture(icon,icon:GetTexture())
    dimLegend(button)
    flatten(button)
end

-- Tighten an already aligned row of four standard grids. Leave stacked,
-- irregular and individually edited layouts at their hand-placed positions.
local function compactRow(ch)
    local profile = T.db[ch.active]
    local zones = T.Zones()
    if ch.layout~="native" or #zones~=4 or not profile or ch.buttonEdits and next(ch.buttonEdits) then return end
    local layout, row = ch.clusterLayout, {}
    -- Recalculate only our own placements, always from the original positions.
    -- A manual move of any member retires automatic spacing for the row.
    local source=layout
    if ch.cleanRow then
        source={}
        for key,change in pairs(ch.cleanRow) do
            if not T.SamePanelPlacement(layout[key],change.after) then return end
            source[key]=change.before
        end
    end
    for _,zone in ipairs(zones) do
        local key="Native"..zone.id
        local p=source[key]
        local cols,rows=T.ZoneGrid(zone,profile)
        if zone.bar or cols~=5 or rows~=3 or not p or not p.x or not p.y or not p.scale then return end
        row[#row+1]={key=key,p=p}
    end
    table.sort(row,function(a,b) return a.p.x<b.p.x end)
    local size=T.buttonSize
    local pixel=PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale()
    local gap=4*pixel
    local zoom, bottom = math.huge,0
    for i,item in ipairs(row) do
        local p=item.p
        if math.abs(row[1].p.y-p.y)>6 or math.abs(row[1].p.scale-p.scale)>.05 then return end
        if i>1 then
            local prev=row[i-1].p
            local space=p.x-prev.x-5*size*prev.scale
            if space<-.5 or space>size*prev.scale then return end
            gap=math.min(gap,math.max(0,space))
        end
        bottom=bottom+(p.y-3*size*p.scale)/4
        zoom=math.min(zoom,p.scale)
    end
    -- A top line costs no horizontal space. Leave enough room for the
    -- widest active rim beside a resting one, even while a modifier is held.
    local outer=T.PanelBorderOutset(row[1].key,true)
    local idle=T.PanelBorderOutset(row[1].key,false)
    gap=math.max(gap,(outer+idle)*pixel)
    local available=UIParent:GetWidth()-2*outer*pixel
    local cell=math.min(math.floor(math.min(zoom,.96)*size/pixel+.5),math.floor((available-3*gap)/(20*pixel)))*pixel
    if cell<=0 then return end
    local centre=(row[1].p.x+row[4].p.x+5*size*row[4].p.scale)/2
    local span=20*cell+3*gap
    local left=math.max(-available/2,math.min(centre-span/2,available/2-span))
    local top=bottom+3*cell
    local changes={}
    local function set(key,x,y,scale)
        local p={x=x,y=y,scale=scale}
        changes[key]={before=source[key],after=T.CopyPanelPlacement(p)}
        layout[key]=p
    end
    for i,item in ipairs(row) do
        local x=left+(i-1)*(5*cell+gap)
        set(item.key,x,top,cell/size)
        -- Keep the small detached mouse strips immediately above their zone.
        local p=item.p
        for key,m in pairs(source) do
            if key:match("^NativeMouseGroup"..ch.active.."_mouse"..ch.mouseColumns.."_")
                and not changes[key] and m.x and m.y and m.scale and m.scale>0
                and m.x>=p.x and m.x<p.x+5*size*p.scale and math.abs(m.y-size*m.scale-p.y)<10 then
                local col=(m.x-p.x)/(size*p.scale)
                local snapped=math.floor(col+.5)
                if math.abs(snapped-col)<.25 and math.abs(m.scale-p.scale)<.15 then
                    set(key,x+snapped*cell,top+cell+math.max(5,outer+1)*pixel,cell/size)
                else
                    local ratio=cell/(size*p.scale)
                    set(key,x+col*cell,top+(m.y-p.y)*ratio,m.scale*ratio)
                end
            end
        end
    end
    -- A different preset or column count can leave a previously moved strip
    -- dormant. Keep its restore point until Clean Mode is switched off.
    for key,change in pairs(ch.cleanRow or {}) do
        if not changes[key] then changes[key]=change end
    end
    ch.cleanRow=changes
end

function T.RefreshCleanRow()
    if T.char.cleanMode and T.char.cleanRow then compactRow(T.char) end
end

function T.ApplyCleanMode(enabled)
    local ch=T.char
    ch.cleanMode=enabled
    if enabled then
        compactRow(ch)
    else
        for key,change in pairs(ch.cleanRow or {}) do
            if T.SamePanelPlacement(ch.clusterLayout[key],change.after) then
                ch.clusterLayout[key]=change.before
            end
        end
        ch.cleanRow=nil
    end
end

function T.SetCleanMode(enabled)
    if InCombatLockdown() then T.Say("Change Clean Mode after combat."); return end
    if T.editingBlizzard then T.Say("Close Edit Mode before changing Clean Mode."); return end
    if type(enabled)~="boolean" or enabled==(not not T.char.cleanMode) then return end
    T.ApplyCleanMode(enabled)
    T.Refresh()
    return true
end
