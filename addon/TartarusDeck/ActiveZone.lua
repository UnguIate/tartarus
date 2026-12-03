local _, T = ...

T.activeZoneColours={"Gold","Silver","Mint","Sky blue","Violet","Layer colour"}
T.activeZoneWidths={1,2,3,4,5}
T.activeZoneGaps={-8,-6,-4,-2,0,2,4,6,8,12}
T.titleGaps={0,2,4,6,8,12,16,24}
local layerColours={Base="Mint",Shift="Gold",Ctrl="Sky blue",Alt="Violet"}

local function contains(values,v)
    for _,choice in ipairs(values) do if v==choice then return true end end
    return false
end

-- Collapse the old independent cluster and highlight settings into one frame treatment.
-- Prefer the active layout's highlight and keep the character's existing style and corner art.
local function settings()
    local ch=T.char
    if ch.panelBorder then return ch.panelBorder end
    local key=ch.layout=="dynamic" and (ch.panelModesVersion and "focusPanel" or ch.dynamic.mode) or "native"
    local function previous(field)
        local saved=ch[field]
        return type(saved)=="table" and saved[key]
    end
    local active=previous("activeZoneBorders")
    if not contains(T.activeZoneColours,active) then active=nil end
    local function metal(v)
        return type(v)=="table" and (v.finish=="Gold" or v.finish=="Silver")
    end
    local old=type(ch.clusterBorders)=="table" and ch.clusterBorders or {}
    local idle=metal(old.default) and old.default
    if not idle then
        -- Per-panel finishes collapse into one resting finish. Use the widest old line.
        for _,v in pairs(old) do
            if metal(v) and (not idle or (tonumber(v.width) or 1)>(tonumber(idle.width) or 1)) then idle=v end
        end
    end
    local width=previous("activeZoneBorderWidths")
    if not contains(T.activeZoneWidths,width) then
        width=active and not ch.fourZoneStarter and 3 or idle and (tonumber(idle.width) or 1) or 2
    end
    local gap=previous("activeZoneBorderGaps")
    if not contains(T.activeZoneGaps,gap) then gap=active and not ch.fourZoneStarter and 4 or 0 end
    ch.panelBorder={mode=idle and "all" or active and "active" or "off",colour=active or "Layer colour",
        width=contains(T.activeZoneWidths,width) and width or 2,gap=gap}
    return ch.panelBorder
end

function T.CanSetPanelBorderPolicy(panel)
    return panel and type(panel.clusterKey)=="string" and not panel.directionCircle and not panel.mouseDormant
end

function T.PanelBorderKey(panel)
    if panel.clusterKey=="NativeMouse" and T.MouseBorderKeys then
        return T.MouseBorderKeys(panel,true) or panel.clusterKey
    end
    return panel.clusterKey
end

function T.GetPanelBorderPolicy(key)
    local overrides=settings().overrides
    local value=overrides and overrides[key]
    if value=="always" or value=="never" then return value end
    return "inherit"
end

local function removeEntry(s,field,key)
    if s and s[field] and key then
        s[field][key]=nil
        if not next(s[field]) then s[field]=nil end
    end
end

-- Retired group IDs and reused zone frames must not retain either override.
function T.ClearPanelBorderPolicy(key)
    local s=T.char and T.char.panelBorder
    removeEntry(s,"overrides",key)
    removeEntry(s,"includedAlways",key)
    removeEntry(s,"artwork",key)
end

function T.UsesSharedBorderStyles()
    local s=settings()
    if type(s.sharedStyles)~="boolean" then
        s.sharedStyles=true
        if type(s.artwork)=="table" then
            for _,choice in pairs(s.artwork) do
                if type(choice)=="table" and (choice.resting or choice.active) then
                    s.sharedStyles=false
                    break
                end
            end
        end
    end
    return s.sharedStyles
end

function T.HasPanelArtworkOverrides()
    local saved=settings().artwork
    return type(saved)=="table" and next(saved)~=nil
