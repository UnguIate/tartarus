local scene = assert(loadfile("tests/fixtures/ui.lua"))()
local T = scene:Load()
T.Say = function() end
local combat, cursorX, cursorY, held = false, 0, 0, false
function InCombatLockdown() return combat end
function GetCursorPosition() return cursorX,cursorY end
function IsMouseButtonDown() return held end
function SetBinding() error("a layout edit changed a binding") end
function PlaceAction() error("a layout edit moved an action") end
PickupAction, SaveBindings = PlaceAction, SetBinding
local menu
local function newMenu()
    local m = {}
    function m:CreateRadio(label,selected,choose,value)
        self[label] = function() choose(value) end
    end
    m.CreateCheckbox = m.CreateRadio
    function m:CreateButton(label,callback)
        local sub = newMenu()
        self[label] = callback or sub
        return sub
    end
    function m:CreateTitle() end
    m.CreateDivider = m.CreateTitle
    return m
end
MenuUtil = {CreateContextMenu=function(button,render) menu=newMenu(); render(button,menu) end}
local function click(b) b.scripts.OnClick(b,"LeftButton") end
local function choose(button, ...)
    click(button)
    local entry = menu
    for i=1,select("#",...) do entry=assert(entry[select(i,...)]) end
    entry()
end
local function near(a,b) assert(math.abs(a-b)<0.0001, a.." differs from "..b) end
local p = T.db.wow
p.binds.Base[17], p.binds.Base[18] = "TOGGLEWORLDMAP", "OPENALLBAGS"
p.fingers = {Mouse1="Thumb"}
for _, prefix in ipairs(T.barFrames) do
    for i=1,12 do
        local b = _G[prefix..i]
        b.icon = b:CreateTexture(nil,"ARTWORK")
        b.icon:SetSize(33,32); b.icon:SetPoint("CENTER",b,"CENTER",1,-1)
        b.NormalTexture = b:CreateTexture(nil,"ARTWORK"); b.NormalTexture:SetAlpha(0.8)
        b.PushedTexture=b:CreateTexture(nil,"ARTWORK")
        b.NormalTexture:SetVertexColor(0.85,0.7,0.6,0.9); b.NormalTexture:SetDesaturation(0.2)
        b.PushedTexture:SetVertexColor(0.4,0.6,0.8,0.55)
        b.icon:SetVertexColor(0.7,0.1,0.15,0.98); b.icon:SetDesaturation(0.3)
        b.SlotArt = b:CreateTexture(nil,"ARTWORK")
        b.Border=b:CreateTexture(nil,"OVERLAY"); b.cooldown=CreateFrame("Cooldown",nil,b)
        b.SpellActivationAlert=CreateFrame("Frame",nil,b)
        b.UpdateButtonArt=function(self) self.NormalTexture:SetVertexColor(1,1,1,1) end
        b.HotKey = b:CreateFontString(nil,"OVERLAY","NumberFontNormalSmallGray")
        b.HotKey:SetAlpha(0.65); b.HotKey:SetText("1")
        b.UpdateHotkeys = function(self) self.HotKey:SetText("1") end
    end
end
T.char.clusterLayout = {
    NativeBase={x=-90,y=160,scale=1.1}, NativeShift={x=-320,y=146,scale=0.83},
    NativeCtrl={x=185,y=146,scale=0.81}, NativeAlt={x=-310,y=-32,scale=0.83},
    NativeMouse={x=-75,y=-20,scale=0.9}, NativeOther={x=200,y=-31,scale=1.2},
}
local oldHook=hooksecurefunc
function hooksecurefunc(receiver,method,after)
    if type(receiver)~="table" or method~="UpdateButtonArt" then return oldHook(receiver,method,after) end
    local original=receiver[method]
    receiver[method]=function(self,...) original(self,...); after(self,...) end
end
T.Refresh()
local base,shift,ctrl,alt,mouse,other = TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckNativeCtrl,
    TartarusDeckNativeAlt,TartarusDeckNativeMouse,TartarusDeckNativeOther
local function iconFits(b,icon)
    assert(not b.tartarusFingerGuide and b.tartarusBezel:IsShown())
    assert(b.tartarusBezel.atlas=="UI-HUD-ActionBar-IconFrame")
    local first,parent,_,x,y=icon:GetPoint(1)
    assert(first=="TOPLEFT" and parent==b and x>=3 and y<=-3)
    local last,otherParent,_,right,bottom=icon:GetPoint(2)
    assert(last=="BOTTOMRIGHT" and otherParent==b and right==-x and bottom==-y)
    if b.squareKeyArt then near(b:GetWidth()-2*x, b:GetHeight()+2*y)
    else assert(x==3 and y==-3) end
