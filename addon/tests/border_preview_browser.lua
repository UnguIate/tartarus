local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local menu
MenuUtil={CreateContextMenu=function(_,build)
    menu={CreateTitle=function() end,CreateRadio=function(self,label,test,choose,v)
        self[label]={checked=function() return test(v) end,choose=function() choose(v) end}
    end};build(nil,menu)
end}
local function click(b) assert(b:IsVisible() and b.enabled);b.scripts.OnClick(b,"LeftButton") end
local function choose(b,id) click(b);assert(menu[id],id).choose() end
T.Refresh()
T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor
click(e.borderModes.all)
for _,role in ipairs({"resting","active"}) do
    local row=e.borderRows[role]
    local sample=row.sample
    assert(#row.icons==5 and row.icons[1]:GetWidth()*5==sample:GetWidth())
    click(row.artwork)
    local options=menu
    for _,style in ipairs(T.borderStyles) do
        assert(options[style],style)
        choose(row.artwork,style)
        click(row.artwork)
        assert(menu[style].checked() and row.artwork.label:GetText()==style)
        assert(row.sample==sample and sample.border:IsVisible() and sample.border.style==style)
        click(row.colour)
        assert((menu["Original colours"]~=nil)==T.StyleHasOriginalColours(style))
        assert((menu["Layer colour"]~=nil)==(role=="active"))
        assert((menu["Muted metal"]~=nil)==(role=="resting"))
    end
    choose(row.artwork,"Line")
    for _,width in ipairs(T.activeZoneWidths) do
        choose(row.width,width.." px")
        local line=sample.border.edges[1]
        local pixel=PixelUtil.GetPixelToUIUnitFactor()/sample:GetEffectiveScale()
        assert(line:IsVisible() and not sample.border.edges[2]:IsVisible())
        assert(math.abs(line:GetHeight()-width*pixel)<.0001)
    end
end
click(e.borderModes.active)
assert(e.borderRows.active.sample:IsVisible() and not e.borderRows.resting.sample:IsVisible())
print("Style menus and previews cover every zone style, colour family and line width.")
