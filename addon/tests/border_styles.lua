local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local preview=CreateFrame("Frame",nil,UIParent)
local live=CreateFrame("Frame",nil,UIParent)
preview:SetSize(160,54); live:SetSize(5*36,3*36)
local before=T.GetBorderStyle()
local ids={}
for _,style in ipairs(T.borderStyles) do
    assert(T.borderStyleLabels[style] and not ids[style]); ids[style]=true
    T.DrawClusterBorder(preview,"Gold",2,0,style)
    assert(T.GetBorderStyle()==before and preview.border.style==style)
    if style=="Line" then
        assert(preview.border.outerPixels==0 and preview.border.edges[1]:IsShown())
        for i=2,4 do assert(not preview.border.edges[i]:IsShown()) end
    end
end
local atlasTiles={Sentinel={0,0},Runic={.5,0},Verdant={0,.5},Sunforged={.5,.5}}
local motifs={"Bloom","Wildfire","Tempest","Regalia","Starlight","Paws","Ironmaw","Circuit","Flint"}
for index,style in ipairs(motifs) do
    local slot=index-1
    atlasTiles[style]={slot%4/4,math.floor(slot/4)/4,"PanelMotifs",.25}
end
local sequence={"Sentinel","Verdant","Runic","Sunforged","Fantasy","Simple","Elaborate","Runic"}
for _,style in ipairs(motifs) do sequence[#sequence+1]=style end
local pooled
for _,style in ipairs(sequence) do
    T.SetBorderStyle(style)
    T.DrawClusterBorder(live,"Gold",2,-2)
    local border=live.border
    assert(border:IsVisible() and border.style==style)
    for i=1,4 do assert(border.edges[i]:IsShown()~=T.BorderHasCorners(style)) end
    if T.BorderHasCorners(style) then
        assert(border.art:IsVisible() and border.outerPixels==2)
        if pooled then assert(border.art==pooled) end
        pooled=border.art
        local coords=atlasTiles[style]
        if coords then
            local prefix="Interface\\AddOns\\TartarusDeck\\"..(coords[3] or "PanelOrnaments")
            local clasp=(coords[4] or .5)/4
            for i,c in ipairs(border.art.corners) do
                assert(c.clasp.texture==prefix and c.stone.texture==prefix)
                local l,r,t,b=unpack(c.clasp.texCoord)
                assert(math.min(l,r)==coords[1] and math.max(l,r)==coords[1]+clasp)
                assert(math.min(t,b)==coords[2] and math.max(t,b)==coords[2]+clasp)
                assert((l>r)==(i==2 or i==3) and (t>b)==(i>=3))
                assert(c.stone.all==c.clasp)
                local il,ir,it,ib=unpack(c.stone.texCoord)
                assert(math.min(il,ir)==coords[1]+2*clasp and math.max(il,ir)==coords[1]+3*clasp)
                assert(math.min(it,ib)==coords[2]+2*clasp and math.max(it,ib)==coords[2]+3*clasp)
            end
        end
        T.TintClusterBorder(border,"Resting")
        assert(border.finish=="Resting" and border.art:IsVisible())
        T.TintClusterBorder(border,"Violet")
        assert(border.art.corners[1].stone.tint[3]>border.art.corners[1].stone.tint[1])
        for _,zoom in ipairs({0.65,1.9}) do
            live:SetSize(50,34); live:SetScale(zoom)
            T.DrawClusterBorder(live,"Violet",2,-2)
            assert(math.abs(border.art.rails[1]:GetHeight()*zoom-2)<.001)
            assert(border.reachX<=live:GetWidth()/2+border.outerPixels/zoom+.001)
            assert(border.reachY<=live:GetHeight()/2+border.outerPixels/zoom+.001)
        end
    else
        assert(not border.art:IsShown())
    end
end
-- The motif is readable at HUD size and keeps its shape at every zoom.
for _,size in ipairs({{"Small",32},{"Medium",44},{"Large",56},{"Grand",80}}) do
    T.char.fantasyCornerSize=size[1] -- Existing corner sizing survives upgrades.
    for _,scale in ipairs({.75,1,1.7}) do
        live:SetSize(280,160);live:SetScale(scale)
        T.DrawClusterBorder(live,"Gold",2,0,"Paws")
        local c=live.border.art.corners[1]
        assert(math.abs(c.clasp:GetWidth()*scale-size[2]*.46)<.001)
        assert(math.abs(c.horizontal:GetWidth()-3*c.horizontal:GetHeight())<.001)
        assert(math.abs(c.vertical:GetHeight()-3*c.vertical:GetWidth())<.001)
        assert(math.abs(live.border.art.rails[1]:GetHeight()*scale-2)<.001)
        local _,_,_,x=live.border.art.rails[1]:GetPoint(1)
        assert(x<c.clasp:GetWidth(),"continuous rail should meet the illustrated corner")
    end
end
local old=T.char.borderStyle; T.SetBorderStyle("unknown"); assert(T.char.borderStyle==old)
T.DrawClusterBorder(live,"Off",2,0); assert(not live.border:IsVisible())
print("Registered border styles, mirrored atlas regions, single-frame reuse, selected tint, preview isolation and scaled rails passed.")