end
local first = assert(base.cells[1].entry.button)
local function tint(region,r,g,b,a)
    local cr,cg,cb,ca=region:GetVertexColor()
    near(cr,r); near(cg,g); near(cb,b); near(ca,a)
end
local function nativeArtwork()
    tint(first.icon,0.7,0.1,0.15,0.98); near(first.icon:GetDesaturation(),0.3)
    assert(first.icon:GetNumPoints()==1 and first.icon:GetPoint(1)=="CENTER" and first.icon:GetWidth()==33)
    for _,region in ipairs({first.SlotArt,first.Border,first.SpellActivationAlert,first.cooldown}) do
        assert(not region.tint and not region.desaturation and region:GetAlpha()==1)
    end
    assert(first.NormalTexture:GetAlpha()==0.8 and not first.tartarusFingerGuide and not first.tartarusBezel)
end
local function nativeRim(finger)
    local c=T.fingerColors[finger]
    if c then
        tint(first.NormalTexture,c[1],c[2],c[3],0.9); tint(first.PushedTexture,c[1],c[2],c[3],0.55)
        near(first.NormalTexture:GetDesaturation(),1); near(first.PushedTexture:GetDesaturation(),1)
    else
        tint(first.NormalTexture,0.85,0.7,0.6,0.9); tint(first.PushedTexture,0.4,0.6,0.8,0.55)
        near(first.NormalTexture:GetDesaturation(),0.2); near(first.PushedTexture:GetDesaturation(),0)
    end
    nativeArtwork()
end
nativeRim("Ring"); first:UpdateButtonArt(); nativeRim("Ring")
local mouseFace=mouse.cells[1].entry.button
local thumb=T.fingerColors.Thumb
tint(mouseFace.NormalTexture,thumb[1],thumb[2],thumb[3],0.9)
tint(mouseFace.icon,0.7,0.1,0.15,0.98)
-- A skin that shares its normal region with the spell face must not recolour the face.
local skinned=CreateFrame("Button",nil,UIParent)
skinned.icon=skinned:CreateTexture(nil,"ARTWORK")
skinned.NormalTexture=skinned.icon; skinned.PushedTexture=skinned.icon
skinned.icon:SetVertexColor(0.7,0.8,0.9,1)
T.DrawFingerGuide(skinned,p,2); tint(skinned.icon,0.7,0.8,0.9,1)
T.SetFinger(p,2,"Index"); nativeRim("Index")
T.SetFinger(p,2,nil); nativeRim(nil)
T.SetFinger(p,2,"Ring"); nativeRim("Ring")
p.showFingers=false; T.Refresh(); nativeRim(nil)
p.showFingers=true; T.Refresh(); nativeRim("Ring")
T.OpenPanels(); scene:Click("Appearance")
local e=TartarusDeckEditor
scene:Click("Finger guides")
click(e.showFingers); nativeRim(nil); tint(e.caps[2].tartarusBezel,1,1,1,1)
click(e.showFingers); nativeRim("Ring")
local ring=T.fingerColors.Ring
tint(e.caps[2].tartarusBezel,ring[1],ring[2],ring[3],1)
scene:Click("Appearance")
T.char.simpleBorders=true; assert(T.GetBorderStyle()=="Simple")
click(e.borderModes.all)
choose(e.borderRows.resting.artwork,"Simple");choose(e.borderRows.active.artwork,"Simple")
choose(e.borderRows.resting.width,"2 px"); choose(e.borderRows.active.width,"2 px")
assert(base.border.simple and not base.border.facets[1]:IsShown() and base.border.cut==0)
near(base.border.edges[2]:GetWidth(),2/base.zoom); nativeRim("Ring")
choose(e.borderRows.resting.artwork,"Elaborate");choose(e.borderRows.active.artwork,"Elaborate")
assert(base.border.facets[1]:IsShown()); nativeRim("Ring")
T.char.panelTitles="all"
choose(e.borderRows.resting.artwork,"Fantasy");choose(e.borderRows.active.artwork,"Fantasy")
choose(e.borderRows.active.colour,"Gold")
choose(e.activeZoneGap,"8 px outside")
local originalBorder=base.border
local art=originalBorder.art
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f; break end end
local function selectLayer(layer)
    driver:SetAttribute("state-tdzone",layer)
    driver.scripts.OnAttributeChanged(driver,"state-tdzone")
