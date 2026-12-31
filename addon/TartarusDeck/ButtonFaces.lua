local _, T = ...

-- Only Deck-owned faces need an inset. Blizzard already masks and positions its icons.
local function fitIcon(frame, icon, inset)
    if not icon then return end
    local saved = frame.tartarusIconPoints
    if inset then
        local x, y = inset, inset
        if frame.squareKeyArt then
            local difference = (frame:GetWidth()-frame:GetHeight())/2
            x, y = x+math.max(0,difference), y+math.max(0,-difference)
        end
        if saved and saved.x == x and saved.y == y then return end
        if not saved then
            saved = {width=icon:GetWidth(), height=icon:GetHeight()}
            for i=1,icon:GetNumPoints() do saved[i] = {icon:GetPoint(i)} end
            frame.tartarusIconPoints = saved
        end
        saved.x, saved.y = x, y
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
        icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -x, y)
    elseif saved then
        icon:ClearAllPoints()
        icon:SetSize(saved.width, saved.height)
        for _, pt in ipairs(saved) do icon:SetPoint(unpack(pt)) end
        frame.tartarusIconPoints = nil
    end
end

local circle = "Interface\\AddOns\\TartarusDeck\\RoundButtonMask"
local ring = "Interface\\AddOns\\TartarusDeck\\RoundButtonRing"

local function roundButton(frame, enabled, icon)
    if not enabled and not frame.thumbMask then return end
    if not frame.thumbMask then
        local mask = frame:CreateMaskTexture()
        mask:SetTexture(circle,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(frame)
        frame.thumbMask = mask
        local trim = frame:CreateTexture(nil,"OVERLAY",nil,7)
        trim:SetTexture(ring); trim:SetAllPoints(frame)
        trim:SetVertexColor(.38,.45,.49,.9)
        frame.thumbRing = trim
    end
    if frame.roundThumb ~= enabled then
        for _,texture in pairs({icon=icon,fill=frame.background or frame.fill,hover=frame.hover,pushed=frame.spellPushed}) do
            if enabled then texture:AddMaskTexture(frame.thumbMask) else texture:RemoveMaskTexture(frame.thumbMask) end
        end
        if frame.cooldown then
            frame.cooldown:SetSwipeTexture(enabled and circle or "Interface\\Buttons\\WHITE8X8")
            frame.cooldown:SetUseCircularEdge(enabled)
        end
        if frame.chargeCooldown then frame.chargeCooldown:SetUseCircularEdge(enabled) end
        frame.roundThumb = enabled
    end
    frame.thumbRing:SetShown(enabled)
end

function T.StyleButtonFace(frame, profile, key, icon)
    local name
    if not frame.modifierInLegend and profile and profile.showModifierNames and type(key)=="number" then
        name=T.ModifierKeyName(profile,key,T.Input(T.char.active,profile,key))
    end
    local label=frame.tartarusModifierName
    if name and not label then
        label=frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        label:SetPoint("CENTER")
        label:SetMaxLines(1)
        frame.tartarusModifierName=label
    end
    if label then label:SetText(name or ""); label:SetShown(name~=nil) end
    if frame.NormalTexture then return end
    local clean=T.char and T.char.cleanMode
    local round=not not (not clean and profile and T.thumbNames[key])
    roundButton(frame,round,icon or frame.icon)
    local hasKey=not not (profile and key)
    if not clean and not round and hasKey and not frame.tartarusBezel then
        -- Keycaps, previews and non-action commands use the same rim atlas as Blizzard.
        local rim=frame:CreateTexture(nil,"ARTWORK",nil,2)
        rim:SetAtlas("UI-HUD-ActionBar-IconFrame")
        if frame.squareKeyArt and rim.SetTextureSliceMargins then rim:SetTextureSliceMargins(5,5,5,5) end
        rim:SetAllPoints(frame)
        frame.tartarusBezel,frame.deckKeyRim=rim,true
    end
    if frame.tartarusBezel then
        frame.tartarusBezel:SetShown(not clean and not round and (not frame.deckKeyRim or hasKey))
    end
    fitIcon(frame,icon or frame.icon,profile and (clean and 0 or round and 2 or 3) or nil)
end
