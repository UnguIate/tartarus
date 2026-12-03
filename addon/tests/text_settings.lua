local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateRadio=function(self,label,selected,choose,value)
        self[label]={selected=selected(value),choose=function() choose(value) end}
    end}
    build(nil,menu)
end}
local function choices(button)
    assert(button.enabled and button:IsVisible())
    button.scripts.OnClick(button,"LeftButton")
    return menu
end
local function choose(button,label) assert(choices(button)[label],label).choose() end
local function near(a,b) assert(math.abs(a-b)<.001,("%f / %f"):format(a,b)) end

T.Refresh(); T.OpenPanels()
local e=TartarusDeckEditor
assert(not e.titleSlider)
T.OpenAppearance("Text & titles")
assert(not e.borderRows and e.titleSlider:IsVisible())
local row,slider=e.titleSample,e.titleSlider
assert(slider:IsMouseClickEnabled() and slider:IsMouseMotionEnabled())
assert(choices(e.titles).Off.selected and row.title:IsVisible())
choose(e.titles,"All layer panels")
choose(e.titleFace,"Morpheus"); choose(e.titleSize,"135%")
choose(e.uiFace,"Arial Narrow"); choose(e.uiSize,"90%")
choose(e.titleGap,"24 px")
local function checkPosition(n)
    assert(slider:GetValue()==n and T.GetTitlePosition()==n)
    local point,anchor,anchorPoint,x,y=row.title:GetPoint(1)
    assert(point=="BOTTOM" and anchor==row and anchorPoint=="TOPLEFT")
    near(x,row:GetWidth()/2+(row:GetWidth()-row.title:GetWidth())*n/200)
    near(y,T.GetTitleGap()*PixelUtil.GetPixelToUIUnitFactor()/row:GetEffectiveScale())
end
checkPosition(0)
scene:Click("Left",slider.parent); checkPosition(-100)
assert(not e.titleLeft.enabled and e.titleRight.enabled)
local reads=0
local getTexture=C_ActionBar.GetActionTexture
C_ActionBar.GetActionTexture=function(...) reads=reads+1; return getTexture(...) end
slider:SetValue(-37); checkPosition(-37)
assert(reads==0)
T.UpdateEditor(); assert(reads>0)
assert(e.titlePlaceLabel:GetText()=="Horizontal position · 37% left")
slider.scripts.OnMouseWheel(slider,-1); checkPosition(-38)
scene:Click("+",slider.parent); checkPosition(-37)
scene:Click("Right",slider.parent); checkPosition(100)
assert(not e.titleRight.enabled)
assert(e.titleFace.label:GetText()=="Font · Morpheus" and e.uiFace.label:GetText()=="Font · Arial Narrow")
scene:Click("Labels & layout")
assert(not e.titles:IsVisible() and e.nativePrefixes:IsVisible())
scene:Click("Text & titles"); checkPosition(100)
assert(e.uiSize.label:GetText()=="Size · 90%" and e.titleSize.label:GetText()=="Size · 135%")
scene:Click("Reset title style")
checkPosition(0)
assert(choices(e.titleGap)["4 px"].selected and choices(e.titleFace)["Game default"].selected)
assert(choices(e.titleSize)["100%"].selected and choices(e.uiSize)["90%"].selected)
assert(choices(e.titles)["All layer panels"].selected)
scene:Click("Reset interface text")
assert(choices(e.uiFace)["Game default"].selected and choices(e.uiSize)["100%"].selected)
assert(not T.char.typography)
print("Text & titles menus, independent resets, live slider, one-percent nudges and preview alignment passed.")