end
selectLayer("Base")
assert(e.activeZoneGap.label:GetText()=="8 px outside" and not base.activeZoneBorder)
assert(art:IsVisible() and not base.border.edges[1]:IsShown() and not base.border.facets[1]:IsShown())
local function checkCasting(panel, border, width)
    local px=PixelUtil.GetPixelToUIUnitFactor()/panel:GetEffectiveScale()
    local artwork=border.art
    local outside=border.outerPixels or 0
    local reachX=math.min(56, panel:GetWidth()/(2*px)+outside)
    local reachY=math.min(56, panel:GetHeight()/(2*px)+outside)
    local core=math.min(14,reachX,reachY)
    for i,c in ipairs(artwork.corners) do
        near(c.clasp:GetWidth()/px,core); near(c.clasp:GetHeight()/px,core)
        assert(c.stone.all==c.clasp and c.clasp.texture=="Interface\\AddOns\\TartarusDeck\\FantasyCorner")
        assert(c.horizontal:IsShown()==(reachX>core) and c.vertical:IsShown()==(reachY>core))
        if c.horizontal:IsShown() then near(c.horizontal:GetWidth()/px+core,reachX); near(c.horizontal:GetHeight()/px,core) end
        if c.vertical:IsShown() then near(c.vertical:GetHeight()/px+core,reachY); near(c.vertical:GetWidth()/px,core) end
        for _,piece in pairs(c) do
            local left,right,top,bottom=unpack(piece.texCoord)
            assert((left>right)==(i==2 or i==3) and (top>bottom)==(i>=3))
        end
    end
    near(artwork.rails[1]:GetHeight()/px,width)
    near(artwork.rims[2]:GetWidth()/px,width+2)
    local _,_,_,_,railY=artwork.rails[1]:GetPoint(1)
    local _,_,_,_,highlightY=artwork.highlights[1]:GetPoint(1)
    near(railY,highlightY); near(artwork.highlights[1]:GetHeight()/px,1)
end
checkCasting(base,base.border,2)
local restingArt=shift.border.art.corners[1]
assert(restingArt.clasp.desaturated and restingArt.horizontal.desaturated and restingArt.vertical.desaturated)
assert(art.rails[1].color[1]==1 and art.rails[1].color[2]>0.7 and art.highlights[1].color[2]>0.85)
assert(art.rails[1].color[4]==1 and art.rims[1].color[4]==1)
local casting=art.corners[1]
assert(casting.clasp.desaturated==false and casting.clasp.tint[1]==1 and casting.clasp.tint[3]==1)
assert(casting.stone.tint[1]>casting.stone.tint[3])
nativeRim("Ring")
local function checkFantasySpace(gap)
    local width=T.GetBorderWidth("active")
    checkCasting(base,base.border,width)
    near(base.border.outerPixels-width-2,gap)
    assert(originalBorder==base.border and not base.activeZoneBorder)
    local _,_,_,_,above=base.layerTitles[1]:GetPoint(1)
    near(above,(T.GetTitleGap()+math.max(0,base.border.outerPixels))*PixelUtil.GetPixelToUIUnitFactor()/UIParent:GetEffectiveScale())
end
checkFantasySpace(8)
choose(e.borderRows.resting.width,"1 px"); choose(e.borderRows.active.width,"1 px"); checkFantasySpace(8)
choose(e.borderRows.resting.width,"5 px"); choose(e.borderRows.active.width,"5 px"); checkFantasySpace(8)
choose(e.activeZoneGap,"Flush"); checkFantasySpace(0)
choose(e.activeZoneGap,"8 px inset"); checkFantasySpace(-8)
scene:Click("Text & titles"); choose(e.titleGap,"0 px"); checkFantasySpace(-8)
choose(e.titleGap,"24 px"); checkFantasySpace(-8)
scene:Click("Panel borders"); selectLayer("Shift")
assert(base.border==originalBorder and base.border.finish=="Resting" and shift.border.finish=="Gold")
click(e.borderModes.active)
assert(not base.border:IsShown() and shift.border:IsShown())
click(e.borderModes.off)
assert(not shift.border:IsShown() and not mouse.border:IsShown())
T.char.panelTitles=nil
click(e.borderModes.all)
choose(e.borderRows.resting.artwork,"Simple");choose(e.borderRows.active.artwork,"Simple")
assert(not art:IsShown() and base.border.edges[1]:IsShown())
choose(e.borderRows.resting.artwork,"Elaborate");choose(e.borderRows.active.artwork,"Elaborate")
scene:Click("Labels & layout"); click(e.tartarusLabels)
assert(first.tartarusLegend:GetText()=="2" and first.HotKey:GetAlpha()==0)
first:UpdateHotkeys()
assert(first.HotKey:GetAlpha()==0 and first.tartarusLegend:IsShown())
for i,key in ipairs(T.grid) do
    local cell=base.cells[i]
    local label=(cell.entry.button or cell).tartarusLegend
    assert(label and label:GetText()==tostring(key), "physical key "..key)
