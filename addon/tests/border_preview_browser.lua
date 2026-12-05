local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
function GameTooltip:IsOwned(button) return self.owner==button end
T.SetSharedBorderPair("Simple","Runic")
T.SetPanelBorderMode("all")
T.ChooseBorderColour("resting","Violet")
T.ChooseBorderColour("active","Original colours")
T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor

local function click(b)
    assert(b:IsVisible() and b.enabled)
    b.scripts.OnClick(b,"LeftButton")
end
local function sample(role) return e.borderRows[role].sample.border end
local function browse(style)
    local pages=math.ceil(#T.borderStyles/#e.borderTiles)
    for page=2,pages do
        if e.artworkPrev.enabled then click(e.artworkPrev) end
    end
    for page=1,pages do
        for _,tile in ipairs(e.borderTiles) do
            if tile:IsVisible() and tile.style==style then return tile end
        end
        if page<pages then click(e.artworkNext) end
    end
    error(style.." is missing from the gallery")
end

local refreshes=0
local refresh=T.Refresh
T.Refresh=function(...) refreshes=refreshes+1; return refresh(...) end
local slots={unpack(e.borderTiles)}
local seen={}
for page=1,math.ceil(#T.borderStyles/#slots) do
    for i,tile in ipairs(e.borderTiles) do
        assert(tile==slots[i],"Page changes should reuse gallery tiles")
        if tile:IsVisible() then
            assert(T.borderStyleLabels[tile.style] and not seen[tile.style])
            seen[tile.style]=true
        end
    end
    if not e.artworkNext.enabled then break end
    click(e.artworkNext)
end
assert(not e.artworkNext.enabled)
for _,style in ipairs(T.borderStyles) do assert(seen[style],style) end

local tile=browse("Wildfire")
local panel=TartarusDeckNativeBase
local liveStyle=panel.border.style
tile.scripts.OnEnter(tile)
assert(sample("resting").style=="Wildfire" and sample("active").style=="Wildfire")
assert(sample("resting").materialFinish=="Violet" and sample("active").originalColours)
assert(T.GetBorderArtwork(nil,"resting")=="Simple" and T.GetBorderArtwork(nil,"active")=="Runic")
assert(panel.border.style==liveStyle and refreshes==0,"Browsing must leave HUD panels alone")
tile.scripts.OnLeave(tile)
assert(sample("resting").style=="Simple" and sample("active").style=="Runic")
click(tile)
assert(T.GetBorderArtwork(nil,"resting")=="Wildfire" and T.GetBorderArtwork(nil,"active")=="Runic")
click(e.galleryRoles.active)
click(browse("Laurel"))
assert(T.GetBorderArtwork(nil,"active")=="Laurel" and T.GetBorderArtwork(nil,"resting")=="Wildfire")

local target=T.CapturePanelBorderTarget(panel)
T.OpenPanelBorderArtwork(target)
tile=e.borderTiles[1]
tile.scripts.OnClick(tile,"LeftButton")
assert(T.UsesSharedBorderStyles() and not T.GetBorderArtworkChoice(target.key,"resting")
    and not T.GetBorderArtworkChoice(target.key,"active"))
click(e.usePanelArtwork)
click(e.galleryRoles.active)
tile=browse("Bloom")
click(tile)
assert(T.GetBorderArtworkChoice(target.key,"active")=="Bloom" and T.GetBorderArtwork(nil,"active")=="Laurel")

tile=browse("Paws")
InCombatLockdown=function() return true end
tile.scripts.OnClick(tile,"LeftButton")
InCombatLockdown=function() return false end
assert(T.GetBorderArtworkChoice(target.key,"active")=="Bloom")
target.current=function() return false end
tile.scripts.OnClick(tile,"LeftButton")
assert(T.GetBorderArtworkChoice(target.key,"active")=="Bloom" and T.GetBorderArtwork(nil,"active")=="Laurel")
print("Border gallery paging, hover previews, separate palettes, scoped choices and blocked writes passed.")
