local _, T = ...

local gameDefault="Game default"
T.fontFaces={gameDefault,"Friz Quadrata","Arial Narrow","Morpheus","Skurri"}
T.fontScales={
    ui={85,90,95,100,105,110,115},
    title={75,85,90,100,110,120,135,150},
}
-- These are client font families, each with Roman, Cyrillic and CJK members.
local faceObjects={
    ["Friz Quadrata"]="SystemFont_Shadow_Med1",
    ["Arial Narrow"]="SystemFont16_Shadow_ThickOutline",
    Morpheus="QuestFont_30",
    Skurri="NumberFont_Outline_Huge",
}
local alphabets={"roman","korean","simplifiedchinese","traditionalchinese","russian"}
local families, familyCount={},0
local controls=setmetatable({}, {__mode="k"})

local function validScale(role,n)
    for _,p in ipairs(T.fontScales[role] or {}) do if p==n then return true end end
    return false
end

function T.GetTypography(role)
    local saved=T.char and T.char.typography
    local prefs=type(saved)=="table" and saved[role]
    if type(prefs)~="table" then return gameDefault,100 end
    return faceObjects[prefs.face] and prefs.face or gameDefault,validScale(role,prefs.percent) and prefs.percent or 100
end

local function inheritStyle(dest,source)
    dest:SetTextColor(source:GetTextColor())
    dest:SetShadowColor(source:GetShadowColor())
    dest:SetShadowOffset(source:GetShadowOffset())
    dest:SetSpacing(source:GetSpacing())
    dest:SetJustifyH(source:GetJustifyH())
    dest:SetJustifyV(source:GetJustifyV())
end

-- A FontStyle such as GameFontHighlightSmall may inherit through other styles
-- before reaching the actual five-member family.
local function alphabetFont(font,alphabet)
    local visited={}
    while font and not visited[font] do
        visited[font]=true
        if font.GetFontObjectForAlphabet then
            local ok,member=pcall(font.GetFontObjectForAlphabet,font,alphabet)
            if ok and member then return member end
        end
        font=font.GetFontObject and font:GetFontObject()
    end
end

-- Cache a private family per original template and requested style. Derive the
-- height and flags from the original for each alphabet, including mixed-script
-- text on an English client. No Blizzard font object is mutated.
local function family(base,face,percent)
    if face==gameDefault and percent==100 then return base end
    if not CreateFontFamily then return base end
    local key=face..percent
    local variants=families[base]
    if variants and variants[key] then return variants[key] end
    local source=_G[faceObjects[face]] or base
    local members,originals={},{}
    for _,alphabet in ipairs(alphabets) do
        local original=alphabetFont(base,alphabet)
        local chosen=source~=base and alphabetFont(source,alphabet) or original
        if not original then return base end
        local path,height,flags=original:GetFont()
        if chosen then path=chosen:GetFont() or path end
        if not path or not height or height<=0 then return base end
        members[#members+1]={alphabet=alphabet,file=path,height=height*percent/100,flags=flags or ""}
        originals[alphabet]=original
    end
    familyCount=familyCount+1
    local made=CreateFontFamily("TartarusDeckFont"..familyCount,members)
    inheritStyle(made,base)
    for alphabet,original in pairs(originals) do inheritStyle(made:GetFontObjectForAlphabet(alphabet),original) end
    variants=variants or {}
    variants[key]=made
    families[base]=variants
    return made
end

-- Some widgets set their own colour (finger labels, selected layers), shadow
-- or justification. Those local choices must survive changing the inherited face.
local function applyText(object,style,face,percent)
    local target=family(style.base,face,percent)
    if object:GetFontObject()==target then return end
    local r,g,b,a=object:GetTextColor()
    local h,v=object:GetJustifyH(),object:GetJustifyV()
    local sr,sg,sb,sa=object:GetShadowColor()
    local x,y=object:GetShadowOffset()
    local spacing=object:GetSpacing()
    object:SetFontObject(target)
    object:SetTextColor(r,g,b,a)
    object:SetShadowColor(sr,sg,sb,sa)
    object:SetShadowOffset(x,y)
    object:SetSpacing(spacing)
    object:SetJustifyH(h);object:SetJustifyV(v)
end

local buttonStates={"Normal","Highlight","Disabled"}
local function apply(object,style)
    local face,percent=T.GetTypography(style.role)
    if style.base then applyText(object,style,face,percent); return end
    for _,state in ipairs(buttonStates) do
        local base=style[state]
        if base then object["Set"..state.."FontObject"](object,family(base,face,percent)) end
    end
end

local function trackText(object,role)
    if not object or not object.GetFontObject or not object.SetFontObject then return object end
    local style=controls[object]
    if not style then
        local base=object:GetFontObject()
        if not base then return object end
        style={role=role,base=base}
        controls[object]=style
    else style.role=role end
    apply(object,style)
    return object
end

function T.StyleUIText(object) return trackText(object,"ui") end
function T.StylePanelTitle(object) return trackText(object,"title") end

function T.StyleUIButton(button)
    if not button.GetNormalFontObject then return button end
    local style={role="ui"}
    for _,state in ipairs(buttonStates) do style[state]=button["Get"..state.."FontObject"](button) end
    controls[button]=style
    apply(button,style)
    return button
end

function T.SetTypography(role,face,percent)
    if not T.char or not T.fontScales[role] or InCombatLockdown() then return end
    local oldFace,oldSize=T.GetTypography(role)
    face,percent=face or oldFace,percent or oldSize
    if (face~=gameDefault and not faceObjects[face]) or not validScale(role,percent) then return end
    if oldFace==face and oldSize==percent then return end
    local saved=type(T.char.typography)=="table" and T.char.typography or {}
    if face==gameDefault and percent==100 then saved[role]=nil
    else saved[role]={face=face,percent=percent} end
    T.char.typography=next(saved) and saved or nil
    for object,style in pairs(controls) do if style.role==role then apply(object,style) end end
    if role=="title" and T.RefreshPanelTitles then T.RefreshPanelTitles() end
    if T.UpdateEditor then T.UpdateEditor() end
end

function T.ResetTypography(role) T.SetTypography(role,gameDefault,100) end

-- Menu rows are pooled by Blizzard. Style the labels only for this Deck menu
-- and restore their original template when Blizzard releases the corresponding row.
local function styleMenu(row)
    local fs=row.fontString
    if fs then
        T.StyleUIText(fs)
        if controls[fs] and fs.SetTextToFit then fs:SetTextToFit(fs:GetText()) end
    end
end
local function releaseMenu(row)
    local fs=row.fontString
    local style=fs and controls[fs]
    if style then
        applyText(fs,style,gameDefault,100)
        controls[fs]=nil
    end
end
local function menuRows(menu)
    if not menu.EnumerateElementDescriptions then return end
    for _,item in menu:EnumerateElementDescriptions() do
        item:AddInitializer(styleMenu)
        item:AddResetter(releaseMenu)
        menuRows(item)
    end
end

function T.ContextMenu(owner,build)
    return MenuUtil.CreateContextMenu(owner,function(frame,menu)
        build(frame,menu)
        menuRows(menu)
    end)
end
