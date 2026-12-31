local _, T = ...

local sections = {"Panel borders", "Labels & layout", "Text & titles"}
local titleModes = {off="Off", sides="Side panels only", all="All layer panels"}

local function px(n) return n.." px" end

local function section(parent)
    local frame = CreateFrame("Frame",nil,parent)
    frame:SetAllPoints(parent)
    return frame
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
    row.icons,row.rims={},{}
    for i=1,5 do
        local cell=CreateFrame("Frame",nil,row)
        cell:SetSize(32,32)
        T.Fill(cell,"BACKGROUND",.065,.09,.10)
        local icon=cell:CreateTexture(nil,"ARTWORK")
        local rim=cell:CreateTexture(nil,"OVERLAY")
        rim:SetAllPoints(); rim:SetAtlas("UI-HUD-ActionBar-IconFrame")
        row.icons[i],row.rims[i]=icon,rim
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
    e.uiSample=T.Text(sample,"GameFontNormalLarge","Panels",16,26)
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
    local clean=T.char.cleanMode
    row:SetWidth(clean and 160 or 168)
    T.StylePanelTitle(row.title)
    T.PlacePanelTitle(row.title,row,row:GetWidth(),0,gap*PixelUtil.GetPixelToUIUnitFactor()/row:GetEffectiveScale())
    if e.movingSampleTitle then return end
    local id=T.char.active
    local p=id and T.db[id]
    for i,icon in ipairs(row.icons) do
        local cell=icon:GetParent()
        cell:ClearAllPoints()
        cell:SetPoint("LEFT",row,"LEFT",(i-1)*(clean and 32 or 34),0)
        local inset=clean and 0 or 2
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT",inset,-inset); icon:SetPoint("BOTTOMRIGHT",-inset,inset)
        row.rims[i]:SetShown(not clean)
        local command=p and T.FaceCommand(id,p,T.grid[i],"Shift")
        T.SetFaceTexture(icon,T.FaceInfo(command),command)
    end
end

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

local function borderMenu(button,role,field)
    local clean=T.char.cleanMode
    local style=T.GetBorderArtwork(nil,role)
    local function apply(value)
        if InCombatLockdown() or T.editingBlizzard or T.char.cleanMode~=clean then return end
        if role=="resting" and T.GetPanelBorderMode()~="all" then return end
        if field=="artwork" then T.ChooseBorderArtwork(nil,role,value)
        elseif field=="width" then T.SetBorderWidth(role,value)
        elseif T.GetBorderArtwork(nil,role)==style then T.ChooseBorderColour(role,value) end
    end
    T.ContextMenu(button,function(_,menu)
        if field=="artwork" then
            for _,id in ipairs(T.borderStyles) do
                menu:CreateRadio(id,function(v) return v==style end,apply,id)
            end
        elseif field=="width" then
            for _,n in ipairs(T.activeZoneWidths) do
                menu:CreateRadio(px(n),function(v) return v==T.GetBorderWidth(role) end,apply,n)
            end
        else
            for _,id in ipairs(menuColours) do
                if (id~="Original colours" or T.StyleHasOriginalColours(style))
                    and (id~="Layer colour" or role=="active") and (id~="Resting" or role=="resting") then
                    menu:CreateRadio(colourName(id),function(v) return v==T.GetBorderColourChoice(role,style) end,apply,id)
                end
            end
        end
    end)
end

local function borderRow(parent,menuButton,role,title)
    local row=CreateFrame("Frame",nil,parent)
    row:SetSize(960,80)
    T.Text(row,"GameFontHighlight",title,0,32)
    local function picker(field,x,width)
        return menuButton(row,"",x,25,width,function(button) borderMenu(button,role,field) end)
    end
    row.artwork=picker("artwork",158,211)
    row.colour=picker("colour",383,205)
    row.width=picker("width",602,106)
    row.sample=CreateFrame("Frame",nil,row)
    row.sample:SetSize(210,42)
    row.sample:SetPoint("LEFT",row,"LEFT",743,0)
    T.Fill(row.sample,"BACKGROUND",.065,.09,.105)
    row.icons={}
    for i=1,5 do
        local icon=row.sample:CreateTexture(nil,"ARTWORK")
        icon:SetSize(42,42)
        icon:SetPoint("LEFT",row.sample,"LEFT",(i-1)*42,0)
        icon:SetTexCoord(.07,.93,.07,.93)
        icon:SetAlpha(role=="active" and .76 or .5)
        row.icons[i]=icon
    end
    return row