end

function T.SetSharedBorderStyles(enabled)
    if InCombatLockdown() or type(enabled)~="boolean" then return end
    if T.UsesSharedBorderStyles()~=enabled then
        settings().sharedStyles=enabled
        T.Refresh()
    end
    return true
end

function T.SetSharedBorderPair(resting,active,lightOnHold)
    if InCombatLockdown() or not T.borderStyleLabels[resting] or not T.borderStyleLabels[active] then return end
    local s=settings()
    s.sharedStyles,s.mode,s.activeStyle=true,"all",active
    if lightOnHold then
        T.char.restingBorderPalette,T.char.activeBorderPalette="finish","original"
    end
    -- The resting artwork setter also migrates simpleBorders and refreshes once,
    -- after both roles and their visibility are ready for the renderer.
    T.SetBorderStyle(resting)
    return true
end

-- A nil choice is meaningful: global active follows global resting, while a
-- panel inherits the corresponding global state. Old single-style saves are linked.
function T.GetBorderArtworkChoice(key,state)
    local s=settings()
    if key then
        local styles=s.artwork and s.artwork[key]
        local choice=type(styles)=="table" and styles[state]
        return T.borderStyleLabels[choice] and choice or nil
    end
    if state=="active" then return T.borderStyleLabels[s.activeStyle] and s.activeStyle or nil end
    return T.GetBorderStyle()
end

function T.GetBorderArtwork(key,state)
    if key and not T.UsesSharedBorderStyles() then
        local choice=T.GetBorderArtworkChoice(key,state)
        if choice then return choice end
    end
    return T.GetBorderArtworkChoice(nil,state) or T.GetBorderStyle()
end

local function storeArtwork(key,state,style)
    local s=settings()
    if style then
        s.artwork=s.artwork or {}
        s.artwork[key]=s.artwork[key] or {}
        s.artwork[key][state]=style
    elseif s.artwork and s.artwork[key] then
        s.artwork[key][state]=nil
        if not next(s.artwork[key]) then removeEntry(s,"artwork",key) end
    end
end

function T.SetBorderArtwork(key,state,style)
    if InCombatLockdown() or (state~="resting" and state~="active") then return end
    if style~=nil and not T.borderStyleLabels[style] then return end
    if key~=nil and (type(key)~="string" or key=="" or key=="StickCompass") then return end
    local enableIndividual=key and T.UsesSharedBorderStyles()
    if not enableIndividual and T.GetBorderArtworkChoice(key,state)==style then return end
    if key then
        settings().sharedStyles=false
        storeArtwork(key,state,style)
    elseif state=="active" then settings().activeStyle=style
    else T.SetBorderStyle(style or "Elaborate"); return end
    T.Refresh()
end

-- Keep the other row's appearance when first editing an old linked pair.
function T.ChooseBorderArtwork(key,role,style)
    if InCombatLockdown() or not T.borderStyleLabels[style] then return end
    if not key and role=="resting" and style~=T.GetBorderStyle() and not T.GetBorderArtworkChoice(nil,"active") then
        settings().activeStyle=T.GetBorderStyle()
    end
    T.SetBorderArtwork(key,role,style)
end

local function storePolicy(key,value)
    if T.GetPanelBorderPolicy(key)==value then return end
    if value=="inherit" then
        removeEntry(settings(),"overrides",key)
    else
        local s=settings()
        s.overrides=s.overrides or {}
        s.overrides[key]=value
    end
    return true
end

-- Called while splitting a Mouse panel, before all new groups are refreshed together.
function T.CopyPanelBorderPolicy(sourceKey,targetKey)
    if InCombatLockdown() or not sourceKey or not targetKey or sourceKey==targetKey then return end
    local s=settings()
    if s.includedAlways then s.includedAlways[targetKey]=s.includedAlways[sourceKey] end
    storePolicy(targetKey,T.GetPanelBorderPolicy(sourceKey))
    storeArtwork(targetKey,"resting",T.GetBorderArtworkChoice(sourceKey,"resting"))
    storeArtwork(targetKey,"active",T.GetBorderArtworkChoice(sourceKey,"active"))
