-- Exercise the five-alphabet font API used by Forever, including pooled menu rows.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local alphabets={"roman","korean","simplifiedchinese","traditionalchinese","russian"}
local font,methods={},getmetatable(UIParent).__index
font.__index=font
function font:GetFont() return self.file,self.height,self.flags end
function font:GetFontObjectForAlphabet(id) return self.members and self.members[id] end
function font:GetTextColor() return .8,.7,.6,1 end
function font:GetShadowColor() return 0,0,0,1 end
function font:GetShadowOffset() return 1,-1 end
function font:GetSpacing() return 1 end
function font:GetJustifyH() return "LEFT" end
function font:GetJustifyV() return "MIDDLE" end
for _,api in ipairs({"SetTextColor","SetShadowColor","SetShadowOffset","SetSpacing","SetJustifyH","SetJustifyV"}) do
    font[api]=function(self) assert(self.owned,"A Blizzard font was modified") end
end
local function newFont(name,members,owned)
    local set=setmetatable({name=name,members={},owned=owned},font)
    for _,m in ipairs(members) do set.members[m.alphabet]=setmetatable({file=m.file,height=m.height,flags=m.flags,owned=owned},font) end
    function set:GetFont() return self.members.roman:GetFont() end
    return set
end
local function stock(name)
    if _G[name] then return _G[name] end
    local rows={}
    for i,alphabet in ipairs(alphabets) do
        rows[i]={alphabet=alphabet,file=name.."/"..alphabet,height=(name:find("Huge") and 20 or 10)+i,flags="OUTLINE"}
    end
    local f=newFont(name,rows,false); _G[name]=f;return f
end
for _,name in ipairs({"SystemFont_Shadow_Med1","SystemFont16_Shadow_ThickOutline","QuestFont_30","NumberFont_Outline_Huge"}) do stock(name) end
local made=0
function CreateFontFamily(name,members) made=made+1;return newFont(name,members,true) end
function methods:GetFontObject() return self.fontObject or stock(self.font or "GameFontHighlight") end
function methods:SetFontObject(value) self.fontObject=value end
function methods:GetFont() return self:GetFontObject():GetFont() end
function methods:GetShadowColor() return unpack(self.shadow or {0,0,0,1}) end
function methods:GetShadowOffset() return unpack(self.offset or {1,-1}) end
function methods:GetSpacing() return self.spacing or 0 end
function methods:SetShadowColor(...) self.shadow={...} end
function methods:SetShadowOffset(...) self.offset={...} end
function methods:SetSpacing(v) self.spacing=v end
function methods:GetJustifyH() return self.align or "CENTER" end
function methods:GetJustifyV() return self.alignV or "MIDDLE" end
function methods:SetJustifyV(v) self.alignV=v end
function methods:GetTextColor() return unpack(self.textColor or {1,1,1,1}) end
for _,state in ipairs({"Normal","Highlight","Disabled"}) do
    methods["Get"..state.."FontObject"]=function(self) return self[state] or stock("GameFont"..state) end
    methods["Set"..state.."FontObject"]=function(self,v) self[state]=v end
end
local T=scene:Load()
local fakeStock=ActionButton1:CreateFontString(nil,"OVERLAY","GameFontHighlight")
T.Refresh();T.OpenPanels()
local ed=TartarusDeckEditor
local tab=ed.tabs["Keybindings"].label
local original,searchOriginal=tab:GetFontObject(),ed.picker.search:GetFontObject()
local nativeFont=fakeStock:GetFontObject()
assert(made==0)
tab:SetTextColor(.11,.22,.33,.44);tab:SetShadowOffset(2,-2)
T.SetTypography("ui","Arial Narrow",115)
local function check(fs,source,percent,orig)
    local family=fs:GetFontObject()
    for _,alpha in ipairs(alphabets) do
        local m=family:GetFontObjectForAlphabet(alpha)
        assert(m.file==source.."/"..alpha)
        assert(math.abs(m.height-orig.members[alpha].height*percent/100)<1e-6)
        assert(m.flags==orig.members[alpha].flags)
    end
end
check(tab,"SystemFont16_Shadow_ThickOutline",115,original)
check(ed.picker.search,"SystemFont16_Shadow_ThickOutline",115,searchOriginal)
check(ed.capture.title,"SystemFont16_Shadow_ThickOutline",115,stock("GameFontNormalLarge"))
assert(tab.textColor[1]==.11 and tab.textColor[4]==.44)
assert(fakeStock:GetFontObject()==nativeFont)
local lazy=T.Control(UIParent,"Later menu",1,1,100,26,function() end)
check(lazy.label,"SystemFont16_Shadow_ThickOutline",115,original)
assert(lazy.label:GetFontObject()==tab:GetFontObject())
T.SetTypography("title","Morpheus",135)
local title=T.StylePanelTitle(UIParent:CreateFontString(nil,"OVERLAY","GameFontNormal"))
check(title,"QuestFont_30",135,stock("GameFontNormal"))
assert(T.char.typography.ui.face=="Arial Narrow" and T.char.typography.title.percent==135)
T.ToggleArrangement()
local done=TartarusDeckArrangeDone
assert(done:GetNormalFontObject().owned and done:GetDisabledFontObject().owned and done:GetNormalFontObject()~=done:GetDisabledFontObject())
local label=UIParent:CreateFontString(nil,"OVERLAY","GameFontNormal")
local item,child,menu={},{},{}
function item:AddInitializer(fn) self.init=fn end
function item:AddResetter(fn) self.reset=fn end
function item:EnumerateElementDescriptions() return ipairs({}) end
setmetatable(child,{__index=item})
function item:EnumerateElementDescriptions() return ipairs(self==item and {child} or {}) end
function menu:EnumerateElementDescriptions() return ipairs({item}) end
MenuUtil={CreateContextMenu=function(owner,build) build(owner,menu) end}
T.ContextMenu(ed,function() end)
local row={fontString=label}
child.init(row);check(label,"SystemFont16_Shadow_ThickOutline",115,stock("GameFontNormal"))
child.reset(row);assert(label:GetFontObject()==stock("GameFontNormal"))
T.ResetTypography("ui")
assert(tab:GetFontObject()==original and ed.picker.search:GetFontObject()==searchOriginal)
assert(tab.textColor[1]==.11 and tab.textColor[4]==.44 and tab.offset[2]==-2)
assert(done:GetDisabledFontObject()==stock("GameFontDisabled"))
check(title,"QuestFont_30",135,stock("GameFontNormal"))
T.SetTypography("ui","Bogus",100);T.SetTypography("title","Skurri",-20)
assert(T.GetTypography("ui")=="Game default" and T.GetTypography("title")=="Morpheus")
T.ResetTypography("title")
assert(not T.char.typography and title:GetFontObject()==stock("GameFontNormal"))
T.char.typography={ui={face="Skurri",percent=90}}
local reloaded=T.Text(UIParent,"GameFontHighlight","New window",0,0)
check(reloaded,"NumberFont_Outline_Huge",90,stock("GameFontHighlight"))
assert(label:GetFontObject()==stock("GameFontNormal"))
print("Localized UI and title fonts, percentages, live and lazy labels, template states, popup recycling and native font isolation passed.")
