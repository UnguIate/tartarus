local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local styled={}
local function style(title)
    styled[title]=true
    function title:GetStringHeight() return self.testHeight or 14 end
end
T.StylePanelTitle=style
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." vs "..tostring(b)) end
local function check(panel,title,pos,caption)
    local point,parent,rel,x,y=title:GetPoint(1)
    assert(styled[title] and title:GetText()==caption and parent==title.anchorPage)
    assert(point=="BOTTOM" and rel=="TOP" and title:GetNumPoints()==1)
    local width=panel:GetWidth()*panel.zoom
    local label=math.min(width,math.ceil(title:GetUnboundedStringWidth()))
    near(x,(width-label)*pos/200);near(label,title:GetWidth())
    assert(x-label/2>=-width/2-.0001 and x+label/2<=width/2+.0001)
    near(y,((panel.borderReserve or 0)+T.GetTitleGap())/UIParent:GetEffectiveScale())
    near(title:GetEffectiveScale(),UIParent:GetEffectiveScale())
end
UIParent:SetScale(.75)
T.char.panelTitles="all"
T.Refresh()
local base=TartarusDeckNativeBase
local label=base.stock.layerTitle
check(base,label,0,"Native")
local originalX,originalY,originalScale=base.layoutX,base.layoutY,base.zoom
local oldRefresh=T.Refresh
T.Refresh=function() error("Title settings invoked protected layout") end
T.SetTitlePosition(-103); check(base,label,-100,"Native")
T.SetTitlePosition("44.6"); check(base,label,45,"Native")
T.SetTitlePosition(100); T.SetTitleGap(12); check(base,label,100,"Native")
assert(base.layoutX==originalX and base.layoutY==originalY and base.zoom==originalScale)
label.testHeight=23; T.RefreshPanelTitles();check(base,label,100,"Native")
T.Refresh=oldRefresh
T.EditZone(1,"name","This is a much longer native panel title")
T.SaveClusterPlacement(base,base.layoutX,base.layoutY,.6)
check(base,label,100,"This is a much longer native panel title")
near(label:GetWidth(),base:GetWidth()*base.zoom)

-- Secure modifier pages and the D-pad use the same title geometry, including
-- currently hidden pages. Repositioning a title leaves page visibility intact.
T.SetLayout("focus")
local focus=TartarusDeckNativeDynamic
for _,layer in ipairs(T.layers) do
    local page=focus.pages[layer]
    if page then check(focus,page.layerTitle,100,T.layerNames[layer]) end
end
T.SetLayout("native")
T.db.dpad.separatePadLayers=true
T.db.dpad.padLayers.Shift=true
assert(T.Select("dpad",true));T.Refresh()
local pad=TartarusDeckNativePadShift
check(pad,pad.stock.layerTitle,100,"D-pad · Shift")
local text=CreateFrame("Frame",nil,UIParent):CreateFontString(nil,"OVERLAY","GameFontNormal")
text:SetText("Preview"); style(text)
T.PlacePanelTitle(text,UIParent,160,10,5)
local _,anchor,point,x,y=text:GetPoint(1)
assert(anchor==UIParent and point=="TOPLEFT");near(x,170-text:GetWidth()/2);near(y,5)

local function pin(id,layer,x)
    local p=T.NewCluster(UIParent,id,layer)
    p.watchLayer=layer
    T.PositionCluster(p,36,36,x,190,1)
    T.SaveClusterPlacement(p,x,190,1)
    p:Show()
    return p
end
local a,b=pin("WatchTitleTestA","Shift",0),pin("WatchTitleTestB","Ctrl",36)
T.SetWatchPanels({a,b})
local function groupTitle(pos)
    local group=a.watchGroup
    assert(group and group==b.watchGroup and group.anchor.watchTitle:IsShown())
    local title=group.anchor.watchTitle
    local _,an,origin,x,y=title:GetPoint(1)
    local left=a:IsShown() and 0 or 36
    local width=(a:IsShown() and b:IsShown()) and 72 or 36
    assert(styled[title] and origin=="TOPLEFT" and an==group.anchor)
    near(x+an.layoutX,left+width/2+(width-title:GetWidth())*pos/200)
    near(y,T.GetTitleGap()/UIParent:GetEffectiveScale())
end
groupTitle(100)
T.SetTitlePosition(-32);groupTitle(-32)
a:Hide();T.PaintWatchTitles();groupTitle(-32)
assert(b.watchTitle:GetText()=="Ctrl")
T.SetTitleGap(0);groupTitle(-32)
T.SetTitlePosition(0);assert(T.GetTitlePosition()==0)
print("Scaled panel, focus page, D-pad, preview and reminder title widths, offsets and live updates passed.")