end

function T.SetPanelBorderPolicy(key,value)
    if InCombatLockdown() or type(key)~="string" or key=="" or key=="StickCompass" then return end
    if value~="always" and value~="never" and value~="inherit" then return end
    removeEntry(settings(),"includedAlways",key)
    if storePolicy(key,value) then T.Refresh(); return true end
end

function T.ToggleBorderExclusion(key)
    if InCombatLockdown() or type(key)~="string" or key=="" or key=="StickCompass" then return end
    local s=settings()
    local policy=T.GetPanelBorderPolicy(key)
    if policy=="never" then
        storePolicy(key,s.includedAlways and s.includedAlways[key] and "always" or "inherit")
        removeEntry(s,"includedAlways",key)
    else
        if policy=="always" then
            s.includedAlways=s.includedAlways or {}
            s.includedAlways[key]=true
        end
        storePolicy(key,"never")
    end
    T.Refresh()
end

function T.SetOnlyPanelBorderPolicy(selected, keys)
    if InCombatLockdown() or type(selected)~="string" or type(keys)~="table" or not contains(keys,selected) then return end
    local changed
    for _,key in ipairs(keys) do
        removeEntry(settings(),"includedAlways",key)
        if storePolicy(key,key==selected and "always" or "never") then changed=true end
    end
    if changed then T.Refresh() end
    return true
end

local function hasAlways(s)
    for _,policy in pairs(s.overrides or {}) do
        if policy=="always" then return true end
    end
    return false
end

function T.GetPanelBorderMode(key)
    if key then
        local policy=T.GetPanelBorderPolicy(key)
        if policy=="always" then return "all" end
        if policy=="never" then return "off" end
    end
    return settings().mode
end
function T.GetActiveZoneColour() return settings().colour end
function T.GetRestingBorderFinish() return settings().restingColour or "Resting" end

function T.GetBorderColourChoice(role,style)
    if T.StyleHasOriginalColours(style) and T.GetBorderColourMode(role)=="original" then return "Original colours" end
    return role=="active" and T.GetActiveZoneColour() or T.GetRestingBorderFinish()
end

function T.ChooseBorderColour(role,choice)
    if InCombatLockdown() or (role~="active" and role~="resting") then return end
    local original=choice=="Original colours"
    if not original and not contains(T.activeZoneColours,choice) and choice~="Resting" then return end
    if (role=="resting" and choice=="Layer colour") or (role=="active" and choice=="Resting") then return end
    local s=settings()
    if not original then
        if role=="active" then s.colour=choice else s.restingColour=choice~="Resting" and choice or nil end
    end
    T.char[role=="active" and "activeBorderPalette" or "restingBorderPalette"]=original and "original" or "finish"
    T.RefreshClusterBorders()
    T.UpdateEditor()
end

local widthField={resting="restingWidth",active="activeWidth"}

function T.GetBorderWidth(role)
    local s=settings()
    local value=s[widthField[role]]
    if contains(T.activeZoneWidths,value) then return value end
    return contains(T.activeZoneWidths,s.width) and s.width or 2
end

function T.GetActiveZoneBorderGap() return settings().gap end

function T.SetPanelBorderMode(mode)
    if InCombatLockdown() or (mode~="active" and mode~="all" and mode~="off") then return end
    settings().mode=mode
    T.Refresh()
end

function T.SetActiveZoneBorder(colour)
    if InCombatLockdown() then return end
    if colour=="Off" then T.SetPanelBorderMode("off"); return end
    if not contains(T.activeZoneColours,colour) then return end
    local s=settings()
    s.colour=colour
    if s.mode=="off" and not hasAlways(s) then s.mode="active" end
    T.Refresh()
