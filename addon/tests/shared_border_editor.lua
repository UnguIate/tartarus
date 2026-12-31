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
-- Even layouts from before Clean Mode use just two shared styles.
T.char.panelBorder={mode="off",activeStyle="Fantasy",colour="Gold",width=3,
    overrides={NativeBase="never"},artwork={NativeBase={active="Runic"}}}
T.Refresh()
T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor
local resting,active=e.borderRows.resting,e.borderRows.active
assert(not e.borderModes.off and not e.artworkScope and not e.usePanelArtwork and not e.borderTiles)
assert(not e.panelExclusions and not e.activeZoneGap and not e.cornerSize)
assert(active:IsVisible() and not resting:IsVisible() and T.GetPanelBorderMode()=="active")
assert(active.artwork.label:GetText()=="Fantasy" and active.width.label:GetText()=="3 px")
click(e.borderModes.all)
assert(resting:IsVisible())
choose(resting.artwork,"Paws")
choose(resting.colour,"Violet")
choose(resting.width,"1 px")
choose(active.artwork,"Sunforged")
choose(active.colour,"Silver")
choose(active.width,"5 px")
click(resting.artwork)
local pending=menu.Simple
click(e.borderModes.active)
pending.choose()
assert(not resting:IsVisible() and T.GetBorderArtwork(nil,"resting")=="Paws")
click(e.borderModes.all)
assert(resting:IsVisible() and active.colour.label:GetText()=="Silver")
click(active.artwork)
local old=menu.Fantasy
click(e.cleanMode)
old.choose()
assert(T.char.cleanMode and active.artwork.label:GetText()=="Line" and not resting:IsVisible())
assert(active.colour.label:GetText()=="Layer colour" and active.width.label:GetText()=="3 px")
click(e.borderModes.all)
choose(resting.artwork,"Simple")
choose(active.artwork,"Line")
choose(active.colour,"Mint")
choose(active.width,"2 px")
click(e.cleanMode)
assert(resting.artwork.label:GetText()=="Paws" and resting.colour.label:GetText()=="Violet")
assert(resting.width.label:GetText()=="1 px" and active.artwork.label:GetText()=="Sunforged")
assert(active.width.label:GetText()=="5 px" and active.colour.label:GetText()=="Silver")
click(e.cleanMode)
assert(active.artwork.label:GetText()=="Line" and active.colour.label:GetText()=="Mint")
assert(active.width.label:GetText()=="2 px" and resting.artwork.label:GetText()=="Simple")
click(active.colour)
local stale=menu.Gold
InCombatLockdown=function() return true end
T.UpdateEditor()
stale.choose()
assert(T.GetActiveZoneColour()=="Mint")
assert(not active.artwork.enabled and not resting.colour.enabled and not e.cleanMode.enabled)
assert(not e.borderModes.active.enabled and not e.borderModes.all.enabled)
print("Zone-only controls, separate Clean Mode preferences, stale menus and combat guards passed.")