end
assert(shift.cells[1].entry.button.tartarusLegend:GetText()=="S-2")
T.char.hideNativePrefixes=true; T.Refresh()
assert(shift.cells[1].entry.button.tartarusLegend:GetText()=="2")
assert(not mouse.cells[1].entry.button.tartarusLegend or not mouse.cells[1].entry.button.tartarusLegend:IsShown())
local mouseCommand=mouse.cells[1].entry.command
p.binds.Base[23]=mouseCommand; T.Refresh()
assert(mouse.cells[1].entry.button.tartarusLegend:GetText()=="23" and mouse.cells[1].entry.button.HotKey:GetAlpha()==0)
p.binds.Base[23]=nil; T.Refresh()
assert(not mouse.cells[1].entry.button.tartarusLegend:IsShown() and mouse.cells[1].entry.button.HotKey:GetAlpha()==0.65)
scene:Click("Keybindings")
assert(e.caps[2].label:GetText()=="2" and not e.caps[2].number:IsShown())
iconFits(e.caps[2],e.caps[2].texture)
scene:Click("Appearance"); click(e.keyboardLabels)
choose(e.numberOffset,"+1  ·  1 → 2")
assert(first.tartarusLegend:GetText()=="2" and T.KeypadLegend(p,9,"Base","W")=="W")
scene:Click("Keybindings"); assert(e.caps[2].label:GetText()=="2" and e.caps[9].label:GetText()=="W")
scene:Click("Appearance"); click(e.keyboardLabels)
assert(first.tartarusLegend:GetText()=="1" and first.HotKey:GetAlpha()==0 and not p.keyLabels)
scene:Click("Keybindings"); assert(e.caps[14].label:GetText()=="A" and not e.caps[14].number:IsShown())
scene:Click("Appearance"); click(e.tartarusLabels)
scene:Click("Panel borders"); choose(e.borderRows.resting.artwork,"Simple");choose(e.borderRows.active.artwork,"Simple")
T.SetLayout("blizzard")
assert(first.icon:GetNumPoints()==1 and first.icon:GetPoint(1)=="CENTER" and first.icon:GetWidth()==33)
assert(first.HotKey:GetAlpha()==0.65); nativeRim(nil)
T.SetLayout("focus")
assert(T.char.dynamic.mode=="single" and TartarusDeckNativeDynamic.pages.Shift)
assert(not TartarusDeckNativeFocusShift or not TartarusDeckNativeFocusShift:IsVisible())
T.SetLayout("native")

-- Drag the actual arrangement handles at non-unit UI and panel scales.
UIParent:SetScale(0.8)
T.ToggleArrangement()
local mode,auto=TartarusDeckArrangeButtons,TartarusDeckArrangeAuto
click(mode)
assert(not mouse.handle:IsShown() and mouse.buttonHandles[1]:IsVisible())
local panelSnap=T.char.snapPanels
T.char.snapPanels=true
local function drag(panel,index,dx,dy,expectRejected)
    local handle=panel.buttonHandles[index]
    local pitch=T.buttonSize*panel:GetEffectiveScale()
    local scale=UIParent:GetEffectiveScale()
    local entry=panel.utilityCells[index]
    local startX=(UIParent:GetWidth()/2+panel.layoutX)*scale+(entry.col+0.3)*pitch
    local startY=(UIParent:GetHeight()/2+panel.layoutY)*scale-(entry.row+0.6)*pitch
    cursorX,cursorY=startX,startY
    handle.scripts.OnMouseDown(handle,"LeftButton")
    -- WoW fires OnDragStart after the pointer has already moved a few pixels.
    cursorX,cursorY=startX+3,startY-2
    handle.scripts.OnDragStart(handle)
    cursorX,cursorY=startX+dx*pitch,startY-dy*pitch
    local ghost=TartarusDeckArrange.ghost
    ghost.scripts.OnUpdate(ghost)
    local previewCount=0
    for _,part in ipairs(ghost.tiles) do if part:IsVisible() then previewCount=previewCount+1 end end
    local _,_,_,previewX,previewY=ghost:GetPoint(1)
    handle.scripts.OnDragStop(handle)
    handle.scripts.OnMouseUp(handle,"LeftButton")
    local e=panel.utilityCells[index]
    if expectRejected then near(e.col,entry.col); near(e.row,entry.row)
    else
        near(previewX,panel.layoutX+e.col*T.buttonSize*panel.zoom)
        near(previewY,panel.layoutY-e.row*T.buttonSize*panel.zoom)
    end
    return previewCount
