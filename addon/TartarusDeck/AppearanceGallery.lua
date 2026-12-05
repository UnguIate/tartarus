local _, T = ...

local S = T.StickAngle
local sections = {"Panel borders", "Labels & layout", "Text & titles"}
local titleModes = {off="Off", sides="Side panels only", all="All layer panels"}
local circleLabels = {off="Off", physical="Physical", corrected="Corrected", both="Both"}

local function px(n) return n.." px" end
local function edge(n)
    if n < 0 then return -n.." px inset" end
    return n == 0 and "Flush" or n.." px outside"
end

local function section(parent)
    local frame = CreateFrame("Frame",nil,parent)
    frame:SetAllPoints(parent)
    return frame
end

local function selectTile(b, selected, enabled)
    T.Mark(b,selected,enabled)
    b.line:SetShown(selected)
end

local function dropdown(parent, menuButton, title, x, y, width, values, get, set, format)
    return menuButton(parent,"",x,y,width,function(b)
        T.ContextMenu(b,function(_,menu)
            menu:CreateTitle(title)
            for _,value in ipairs(values) do
                menu:CreateRadio(format and format(value) or tostring(value),function(v) return get()==v end,set,value)
            end
        end)
    end)
end

local function fontControls(parent, menuButton, role, x, y, faceWidth, sizeWidth)
    local face=dropdown(parent,menuButton,"Font",x,y,faceWidth,T.fontFaces,
        function() return T.GetTypography(role) end,
        function(value) T.SetTypography(role,value) end)
    local size=dropdown(parent,menuButton,"Font size",x+faceWidth+8,y,sizeWidth,T.fontScales[role],
        function() return select(2,T.GetTypography(role)) end,
        function(value) T.SetTypography(role,nil,value) end,function(value) return value.."%" end)
    return face,size
end

