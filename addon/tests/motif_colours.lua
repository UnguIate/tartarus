local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local accents={
    Bloom={169,185,110},Wildfire={246,138,67},Tempest={132,207,227},Regalia={217,175,98},
    Starlight={229,166,220},Paws={235,174,158},Ironmaw={183,128,103},Circuit={72,201,173},Flint={196,174,127},Laurel={103,182,104},
}
local function near(a,b) assert(math.abs(a-b)<.000001,tostring(a).." / "..tostring(b)) end
local function original(rim,style,active)
    local gain=active and 1 or .8
    assert(rim.originalColours and rim.style==style and rim.art.path=="PanelMotifsColour")
    local accent=accents[style]
    for i,corner in ipairs(rim.art.corners) do
        for _,piece in ipairs({corner.clasp,corner.horizontal,corner.vertical,corner.stone}) do
            assert(piece.texture=="Interface\\AddOns\\TartarusDeck\\PanelMotifsColour" and not piece.desaturated)
            for c=1,3 do near(piece.tint[c],gain) end
        end
        for c=1,3 do
            local v=accent[c]/255
            near(rim.art.rims[i].color[c],v*.18)
            near(rim.art.rails[i].color[c],v*(active and 1 or .72))
            near(rim.art.highlights[i].color[c],(v+(1-v)*.25)*(active and 1 or .72))
        end
        near(rim.art.highlights[i].color[4],.5)
    end
end
local sample=CreateFrame("Frame",nil,UIParent);sample:SetSize(145,60)
assert(T.GetBorderColourMode()=="finish" and not T.SetBorderColourMode("bad"))
for _,style in ipairs(T.borderStyles) do assert(T.StyleHasOriginalColours(style)==(accents[style]~=nil)) end
T.DrawClusterBorder(sample,"Resting",2,0,"Bloom")
local rim=sample.border
local corner=rim.art.corners[1]
local neutralUV={corner.clasp:GetTexCoord()}
assert(rim.art.path=="PanelMotifs" and not rim.originalColours)
assert(T.SetBorderColourMode("original"))
-- Previously cached texture+finish must repaint, including the original UV orientation and width.
T.DrawClusterBorder(sample,"Resting",2,0,"Bloom")
original(rim,"Bloom",false)
for i,v in ipairs({corner.clasp:GetTexCoord()}) do near(v,neutralUV[i]) end
for style in pairs(accents) do
    T.DrawClusterBorder(sample,"Resting",2,-2,style)
    original(rim,style,false)
    for _,finish in ipairs({"Gold","Violet","Silver","Mint"}) do
        T.TintClusterBorder(rim,finish);original(rim,style,true)
    end
end
for _,style in ipairs({"Simple","Elaborate","Fantasy","Sentinel","Runic","Verdant","Sunforged"}) do
    T.DrawClusterBorder(sample,"Violet",2,0,style)
    assert(not rim.originalColours and rim.style==style)
    if T.BorderHasCorners(style) then
        assert(rim.art.corners[1].stone.tint[3]>rim.art.corners[1].stone.tint[1])
        near(rim.art.rims[1].color[1],.12)
    end
end
T.SetSharedBorderPair("Paws","Paws");T.Refresh()
local base,shift=TartarusDeckNativeBase,TartarusDeckNativeShift
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f;break end end
local function hold(layer) driver:SetAttribute("state-tdzone",layer);driver.scripts.OnAttributeChanged(driver,"state-tdzone") end
hold("Base");local primary=base.border;original(primary,"Paws",true)
local oldCount=#scene.nodes
local comb=false
function InCombatLockdown() return comb end
comb=true
-- A combat state transition with the same artwork requires only a tint, even at the same width.
local swaps=0
for _,p in ipairs({base,shift}) do
    for _,c in ipairs(p.border.art.corners) do
        for _,piece in ipairs({c.clasp,c.horizontal,c.vertical,c.stone}) do
            local set=piece.SetTexture
            piece.SetTexture=function(self,v) swaps=swaps+1;set(self,v) end
        end
    end
