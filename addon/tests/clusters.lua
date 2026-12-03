-- Run from wow-tartarus-deck with Lua 5.1: lua tests/clusters.lua
local cursorX, cursorY, pressed, combat = 0, 0, false, false
function GetCursorPosition() return cursorX, cursorY end
function IsMouseButtonDown() return pressed end
function InCombatLockdown() return combat end
local methods = {}
function CreateFrame(_, name, parent)
    local frame = setmetatable({shown = true, scripts = {}, parent = parent, scale = 1}, {__index = methods})
    if name then _G[name] = frame end
    if parent then parent.lastChild = frame end
    return frame
end
function methods:SetSize(w, h) assert(not combat); self.w, self.h = w, h end
function methods:SetPoint(...) assert(not combat); self.point = {...} end
function methods:SetScale(scale) assert(not combat); self.scale = scale end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:GetEffectiveScale() return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(level) self.level = level end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:Show() self.shown = true end
function methods:Hide()
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:SetEnabled(on) self.enabled = on end
function methods:SetShown(on) if on then self:Show() else self:Hide() end end
function methods:CreateFontString() return CreateFrame(nil, nil, self) end
function methods:SetText(text) self.text = text end
local function noop() end
for _, name in ipairs({"ClearAllPoints", "SetFrameStrata", "SetAllPoints", "EnableMouse", "EnableMouseWheel",
    "SetNormalTexture", "SetHighlightTexture", "SetPushedTexture"}) do methods[name] = noop end
UIParent, GameTooltip, UISpecialFrames = CreateFrame(), CreateFrame(), {}
UIParent:SetSize(1200, 800)
UIParent:SetScale(0.75)
local T = {char = {bars = true, active = "wow", clusterLayout = {}}, Fill = noop, Say = noop, CloseEditor = noop}
T.StylePanelTitle=noop
function methods:GetStringHeight() return 13 end
function methods:GetUnboundedStringWidth() return #(self.text or "")*6.5 end
function methods:SetWidth(w) self.w=w end
methods.SetWordWrap,methods.SetMaxLines=noop,noop
assert(loadfile("TartarusDeck/ActiveZone.lua"))("TartarusDeck", T)
assert(loadfile("TartarusDeck/ButtonLayout.lua"))("TartarusDeck", T)
assert(loadfile("TartarusDeck/Typography.lua"))("TartarusDeck", T)
assert(loadfile("TartarusDeck/Clusters.lua"))("TartarusDeck", T)
assert(loadfile("TartarusDeck/ReminderGroups.lua"))("TartarusDeck", T)
local base, mouse = T.NewCluster(UIParent, "NativeBase", "Native"), T.NewCluster(UIParent, "NativeMouse", "Mouse")
local function layout()
    T.PositionCluster(base, 206, 122, -350, 0, 1)
    T.PositionCluster(mouse, 164, 122, 50, 0, 1)
end
layout()
assert(not base.handle and not mouse.handle and next(T.char.clusterLayout) == nil)
T.ToggleArrangement()
local controller, handle = TartarusDeckArrange, base.handle
local corner = handle.lastChild
assert(controller:IsVisible() and handle:IsVisible() and mouse.handle:IsVisible())

local function drag(target, dx, dy, whileHeld)
    pressed = true
    target.scripts.OnMouseDown(target, "LeftButton")
    cursorX, cursorY = cursorX+dx, cursorY+dy
    controller.scripts.OnUpdate(controller)
    if whileHeld then whileHeld() end
    pressed = false
    target.scripts.OnMouseUp(target, "LeftButton")
    assert(not controller.scripts.OnUpdate)