local function titleSlider(e,parent)
    local function place(value)
        e.movingSampleTitle=true
        T.SetTitlePosition(value)
        e.movingSampleTitle=nil
    end
    local slider=CreateFrame("Slider",nil,parent)
    slider:SetSize(420,26)
    slider:SetPoint("TOPLEFT",parent,"TOPLEFT",63,-165)
    slider:SetOrientation("HORIZONTAL")
    slider:EnableMouse(true)
    slider:SetMinMaxValues(-100,100)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    local track=slider:CreateTexture(nil,"BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(3)
    track:SetColorTexture(.30,.40,.44)
    local middle=slider:CreateTexture(nil,"ARTWORK")
    middle:SetSize(2,10); middle:SetPoint("CENTER"); middle:SetColorTexture(.66,.78,.79)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:GetThumbTexture():SetSize(22,22)
    slider:EnableMouseWheel(true)
    slider:SetScript("OnMouseWheel",function(_,step) place(T.GetTitlePosition()+step) end)
    slider:SetScript("OnValueChanged",function(_,value)
        if not e.readingTitlePosition then place(value) end
    end)
    e.titleSlider=slider
    e.titleLeft=T.Control(parent,"−",16,165,36,26,function() place(T.GetTitlePosition()-1) end)
    e.titleRight=T.Control(parent,"+",494,165,36,26,function() place(T.GetTitlePosition()+1) end)
    e.titleStops={}
    for i,entry in ipairs({{"Left",-100},{"Centre",0},{"Right",100}}) do
        local value=entry[2]
        e.titleStops[value]=T.Control(parent,entry[1],16+(i-1)*174,201,166,27,function() place(value) end)
    end
end

local function textPage(e,page,card,menuButton)
    local titles=card(page,20,169,546,338)
    local ui=card(page,578,169,442,338)
    T.Text(titles,"GameFontNormalLarge","Panel titles",16,17)
    e.titleReset=T.Control(titles,"Reset title style",381,12,149,27,function()
        if InCombatLockdown() then return end
        T.ResetTypography("title")
        T.SetTitlePosition(0)
        T.SetTitleGap(4)
    end)
    e.titles=dropdown(titles,menuButton,"Show panel titles",16,52,299,{"off","sides","all"},
        function() return T.char.panelTitles or "off" end,function(v)
            if InCombatLockdown() then return end
            T.char.panelTitles=v~="off" and v or nil
            T.Refresh()
        end,function(v) return titleModes[v] end)
    e.titleGap=dropdown(titles,menuButton,"Space above the panel",323,52,207,T.titleGaps,T.GetTitleGap,T.SetTitleGap,px)
    e.titleFace,e.titleSize=fontControls(titles,menuButton,"title",16,91,299,207)
    e.titlePlaceLabel=T.Text(titles,"GameFontHighlight","",16,140)
    titleSlider(e,titles)

    T.Text(titles,"GameFontHighlightSmall","Title preview",16,302)
    local row=CreateFrame("Frame",nil,titles)
    row:SetPoint("TOP",titles,"TOP",0,-296); row:SetSize(170,32)
    e.titleSample=row
    row.icons={}
    for i=1,5 do
        local cell=CreateFrame("Frame",nil,row)
        cell:SetSize(32,32); cell:SetPoint("LEFT",row,"LEFT",(i-1)*34,0)
        T.Fill(cell,"BACKGROUND",.065,.09,.10)
        local icon=cell:CreateTexture(nil,"ARTWORK")
        icon:SetPoint("TOPLEFT",2,-2); icon:SetPoint("BOTTOMRIGHT",-2,2)
        local rim=cell:CreateTexture(nil,"OVERLAY")
        rim:SetAllPoints(); rim:SetAtlas("UI-HUD-ActionBar-IconFrame")
        row.icons[i]=icon
    end
    row.title=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
    row.title:SetText(T.layerNames.Shift); row.title:SetTextColor(unpack(T.accent.Shift))

    T.Text(ui,"GameFontNormalLarge","Interface text",16,17)
    T.Control(ui,"Reset interface text",253,12,173,27,function() T.ResetTypography("ui") end)
    e.uiFace,e.uiSize=fontControls(ui,menuButton,"ui",16,52,242,160)
    T.Text(ui,"GameFontHighlightSmall","Applies to Tartarus Deck menus and settings.",16,99)
    T.Text(ui,"GameFontNormal","Interface preview",16,163)
    local sample=CreateFrame("Frame",nil,ui)
    sample:SetPoint("TOPLEFT",ui,"TOPLEFT",16,-192); sample:SetSize(410,124)
    T.Fill(sample,"BACKGROUND",.061,.093,.108)
    e.uiSample=T.Text(sample,"GameFontNormalLarge","Keybindings",16,26)
    local hint=T.Text(sample,"GameFontHighlight","Select a button to change its binding.",16,62)
    hint:SetWidth(378); hint:SetWordWrap(true)
end

local function refreshText(e)
    local mode=T.char.panelTitles or "off"
    local gap,position=T.GetTitleGap(),T.GetTitlePosition()
    e.titles.label:SetText("Show titles · "..(titleModes[mode] or "Off"))
    e.titleGap.label:SetText("Title gap · "..px(gap))
    e.readingTitlePosition=true
    e.titleSlider:SetValue(position)
    e.readingTitlePosition=nil
    local where=position==0 and "Centre" or math.abs(position).."% "..(position<0 and "left" or "right")
    e.titlePlaceLabel:SetText("Horizontal position · "..where)
    T.Mark(e.titleLeft,false,position>-100); T.Mark(e.titleRight,false,position<100)
    for value,b in pairs(e.titleStops) do T.Mark(b,value==position) end
    for _,role in ipairs({"ui","title"}) do
        local face,size=T.GetTypography(role)
        e[role.."Face"].label:SetText("Font · "..face)
        e[role.."Size"].label:SetText("Size · "..size.."%")
    end
    local row=e.titleSample
    T.StylePanelTitle(row.title)
    T.PlacePanelTitle(row.title,row,row:GetWidth(),0,gap*PixelUtil.GetPixelToUIUnitFactor()/row:GetEffectiveScale())
    if e.movingSampleTitle then return end
    local id=T.char.active
    local p=id and T.db[id]
    for i,icon in ipairs(row.icons) do
        local command=p and T.FaceCommand(id,p,T.grid[i],"Shift")
        T.SetFaceTexture(icon,T.FaceInfo(command),command)
    end
end

local roles={"resting","active"}
local roleName={resting="Resting",active="Active"}
local menuColours={"Original colours","Resting","Gold","Silver","Mint","Sky blue","Violet","Layer colour"}
local function colourName(name) return name=="Resting" and "Muted metal" or name end

local function checkbox(parent,x,y,width,click)
    local b=T.Control(parent,"",x,y,width,27,click)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT",b,"LEFT",29,0); b.label:SetPoint("RIGHT",b,"RIGHT",-4,0)
    b.label:SetJustifyH("LEFT")
    local box=b:CreateTexture(nil,"ARTWORK")
    box:SetSize(15,15); box:SetPoint("LEFT",b,"LEFT",7,0)
    box:SetColorTexture(.075,.11,.14,1)
    b.check=b:CreateTexture(nil,"OVERLAY")
    b.check:SetSize(23,23); b.check:SetPoint("CENTER",box)
    b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    return b
end

local function markCheck(b,checked,enabled)
    b.check:SetShown(checked); T.Mark(b,checked,enabled)
end

local function displayedStyle(target,role)
    return (target and T.GetBorderArtworkChoice(target.key,role)) or T.GetBorderArtwork(nil,role)
end

local function artworkMenu(e,role,b)
    local target=e.artworkTarget
    local key=target and target.key
    local function current()
        return not InCombatLockdown() and e.artworkTarget==target and (not target or target.current())
    end
    T.ContextMenu(b,function(_,menu)
        menu:CreateTitle(roleName[role].." artwork")
        if target then
            menu:CreateRadio("Use panel default",function() return not T.GetBorderArtworkChoice(key,role) end,function()
                if current() and not T.UsesSharedBorderStyles() then T.SetBorderArtwork(key,role,nil) end
            end)
        end
        for _,id in ipairs(T.borderStyles) do
            local style=id
            local row=menu:CreateRadio(style,function()
                return (key and T.GetBorderArtworkChoice(key,role) or not key and displayedStyle(nil,role))==style
            end,function()
                if current() and (not key or not T.UsesSharedBorderStyles()) then T.ChooseBorderArtwork(key,role,style) end
            end)
            if row and row.SetTooltip then
                row:SetTooltip(function(tooltip) tooltip:AddLine(T.borderStyleLabels[style]) end)
            end
        end
    end)
end

local function colourMenu(e,role,b)
    local style=displayedStyle(e.artworkTarget,role)
    T.ContextMenu(b,function(_,menu)
        menu:CreateTitle(roleName[role].." colour · All panels")
        for _,colour in ipairs(menuColours) do
            if (colour~="Original colours" or T.StyleHasOriginalColours(style))
                and (colour~="Layer colour" or role=="active") and (colour~="Resting" or role=="resting") then
                menu:CreateRadio(colourName(colour),function(id) return T.GetBorderColourChoice(role,style)==id end,
                    function(id) T.ChooseBorderColour(role,id) end,colour)
            end
        end
    end)
end

local function drawBorderSample(sample,role,style,w,h)
    local width,gap=T.GetBorderWidth(role),T.GetActiveZoneBorderGap()
    local unit=PixelUtil.GetPixelToUIUnitFactor()/sample:GetEffectiveScale()
    local margin=math.max(0,T.BorderOutset(width,gap,style)*unit)
    sample:SetSize(math.max(16,w-2*margin),math.max(10,h-2*margin))
    local finish=role=="resting" and "Resting" or T.GetActiveZoneColour()
    T.DrawClusterBorder(sample,finish=="Layer colour" and "Gold" or finish,width,gap,style)
end

local function previewArtwork(e,style)
    e.previewArtwork=style
    e.artworkHeading:SetText(style and ("Preview · "..style) or "Browse artwork")
    for _,role in ipairs(roles) do
        local sample=e.borderRows[role].sample
        if sample:IsShown() then
            drawBorderSample(sample,role,style or displayedStyle(e.artworkTarget,role),146,43)
        end
    end
end

local function refreshArtworkTiles(e)
    local role=e.galleryRole
    local selected=displayedStyle(e.artworkTarget,role)
    local count=#e.borderTiles
    local pages=math.ceil(#T.borderStyles/count)
    e.artworkPage=math.max(1,math.min(e.artworkPage,pages))
    e.artworkPageLabel:SetText(e.artworkPage.." / "..pages)
    T.Mark(e.artworkPrev,false,e.artworkPage>1)
    T.Mark(e.artworkNext,false,e.artworkPage<pages)
    for state,b in pairs(e.galleryRoles) do
        T.Mark(b,state==role,e.borderRows[state].sample:IsShown())
    end
    for i,b in ipairs(e.borderTiles) do
        local style=T.borderStyles[(e.artworkPage-1)*count+i]
        b.style=style
        b:SetShown(style~=nil)
        if style then
            b.label:SetText(style)
            T.Mark(b,style==selected)
            drawBorderSample(b.sample,role,style,89,32)
        end
    end
    previewArtwork(e,e.previewArtwork)
end

local function artworkBrowser(e,art)
    e.galleryRole,e.artworkPage="resting",1
    e.artworkHeading=T.Text(art,"GameFontNormal","Browse artwork",16,167)
    T.Text(art,"GameFontNormal","Apply to",240,167)
    e.galleryRoles={}
    for i,role in ipairs(roles) do
        local state=role
        e.galleryRoles[state]=T.Control(art,roleName[state],295+(i-1)*80,159,74,26,function()
            e.galleryRole,e.previewArtwork=state,nil
            refreshArtworkTiles(e)
        end)
    end
    local function turn(step)
        e.artworkPage,e.previewArtwork=e.artworkPage+step,nil
        refreshArtworkTiles(e)
    end
    e.artworkPrev=T.Control(art,"‹",533,159,29,26,function() turn(-1) end)
    e.artworkPageLabel=T.Text(art,"GameFontHighlightSmall","",572,167)
    e.artworkNext=T.Control(art,"›",615,159,29,26,function() turn(1) end)
    e.borderTiles={}
    for i=1,6 do
        local tile=T.Control(art,"",16+(i-1)*106,192,99,62,function(b)
            local target,role=e.artworkTarget,e.galleryRole
            if not b.style or InCombatLockdown() or not e.borderRows[role].sample:IsShown() then return end
            if target and (T.UsesSharedBorderStyles() or not target.current()) then return end
            T.ChooseBorderArtwork(target and target.key,role,b.style)
        end)
        tile.label:ClearAllPoints()
        tile.label:SetPoint("BOTTOMLEFT",tile,"BOTTOMLEFT",2,5)
        tile.label:SetPoint("BOTTOMRIGHT",tile,"BOTTOMRIGHT",-2,5)
        tile.sample=CreateFrame("Frame",nil,tile)
        tile.sample:SetPoint("CENTER",tile,"TOP",0,-23)
        tile.sample:EnableMouse(false)
        T.Fill(tile.sample,"BACKGROUND",.065,.098,.12)
        tile:HookScript("OnEnter",function(b) previewArtwork(e,b.style) end)
        tile:HookScript("OnLeave",function(b)
            if e.previewArtwork==b.style then previewArtwork(e,nil) end
        end)
        e.borderTiles[i]=tile
    end
    art:HookScript("OnHide",function() e.previewArtwork=nil end)
end

local function borders(e,page,card,menuButton)
    local art=card(page,20,169,661,338)
    local options=card(page,693,169,327,338)
    T.Text(art,"GameFontNormalLarge","Panel artwork",16,15)
    e.artworkScope=menuButton(art,"",179,10,242,function(button)
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle("Edit artwork for")
            menu:CreateRadio("Panel defaults",function() return not e.artworkTarget end,function()
                e.artworkTarget=nil; T.UpdateEditor()
            end)
            for _,panel in ipairs(T.BorderPanelTargets()) do
                local target=T.CapturePanelBorderTarget(panel)
                if target then
                    menu:CreateRadio(T.BorderPanelLabel(panel),function() return e.artworkTarget and e.artworkTarget.key==target.key end,
                        function() if target.current() then e.artworkTarget=target; T.UpdateEditor() end end)
                end
            end
        end)
    end)
    e.usePanelArtwork=checkbox(art,433,11,212,function() T.SetSharedBorderStyles(not T.UsesSharedBorderStyles()) end)
    e.usePanelArtwork.label:SetText("Use panel overrides")

    for _,field in ipairs({{"State",16},{"Artwork",87},{"Colour",252},{"Width",402},{"Preview",504}}) do
        T.Text(art,"GameFontNormal",field[1],field[2],47)
    end
    e.borderRows={}
    for i,role in ipairs(roles) do
        local state=role
        local y=67+(i-1)*49
        local row={}
        row.name=T.Text(art,"GameFontHighlight",roleName[state],16,y+8)
        row.artwork=menuButton(art,"",87,y,157,function(b) artworkMenu(e,state,b) end)
        row.colour=menuButton(art,"",252,y,142,function(b) colourMenu(e,state,b) end)
        row.width=dropdown(art,menuButton,roleName[state].." line width",402,y,78,T.activeZoneWidths,
            function() return T.GetBorderWidth(state) end,function(n) T.SetBorderWidth(state,n) end,px)
        row.sample=CreateFrame("Frame",nil,art)
        row.sample:SetPoint("CENTER",art,"TOPLEFT",557,-y-15)
        row.sample:EnableMouse(false)
        T.Fill(row.sample,"BACKGROUND",.065,.098,.12)
        e.borderRows[state]=row
    end
    artworkBrowser(e,art)
    T.Text(art,"GameFontNormal","Button gap",16,275)
    T.Text(art,"GameFontNormal","Corner size",324,275)
    e.activeZoneGap=dropdown(art,menuButton,"Distance from buttons",105,266,185,T.activeZoneGaps,T.GetActiveZoneBorderGap,T.SetActiveZoneBorderGap,edge)
    e.cornerSize=dropdown(art,menuButton,"Corner size",410,266,165,T.fantasyCornerSizes,T.FantasyCornerSize,T.SetFantasyCornerSize)
    e.borderHint=T.Text(art,"GameFontHighlightSmall","",16,305)
    e.borderHint:SetWidth(628); e.borderHint:SetWordWrap(true); e.borderHint:SetMaxLines(2)

    T.Text(options,"GameFontNormalLarge","Show borders",16,15)
    e.borderModes={}
    local x=16
    for _,entry in ipairs({{"off","Off",49},{"active","Active only",113},{"all","All panels",117}}) do
        local id,label,width=unpack(entry)
        e.borderModes[id]=T.Control(options,label,x,44,width,28,function() T.SetPanelBorderMode(id) end)
        x=x+width+7
    end
    T.Text(options,"GameFontNormal","Exclude panels",16,92)
    e.borderPrev=T.Control(options,"‹",233,83,29,25,function() e.borderPage=e.borderPage-1; T.UpdateEditor() end)
    e.borderNext=T.Control(options,"›",270,83,29,25,function() e.borderPage=e.borderPage+1; T.UpdateEditor() end)
    e.borderChecks={}
    for i=1,10 do
        e.borderChecks[i]=checkbox(options,16+(i-1)%2*148,119+math.floor((i-1)/2)*34,142,function(b)
            if b.target and b.target.current() then T.ToggleBorderExclusion(b.target.key) end
        end)
    end
    e.exclusionHint=T.Text(options,"GameFontHighlightSmall","",16,301)
    e.exclusionHint:SetWidth(292); e.exclusionHint:SetWordWrap(true); e.exclusionHint:SetMaxLines(2)
end

local function refreshBorders(e)
    if not e.borderRows then e.buildBorderGallery() end
    local editable=not InCombatLockdown()
    if editable and e.artworkTarget and not e.artworkTarget.current() then e.artworkTarget=nil end
    local target=e.artworkTarget
    local panel=target and target.panel
    local restingOnly=panel and not panel.borderTarget
    -- borderTarget is cleared when the global visibility driver is disabled.
    -- Physical utility panels still have only a resting state in that case.
    if panel and T.GetPanelBorderMode()=="off" then
        restingOnly=panel.utilityCells or panel.watchLayer or panel.clusterKey=="ThumbButtons" or panel.clusterKey:find("Pad")
    end
    local shared=T.UsesSharedBorderStyles()
    local gap=T.GetActiveZoneBorderGap()
    e.artworkScope.label:SetText(panel and panel.clusterName or "Panel defaults")
    T.Mark(e.artworkScope,false,editable)
    e.usePanelArtwork:SetShown(target~=nil or T.HasPanelArtworkOverrides())
    markCheck(e.usePanelArtwork,not shared,editable)
    for _,state in ipairs(roles) do
        local row=e.borderRows[state]
        local style=displayedStyle(target,state)
        local available=state=="resting" or not restingOnly
        local width=T.GetBorderWidth(state)
        row.artwork.label:SetText(style)
        row.colour.label:SetText(colourName(T.GetBorderColourChoice(state,style)))
        row.width.label:SetText(px(width))
        T.Mark(row.artwork,false,editable and available and (not target or not shared))
        T.Mark(row.colour,false,editable and available and not target)
        T.Mark(row.width,false,editable and available and not target)
        row.sample:SetShown(available)
    end
    if restingOnly then e.galleryRole="resting" end
    refreshArtworkTiles(e)
    e.activeZoneGap.label:SetText(edge(gap)); T.Mark(e.activeZoneGap,false,editable and not target)
    e.cornerSize.label:SetText(T.FantasyCornerSize()); T.Mark(e.cornerSize,false,editable and not target)
    for id,b in pairs(e.borderModes) do T.Mark(b,id==T.GetPanelBorderMode(),editable) end
    if not editable then e.borderHint:SetText("Border settings can be changed after combat.")
    elseif target and shared then e.borderHint:SetText("Turn on Use panel overrides to edit this panel’s artwork.")
    elseif restingOnly then e.borderHint:SetText("This panel uses resting artwork. Colour, width and spacing are set in Panel defaults.")
    elseif target then e.borderHint:SetText("Choose Use panel default in either artwork menu to reset that state.")
    else e.borderHint:SetText("Hover over artwork to preview both states. Click a style to apply it to the selected state.") end

    local panels=T.BorderPanelTargets()
    local pageCount=math.max(1,math.ceil(#panels/#e.borderChecks))
    local page=math.min(pageCount,math.max(1,e.borderPage or 1))
    e.borderPage=page
    e.borderPrev:SetShown(pageCount>1); e.borderNext:SetShown(pageCount>1)
    T.Mark(e.borderPrev,false,page>1); T.Mark(e.borderNext,false,page<pageCount)
    for i,b in ipairs(e.borderChecks) do
        local p=panels[(page-1)*#e.borderChecks+i]
        if not p or not editable then b.target=nil
        elseif not b.target or b.target.panel~=p or not b.target.current() then b.target=T.CapturePanelBorderTarget(p) end
        b:SetShown(p~=nil)
        if p then
            b.label:SetText(p.clusterName)
            markCheck(b,T.GetPanelBorderPolicy(T.PanelBorderKey(p))=="never",editable)
        end
    end
    e.exclusionHint:SetText(#panels==0 and "No panels in this layout." or pageCount>1 and ("Page "..page.." of "..pageCount) or "")
end

function T.OpenPanelBorderArtwork(target)
    if not target.current() then return end
    T.OpenAppearance("Panel borders")
    local e=TartarusDeckEditor
    e.artworkTarget=target
    T.UpdateEditor()
end

local compassFamilies={"Compass faces","Pointer only","Minimal"}
local responses={fixed="Fixed",scale="Grow",travel="Travel"}
local guides={ring="Thin ring",cardinal="4 cardinal marks",eight="8 compass marks",none="None"}
local function guideName(id)
    if id~="original" then return guides[id] end
    local theme=S.CircleTheme()
    return theme.pointerOnly and not theme.halo and "Default (no border)" or "Style artwork"
end
local animations={off="Off",pulse="Pulse",shimmer="Shimmer"}
local bearings={"Forward","Forward-right","Right","Back-right","Back","Back-left","Left","Forward-left"}

local function compassFamily(theme)
    if theme.collection=="minimal" then return "Minimal" end
    return theme.pointerOnly and "Pointer only" or "Compass faces"
end

local function updateAim(e)
    local x,y=e.aimX,e.aimY
    local strength=math.sqrt(x*x+y*y)
    local direction=strength==0 and "Centre" or bearings[math.floor(math.atan2(x,y)/(math.pi/4)+.5)%8+1]
    e.circleSampleInfo:SetText(("Preview · %s · %d%%"):format(direction,math.floor(strength*100+.5)))
    local mode=T.char.stickCircle or "both"
    e.circleExample:Refresh(S.CircleTheme().id,x,y,nil,mode=="off" and "both" or mode)
end

local function compassSample(e,options)
    local area=CreateFrame("Frame",nil,options)
    area:SetSize(106,106);area:SetPoint("TOPLEFT",16,-42);area:EnableMouse(true)
    e.circleExample=S.CreateCirclePreview(area,106)
    e.circleExample:SetPoint("CENTER")
    e.aimX,e.aimY=.39,.73
    e.circleSampleInfo=T.Text(options,"GameFontHighlight","",136,51)
    local help=T.Text(options,"GameFontHighlightSmall","Move from the centre to the edge to vary direction and strength.",136,74)
    help:SetWidth(302);help:SetWordWrap(true)
    e.pointerLegend=T.Text(options,"GameFontHighlightSmall","",136,107)
    e.pointerLegend:SetWidth(302);e.pointerLegend:SetWordWrap(true)
    e.circleStatus=T.Text(options,"GameFontNormalSmall","",136,132)
    e.circleStatus:SetWidth(302)

    local function tick(self,dt)
        if self.aiming then
            local cx,cy=self:GetCenter()
            if cx and cy then
                local x,y=GetCursorPosition()
                local scale,radius=self:GetEffectiveScale(),self:GetWidth()/2
                x,y=(x/scale-cx)/radius,(y/scale-cy)/radius
                local clamp=math.max(1,math.sqrt(x*x+y*y))
                x,y=x/clamp,y/clamp
                if e.aimX~=x or e.aimY~=y then
                    e.aimX,e.aimY=x,y
                    updateAim(e)
                end
            end
        end
        if S.CircleAnimation()~="off" then e.circleExample:Animate(dt) end
    end
    e.syncSampleClock=function()
        area:SetScript("OnUpdate",area:IsVisible() and (area.aiming or S.CircleAnimation()~="off") and tick or nil)
    end
    area:SetScript("OnEnter",function(self) self.aiming=true;e.syncSampleClock() end)
    area:SetScript("OnLeave",function(self) self.aiming=nil;e.syncSampleClock() end)
    local function stop() area.aiming=nil;area:SetScript("OnUpdate",nil) end
    area:SetScript("OnShow",e.syncSampleClock)
    area:SetScript("OnHide",stop)
    e.compassDisplay:HookScript("OnHide",stop)
    e.pages.Compass:HookScript("OnHide",stop)
    e:HookScript("OnHide",stop)
end

local function compass(e,page,card,menuButton)
    local gallery=card(page,20,169,530,338)
    local options=card(page,562,169,458,338)
    T.Text(gallery,"GameFontNormalLarge","Compass style",16,14)
    e.circleFilters={}
    for i,family in ipairs(compassFamilies) do
        local key=family
        e.circleFilters[key]=T.Control(gallery,key,16+(i-1)*169,45,160,27,function()
            e.circleFamily=key; e.circleGalleryPage=1
            T.UpdateEditor()
        end)
    end
    e.circleTiles={}
    e.circleCounts={}
    for _,theme in ipairs(S.CircleThemes) do
        local id=theme.id
        local primary=theme.pointerOnly and "Pointer only" or "Compass faces"
        local index=e.circleCounts[primary] or 0
        local locations={[primary]=index}
        e.circleCounts[primary]=index+1
        if theme.collection=="minimal" then
            locations.Minimal=e.circleCounts.Minimal or 0
            e.circleCounts.Minimal=locations.Minimal+1
        end
        local b=T.Control(gallery,theme.name,16+index%4*126,85+math.floor(index%8/4)*98,120,91,function()
            S.SetCircleTheme(id); T.UpdateEditor()
        end)
        b.label:ClearAllPoints()
        b.label:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",3,7)
        b.label:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,7)
        b.line=b:CreateTexture(nil,"OVERLAY")
        b.line:SetColorTexture(.42,.90,.74)
        b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(2)
        if theme.pointerOnly then b.sampleX,b.sampleY=0,.8 end
        b.preview=S.CreateCirclePreview(b,65,true)
        b.preview:SetPoint("TOP",b,"TOP",0,-3)
        b.locations=locations
        e.circleTiles[id]=b
    end
    e.circleHint=T.Text(gallery,"GameFontHighlightSmall","",16,290)
    e.circleHint:SetWidth(388);e.circleHint:SetWordWrap(true)
    e.circlePrev=T.Control(gallery,"‹",416,285,39,27,function()
        e.circleGalleryPage=math.max(1,(e.circleGalleryPage or 1)-1);T.UpdateEditor()
    end)
    e.circleNext=T.Control(gallery,"›",463,285,39,27,function()
        e.circleGalleryPage=(e.circleGalleryPage or 1)+1;T.UpdateEditor()
    end)
    e.circleName=T.Text(options,"GameFontNormalLarge","",16,14)
    compassSample(e,options)
    local left,right,width=16,233,209
    e.circleMode=menuButton(options,"",left,154,width,function(b)
        T.ContextMenu(b,function(_,menu)
            menu:CreateTitle("Direction markers")
            local single=S.CircleUsesSingle(S.CircleTheme())
            for _,id in ipairs(single and {"off","active"} or {"off","physical","corrected","both"}) do
                menu:CreateRadio(id=="active" and "In-use direction" or circleLabels[id],function(v)
                    local mode=T.char.stickCircle or "off"
                    return v==mode or v=="active" and mode~="off"
                end,function(v)
                    local old=T.char.stickCircle
                    T.SetCircleMode(v=="active" and (old and old~="off" and old or "corrected") or v)
                end,id)
            end
        end)
    end)
    e.circleScale=dropdown(options,menuButton,"Circle size",right,154,width,{.5,.75,1,1.25,1.5,2,2.5},
        S.CircleScale,function(n) S.SetCircleScale(n);T.UpdateEditor() end,function(n) return math.floor(n*100+.5).."%" end)
    e.circleBorder=dropdown(options,menuButton,"Compass border",left,189,width,{"original","ring","cardinal","eight","none"},
        S.CircleBorder,S.SetCircleBorder,guideName)
    e.circleOpacity=dropdown(options,menuButton,"Border opacity",right,189,width,{0,25,50,75,100},S.CircleDialOpacity,
        function(v) S.SetCircleDialOpacity(v);T.UpdateEditor() end,function(v) return v.."%" end)
    e.circleColour=dropdown(options,menuButton,"Pointer colour",left,224,width,{"fixed","quadrant"},S.CircleColour,
        function(v) S.SetCircleColour(v);T.UpdateEditor() end,function(v) return v=="fixed" and "Fixed" or "By quadrant" end)
    e.circleResponse=dropdown(options,menuButton,"Pointer response to stick strength",right,224,width,{"fixed","scale","travel"},
        S.CircleResponse,S.SetCircleResponse,function(id)
            return id=="fixed" and "Fixed size and distance" or id=="scale" and "Grow with strength" or "Travel with strength"
        end)
    e.circleRays=T.Control(options,"",right,224,width,29,function() S.SetCircleRays(not S.CircleRays()) end)
    e.circleRays:HookScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_TOP")
        GameTooltip:AddLine("Centre lines")
        GameTooltip:AddLine("Draw a line from the centre to each direction marker. Its distance from the centre shows stick strength.",1,1,1,true)
        GameTooltip:Show()
    end)
    e.circleRays:HookScript("OnLeave",function() GameTooltip:Hide() end)
    e.circleAnimation=dropdown(options,menuButton,"Pointer animation",left,259,width,{"off","pulse","shimmer"},
        S.CircleAnimation,S.SetCircleAnimation,function(id) return animations[id] end)
    e.circleLabels=T.Control(options,"",right,259,width,29,T.ToggleCircleLabels)
    e.circleRest=T.Control(options,"",left,294,width,29,function()
        T.char.circleAtRest=not T.char.circleAtRest or nil
        T.SyncDirectionCircle();T.UpdateEditor()
    end)
    e.circleMove=T.Control(options,"Move / resize circle",right,294,width,29,function() T.ToggleArrangement(true) end)
end

function T.MakeAppearanceGallery(e,page,card,menuButton)
    e.appearancePages,e.appearanceTabs={},{}
    for i,name in ipairs(sections) do
        local tab=name
        e.appearancePages[tab]=section(page)
        e.appearanceTabs[tab]=T.Control(page,tab,20+(i-1)*167,118,159,32,function() T.OpenAppearance(tab) end)
    end
    -- Build artwork when its section opens, so opening Keybindings never allocates it.
    e.buildBorderGallery=function() borders(e,e.appearancePages["Panel borders"],card,menuButton) end
    e.buildTextPage=function() textPage(e,e.appearancePages["Text & titles"],card,menuButton) end
    return e.appearancePages["Labels & layout"]
end

function T.UpdateAppearanceGallery(e)
    local name=e.appearanceSection or sections[1]
    for tab,page in pairs(e.appearancePages) do
        page:SetShown(tab==name)
        T.Mark(e.appearanceTabs[tab],tab==name)
    end
    if name=="Text & titles" then
        if not e.titleSlider then e.buildTextPage() end
        refreshText(e)
    elseif name=="Panel borders" then
        refreshBorders(e)
    end
end

function T.MakeCompassPage(e,page,card,menuButton)
    e.compassTabs={}
    for i,entry in ipairs({{"display","Styles & display"},{"stick","Stick calibration"},{"pad","D-pad calibration"}}) do
        local id,name=unpack(entry)
        e.compassTabs[id]=T.Control(page,name,20+(i-1)*167,118,159,32,function() T.OpenCompass(id) end)
    end
    e.compassDisplay=section(page)
    e.buildCircleGallery=function() compass(e,e.compassDisplay,card,menuButton) end
    e.buildStickPage=function() return T.MakeStickAnglePanel(e,page,card) end
    e.buildPadPage=function() return T.MakePadCalibration(e,page,card) end
end

local function updateCircleGallery(e,analogue)
    if not e.circleTiles then e.buildCircleGallery() end
    local theme=S.CircleTheme()
    local single=S.CircleUsesSingle(theme)
    local family=e.circleFamily or compassFamily(theme)
    local pages=math.max(1,math.ceil((e.circleCounts[family] or 0)/8))
    local selectedIndex=e.circleTiles[theme.id].locations[family] or 0
    local page=math.max(1,math.min(pages,e.circleGalleryPage or math.floor(selectedIndex/8)+1))
    e.circleGalleryPage=page
    for id,b in pairs(e.circleFilters) do T.Mark(b,id==family) end
    local colour,opacity=S.CircleColour(),S.CircleDialOpacity()
    local border,response,animation=S.CircleBorder(),S.CircleResponse(),S.CircleAnimation()
    local rays=S.CircleRays()
    for id,b in pairs(e.circleTiles) do
        local index=b.locations[family]
        local show=index~=nil and math.floor(index/8)+1==page
        b:SetShown(show)
        if show then
            if b.galleryIndex~=index then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT",b:GetParent(),"TOPLEFT",16+index%4*126,-85-math.floor(index%8/4)*98)
                b.galleryIndex=index
            end
            selectTile(b,id==theme.id)
            if b.lastColour~=colour or b.lastRays~=rays then
                b.preview:Refresh(id,b.sampleX,b.sampleY)
                b.lastColour,b.lastRays=colour,rays
            end
        end
    end
    e.circleNext:SetShown(pages>1);T.Mark(e.circleNext,false,page<pages)
    e.circlePrev:SetShown(pages>1);T.Mark(e.circlePrev,false,page>1)
    local hint=family=="Minimal" and "Lightweight dials and standalone pointers."
        or family=="Pointer only" and "One pointer follows the movement direction WoW is using."
        or "These dials can show your physical and corrected directions together."
    e.circleHint:SetText(pages>1 and ("%s   %d / %d"):format(hint,page,pages) or hint)
    e.circleName:SetText(theme.name)
    updateAim(e)
    e.syncSampleClock()
    local mode=T.char.stickCircle or "off"
    e.pointerLegend:SetText(colour=="quadrant" and "|cff75ffb8Forward|r · |cffffba54Left / Right|r · |cffff7894Back|r"
        or single and "One pointer follows the active direction."
        or mode=="physical" and "Hollow blue · Physical" or mode=="corrected" and "Solid gold · Corrected"
        or "Hollow blue · Physical     Solid gold · Corrected")
    e.circleMode.label:SetText("Markers · "..(single and mode~="off" and "In use" or circleLabels[mode] or "Off"))
    e.circleScale.label:SetText(("Size · %d%%"):format(math.floor(S.CircleScale()*100+.5)))
    e.circleColour.label:SetText(colour=="quadrant" and "Colour · By quadrant" or "Colour · Fixed")
    e.circleBorder.label:SetText("Border · "..guideName(border))
    e.circleResponse.label:SetText("Stick strength · "..responses[response])
    e.circleResponse:SetShown(single)
    e.circleRays:SetShown(not single)
    e.circleRays.label:SetText("Centre lines · "..(rays and "On" or "Off"))
    T.Mark(e.circleRays,rays)
    e.circleAnimation.label:SetText("Animation · "..animations[animation])
    e.circleOpacity.label:SetText("Border opacity · "..opacity.."%")
    e.circleOpacity:SetShown(border~="none" and (border~="original" or not single or theme.halo==true))
    e.circleLabels.label:SetText(T.char.hideCircleLabels and "Show labels · Off" or "Show labels · On")
    e.circleRest.label:SetText(T.char.circleAtRest and "Show at rest · On" or "Show at rest · Off")
    T.Mark(e.circleRest,T.char.circleAtRest);T.Mark(e.circleLabels,not T.char.hideCircleLabels)
    T.Mark(e.circleMode,false,analogue)
    T.Mark(e.circleMove,false,analogue and mode~="off" and not T.editingBlizzard)
    e.circleStatus:SetText(not analogue and "Choose analogue movement to show this HUD." or mode=="off" and "HUD is off. This is a preview." or "")
end

function T.UpdateCompassPage(e,p)
    local sectionID=e.compassSection or "display"
    local analogue=p and p.move=="Stick"
    local pad=p and p.pad
    if (sectionID=="stick" and not analogue) or (sectionID=="pad" and not pad) then sectionID="display" end
    e.compassSection=sectionID
    for k,b in pairs(e.compassTabs) do
        local available=k=="display" or (k=="stick" and analogue) or (k=="pad" and pad)
        b:SetShown(not not available)
        T.Mark(b,k==sectionID)
    end
    -- Keyboard movement presets put D-pad calibration immediately after the gallery.
    e.compassTabs.pad:ClearAllPoints()
    e.compassTabs.pad:SetPoint("TOPLEFT",e.pages.Compass,"TOPLEFT",analogue and 354 or 187,-118)
    e.compassDisplay:SetShown(sectionID=="display")
    if sectionID=="stick" and not e.stickPanel then e.stickPanel=e.buildStickPage() end
    if sectionID=="pad" and not e.padCalibration then e.padCalibration=e.buildPadPage() end
    if e.stickPanel then e.stickPanel:SetShown(sectionID=="stick") end
    if e.padCalibration then e.padCalibration:SetShown(sectionID=="pad") end
    if sectionID=="stick" then e.stickPanel:Start()
    elseif sectionID=="pad" then e.padCalibration:Start()
    else updateCircleGallery(e,analogue) end
end