end

function T.SetBorderWidth(role,width)
    local field=widthField[role]
    if InCombatLockdown() or not field or not contains(T.activeZoneWidths,width) then return end
    if T.GetBorderWidth(role)~=width then
        local s=settings()
        s[field]=width~=(s.width or 2) and width or nil
        T.Refresh()
    end
    return true
end

function T.SetActiveZoneBorderGap(gap)
    if InCombatLockdown() or not contains(T.activeZoneGaps,gap) then return end
    settings().gap=gap
    T.RefreshClusterBorders()
    T.UpdateEditor()
end

function T.GetTitleGap() return T.char.titleGap or 4 end
function T.SetTitleGap(gap)
    if InCombatLockdown() or not contains(T.titleGaps,gap) or gap==T.GetTitleGap() then return end
    T.char.titleGap=gap
    T.RefreshPanelTitles()
    T.UpdateEditor()
end

local function activeFinish(panel,s)
    if s.colour=="Layer colour" then return layerColours[panel.activeBorderLayer or "Base"] end
    return s.colour
end

-- Reserve the larger visible artwork before the player presses a modifier.
-- Titles and aligned rows stay in place as a plain rim becomes an ornate one.
function T.PanelBorderOutset(key,canFocus)
    local s=settings()
    local mode=T.GetPanelBorderMode(key)
    local outset=0
    if mode=="all" then
        outset=math.max(outset,T.BorderOutset(T.GetBorderWidth("resting"),s.gap,T.GetBorderArtwork(key,"resting")))
    end
    if mode~="off" and canFocus then
        outset=math.max(outset,T.BorderOutset(T.GetBorderWidth("active"),s.gap,T.GetBorderArtwork(key,"active")))
    end
    return outset
end

local function showState(panel,s)
    if panel.effectiveBorderMode=="off" or not panel.primaryBorder then return end
    local active=panel.activeBorderLayer~=nil
    local rim=active and panel.useActiveBorder and panel.preparedActiveBorder or panel.primaryBorder
    if panel.border~=rim then panel.border:Hide(); panel.border=rim end
    if not active and panel.effectiveBorderMode=="active" then rim:Hide();return end
    T.TintClusterBorder(rim,active and activeFinish(panel,s) or "Resting")
    rim:Show()
end

function T.PreparePanelBorder(panel)
    if panel.directionCircle then return end
    local s=settings()
    local key=T.PanelBorderKey(panel)
    local mode=T.GetPanelBorderMode(key)
    local needed=not panel.mouseDormant and (mode=="all" or (mode=="active" and panel.borderTarget))
    local visible=needed and (mode=="all" or panel.activeBorderLayer~=nil) or false
    panel.effectiveBorderMode=needed and mode or "off"
    local restingStyle=needed and T.GetBorderArtwork(key,"resting")
    local restingWidth,activeWidth=T.GetBorderWidth("resting"),T.GetBorderWidth("active")
    if panel.utilityCells and T.DrawUtilityBorders and
        T.DrawUtilityBorders(panel,"Resting",restingWidth,s.gap,restingStyle,visible) then
        T.PositionClusterTitles(panel)
        return
    end
    if needed then
        local activeStyle=T.GetBorderArtwork(key,"active")
        panel.border=panel.primaryBorder or panel.border
        T.DrawClusterBorder(panel,mode=="active" and activeFinish(panel,s) or "Resting",mode=="active" and activeWidth or restingWidth,s.gap,
            mode=="active" and activeStyle or restingStyle)
        panel.primaryBorder=panel.border
        panel.borderReserve=math.max(0,panel.border.outerPixels)
        local differentPalette=T.StyleHasOriginalColours(activeStyle) and T.GetBorderColourMode("active")~=T.GetBorderColourMode("resting")
        panel.useActiveBorder=panel.borderTarget and mode=="all" and (activeStyle~=restingStyle or activeWidth~=restingWidth or differentPalette)
        if panel.useActiveBorder then
            panel.border=panel.preparedActiveBorder
            T.DrawClusterBorder(panel,activeFinish(panel,s),activeWidth,s.gap,activeStyle)
            panel.preparedActiveBorder=panel.border
            panel.borderReserve=math.max(panel.borderReserve,panel.border.outerPixels)
        end
        if panel.preparedActiveBorder then panel.preparedActiveBorder:Hide() end
        panel.border=panel.primaryBorder
        showState(panel,s)
    else
        if panel.border then panel.border:Hide() end
        if panel.primaryBorder then panel.primaryBorder:Hide() end
        if panel.preparedActiveBorder then panel.preparedActiveBorder:Hide() end
        panel.borderReserve=0
    end
    T.PositionClusterTitles(panel)
