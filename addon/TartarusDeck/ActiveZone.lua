local _, T = ...

T.activeZoneColours={"Gold","Silver","Mint","Sky blue","Violet","Layer colour"}
T.activeZoneWidths={1,2,3,4,5}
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
    if ch.cleanMode then
        ch.cleanPanelBorder=ch.cleanPanelBorder or {
            mode="active",colour="Layer colour",activeWidth=3,restingWidth=1,
            activeStyle="Line",restingStyle="Line",
        }
        return ch.cleanPanelBorder
    end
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
    ch.panelBorder={mode=idle and "all" or "active",colour=active or "Layer colour",
        width=contains(T.activeZoneWidths,width) and width or 2}
    return ch.panelBorder
end
T.PanelBorderSettings=settings

function T.GetPanelBorderMode()
    return settings().mode=="all" and "all" or "active"
end

function T.RefreshBorderLayout()
    if T.char.cleanMode then T.RefreshCleanRow() end
    T.Refresh()
end

function T.SetPanelBorderMode(mode)
    if InCombatLockdown() or (mode~="active" and mode~="all") then return end
    settings().mode=mode
    T.RefreshBorderLayout()
end

function T.GetBorderArtwork(_,role)
    local style=settings().activeStyle
    if role=="active" and T.borderStyleLabels[style] then return style end
    return T.GetBorderStyle()
end

-- When updating an older save with one style, keep the other row unchanged.
function T.ChooseBorderArtwork(key,role,style)
    if InCombatLockdown() or key or not T.borderStyleLabels[style] then return end
    local s=settings()
    if role=="resting" then
        s.activeStyle=T.GetBorderArtwork(nil,"active")
        T.SetBorderStyle(style)
    elseif role=="active" then
        s.activeStyle=style
        T.RefreshBorderLayout()
    end
end

function T.GetActiveZoneColour()
    local colour=settings().colour
    return contains(T.activeZoneColours,colour) and colour or "Layer colour"
end

function T.GetRestingBorderFinish()
    local colour=settings().restingColour
    return colour~="Layer colour" and contains(T.activeZoneColours,colour) and colour or "Resting"
end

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
    local palette=T.char.cleanMode and s or T.char
    palette[role.."BorderPalette"]=original and "original" or "finish"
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

function T.SetBorderWidth(role,width)
    local field=widthField[role]
    if InCombatLockdown() or not field or not contains(T.activeZoneWidths,width) then return end
    if T.GetBorderWidth(role)~=width then
        local s=settings()
        s[field]=width~=(s.width or 2) and width or nil
        T.RefreshBorderLayout()
    end
    return true
end

function T.GetTitleGap() return T.char.titleGap or 4 end
function T.SetTitleGap(gap)
    if InCombatLockdown() or not contains(T.titleGaps,gap) or gap==T.GetTitleGap() then return end
    T.char.titleGap=gap
    T.RefreshPanelTitles()
    T.UpdateEditor()
end

-- Reserve the wider of the two frames before a modifier changes. A top
-- line needs clearance for the title but no extra horizontal space.
function T.PanelBorderOutset(key,canFocus)
    if key~="NativeDynamic" and key~="NativeStatic" then
        local id=key and key:match("^Native(.+)$")
        local zone
        for _,z in ipairs(T.Zones()) do if id==z.id then zone=z; break end end
        if not zone then return 0 end
        if zone.bar then canFocus=false end
    end
    local inset=0
    if T.GetPanelBorderMode()=="all" then
        inset=T.BorderOutset(T.GetBorderWidth("resting"),0,T.GetBorderArtwork(nil,"resting"))
    end
    if canFocus then
        inset=math.max(inset,T.BorderOutset(T.GetBorderWidth("active"),0,T.GetBorderArtwork(nil,"active")))
    end
    return inset
end

local function activeFinish(panel)
    local colour=T.GetActiveZoneColour()
    return colour=="Layer colour" and layerColours[panel.activeBorderLayer or "Base"] or colour
end

