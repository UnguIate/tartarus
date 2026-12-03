local _, T = ...

T.fingers = {"Index", "Middle", "Ring", "Pinky", "Thumb"}
T.fingerColors = {
    Index={1.00, 0.73, 0.29}, Middle={0.35, 0.79, 1.00}, Ring={0.77, 0.58, 1.00},
    Pinky={1.00, 0.49, 0.62}, Thumb={0.39, 0.88, 0.66},
}
local defaults = {
    [5]="Index", [6]="Index", [11]="Index", [12]="Index", [17]="Index", [18]="Index", [23]="Index", [27]="Index",
    [4]="Middle", [10]="Middle", [16]="Middle", [22]="Middle",
    [2]="Ring", [3]="Ring", [9]="Ring", [15]="Ring", [21]="Ring", [26]="Ring", [20]="Pinky",
}

function T.FingerFor(profile, key)
    if not profile or not key then return end
    local finger = profile.fingers and profile.fingers[key]
    if finger == nil then finger = defaults[key] end
    if T.fingerColors[finger] then return finger end
end

function T.SetFinger(profile, key, finger)
    if InCombatLockdown() or not profile or not key or (finger and not T.fingerColors[finger]) then return end
    profile.fingers = profile.fingers or {}
    if defaults[key] == finger then profile.fingers[key] = nil
    else profile.fingers[key] = finger or false end
    T.Refresh()
end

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

-- A WoW action button has different metal rims for its normal and pressed states.
-- Store the original tint on each region so releasing a button also restores a UI skin.
local function tintRim(texture, colour)
    if not texture then return end
    local saved=texture.tartarusRimTint
    if colour then
        if not saved then
            local r,g,b,a=texture:GetVertexColor()
            saved={r or 1,g or 1,b or 1,a or 1,desaturation=texture:GetDesaturation()}
            texture.tartarusRimTint=saved
        end
        texture:SetDesaturation(1)
        texture:SetVertexColor(colour[1],colour[2],colour[3],saved[4])
    elseif saved then
        texture:SetDesaturation(saved.desaturation or 0)
        texture:SetVertexColor(unpack(saved))
        texture.tartarusRimTint=nil
    end
end

local neutralRing={0.38,0.45,0.49}

local function tintStock(frame)
    local colour=T.fingerColors[frame.tartarusFinger]
    if frame.NormalTexture~=frame.icon then tintRim(frame.NormalTexture,colour) end
    if frame.PushedTexture~=frame.icon then tintRim(frame.PushedTexture,colour) end
end

function T.DrawFingerGuide(frame, profile, key, icon)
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
    local finger=T.FingerFor(profile,key)
    if profile and profile.showFingers==false then finger=nil end
    if frame.NormalTexture then
        frame.tartarusFinger=finger
        tintStock(frame)
        if finger and not frame.tartarusRimHook and frame.UpdateButtonArt then
            hooksecurefunc(frame,"UpdateButtonArt",tintStock)
            frame.tartarusRimHook=true
        end
        return
    end

    local round=not not (profile and T.thumbNames[key])
    roundButton(frame,round,icon or frame.icon)
    if round then
        local colour=T.fingerColors[finger] or neutralRing
        frame.thumbRing:SetVertexColor(colour[1],colour[2],colour[3],finger and 1 or 0.9)
    end
    local hasKey=not not (profile and key)
    if not round and hasKey and not frame.tartarusBezel then
        -- Keycaps, previews and non-action commands use the same rim atlas as Blizzard.
        local rim=frame:CreateTexture(nil,"ARTWORK",nil,2)
        rim:SetAtlas("UI-HUD-ActionBar-IconFrame")
        if frame.squareKeyArt and rim.SetTextureSliceMargins then rim:SetTextureSliceMargins(5,5,5,5) end
        rim:SetAllPoints(frame)
        frame.tartarusBezel,frame.deckKeyRim=rim,true
    end
    if frame.tartarusBezel then
        frame.tartarusBezel:SetShown(not round and (not frame.deckKeyRim or hasKey))
        tintRim(frame.tartarusBezel,not round and T.fingerColors[finger] or nil)
        tintRim(frame.spellPushed,not round and T.fingerColors[finger] or nil)
    end
    fitIcon(frame,icon or frame.icon,profile and (round and 2 or 3) or nil)
end
