local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local menu
MenuUtil={CreateContextMenu=function(owner,build)
    menu={CreateTitle=function() end,CreateRadio=function(self,name,selected,choose,id)
        self[name]=function() choose(id) end
    end}
    build(owner,menu)
end}
T.ChooseBorderArtwork(nil,"resting","Bloom")
T.ChooseBorderArtwork(nil,"active","Bloom")
T.SetPanelBorderMode("all")
T.ChooseBorderColour("active","Gold");T.OpenAppearance("Panel borders")
local e=TartarusDeckEditor
local active,resting=TartarusDeckNativeBase,TartarusDeckNativeShift
local function highlightBase()
    for _,f in ipairs(scene.nodes) do
        if f.attrs["rule-tdzone"] then
            f:SetAttribute("state-tdzone","Base");f.scripts.OnAttributeChanged(f,"state-tdzone");return
        end
    end
    error("No active zone driver")
end
local function choose(role,field,value)
    local b=e.borderRows[role][field]
    assert(b:IsVisible() and b.enabled);b.scripts.OnClick(b);assert(menu[value],value)()
end
local function matches(role,panel)
    local sample=e.borderRows[role].sample.border
    assert(sample.style==panel.border.style and sample.materialFinish==panel.border.materialFinish)
    assert(table.concat(sample.art.rails[1].color,",")==table.concat(panel.border.art.rails[1].color,","))
    assert(sample.art.corners[1].clasp.texture==panel.border.art.corners[1].clasp.texture)
end
highlightBase()
matches("resting",resting);matches("active",active)
choose("active","colour","Violet");choose("resting","colour","Gold")
assert(active.border.materialFinish=="Violet" and resting.border.materialFinish=="Gold")
matches("resting",resting);matches("active",active)
choose("active","artwork","Wildfire");choose("active","colour","Original colours")
highlightBase()
assert(T.GetBorderColourMode("resting")=="finish" and T.GetBorderColourMode("active")=="original")
assert(active.border.originalColours and not resting.border.originalColours)
choose("resting","artwork","Laurel");choose("resting","colour","Original colours");highlightBase()
matches("resting",resting);matches("active",active)
choose("resting","colour","Muted metal")
assert(T.GetBorderColourMode("active")=="original" and active.border.originalColours)
choose("active","colour","Mint");assert(T.GetPanelBorderMode()=="all")
assert(not e.activeZoneGap and not e.cornerSize and e.borderRows.resting.colour:IsVisible() and e.borderRows.active.colour:IsVisible())
InCombatLockdown=function() return true end;T.UpdateEditor()
for _,row in pairs(e.borderRows) do assert(not row.artwork.enabled and not row.colour.enabled and not row.width.enabled) end
print("Simultaneous previews, chosen resting and active finishes, mixed original palettes and disabled geometry during combat passed.")