end
local function dragTo(panel,index,col,row)
    local entry=panel.utilityCells[index]
    drag(panel,index,col-entry.col,row-entry.row)
end
local magnet,grid=TartarusDeckArrangeSnapButtons,TartarusDeckArrangeSnapGrid
assert(magnet:IsVisible() and grid:IsVisible() and not T.char.snapButtons and not T.char.snapButtonGrid)
local anchorCol,anchorRow=-2.4,-2.25
dragTo(mouse,1,anchorCol,anchorRow)
click(magnet)
assert(T.char.snapButtons and not T.char.snapButtonGrid)
-- Touch the stationary, off-grid button from the right and below.
dragTo(mouse,2,anchorCol+1.08,anchorRow-0.07)
near(mouse.utilityCells[2].col,anchorCol+1); near(mouse.utilityCells[2].row,anchorRow)
dragTo(mouse,3,anchorCol+0.04,anchorRow+0.91)
near(mouse.utilityCells[3].col,anchorCol); near(mouse.utilityCells[3].row,anchorRow+1)
-- A larger button from the other panel can join the left edge.
local mousePitch,otherPitch=T.buttonSize*mouse.zoom,T.buttonSize*other.zoom
local left=mouse.layoutX+anchorCol*mousePitch-otherPitch
local top=mouse.layoutY-anchorRow*mousePitch
dragTo(other,1,(left-other.layoutX)/otherPitch+0.04,(other.layoutY-top)/otherPitch+0.02)
near(other.layoutX+other.utilityCells[1].col*otherPitch,left)
near(other.layoutY-other.utilityCells[1].row*otherPitch,top)
click(grid)
dragTo(mouse,4,anchorCol+0.07,anchorRow-1.06)
near(mouse.utilityCells[4].col,anchorCol); near(mouse.utilityCells[4].row,anchorRow-1)
near(mouse.utilityCells[1].col,anchorCol); near(mouse.utilityCells[1].row,anchorRow)
click(magnet)
dragTo(mouse,4,-4.64,-2.61)
near(mouse.utilityCells[4].col,-5); near(mouse.utilityCells[4].row,-3)
click(mode); assert(not magnet:IsVisible() and not grid:IsVisible())
click(mode); assert(grid:IsVisible() and grid:GetText()=="Snap to grid · On")
click(grid)
assert(not T.char.snapButtons and not T.char.snapButtonGrid and T.char.snapPanels)
local group=TartarusDeckArrangeDragGroups
assert(group:IsVisible() and not T.char.dragButtonGroups)
click(group)
-- Three mouse buttons and the larger Other slot share edges; the isolated fourth does not.
assert(drag(mouse,2,0.37,-0.29)==4)
near(mouse.utilityCells[1].col,anchorCol+0.37); near(mouse.utilityCells[3].row,anchorRow+1-0.29)
near(other.layoutX+other.utilityCells[1].col*otherPitch,left+0.37*mousePitch)
near(other.layoutY-other.utilityCells[1].row*otherPitch,top+0.29*mousePitch)
near(mouse.utilityCells[4].col,-5); near(mouse.utilityCells[4].row,-3)
click(group)
choose(TartarusDeckArrange.reset,"Mouse")
choose(TartarusDeckArrange.reset,"Other slots")
-- Slightly uneven hand-placed rows saved before groups existed must move as one.
local points={{-4.677,-3.833},{-3.666,-3.808},{-2.694,-3.820},{-1.706,-3.820},
    {15,1},{14.987,2.013},{14.987,2.961}}