end

local driver,lit
local resting,fighting,targets={},{},{}

-- A modifier switches between already sized decorations. It never reanchors
-- protected buttons or creates a frame, texture or line during combat.
local function setLit(group,layer)
    local s=settings()
    for _,panel in ipairs(group or {}) do
        panel.activeBorderLayer=layer
        showState(panel,s)
    end
end

local function paint()
    local layer=driver:GetAttribute("state-tdzone")
    local map=driver:GetAttribute("state-tdcombat")=="yes" and fighting or resting
    local group=map[layer]
    if lit~=group then setLit(lit,nil) end
    setLit(group,layer)
    lit=group
end

local function installDriver(enabled)
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnAttributeChanged", function(_, name)
            if name == "state-tdzone" or name == "state-tdcombat" then paint() end
        end)
    end
    if not driver.rule then RegisterStateDriver(driver, "tdcombat", "[combat] yes; no") end
    local rule = T.ModifierRule(enabled, function(layer) return layer end)
    if driver.rule ~= rule then
        RegisterStateDriver(driver, "tdzone", rule)
        driver.rule = rule
    end
    paint()
end

function T.LayoutActiveZone(visible,preview)
    for p in pairs(targets) do p.borderTarget,p.activeBorderLayer=nil,nil end
    resting,fighting,targets,lit={},{},{},nil
    local s=settings()
    if not visible or (s.mode=="off" and not hasAlways(s)) then
        if driver and driver.rule then
            UnregisterStateDriver(driver,"tdzone")
            UnregisterStateDriver(driver,"tdcombat")
            driver.rule=nil
        end
        T.RefreshClusterBorders()
        return
    end
    local prefix=preview and "TartarusDeckPreviewNative" or "TartarusDeckNative"
    local function add(group,key)
        local panel=_G[prefix..key]
        if panel then
            group[#group+1]=panel
            targets[panel],panel.borderTarget=true,true
        end
        return group
    end
    local d=T.char.dynamic
    local mode=T.char.layout=="dynamic" and d.mode or T.char.layout
    local enabled
    if mode=="native" then
        for _,z in ipairs(T.Zones()) do
            if not z.bar then resting[z.layer]=add(resting[z.layer] or {},z.id) end
        end
        fighting=resting
    elseif mode=="single" then
        local main=add({},"Dynamic")
        for _,layer in ipairs(T.layers) do resting[layer]=main end
        enabled,fighting=T.DynamicLayers(),resting
    else
        local main,side=add({},"Dynamic"),add({},"Static")
        local switched=T.DynamicLayers()
        enabled={}
        for _,layer in ipairs(T.layers) do
            local onMain=layer=="Base" or switched[layer]
            enabled[layer]=onMain or layer==d.static
            if layer==d.static then resting[layer]=side
            elseif onMain then resting[layer]=main end
            if mode=="rest" then fighting[layer]=onMain and main or nil
            else fighting[layer]=resting[layer] end
        end
    end
    T.RefreshClusterBorders()
    installDriver(enabled)
end