end

local function borders(e,page,card,menuButton)
    local box=card(page,20,169,1000,338)
    e.borderBox=box
    T.Text(box,"GameFontNormalLarge","Zone borders",20,23)
    e.borderModes={
        active=T.Control(box,"Active only",178,16,167,32,function() T.SetPanelBorderMode("active") end),
        all=T.Control(box,"All zones",352,16,167,32,function() T.SetPanelBorderMode("all") end),
    }
    T.Text(box,"GameFontNormal","Style",178,85)
    T.Text(box,"GameFontNormal","Colour",403,85)
    T.Text(box,"GameFontNormal","Width",622,85)
    T.Text(box,"GameFontNormal","Preview",763,85)
    e.borderRows={
        active=borderRow(box,menuButton,"active","Active zone"),
        resting=borderRow(box,menuButton,"resting","Other zones"),
    }
    e.borderRows.active:SetPoint("TOPLEFT",20,-108)
    e.borderRows.resting:SetPoint("TOPLEFT",20,-206)
end

local function refreshBorders(e)
    if not e.borderBox then e.buildBorderGallery() end
    local mode=T.GetPanelBorderMode()
    local editable=not InCombatLockdown() and not T.editingBlizzard
    for id,b in pairs(e.borderModes) do T.Mark(b,id==mode,editable) end
    e.borderBox:SetHeight(mode=="all" and 306 or 208)
    for role,row in pairs(e.borderRows) do
        local shown=role=="active" or mode=="all"
        row:SetShown(shown)
        if shown then
            local style=T.GetBorderArtwork(nil,role)
            local colour=T.GetBorderColourChoice(role,style)
            local width=T.GetBorderWidth(role)
            row.artwork.label:SetText(style)
            row.colour.label:SetText(colourName(colour))
            row.width.label:SetText(px(width))
            T.Mark(row.artwork,false,editable)
            T.Mark(row.colour,false,editable)
            T.Mark(row.width,false,editable)
            local id=T.char.active
            local p=id and T.db[id]
            for i,icon in ipairs(row.icons) do
                local command=p and T.FaceCommand(id,p,T.grid[i+5],"Base")
                T.SetFaceTexture(icon,T.FaceInfo(command),command)
            end
            local finish=role=="resting" and "Resting" or T.GetActiveZoneColour()
            T.DrawClusterBorder(row.sample,finish=="Layer colour" and "Mint" or finish,width,0,style)
        end
    end
end

function T.MakeAppearanceGallery(e,page,card,menuButton)
    e.appearancePages,e.appearanceTabs={},{}
    for i,name in ipairs(sections) do
        local tab=name
        e.appearancePages[tab]=section(page)
        e.appearanceTabs[tab]=T.Control(page,tab,20+(i-1)*167,118,159,32,function() T.OpenAppearance(tab) end)
    end
    e.cleanMode=checkbox(page,844,120,176,function() T.SetCleanMode(not T.char.cleanMode) end)
    e.cleanMode.label:SetText("Clean Mode")
    e.cleanMode:HookScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_TOP")
        GameTooltip:SetText("Clean Mode")
        GameTooltip:AddLine("Edge-to-edge icons and compact rows. Each mode remembers its own zone borders.",.85,.9,1,true)
        GameTooltip:AddLine(TartarusDeckHD_Icon and "HD icon library loaded" or "Using game icons",.45,.9,.73)
        GameTooltip:Show()
    end)
    -- Build artwork when its section opens, so opening Panels never allocates it.
    e.buildBorderGallery=function() borders(e,e.appearancePages["Panel borders"],card,menuButton) end
    e.buildTextPage=function() textPage(e,e.appearancePages["Text & titles"],card,menuButton) end
    return e.appearancePages["Labels & layout"]
end

function T.UpdateAppearanceGallery(e)
    markCheck(e.cleanMode,T.char.cleanMode,not InCombatLockdown() and not T.editingBlizzard)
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
