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
local base=TartarusDeckNativeBase
local key=T.PanelBorderKey(base)
T.SetPanelBorderPolicy(key,"never")
T.SetBorderArtwork(key,"active","Runic")
T.SetBorderArtwork(nil,"resting","Fantasy")
T.SetPanelBorderMode("off");T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor
local resting,active=e.borderRows.resting,e.borderRows.active
assert(not T.UsesSharedBorderStyles() and resting.artwork.label:GetText()=="Fantasy" and active.artwork.label:GetText()=="Fantasy")
choose(resting.artwork,"Paws")
assert(T.GetBorderArtwork(nil,"active")=="Fantasy" and T.GetBorderArtworkChoice(key,"active")=="Runic" and T.GetPanelBorderMode()=="off")
choose(active.artwork,"Sunforged")
click(e.usePanelArtwork)
assert(T.UsesSharedBorderStyles() and T.GetBorderArtwork(key,"active")=="Sunforged" and T.GetPanelBorderPolicy(key)=="never")
T.OpenPanelBorderArtwork(T.CapturePanelBorderTarget(base))
assert(e.artworkTarget.key==key and not active.artwork.enabled and e.borderHint.text:find("Use panel overrides",1,true))
assert(active.artwork.label:GetText()=="Runic" and T.GetBorderArtwork(key,"active")=="Sunforged")
click(e.usePanelArtwork);assert(active.artwork.enabled and T.GetBorderArtwork(key,"active")=="Runic")
choose(active.artwork,"Sentinel")
assert(T.GetBorderArtwork(nil,"active")=="Sunforged" and T.GetPanelBorderPolicy(key)=="never")
choose(active.artwork,"Use panel default")
assert(T.GetBorderArtworkChoice(key,"active")==nil and T.GetBorderArtwork(key,"active")=="Sunforged")
choose(e.artworkScope,"Panel defaults");assert(not e.artworkTarget)
choose(e.artworkScope,T.BorderPanelLabel(base))
assert(e.artworkTarget.panel==base)
click(active.artwork);local stale=menu.Fantasy
choose(e.artworkScope,"Panel defaults");stale.choose()
assert(T.GetBorderArtworkChoice(key,"active")==nil)
InCombatLockdown=function() return true end;T.UpdateEditor()
assert(not active.artwork.enabled and not e.artworkScope.enabled and not e.usePanelArtwork.enabled)
print("Independent saved defaults, explicit panel artwork overrides, single-state reset, stale menus and combat guards passed.")