end
local function near(a, b) assert(math.abs(a-b) < 0.0001, ("%s ~= %s"):format(a,b)) end
drag(handle, 75, 45)
near(base.layoutX, -250); near(base.layoutY, 60)
drag(corner, 206*0.75*0.5, -122*0.75*0.5)
near(base.zoom, 1.5); near(base.layoutX, -250); near(base.layoutY, 60)
assert(base.point[1] == "TOPLEFT" and base.point[2] == UIParent and base.point[3] == "CENTER")
near(base.point[4]*base.scale, -250); near(base.point[5]*base.scale, 60)
mouse.handle.scripts.OnMouseWheel(mouse.handle, -1)
near(mouse.zoom, 0.95); near(mouse.layoutX, 50); near(mouse.layoutY, 0)
near(base.zoom, 1.5)
layout()
near(base.layoutX, -250); near(base.zoom, 1.5); near(mouse.zoom, 0.95)
local handleMenu
MenuUtil={CreateContextMenu=function(_,build)
    handleMenu={CreateTitle=function() end,CreateRadio=function() end,CreateDivider=function() end}
    function handleMenu:CreateButton(name,fn) self[name]=fn; return self end
    build(nil,handleMenu)
end}
handle.scripts.OnMouseUp(handle, "RightButton")
assert(controller:IsShown()); handleMenu["Done arranging"]()
assert(not controller:IsShown() and not handle:IsVisible())

local reopened = 0
T.OpenEditor = function() reopened = reopened+1 end
T.ToggleArrangement(true)
assert(TartarusDeckArrangeDone:IsVisible() and TartarusDeckArrangeDone.text=="Done arranging")
TartarusDeckArrangeDone.scripts.OnClick()
assert(reopened==1 and not controller:IsShown() and not TartarusDeckArrangeDone:IsVisible())
T.ToggleArrangement()
TartarusDeckArrangeDone.scripts.OnClick()
assert(reopened==1 and not controller:IsShown())

T.ToggleArrangement()
for _ = 1, 50 do handle.scripts.OnMouseWheel(handle, 1) end
near(base.zoom, 2)
for _ = 1, 50 do handle.scripts.OnMouseWheel(handle, -1) end
near(base.zoom, 0.5)
drag(handle, 5000, -5000)
near(base.layoutX + base.w*base.zoom, 600); near(base.layoutY - base.h*base.zoom, -400)
pressed = true
handle.scripts.OnMouseDown(handle, "LeftButton")
cursorX = cursorX-75
combat = true
controller.scripts.OnUpdate(controller)
assert(not controller:IsShown() and not controller.scripts.OnUpdate)
near(base.layoutX + base.w*base.zoom, 600)
T.ToggleArrangement()
assert(not controller:IsShown())
print("Independent cluster movement, corner and wheel sizing, UI scale, saved geometry, edges and combat passed.")

combat, pressed = false, false
base:Hide(); mouse:Hide()
T.editingBlizzard = true
T.char.clusterLayout = {NativeBase = {x = -200, y = 40, scale = 1}}
assert(loadfile("TartarusDeck/EditMode.lua"))("TartarusDeck", T)
EditModeManagerFrame = CreateFrame(nil, nil, UIParent)
EditModeManagerFrame.Grid = CreateFrame(nil, nil, EditModeManagerFrame)
EditModeManagerFrame.Grid.gridSpacing = 40
function EditModeManagerFrame:IsSnapEnabled() return self.snap end
local preview, pad
function T.Refresh()
    if T.PrepareEditPreviews(true) then
        preview = T.EditPreviewCluster("NativeBase", "Native")
        T.PositionCluster(preview, 206, 122, 0, 0, 1)
        pad = T.EditPreviewCluster("NativePad", "D-pad")
        T.PositionCluster(pad, 122, 122, 200, 0, 1)
        T.FinishEditPreviews()
    end
    T.SyncArrangement()
