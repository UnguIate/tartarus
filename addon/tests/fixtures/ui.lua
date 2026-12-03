-- Frame tree for exercising the editor and native layout without a running client.
local scene = {nodes={}}
local methods = {}
local function noop() end
function CreateFrame(kind,name,parent,template)
    local n=setmetatable({kind=kind,name=name,parent=parent,template=template,shown=true,enabled=true,
        points={},attrs={},scripts={},scale=1,alpha=1,uiID=#scene.nodes+1},{__index=methods})
    scene.nodes[n.uiID]=n
    if name then _G[name]=n end
    return n
end
function methods:CreateTexture(_,layer)
    local n=CreateFrame("Texture",nil,self); n.layer=layer; return n
end
function methods:CreateMaskTexture() return CreateFrame("MaskTexture",nil,self) end
function methods:AddMaskTexture(mask) self.mask=mask end
function methods:RemoveMaskTexture(mask) if self.mask==mask then self.mask=nil end end
function methods:SetSwipeTexture(texture) self.swipe=texture end
function methods:SetUseCircularEdge(on) self.circular=on end
function methods:SetMovable(on) self.movable=on end
function methods:StartMoving() self.moving=true end
function methods:StopMovingOrSizing() self.moving=false end
function methods:SetUserPlaced(on) self.userPlaced=on end
function methods:CreateFontString(_,layer,font)
    local n=CreateFrame("FontString",nil,self); n.layer=layer; n.font=font; return n
end
function methods:CreateLine(_,layer) return self:CreateTexture(nil,layer) end
function methods:SetPoint(a,b,c,x,y)
    if type(b)=="number" then x,y,b,c=b,c,self.parent,a
    elseif not b then b,c=self.parent,a end
    local pt={a,b,c or a,x or 0,y or 0}
    for i,old in ipairs(self.points) do if old[1]==a then self.points[i]=pt; return end end
    self.points[#self.points+1]=pt
end
function methods:SetAllPoints(other) self.all=other or self.parent end
function methods:ClearAllPoints() self.points={}; self.all=nil end
function methods:GetNumPoints() return #self.points end
function methods:GetPoint(i) return unpack(self.points[i]) end
function methods:SetSize(w,h) self.w,self.h=w,h end
function methods:SetWidth(w) self.w=w end
function methods:SetHeight(h) self.h=h end
function methods:GetWidth() return self.w or (self.all and self.all:GetWidth()) or 36 end
function methods:GetHeight() return self.h or (self.all and self.all:GetHeight()) or 36 end
function methods:GetScale() return self.scale end
function methods:SetOrientation(value) self.orientation=value end
function methods:SetMinMaxValues(low,high) self.minValue,self.maxValue=low,high end
function methods:SetValueStep(step) self.step=step end
function methods:SetObeyStepOnDrag(value) self.obeyStep=value end
function methods:SetValue(value)
    local v=math.max(self.minValue,math.min(self.maxValue,value))
    if self.value==v then return end
    self.value=v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end
end
function methods:GetValue() return self.value end
function methods:SetThumbTexture(path)
    self.thumb=self.thumb or self:CreateTexture(nil,"ARTWORK")
    self.thumb:SetTexture(path)
end
function methods:GetThumbTexture() return self.thumb end
function methods:SetScale(scale) self.scale=scale end
function methods:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function methods:GetFrameLevel() return self.level or (self.parent and self.parent:GetFrameLevel()+1 or 1) end
function methods:SetFrameLevel(v) self.level=v end
function methods:GetCenter() return self:GetWidth()/2,self:GetHeight()/2 end
function methods:GetLeft() return 120 end
function methods:GetTop() return 380 end
function methods:SetTextureSliceMargins(...) self.sliceMargins={...} end
function methods:SetText(v) self.text=v~=nil and tostring(v) or "" end
function methods:GetText() return self.text or "" end
function methods:GetStringHeight()
    return self.GetFont and select(2,self:GetFont()) or 13
end
function methods:GetUnboundedStringWidth() return #self:GetText()*self:GetStringHeight()/2 end
function methods:SetTextColor(...) self.textColor={...} end
function methods:SetColorTexture(...) self.color={...} end
function methods:SetTexture(t) self.texture,self.atlas=t,nil end
function methods:GetTexCoord() return unpack(self.texCoord or {0,1,0,1}) end
function methods:GetAtlas() return self.atlas end
function methods:SetTexCoord(...) self.texCoord={...} end
function methods:SetDesaturated(value) self.desaturated=value end
function methods:SetAtlas(atlas) self.atlas=atlas end
function methods:SetVertexColor(...) self.tint={...} end
function methods:SetBlendMode(mode) self.blend=mode end
function methods:GetVertexColor() return unpack(self.tint or {1,1,1,1}) end
function methods:GetDesaturation() return self.desaturation or 0 end
function methods:SetDesaturation(v) self.desaturation=v end
function methods:SetHorizTile(on) self.horizTile=on end
function methods:SetVertTile(on) self.vertTile=on end
function methods:SetJustifyH(v) self.align=v end
function methods:SetFocus() self.focus=true end
function methods:ClearFocus() self.focus=false end
function methods:HasFocus() return self.focus end
function methods:SetEnabled(v) self.enabled=v end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:SetShown(v)
    v=not not v
    if self.shown==v then return end
    self.shown=v
    local f=self.scripts[v and "OnShow" or "OnHide"]; if f then f(self) end
end
function methods:Hide() self:SetShown(false) end
function methods:Show() self:SetShown(true) end
function methods:SetScript(k,f) self.scripts[k]=f end
function methods:HookScript(k,f)
    local old=self.scripts[k]; self.scripts[k]=function(...) if old then old(...) end; f(...) end
end
function methods:SetAlpha(v) self.alpha=v end
function methods:GetAlpha() return self.alpha end
function methods:GetEffectiveAlpha()
    return self.alpha*((not self.ignoreAlpha and self.parent) and self.parent:GetEffectiveAlpha() or 1)
end
function methods:SetParent(p) self.parent=p end
function methods:GetParent() return self.parent end
function methods:GetName() return self.name end
function methods:IsIgnoringParentAlpha() return self.ignoreAlpha end
function methods:SetIgnoreParentAlpha(v) self.ignoreAlpha=v end
function methods:IsMouseClickEnabled() return self.clicks~=false end
function methods:IsMouseMotionEnabled() return self.motion~=false end
function methods:IsProtected()
    local explicit = self.template and self.template:find("Secure",1,true) ~= nil or false
    return explicit,explicit
end
function methods:SetMouseClickEnabled(v) self.clicks=v end
function methods:SetAttribute(k,v) self.attrs[k]=v end
function methods:GetAttribute(k) return self.attrs[k] end
function methods:SetFrameRef(k, frame)
    self.refs = self.refs or {}
    self.refs[k] = frame
end
function methods:GetFrameRef(k) return self.refs and self.refs[k] end
function methods:SetID(n) self.actionID=n end
function methods:CalculateAction()
    return self.slot or ((self.attrs.actionpage or 1)-1)*12+(self.actionID or 1)
end
function methods:IsForbidden() return false end
function methods:IsEditModeActive() return false end
for _,k in ipairs({"SetAutoFocus","SetClampedToScreen","SetFrameStrata","SetWordWrap","SetMaxLines","SetMaxLetters",
    "SetJustifyV","SetGradient","SetNormalTexture","SetHighlightTexture","SetPushedTexture","SetDrawEdge",
    "SetHideCountdownNumbers","SetThickness","SetStartPoint","SetEndPoint","SetDrawSwipe",
    "SetCooldownFromDurationObject","Clear","RegisterForClicks","RegisterForDrag","RegisterEvent",
    "EnableMouseWheel","EnableKeyboard","SetPropagateKeyboardInput"}) do methods[k]=noop end
function methods:EnableMouse(v) self.clicks,self.motion=v,v end
function methods:SetMouseMotionEnabled(v) self.motion=v end
function methods:RegisterEvent(event) self.events=self.events or {}; self.events[event]=true end
function methods:UnregisterEvent(event) if self.events then self.events[event]=nil end end

UIParent=CreateFrame("Frame"); UIParent:SetSize(1600,900)
UISpecialFrames={}; SlashCmdList={}; EventRegistry={RegisterCallback=noop}
GameTooltip=CreateFrame("Frame")
C_ActionBar={GetActionTexture=function() end, GetActionBarPage=function() return 1 end, HasAction=function() return false end,
    GetActionDisplayCount=function() return "" end, GetActionCooldownDuration=function() return {} end}
C_Spell={GetSpellInfo=function(s) if s=="Shadowmeld" then return {name=s,spellID=58984,iconID=132089} end end}
PixelUtil={GetPixelToUIUnitFactor=function() return 1 end}
function GetActionInfo() end
function GetBindingKey() end
function GetBindingText(k) return k end
function GetBindingAction() return "" end
function IsShiftKeyDown() return false end
IsControlKeyDown,IsAltKeyDown=IsShiftKeyDown,IsShiftKeyDown
function InCombatLockdown() return false end
function CreateColor(...) return {...} end
function RegisterStateDriver(frame,key,rule)
    frame.attrs["rule-"..key]=rule
    if key=="visibility" and rule=="hide" then frame:Hide()
    elseif key=="visibility" then frame:Show() end
end
function UnregisterStateDriver(frame,key) frame.attrs["rule-"..key]=nil end
function ClearOverrideBindings() end
function SetOverrideBinding() end
SetOverrideBindingSpell,SetOverrideBindingMacro=SetOverrideBinding,SetOverrideBinding
function hooksecurefunc() end
function scene:Load()
    local T={}
    for line in io.lines("TartarusDeck/TartarusDeck.toc") do
        local file=line:match("^([%w_]+%.lua)")
        if file then assert(loadfile("TartarusDeck/"..file))("TartarusDeck",T) end
    end
    for bar,prefix in ipairs(T.barFrames) do
        local stock=CreateFrame("Frame",nil,UIParent)
        if bar==1 then MainActionBar=stock; stock.ActionBarPageNumber=CreateFrame("Frame",nil,stock) end
        for slot=1,12 do
            local button=CreateFrame("Button",prefix..slot,stock,"SecureActionButtonTemplate")
            button.bar,button.container,button.slot=stock,stock,(T.barPages[bar]-1)*12+slot
            button:SetSize(36,36); button:SetPoint("TOPLEFT",stock,"TOPLEFT",(slot-1)*36,0)
        end
    end
    T.char={active="wow",bars=true,layout="native",second="Shift",mouseColumns=4,clusterLayout={},
        dynamic={mode="single",static="Alt",fixedLayer="Base"}}
    T.db={}; T.InitProfiles(T.db); T.InitZones(T.char)
    return T
end
function scene:Button(label,within)
    for _,b in ipairs(self.nodes) do
        if b.kind=="Button" and b.label and b.label.text==label and b.enabled and b:IsVisible() then
            local owner=b
            while owner and owner~=within do owner=owner.parent end
            if not within or owner then return b end
        end
    end
    error("Visible button unavailable: "..label)
end
function scene:Click(label,within)
    local b=self:Button(label,within); b.scripts.OnClick(b,"LeftButton"); return b
end
function scene:Login()
    for _, frame in ipairs(self.nodes) do
        if frame.events and frame.events.ACTIONBAR_SLOT_CHANGED then
            frame.scripts.OnEvent(frame,"PLAYER_LOGIN")
            return
        end
    end
    error("Core login event unavailable")
end
return scene
