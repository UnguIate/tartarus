local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local cx,cy,shift,down=0,0,false,false
function GetCursorPosition() return cx,cy end
function IsMouseButtonDown() return down end
function IsShiftKeyDown() return shift end
function SetBinding() error("Reorder changed a native binding") end
function PlaceAction() error("Reorder changed an action slot") end
function PickupAction() error("Reorder picked up an action") end
C_ActionBar.GetActionTexture=function(slot) return 90000+slot end
C_ActionBar.HasAction=function() return true end
UIParent:SetScale(.8)
T.Refresh()
local mouse=TartarusDeckNativeMouse
T.SaveClusterPlacement(mouse,-285,180,1.1)
local scope=mouse.utilityCells.scope
local positions={}
local roster=T.MouseGroupRoster()
for i,slot in ipairs(roster.slots) do
    if i<=4 then positions[slot.command]={col=i-1,row=0}
    else positions[slot.command]={col=8,row=i-5} end
end
T.char.utilityPositions={[scope]=positions}
T.Refresh(); T.ToggleArrangement()
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." vs "..tostring(b)) end
local function snapshot()
    local slots={}
    for i,s in ipairs(assert(T.MouseGroupRoster()).slots) do
        local v=s.view
        local p=v.panel
        local pitch=T.buttonSize*p.zoom
        slots[i]={command=s.command,group=s.group,x=p.layoutX+v.col*pitch,y=p.layoutY-v.row*pitch,
            size=pitch*v.scale,panel=p,button=v.entry.button}
    end
    return slots
end
local function liveMatches(before,expected)
    local now=snapshot()
    for i,s in ipairs(before) do
        local dest=expected and expected[i] or s
        near(now[i].x,dest.x);near(now[i].y,dest.y);near(now[i].size,s.size)
        assert(now[i].command==s.command and now[i].button==s.button and now[i].group==s.group)
    end
end
local function target(input)
    for _,outline in ipairs(input.panel.mouseArrangeOutlines) do
        if outline:IsVisible() then
            for _,hit in ipairs(outline.members) do
                if hit:IsVisible() and hit.view.entry.command==input.command then return hit,outline end
            end
        end
    end
    error("Missing arrange control for "..input.command)
end
local function cursor(x,y)
    local k=UIParent:GetEffectiveScale()
    cx,cy=(UIParent:GetWidth()/2+x)*k,(UIParent:GetHeight()/2+y)*k
end
local function press(input)
    assert(T.ArrangingPanels() and not T.MovingButtons())
    local hit,outline=target(input)
    cursor(input.x+input.size/2,input.y-input.size/2)
    down,shift=true,true
    hit.scripts.OnMouseDown(hit,"LeftButton")
    return hit,outline
end
local function hover(x,y)
    cursor(x,y)
    TartarusDeckArrange.scripts.OnUpdate(TartarusDeckArrange,.016)
end
local function release(hit)
    down,shift=false,false
    hit.scripts.OnMouseUp(hit,"LeftButton")
    assert(not TartarusDeckArrange.ghost:IsVisible())
end
local function previewMatches(before,expected,source,staying)
    local ghost=TartarusDeckArrange.ghost
    assert(ghost:IsVisible())
    assert(ghost.landing:IsVisible()==(not staying))
    local seen={}
    local _,parent,relative,gx,gy=ghost:GetPoint(1)
    assert(parent==UIParent and relative=="CENTER")
    local rootScale=UIParent:GetEffectiveScale()
    gx,gy=gx*ghost:GetEffectiveScale()/rootScale,gy*ghost:GetEffectiveScale()/rootScale
    for _,tile in ipairs(ghost.tiles) do
        if tile:IsVisible() then
            local index
            for i,s in ipairs(before) do if s.command==tile.command then index=i;break end end
            assert(index and expected[index] and not seen[index],"Preview has an unexpected or duplicate button")
            local s,pos=before[index],expected[index]
            local scale=tile:GetEffectiveScale()/rootScale
            local x,y=gx,gy
            if tile~=ghost then
                local point,anchor,at,dx,dy=tile:GetPoint(1)
                assert(point=="TOPLEFT" and anchor==ghost and at=="TOPLEFT")
                x,y=x+dx*scale,y+dy*scale
            end
            near(x,pos.x);near(y,pos.y);near(tile:GetWidth()*scale,s.size);near(tile:GetHeight()*scale,s.size)
            assert(tile.icon.texture==T.FaceInfo(s.command) and not tile:IsMouseClickEnabled())
            seen[index]=true
        end
    end
    for i,pos in pairs(expected) do
        local s=before[i]
        local copied=i==source or math.abs(s.x-pos.x)>.00001 or math.abs(s.y-pos.y)>.00001
        assert((not not seen[i])==copied,"Incorrect preview for slot "..i)
        local hit=target(s)
        local shaded=hit.shade and hit.shade:IsVisible()
        assert((not not shaded)==(copied and not staying),"Incorrect source shading for slot "..i)
    end