end
T.Refresh()
controller = TartarusDeckEditMode
assert(controller.parent == EditModeManagerFrame and controller:IsVisible())
assert(TartarusDeckEditToggle:IsVisible() and not TartarusDeckEditUndo.enabled)
assert(preview.handle:IsVisible() and pad.handle:IsVisible() and not base.handle:IsVisible())
for _, name in ipairs(UISpecialFrames) do assert(name ~= "TartarusDeckEditMode") end
EditModeManagerFrame.snap = true
drag(preview.handle, 4*0.75, -4*0.75)
near(preview.layoutX, -200); near(preview.layoutY, 40)
EditModeManagerFrame.snap = false
drag(preview.handle, 4*0.75, -4*0.75)
near(preview.layoutX, -196); near(preview.layoutY, 36)
EditModeManagerFrame.Grid:Hide(); EditModeManagerFrame.snap = true
drag(preview.handle, 2*0.75, 1*0.75)
near(preview.layoutX, -194); near(preview.layoutY, 37)
pad.handle.scripts.OnMouseWheel(pad.handle, 1)
near(T.char.clusterLayout.NativePad.scale, 1.05)
assert(TartarusDeckEditUndo.enabled)
TartarusDeckEditToggle.scripts.OnClick()
assert(not preview.handle:IsVisible() and TartarusDeckEditToggle:IsVisible())
TartarusDeckEditToggle.scripts.OnClick()
assert(preview.handle:IsVisible())
TartarusDeckEditUndo.scripts.OnClick()
near(preview.layoutX,-200); near(preview.layoutY,40)
assert(T.char.clusterLayout.NativePad == nil and not TartarusDeckEditUndo.enabled)
preview.handle.scripts.OnMouseWheel(preview.handle, -1)
T.CloseEditPreviews(); T.editingBlizzard = false
assert(not preview:IsVisible() and not TartarusDeckEditToggle:IsVisible())
layout()
near(base.zoom,0.95); near(base.layoutX,-200); near(base.layoutY,40)
print("WoW Edit Mode previews, grid snapping, show/hide, session undo and play-mode positions passed.")

-- Arrange four five-wide banks using real drag callbacks. Native starts off-grid.
local banks, count = {}, 4
local starts = {{"Base",-442,107}, {"Shift",-220,-62}, {"Ctrl",10,-80}, {"Alt",270,-160}}
T.editingBlizzard, T.char.clusterLayout = true, {}
function T.Refresh()
    if T.PrepareEditPreviews(true) then
        for i = 1, count do
            local s = starts[i]
            banks[i] = T.EditPreviewCluster("Native"..s[1], s[1])
            T.PositionCluster(banks[i], 190, 114, s[2], s[3], 1)
        end
        T.FinishEditPreviews()
    end
    T.SyncArrangement()
end
T.Refresh()
local native, shift, ctrl, alt = unpack(banks)
local function dragTo(panel, x, y, expectedX, expectedY)
    local scale = UIParent:GetEffectiveScale()
    drag(panel.handle, (x-panel.layoutX)*scale, (y-panel.layoutY)*scale, function()
        near(panel.layoutX, expectedX); near(panel.layoutY, expectedY)
    end)
    near(panel.layoutX, expectedX); near(panel.layoutY, expectedY)
end
EditModeManagerFrame.Grid:Hide()
dragTo(shift, -247, 103, -252, 107)
EditModeManagerFrame.Grid:Show()
dragTo(ctrl, -60, 114, -62, 107) -- The peer wins even though the bottom already lies on the grid.
EditModeManagerFrame.Grid:Hide()
dragTo(alt, 153, 110, 153, 107) -- Keep a deliberate 25-unit horizontal gap.
near(T.char.clusterLayout.NativeShift.x, -252); near(T.char.clusterLayout.NativeAlt.y, 107)
assert(not T.char.clusterLayout.NativeBase)
dragTo(shift, -280, -139, -280, -139)
near(native.layoutX,-442); near(ctrl.layoutX,-62); near(alt.layoutX,153)
TartarusDeckEditUndo.scripts.OnClick()
assert(next(T.char.clusterLayout) == nil)
for i,p in ipairs(banks) do near(p.layoutX,starts[i][2]); near(p.layoutY,starts[i][3]) end

-- Resizing an independent Native zone preserves its neighbours' automatic placement.
native.handle.scripts.OnMouseWheel(native.handle,1)
assert(T.char.clusterLayout.NativeBase)
for _,p in ipairs({shift,ctrl,alt}) do assert(not T.char.clusterLayout[p.clusterKey]) end
TartarusDeckEditUndo.scripts.OnClick()
assert(next(T.char.clusterLayout)==nil)

-- Different zooms, docking on all four sides, and independent grid fallback.
count = 2
T.char.clusterLayout.NativeBase = {x=-160,y=94,scale=1.5}
T.char.clusterLayout.NativeShift = {x=150,y=-140,scale=0.75}
T.Refresh()
local function snapped(x, y, expectedX, expectedY, released)
    local sx, sy = T.SnapEditCluster(shift, x, y, released)
    near(sx,expectedX); near(sy,expectedY)