end
hold("Shift");original(base.border,"Paws",false);original(shift.border,"Paws",true)
assert(primary==base.border and #scene.nodes==oldCount and swaps==0 and not T.SetBorderColourMode("finish"))
comb=false
T.SetSharedBorderPair("Paws","Circuit");T.SetBorderWidth("active",5);T.SetBorderWidth("resting",1)
hold("Base");local prepared=base.border;assert(prepared~=primary and base.borderReserve==T.PanelBorderOutset(base.clusterKey,true))
comb=true;oldCount=#scene.nodes;hold("Shift")
original(base.border,"Paws",false);original(shift.border,"Circuit",true)
assert(base.border==primary and not prepared:IsShown() and not shift.primaryBorder:IsShown() and #scene.nodes==oldCount)
comb=false
local mouse=TartarusDeckNativeMouse
local mk=T.PanelBorderKey(mouse)
T.SetPanelBorderPolicy(mk,"always");T.SetBorderArtwork(mk,"resting","Tempest")
local roster=T.MouseGroupRoster()
assert(T.AssignMouseGroup(roster,{[roster.slots[1].command]=true},"new","Trinket"))
local group=TartarusDeckNativeMouseGroupwow_mouse4_1
original(group.border,"Tempest",false);original(mouse.border,"Tempest",false)
local gk=T.PanelBorderKey(group)
T.SetPanelBorderPolicy(gk,"never")
assert(T.SetBorderColourMode("finish"));hold("Shift")
assert(not group.border:IsShown() and mouse.border.art.path=="PanelMotifs" and not mouse.border.originalColours)
assert(shift.border.art.path=="PanelMotifs" and shift.border.finish=="Gold")
assert(T.GetBorderWidth("resting")==1 and T.GetBorderWidth("active")==5 and not T.char.originalBorderColours)
assert(T.GetBorderArtworkChoice(gk,"resting")=="Tempest")
-- A mixed-palette pair must be ready even when the two frames have identical geometry.
for _,oldMode in ipairs({"finish","original"}) do
    T.SetBorderColourMode(oldMode)
    assert(T.GetBorderColourMode("resting")==oldMode and T.GetBorderColourMode("active")==oldMode)
    local other=oldMode=="finish" and "original" or "finish"
    T.SetBorderColourMode("active",other)
    assert(T.GetBorderColourMode("resting")==oldMode and T.GetBorderColourMode("active")==other)
end
T.SetSharedBorderPair("Wildfire","Wildfire",true)
T.SetBorderWidth("resting",2);T.SetBorderWidth("active",2)
T.SetActiveZoneBorder("Layer colour")
hold("Base")
for _,panel in ipairs({base,shift}) do
    assert(panel.primaryBorder.art.path=="PanelMotifs" and panel.preparedActiveBorder.art.path=="PanelMotifsColour")
    for _,rim in ipairs({panel.primaryBorder,panel.preparedActiveBorder}) do
        for _,c in ipairs(rim.art.corners) do
            for _,piece in ipairs({c.clasp,c.horizontal,c.vertical,c.stone}) do
                local set=piece.SetTexture
                piece.SetTexture=function(self,v) assert(not comb,"Unexpected combat texture swap");set(self,v) end
            end
        end
    end
end
comb=true;oldCount=#scene.nodes
hold("Shift");original(shift.border,"Wildfire",true);assert(not base.border.originalColours)
hold("Base");original(base.border,"Wildfire",true);assert(not shift.border.originalColours)
assert(#scene.nodes==oldCount and not T.SetBorderColourMode("resting","original"))
comb=false
T.SetPanelBorderMode("active");hold("Shift")
assert(not base.border:IsShown() and shift.border:IsShown())
comb=true;hold("Base");original(base.border,"Wildfire",true);assert(not shift.border:IsShown())
comb=false
print("Ten motif palettes, resting and active brightness, stable UVs, native finish restoration, grouped utility and combat transitions passed.")