end
local function line(before,order,dx,dy)
    local expected={}
    local x,y=before[1].x,before[1].y
    for _,i in ipairs(order) do
        expected[i]={x=x,y=y}
        x,y=x+dx*before[i].size,y+dy*before[i].size
    end
    return expected
end
local function drop(before,source,x,y,expected,hint)
    local hit,outline=press(before[source])
    hover(x,y)
    assert(outline.dropLabel:IsVisible() and outline.dropLabel:GetText():lower():find(hint,1,true))
    previewMatches(before,expected,source)
    liveMatches(before)
    release(hit)
    liveMatches(before,expected)
    for i=1,4 do
        local face,group=target(before[i])
        assert(not group.dropLabel:IsVisible() and (not face.shade or not face.shade:IsVisible()))
    end
    T.Refresh();liveMatches(before,expected)
end
local function exercise(named)
    local baseline=snapshot()
    local first,third=baseline[1],baseline[3]
    local inserted=line(baseline,{2,3,1,4},1,0)
    drop(baseline,1,third.x+third.size/2,third.y-third.size/2,inserted,"insert")
    T.UndoAutoArrange();liveMatches(baseline)

    -- Moving away and returning to the original face cancels safely. A
    -- stale landing preview would suggest that the pending reorder remained.
    local undo=T.char.autoArrangeUndo
    local hit=press(first)
    hover(third.x+third.size/2,third.y-third.size/2);previewMatches(baseline,inserted,1)
    hover(first.x+first.size/2+1,first.y-first.size/2)
    previewMatches(baseline,line(baseline,{1,2,3,4},1,0),1,true);release(hit)
    assert(T.char.autoArrangeUndo==undo);liveMatches(baseline)

    -- The pointer sits three physical pixels below the left endpoint. All
    -- four icons should preview the column before committing any placements.
    local fringe=3/UIParent:GetEffectiveScale()
    local vertical=line(baseline,{1,2,3,4},0,-1)
    drop(baseline,4,first.x+first.size/2,first.y-first.size-fringe,vertical,"column")
    if named then
        local column=snapshot()
        drop(column,3,first.x+first.size+fringe,first.y-first.size/2,line(column,{1,2,3,4},1,0),"row")
        T.UndoAutoArrange();liveMatches(column)
        assert(T.MouseGroupRoster().groups[named].name=="Four buttons")
    else
        T.UndoAutoArrange();liveMatches(baseline)
        assert(not next(T.MouseGroupRoster().groups))
    end
end
exercise()
local selected={}
for i=1,4 do selected[roster.slots[i].command]=true end
local ok,id=T.AssignMouseGroup(T.MouseGroupRoster(),selected,"new","Four buttons")
assert(ok,id)
exercise(id)
-- An irregular group has no single insertion order. Dropping on another
-- face swaps their positions and leaves the other two buttons anchored.
local members=T.MouseGroupRoster().slots
for i,pos in ipairs({{0,0},{1,0},{0,1},{0,2}}) do
    T.MoveUtilityButton(members[i].view.panel.utilityCells,members[i].command,pos[1],pos[2])
end
T.Refresh()
local irregular=snapshot()
local swapped={[1]=irregular[1],[2]=irregular[4],[3]=irregular[3],[4]=irregular[2]}
drop(irregular,2,irregular[4].x+irregular[4].size/2,irregular[4].y-irregular[4].size/2,swapped,"swap")
T.UndoAutoArrange();liveMatches(irregular)
T.CloseArrangement()
print("Same-group insert and row/column Shift-drag preview, native slots, persistence and Undo passed.")