end
snapped(130,92,125,94)
snapped(-299,6,-302.5,8.5)
snapped(-14.5,-80,-17.5,-77)
snapped(-91,181,-88.75,179.5)
snapped(164,90,164,94,true)
EditModeManagerFrame.Grid:Show()
snapped(164,90,164,94,false)
snapped(164,90,160,94,true)
EditModeManagerFrame.snap = false
snapped(130,92,130,92,true)
EditModeManagerFrame.snap = true
EditModeManagerFrame.Grid:Hide()
native:Hide()
ctrl:Show() -- A stale preview from the previous layout must not attract a drag.
snapped(204,-76,204,-76,true)
snapped(130,92,130,92,true)
snapped(shift.layoutX+3,shift.layoutY+3,shift.layoutX+3,shift.layoutY+3,true)
near(shift.zoom,0.75); near(native.zoom,1.5)
print("Live snapping across four clusters, independent gaps, scaled edges, target filtering and undo passed.")

-- The same appearance follows a cluster into Edit Mode, at any zoom or UI scale.
assert(loadfile("TartarusDeck/Borders.lua"))("TartarusDeck", T)
T.UpdateEditor = noop
PixelUtil = {GetPixelToUIUnitFactor = function() return 768/1440 end}
function CreateColor(r, g, b) return {r=r, g=g, b=b, a=1} end
function methods:CreateTexture() return CreateFrame(nil, nil, self) end
methods.CreateLine = methods.CreateTexture
function methods:SetColorTexture(...) self.color = {...} end
function methods:SetGradient(direction, first, last) self.gradient = {direction, first, last} end
function methods:SetWidth(w) self.w = w end
function methods:SetHeight(h) self.h = h end
function methods:SetThickness(value) self.thickness = value end
function methods:SetStartPoint(...) self.startPoint = {...} end
function methods:SetEndPoint(...) self.endPoint = {...} end
function methods:SetAtlas(name) self.atlas = name end
function methods:SetTexture(path) self.texture = path end
methods.SetTexCoord = noop
function methods:SetVertexColor(...) self.tint = {...} end
methods.SetHorizTile, methods.SetVertTile, methods.SetDesaturated = noop, noop, noop
function methods:SetAllPoints(relative) self.anchor = relative end
function methods:EnableMouse(enabled) self.mouse = enabled end
T.RefreshClusterBorders()
assert(not base.border and not native.border and not T.char.clusterBorders)
local function checkBorder(panel,finish,pixels)
    local b=panel.border
    assert(b:IsShown() and b.finish==finish and b.mouse==false)
    local unit=PixelUtil.GetPixelToUIUnitFactor()/panel:GetEffectiveScale()
    near(b.edges[1]:GetHeight(),pixels*unit); near(b.edges[2]:GetWidth(),pixels*unit)
    near(b.facets[1].thickness,pixels*unit); near(b.etches[1].thickness,unit)
end
T.char.panelBorder={mode="all",colour="Gold",width=2,gap=0}
T.RefreshClusterBorders()
checkBorder(base,"Resting",2); checkBorder(native,"Resting",2); checkBorder(shift,"Resting",2)
UIParent:SetScale(1.15)
T.RefreshClusterBorders()
shift.handle.scripts.OnMouseWheel(shift.handle,1)
checkBorder(shift,"Resting",2)
T.char.panelBorder.mode="off"
T.RefreshClusterBorders()
assert(not shift.border:IsShown() and not native.border:IsShown())
print("One border follows the cluster in Edit Mode at a constant physical thickness.")