for i,pt in ipairs(points) do dragTo(mouse,i,pt[1],pt[2]) end
local function checkPositions(dx,dy)
    for i,pt in ipairs(points) do
        near(mouse.utilityCells[i].col,pt[1]+(i<=4 and dx or 0))
        near(mouse.utilityCells[i].row,pt[2]+(i<=4 and dy or 0))
    end
end
click(group)
click(magnet)
-- Snapping must ignore the other three moving buttons as potential targets.
assert(drag(mouse,3,0.58,-0.37)==4); T.Refresh()
checkPositions(0.58,-0.37)
click(magnet)
local moving,stays=mouse.utilityCells[3],mouse.utilityCells[5]
drag(mouse,3,stays.col-moving.col,stays.row-moving.row,true); checkPositions(0.58,-0.37)
drag(mouse,2,-1000,0)
near(mouse.layoutX+mouse.utilityCells[1].col*mousePitch,-UIParent:GetWidth()/2)
checkPositions(mouse.utilityCells[1].col-points[1][1],-0.37)
assert(drag(mouse,5,-0.3,0.2)==3)
click(group)
assert(drag(mouse,5,0.1,0)==1)
choose(TartarusDeckArrange.reset,"Mouse")
local key,command=mouse.utilityCells[1].guideKey,mouse.utilityCells[1].command
drag(mouse,1,0.22,-0.37)
near(mouse.utilityCells[1].col,0.22); near(mouse.utilityCells[1].row,-0.37)
T.Refresh()
near(mouse.utilityCells[1].col,0.22); near(mouse.utilityCells[1].row,-0.37)
-- Releasing over the edge of the next button should leave both where placed.
drag(mouse,1,0.65,0.5)
near(mouse.utilityCells[1].col,0.87); near(mouse.utilityCells[1].row,0.13)
near(mouse.utilityCells[4].col,1); near(mouse.utilityCells[4].row,0)
local fractionalDiagram=T.MouseDiagramPositions("wow",4)
local diagramCells={}
for _,entry in ipairs(fractionalDiagram) do
    local c,r=entry.col,entry.row
    assert(c%1==0 and c>=0 and c<4 and r%1==0 and r>=0 and r<3)
    assert(not diagramCells[r*4+c]); diagramCells[r*4+c]=true
end
local firstHandle=mouse.buttonHandles[1]
drag(mouse,1,1000,1000)
local edge=mouse.utilityCells[1]
near(mouse.layoutX+(edge.col+1)*T.buttonSize*mouse.zoom,UIParent:GetWidth()/2)
near(mouse.layoutY-(edge.row+1)*T.buttonSize*mouse.zoom,-UIParent:GetHeight()/2)
firstHandle.scripts.OnClick(firstHandle,"RightButton")
assert(mouse.utilityCells[1].col==0 and mouse.utilityCells[1].row==0)
drag(mouse,1,1,0)
assert(mouse.utilityCells[1].col==1 and mouse.utilityCells[4].col==0)
assert(mouse.utilityCells[1].command==command and mouse.utilityCells[1].guideKey==key)
assert(T.MouseDiagramPositions("wow",4)[1].col==1)
drag(mouse,1,-2,-1)
near(mouse.utilityCells[1].col,-1); near(mouse.utilityCells[1].row,-1)
local otherCommand=other.utilityCells[1].command
drag(other,1,2.35,1.18)
near(other.utilityCells[1].col,2.35); near(other.utilityCells[1].row,1.18)
assert(other.utilityCells[1].command==otherCommand)
local diagram=T.MouseDiagramPositions("wow",4)
local seen={}
for _,c in ipairs(diagram) do
    local n=c.row*4+c.col
    assert(n>=0 and n<12 and not seen[n]); seen[n]=true
end
T.char.mouseColumns=2; T.Refresh()
assert(mouse.utilityCells[1].col==0 and mouse.utilityCells[1].row==0)
T.char.mouseColumns=4; T.Refresh()
near(mouse.utilityCells[1].col,-1); near(mouse.utilityCells[1].row,-1)
near(other.utilityCells[1].col,2.35); near(other.utilityCells[1].row,1.18)
local h=mouse.buttonHandles[1]
h.scripts.OnDragStart(h); combat=true; T.CloseArrangement()
assert(not TartarusDeckArrange.ghost:IsShown()); near(mouse.utilityCells[1].col,-1)
T.char.snapPanels=panelSnap
combat=false; T.ToggleArrangement()

