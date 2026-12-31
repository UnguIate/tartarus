local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local driver,combat
local register=RegisterStateDriver
function RegisterStateDriver(f,key,rule)
    register(f,key,rule)
    if key=="tdzone" then driver=f; f.attrs["state-tdzone"]="Base" end
end
function hooksecurefunc(object,name,after)
    local old=assert(object[name])
    object[name]=function(self,...) old(self,...); after(self,...) end
end
function InCombatLockdown() return combat end
function PlaceAction() error("appearance moved a spell") end
function SetBinding() error("appearance changed a key") end
T.Say=function() end
local b=ActionButton1
local icon=b:CreateTexture(nil,"BACKGROUND")
b.icon=icon
icon:SetPoint("CENTER",b,"CENTER",1,-1)
icon:SetSize(31,31)
icon:SetTexture(123)
function icon:GetTexture() return self.texture end
function icon:GetMaskTexture(i) if i==1 then return self.mask end end
function icon:GetNumMaskTextures() return self.mask and 1 or 0 end
b.IconMask=b:CreateMaskTexture()
icon:AddMaskTexture(b.IconMask)
b.cooldown=CreateFrame("Cooldown",nil,b)
b.cooldown:SetPoint("CENTER",icon,"CENTER")
for _,name in ipairs({"NormalTexture","PushedTexture","HighlightTexture","CheckedTexture","SlotArt","SlotBackground"}) do
    b[name]=b:CreateTexture(nil,"OVERLAY")
    b[name]:SetAtlas(name)
    b[name]:SetAlpha(.8)
end
function b:UpdateButtonArt() self.NormalTexture:SetAlpha(1) end
function b:Update() end
local order={"Shift","Base","Ctrl","Alt"}
local layout=T.char.clusterLayout
for i,id in ipairs(order) do layout["Native"..id]={x=-440+(i-1)*222,y=40,scale=1.1} end
layout.NativeMouseGroupwow_mouse4_1={x=-311,y=82,scale=1}
T.char.panelBorder={mode="all",colour="Gold",width=3,gap=2,activeStyle="Fantasy"}
T.Refresh()
local base,shift=TartarusDeckNativeBase,TartarusDeckNativeShift
local page=MainActionBar.ActionBarPageNumber
local first=base.buttonViews[1].entry.command
assert(base.border:IsShown() and page:GetAlpha()==1)
T.OpenAppearance("Panel borders")
local switch=TartarusDeckEditor.cleanMode
assert(switch:IsVisible() and not switch.check:IsShown())
function TartarusDeckHD_Icon(id)
    if id==123 or id==456 then return "HD/"..id end
    return id
end
switch.scripts.OnClick(switch,"LeftButton")
assert(T.char.cleanMode and switch.check:IsShown() and not T.nativeIssue)
assert(not base.border:IsShown() and base.cleanLine:IsShown() and not shift.cleanLine:IsShown())
assert(base.cleanLine:GetHeight()==3/base.zoom and T.PanelBorderOutset("NativeBase",true)==0)
assert(base.buttonViews[1].entry.command==first)
assert(page:GetAlpha()==0 and icon:GetTexture()=="HD/123" and icon.all==b and not icon.mask)
assert(icon.texCoord[1]==.08 and b.cooldown.all==icon and b.NormalTexture:GetAlpha()==0)
assert(b.PushedTexture.color[4]==.32 and b.CheckedTexture.color[4]==.24)
b:UpdateButtonArt()
assert(b.NormalTexture:GetAlpha()==0)
icon:Hide(); b:Update(); assert(b.tartarusLegend:GetAlpha()<.3)
icon:Show(); b:Update(); assert(b.tartarusLegend:GetAlpha()>.9)
local cell=base.zoom*38
assert(math.abs(base.layoutX-shift.layoutX-cell*5-4)<.001)
assert(layout.NativeMouseGroupwow_mouse4_1.x==shift.layoutX+3*cell)
local copy=T.CopyPanelPlacement(layout.NativeBase)
combat=true
local n=#scene.nodes
driver.attrs["state-tdzone"]="Shift"
driver.scripts.OnAttributeChanged(driver,"state-tdzone","Shift")
assert(not base.cleanLine:IsShown() and shift.cleanLine:IsShown() and #scene.nodes==n)
icon:SetTexture(789); assert(icon:GetTexture()==789)
icon:SetTexture(456); assert(icon:GetTexture()=="HD/456")
TartarusDeck_Command("clean off")
assert(T.char.cleanMode)
combat=false
driver.attrs["state-tdzone"]="Base"
driver.scripts.OnAttributeChanged(driver,"state-tdzone","Base")
TartarusDeck_Command("clean on")
assert(T.SamePanelPlacement(copy,layout.NativeBase))
assert(T.SaveNamedLayout("Clean layout",false,false))
local saved=T.GetSavedLayout("Clean layout").panels
assert(saved.cleanMode and saved.cleanRow.NativeBase.before.x==-218)
TartarusDeck_Command("clean")
assert(not T.char.cleanMode and not T.char.cleanRow and not base.cleanLine:IsShown())
assert(base.border:IsShown() and layout.NativeBase.x==-218 and layout.NativeMouseGroupwow_mouse4_1.x==-311)
assert(icon:GetTexture()==456 and icon.mask==b.IconMask and icon:GetPoint(1)=="CENTER")
assert(b.NormalTexture:GetAlpha()==.8 and b.PushedTexture:GetAtlas()=="PushedTexture")
assert(page:GetAlpha()==1 and T.char.panelBorder.activeStyle=="Fantasy")
TartarusDeckHD_Icon=nil
T.SetPanelBorderMode("active")
T.SetCleanMode(true)
assert(not T.nativeIssue and icon:GetTexture()==456 and base.cleanLine:IsShown())
local sample=b:CreateTexture(nil,"ARTWORK")
sample:SetTexCoord(.06,.94,.06,.94)
T.SetFaceTexture(sample,123)
assert(sample.texture==123 and sample.texCoord[1]==.08)
layout.NativeBase.x=27
T.SetCleanMode(false)
T.SetFaceTexture(sample,123)
assert(sample.texCoord[1]==.06 and layout.NativeBase.x==27)
assert(not base.cleanLine:IsShown() and base.border:IsShown() and not shift.border:IsShown())
T.SetCleanMode(true)
T.ReleaseNative()
assert(not b.tartarusCleanSkin and icon.mask==b.IconMask and b:GetParent()==b.bar)
assert(page:GetAlpha()==1 and b.cooldown:GetPoint(1)=="CENTER")
print("Clean Mode, stock and HD art, modifier switching, geometry and restore passed.")

-- A pre-zone-settings login can have Clean Mode enabled without saved restore
-- positions. Compact an eligible row once and preserve later manual edits.
function GetNumBindings() return 0 end
C_Timer={After=function() end}
T.InitMinimap=function() end
TartarusDeckCharacter,TartarusDeckDB=T.char,T.db
T.char.cleanRow,T.char.cleanPanelBorder=nil,nil
for i,id in ipairs(order) do layout["Native"..id]={x=-440+(i-1)*222,y=40,scale=1.1} end
scene:Login()
assert(T.char.cleanRow.NativeBase.before.x==-218 and T.char.cleanPanelBorder.mode=="active")
local after=layout.NativeBase.x
assert(after~=-218)
layout.NativeBase.x=after+2
scene:Login()
assert(layout.NativeBase.x==after+2)
T.SetCleanMode(false)
assert(layout.NativeBase.x==after+2 and layout.NativeShift.x==-440)
