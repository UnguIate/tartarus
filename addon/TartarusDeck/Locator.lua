local _, T = ...
local hover, clock
local outlines = {}

local function visible(frame)
    if not frame or not frame:IsVisible() then return false end
    local alpha=frame:GetEffectiveAlpha()
    return not (issecretvalue and issecretvalue(alpha)) and alpha and alpha>.01
end

local function mark(index,target)
    local rim=outlines[index]
    if not rim then
        rim=CreateFrame("Frame",nil,UIParent)
        rim:SetFrameStrata("HIGH")
        rim:EnableMouse(false)
        T.Fill(rim,"BACKGROUND",1,.80,.16,.15)
        outlines[index]=rim
    end
    if rim.locatedFace~=target then
        rim:ClearAllPoints()
        rim:SetAllPoints(target)
        rim.locatedFace=target
        T.DrawClusterBorder(rim,"Gold",3,2,"Simple")
    end
    rim:Show()
end

local function clearFrom(first)
    for i=first,#outlines do
        local rim=outlines[i]
        if rim.locatedFace then
            rim:Hide()
            rim:ClearAllPoints()
            rim.locatedFace=nil
        end
    end
end

function T.StopBindingLocator(owner)
    if not hover or (owner and owner~=hover.owner) then return end
    if GameTooltip:IsOwned(hover.owner) then GameTooltip:Hide() end
    hover=nil
    clock:Hide()
    clearFrom(1)
end

-- The physical control and layer identify a keypad tile even when multiple keys
-- send the same WoW command. Mouse tiles represent native bar commands instead.
local function matches(e)
    if hover.source=="Mouse" then return e.command==hover.command end
    return e.key==hover.control and e.layer==hover.layer
end

local function repaint(force)
    if not hover then return end
    local editor=TartarusDeckEditor
    if InCombatLockdown() or T.char.editorTab~="Keybindings" or T.char.active~=hover.profile
        or editor.bindingSource~=hover.source or not hover.owner:IsVisible() then
        T.StopBindingLocator()
        return
    end
    local count,names=0,{}
    local function found(target,panel)
        count=count+1
        mark(count,target)
        local name=panel.clusterName
        if name~=names[#names] then names[#names+1]=name end
    end
    if T.char.bars and T.char.active~="off" then
        for _,panel in T.EachCluster() do
            if not panel.editPreview and not panel.mouseDormant and visible(panel) then
                local list=panel.buttonViews
                if list then
                    for _,view in ipairs(list) do
                        local target=view.face or view.anchor
                        if matches(view.entry) and not view.hidden and not view.emptyFaded and visible(target)
                            and (not view.page or view.page:IsVisible())
                            and (not panel.stock or panel.stock:IsVisible()) then
                            found(target,panel)
                        end
                    end
                end
                local badge=panel.badge
                if badge and badge.entry and matches(badge.entry) and visible(badge) then
                    found(badge,panel)
                end
            end
        end
    end
    clearFrom(count+1)
    local status=count>0 and ("Highlighted on "..table.concat(names,", ")) or "No matching button on a visible panel."
    local slot=hover.command and T.Slot(hover.command)
    local occupied=slot and C_ActionBar.HasAction(slot)
    if force or hover.status~=status or hover.slot~=slot or hover.occupied~=occupied then
        hover.status,hover.slot,hover.occupied=status,slot,occupied
        hover.tooltip(hover.owner,status,slot,occupied)
    end
end

function T.RefreshBindingLocator(layer)
    if hover and hover.source=="Keypad" and hover.layer~=layer then T.StopBindingLocator(); return end
    repaint(true)
end

function T.StartBindingLocator(owner,source,control,layer,tooltip)
    if not clock then
        clock=CreateFrame("Frame")
        local elapsed=0
        clock:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=.10 then elapsed=0; repaint(false) end
        end)
    end
    local command
    if source=="Mouse" then command=select(3,T.MouseSlot(control,T.char.mouseColumns)) end
    hover={owner=owner,source=source,control=control,layer=layer,profile=T.char.active,command=command,tooltip=tooltip}
    clock:Show()
    repaint(true)
end