local panels={base,shift,ctrl,alt,mouse,other}
local keypads={base,shift,ctrl,alt}
local function photo()
    local s={}
    for _,v in ipairs(panels) do s[v]={x=v.layoutX,y=v.layoutY,scale=v.zoom} end
    return s
end
local function unchanged(p,s)
    near(p.layoutX,s.x); near(p.layoutY,s.y); near(p.zoom,s.scale)
end
local function verifyPack(width,before)
    local rects={}
    for _,v in ipairs(keypads) do
        near(v.zoom*(width and v:GetWidth() or 1),base.zoom*(width and base:GetWidth() or 1))
        local x,y,w,h=T.ClusterExtents(v)
        x,y=v.layoutX+x*v.zoom,-v.layoutY+y*v.zoom
        local r={left=x,top=y,right=x+w*v.zoom,bottom=y+h*v.zoom}
        assert(r.left>=-800.001 and r.right<=800.001 and r.top>=-450.001 and r.bottom<=450.001)
        for _,a in ipairs(rects) do
            assert(r.left>=a.right-0.001 or a.left>=r.right-0.001 or r.top>=a.bottom-0.001 or a.top>=r.bottom-0.001)
        end
        rects[#rects+1]=r
    end
    near(shift.layoutX+shift:GetWidth()*shift.zoom,base.layoutX)
    near(base.layoutX+base:GetWidth()*base.zoom,ctrl.layoutX)
    unchanged(mouse,before[mouse]); unchanged(other,before[other])
end
local before=photo()
assert(auto:GetText()=="Layout tools")
choose(auto,"Arrange keypads once","Pack with matching button sizes"); verifyPack(false,before)
local firstUndo=T.char.autoArrangeUndo
choose(auto,"Arrange keypads once","Pack with matching button sizes")
assert(T.char.autoArrangeUndo==firstUndo, "repeating the same arrangement replaced its undo")
choose(auto,"Undo last arrangement")
for _,v in ipairs(panels) do unchanged(v,before[v]) end
choose(auto,"Arrange keypads once","Pack with matching panel widths"); verifyPack(true,before)
choose(auto,"Undo last arrangement")
choose(auto,"Snap panels while dragging")
local x,y=T.SnapEditCluster(ctrl,base.layoutX+base:GetWidth()*base.zoom+3,base.layoutY-2,true,panels)
near(x,base.layoutX+base:GetWidth()*base.zoom); near(y,base.layoutY)
-- Keep four deliberately unequal keypads away from the screen edges so
-- proportional resizing can be distinguished from packing and clamping.
for i,v in ipairs(keypads) do T.SaveClusterPlacement(v,-460+150*i,100-33*i,.66+i*.09) end
before=photo()
choose(auto,"Link keypad sizes")
for _,v in ipairs(panels) do unchanged(v,before[v]) end
ctrl.handle.scripts.OnMouseWheel(ctrl.handle,1)
local ratio=ctrl.zoom/before[ctrl].scale
assert(ratio>1)
for _,v in ipairs(keypads) do
    near(v.layoutX,before[v].x); near(v.layoutY,before[v].y)
    near(v.zoom,before[v].scale*ratio)
end
unchanged(mouse,before[mouse]); unchanged(other,before[other])
choose(auto,"Undo last arrangement")
for _,v in ipairs(panels) do unchanged(v,before[v]) end
choose(auto,"Link keypad sizes")
for _,v in ipairs(panels) do unchanged(v,before[v]) end
click(mode); choose(TartarusDeckArrange.reset,"Mouse")
assert(mouse.utilityCells[1].col==0); near(other.utilityCells[1].col,2.35)
other.buttonHandles[1].scripts.OnClick(other.buttonHandles[1],"RightButton")
assert(other.utilityCells[1].col==0 and other.utilityCells[1].row==0)
T.CloseArrangement()
EditModeManagerFrame = CreateFrame("Frame",nil,UIParent)
T.editingBlizzard = true
T.Refresh()
local preview=TartarusDeckPreviewNativeBase.cells[1]
assert(preview.tartarusLegend:GetText()=="2")
iconFits(preview, preview.icon)
assert(first.HotKey:GetAlpha()==0.65); nativeRim(nil)
print("Border and icon restoration, keypad numbering, per-slot dragging, persistent slot identity, equal sizing, snapping and undo passed.")