T.layerNames, T.accent = {Base="Native", Shift="Shift"}, {Base={0,1,0}, Shift={1,0.8,0.4}}
function methods:SetTextColor(...) self.textColor={...} end
local cluster = T.NewCluster(UIParent, "CompactSecond", "Shift")
local page = CreateFrame(nil, nil, cluster)
T.PositionCluster(cluster, 190, 114, 0, 0, 0.6)
T.LayerTitle(cluster,page,"Shift",true)
assert(not page.layerTitle)
T.char.panelTitles = "sides"
T.LayerTitle(cluster,page,"Shift",true)
local label = page.layerTitle
assert(label.parent==page and label.point[1]=="BOTTOM" and label.point[3]=="TOP" and label.text=="Shift")
near(label:GetEffectiveScale(), UIParent:GetEffectiveScale())
T.SaveClusterPlacement(cluster,0,0,1.5)
near(label:GetEffectiveScale(), UIParent:GetEffectiveScale())
T.LayerTitle(cluster,page,"Shift",false)
assert(not label:IsShown())
T.char.panelTitles = "all"
T.LayerTitle(cluster,page,"Base",false,true)
assert(label:IsShown() and label.text=="D-pad · Native" and #cluster.layerTitles==1)
print("Optional modifier titles anchor above their own page and keep a constant text size across zooms.")

-- Feed the active-border controller the same layer and combat states as WoW.
assert(loadfile("TartarusDeck/Layout.lua"))("TartarusDeck", T)
assert(loadfile("TartarusDeck/Zones.lua"))("TartarusDeck", T)
assert(loadfile("TartarusDeck/ActiveZone.lua"))("TartarusDeck", T)
local device
function methods:GetAttribute(key) return self.states and self.states[key] end
function RegisterStateDriver(frame, state, rule)
    assert(not combat)
    device = frame
    frame.states = frame.states or {["state-tdzone"]="Base", ["state-tdcombat"]="no"}
    frame[state] = rule
end
function UnregisterStateDriver(frame, state) assert(not combat); frame[state] = nil end
local function activeState(layer, inCombat)
    combat = inCombat
    device.states["state-tdzone"] = layer
    device.states["state-tdcombat"] = inCombat and "yes" or "no"
    device.scripts.OnAttributeChanged(device, "state-tdzone")
end
local slots = {Base=base}
for _, key in ipairs({"Shift", "Ctrl", "Alt", "Dynamic", "Static"}) do
    local panel = T.NewCluster(UIParent, "Native"..key, key)
    T.PositionCluster(panel, 190, 114, -210, 180, 0.8)
    slots[key] = panel
end
local function activeOnly(key, colour, pixels)
    for name,panel in pairs(slots) do
        assert(not panel.activeZoneBorder)
        assert((panel.border and panel.border:IsShown() or false)==(name==key),name)
        if name==key then checkBorder(panel,colour,pixels or 2) end
    end
end
T.char.layout,T.char.dynamic="native",{mode="single",static="Alt"}
T.Refresh=function() T.LayoutActiveZone(true,false) end
T.SetActiveZoneBorder("Gold")
activeOnly("Base","Gold")
local nativeRim=base.border
activeState("Shift",true); activeOnly("Shift","Gold")
activeState("Ctrl",false); activeOnly("Ctrl","Gold")
local function checkGap(panel,width,gap)
    near(panel.border.outerPixels-width,gap)
end
for width=1,5 do
    T.SetBorderWidth("resting",width)
    T.SetBorderWidth("active",width)
    activeOnly("Ctrl","Gold",width)
    checkGap(slots.Ctrl,width,0)
end
for _,gap in ipairs(T.activeZoneGaps) do
    T.SetActiveZoneBorderGap(gap)
    checkGap(slots.Ctrl,5,gap)
end
T.SetActiveZoneBorderGap(-2); checkGap(slots.Ctrl,5,-2)
activeState("Shift",true)
T.SetBorderWidth("active",1); T.SetActiveZoneBorderGap(0)
activeOnly("Shift","Gold",5); checkGap(slots.Shift,5,-2)
activeState("Ctrl",false)
T.SetPanelBorderMode("all")
checkBorder(slots.Ctrl,"Gold",5); checkBorder(base,"Resting",5); checkBorder(mouse,"Resting",5)
activeState("Base",true)
assert(base.border==nativeRim)
checkBorder(base,"Gold",5); checkBorder(slots.Ctrl,"Resting",5)
activeState("Base",false)
T.SetPanelBorderMode("off"); activeOnly(nil)
assert(not device.tdzone and not device.tdcombat and not mouse.border:IsShown())

T.char.layout="dynamic"
T.SetActiveZoneBorder("Layer colour"); T.SetBorderWidth("active",2)
assert(T.GetActiveZoneBorderGap()==-2)
activeState("Ctrl",false); activeOnly("Dynamic","Sky blue")
activeState("Alt",true); activeOnly("Dynamic","Violet")
activeState("Base",false); activeOnly("Dynamic","Mint")
activeState("Shift",true); activeOnly("Dynamic","Gold")
activeState("Base",false)
T.char.dynamic.mode="rest"
T.SetActiveZoneBorder("Silver")
activeState("Alt",false); activeOnly("Static","Silver")
activeState("Alt",true); activeOnly(nil)
activeState("Base",false)
T.char.dynamic.layers={Alt=true,Shift=true}
T.Refresh()
activeState("Alt",true); activeOnly("Dynamic","Silver")
activeState("Alt",false)
T.char.dynamic.mode="split"
T.SetActiveZoneBorder("Violet")
activeState("Alt",true); activeOnly("Static","Violet")
activeState("Base",false)
T.char.dynamic.mode="single"; T.char.dynamic.layers=nil
T.SetActiveZoneBorder("Layer colour"); activeOnly("Dynamic","Mint")
T.SetBorderWidth("active",1); T.SetBorderWidth("active",6); activeOnly("Dynamic","Mint",1)
T.SetBorderStyle("Fantasy")
local art=slots.Dynamic.border.art
activeState("Shift",true)
assert(art:IsVisible() and art.rails[1].color[1]>art.rails[1].color[3])
activeState("Ctrl",true)
assert(art:IsVisible() and art.rails[1].color[3]>art.rails[1].color[1])
T.SetBorderStyle("Simple"); assert(T.GetBorderStyle()=="Fantasy")
activeState("Base",false)
T.SetBorderStyle("Elaborate"); activeOnly("Dynamic","Mint",1)
T.LayoutActiveZone(false,false); activeOnly(nil)
print("A single border follows the usable native or focus modifier across combat.")

-- The standalone cluster uses secure pages independently of the keypad and D-pad settings.
function GetBindingAction() return "" end
function methods:HookScript(event, fn) local old=self.scripts[event]; self.scripts[event]=function(...) if old then old(...) end; fn(...) end end
assert(loadfile("TartarusDeck/Bars.lua"))("TartarusDeck", T)
T.char.active, T.char.layout, T.char.panelTitles = "wow", "native", nil
T.db = {}
T.InitProfiles(T.db)
function T.ShowMirror(page, i, id, profile, key, layer, x, y, hidePrefix, style, hint, scale)
    assert(profile == T.db[id])
    page.keys = page.keys or {}
    page.keys[i] = {key=key, layer=layer, x=x, y=y, scale=scale}
    return CreateFrame("Button",nil,page)
end
T.LayoutThumbPanel(true, false)
assert(not TartarusDeckThumbButtons and not T.db.wow.pad)
T.db.wow.thumbPanel = true
T.LayoutThumbPanel(true, false)
local thumbs = TartarusDeckThumbButtons
local function checkThumbColumn()
    assert(thumbs:IsVisible())
    near(thumbs:GetWidth(),1.5*T.buttonSize); near(thumbs:GetHeight(),3.7*T.buttonSize)
    for _,layer in ipairs(T.layers) do
        local page=thumbs.pages[layer]
        assert(page.visibility==T.LayerVisibility(layer) and #page.keys==3)
        local previous=-1
        for i,key in ipairs(T.thumbControls) do
            local cell=page.keys[i]
            assert(cell.key==key and cell.layer==layer and cell.scale==(i==1 and 1.5 or 1))
            near(cell.x+cell.scale*T.buttonSize/2,thumbs:GetWidth()/2)
            assert(cell.y>previous); previous=cell.y
        end
    end
end
checkThumbColumn()
T.SaveClusterPlacement(thumbs,300,-100,0.8)
for _,id in ipairs({"sweetie","dpad","wow"}) do
    T.char.active=id
    T.db[id].thumbPanel=true
    -- Old per-preset preferences may be present in a released saved profile.
    T.db[id].thumbColumns,T.db[id].thumbShape=3,"round"
    T.LayoutThumbPanel(true,false)
    checkThumbColumn()
    assert(thumbs.zoom==0.8 and thumbs.layoutX==300 and thumbs.layoutY==-100)
end
T.LayoutThumbPanel(false, false)
assert(not thumbs:IsVisible() and not T.db.wow.pad)
print("The thumb panel keeps its placement and four secure action pages in a straight column on every preset.")