local function prepareLine(panel,field,width)
    local line=panel[field]
    if not line then
        line=panel:CreateTexture(nil,"OVERLAY",nil,7)
        line:SetPoint("BOTTOMLEFT",panel,"TOPLEFT")
        line:SetPoint("BOTTOMRIGHT",panel,"TOPRIGHT")
        panel[field]=line
    end
    line:SetHeight(width*PixelUtil.GetPixelToUIUnitFactor()/panel:GetEffectiveScale())
    line:Hide()
    panel.borderReserve=math.max(panel.borderReserve,width)
    return line
end

local function prepareFrame(panel,field,finish,width,style)
    panel.border=panel[field]
    T.DrawClusterBorder(panel,finish,width,0,style)
    panel[field]=panel.border
    panel.border:Hide()
    panel.borderReserve=math.max(panel.borderReserve,panel.border.outerPixels)
    return panel.border
end

local function showState(panel)
    local layer=panel.activeBorderLayer
    local rim=layer and panel.activeRim or panel.restingRim
    if panel.visibleRim and panel.visibleRim~=rim then panel.visibleRim:Hide() end
    panel.visibleRim=rim
    if not rim then return end
    if rim==panel.cleanLine or rim==panel.restingLine then
        if layer and T.GetActiveZoneColour()=="Layer colour" then
            rim:SetColorTexture(unpack(T.accent[layer]))
        else
            rim:SetColorTexture(T.LineColour(layer and activeFinish(panel) or T.GetRestingBorderFinish()))
        end
    else
        panel.border=rim
        T.TintClusterBorder(rim,layer and activeFinish(panel) or "Resting")
    end
    rim:Show()
end

function T.PreparePanelBorder(panel)
    if panel.directionCircle then return end
    if panel.visibleRim then panel.visibleRim:Hide() end
    panel.visibleRim,panel.restingRim,panel.activeRim=nil,nil,nil
    panel.borderReserve=0
    if panel.zonePanel then
        local resting,active=T.GetBorderArtwork(nil,"resting"),T.GetBorderArtwork(nil,"active")
        local rw,aw=T.GetBorderWidth("resting"),T.GetBorderWidth("active")
        if T.GetPanelBorderMode()=="all" then
            if resting=="Line" then panel.restingRim=prepareLine(panel,"restingLine",rw)
            else panel.restingRim=prepareFrame(panel,"primaryBorder","Resting",rw,resting) end
        end
        if panel.borderTarget then
            if active=="Line" then
                panel.activeRim=prepareLine(panel,"cleanLine",aw)
            elseif panel.restingRim and active==resting and aw==rw and
                (not T.StyleHasOriginalColours(active) or T.GetBorderColourMode("active")==T.GetBorderColourMode("resting")) then
                panel.activeRim=panel.restingRim
            else
                local separate=panel.restingRim and resting~="Line"
                panel.activeRim=prepareFrame(panel,separate and "preparedActiveBorder" or "primaryBorder",activeFinish(panel),aw,active)
            end
        end
        showState(panel)
    end
    T.PositionClusterTitles(panel)
end

local driver,lit
local resting,fighting,targets={},{},{}

-- A modifier switches between already sized decorations. It never reanchors
-- protected buttons or creates a frame, texture or line during combat.
local function setLit(group,layer)
    for _,panel in ipairs(group or {}) do
        panel.activeBorderLayer=layer
        showState(panel)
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
    for p in pairs(targets) do p.zonePanel,p.borderTarget,p.activeBorderLayer=nil,nil,nil end
    resting,fighting,targets,lit={},{},{},nil
    if not visible then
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
            targets[panel],panel.zonePanel=true,true
            if group then
                group[#group+1]=panel
                panel.borderTarget=true
            end
        end
        return group
    end
    local d=T.char.dynamic
    local mode=T.char.layout=="dynamic" and d.mode or T.char.layout
    local enabled
    if mode=="native" then
        for _,z in ipairs(T.Zones()) do
            if z.bar then add(nil,z.id) else resting[z.layer]=add(resting[z.layer] or {},z.id) end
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
