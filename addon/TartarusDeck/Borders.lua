local _, T = ...

local metals = {
    Gold = {light = {1.00, 0.88, 0.60}, mid = {0.86, 0.66, 0.32}, shade = {0.64, 0.43, 0.18}},
    Silver = {light = {0.96, 0.98, 1.00}, mid = {0.72, 0.80, 0.88}, shade = {0.48, 0.56, 0.68}},
}
local finishes = {
    Gold = metals.Gold, Silver = metals.Silver,
    Resting = {light={0.69,0.73,0.78}, mid={0.45,0.49,0.55}, shade={0.29,0.32,0.37}},
    Mint = {light = {0.73, 1.00, 0.85}, mid = {0.36, 0.93, 0.68}, shade = {0.17, 0.68, 0.48}},
    ["Sky blue"] = {light = {0.81, 0.95, 1.00}, mid = {0.43, 0.81, 1.00}, shade = {0.20, 0.57, 0.92}},
    Violet = {light = {0.94, 0.87, 1.00}, mid = {0.82, 0.67, 1.00}, shade = {0.62, 0.42, 0.92}},
}
local corners = {{"TOPLEFT",1,-1}, {"TOPRIGHT",-1,-1}, {"BOTTOMRIGHT",-1,1}, {"BOTTOMLEFT",1,1}}
T.borderStyles = {"Simple", "Elaborate", "Fantasy", "Sentinel", "Runic", "Verdant", "Sunforged",
    "Bloom", "Wildfire", "Tempest", "Regalia", "Starlight", "Paws", "Ironmaw", "Circuit", "Flint", "Laurel"}
T.borderStyleLabels = {
    Simple="Simple · flat outline", Elaborate="Elaborate · bevelled metal", Fantasy="Fantasy · Warcraft metalwork",
    Sentinel="Sentinel · field hardware", Runic="Runic · crystal sigils",
    Verdant="Verdant · leaf and vine", Sunforged="Sunforged · winged sunburst",
    Bloom="Bloom · floral wreath", Wildfire="Wildfire · flowing flame", Tempest="Tempest · storm and lightning",
    Regalia="Regalia · royal crown", Starlight="Starlight · shooting star and ribbon", Paws="Paws · paw prints and hearts",
    Ironmaw="Ironmaw · fangs and iron", Circuit="Circuit · etched circuitry", Flint="Flint · knapped stone and cord", Laurel="Laurel · green leaf garland",
}
local textureRoot = "Interface\\AddOns\\TartarusDeck\\"
-- Texture path, upper-left UV and tile span. Each tile uses the same clasp/arms/inlay slices.
local ornaments = {
    Fantasy={"FantasyCorner",0,0,1},
    Sentinel={"PanelOrnaments",0,0,0.5}, Runic={"PanelOrnaments",0.5,0,0.5},
    Verdant={"PanelOrnaments",0,0.5,0.5}, Sunforged={"PanelOrnaments",0.5,0.5,0.5},
    Bloom={"PanelMotifs",0,0,.25}, Wildfire={"PanelMotifs",.25,0,.25}, Tempest={"PanelMotifs",.5,0,.25},
    Regalia={"PanelMotifs",.75,0,.25}, Starlight={"PanelMotifs",0,.25,.25}, Paws={"PanelMotifs",.25,.25,.25},
    Ironmaw={"PanelMotifs",.5,.25,.25}, Circuit={"PanelMotifs",.75,.25,.25}, Flint={"PanelMotifs",0,.5,.25}, Laurel={"PanelMotifs",.25,.5,.25},
}

local function rgb(r,g,b) return {r/255,g/255,b/255} end
local motifRails = {
    Bloom=rgb(169,185,110), Wildfire=rgb(246,138,67), Tempest=rgb(132,207,227),
    Regalia=rgb(217,175,98), Starlight=rgb(229,166,220), Paws=rgb(235,174,158),
    Ironmaw=rgb(183,128,103), Circuit=rgb(72,201,173), Flint=rgb(196,174,127), Laurel=rgb(103,182,104),
}

function T.StyleHasOriginalColours(style) return motifRails[style]~=nil end

local paletteField={resting="restingBorderPalette",active="activeBorderPalette"}

function T.GetBorderColourMode(role)
    local c=T.char
    if not c then return "finish" end
    local choice=c[paletteField[role or "resting"]]
    if choice=="original" or choice=="finish" then return choice end
    return c.originalBorderColours==true and "original" or "finish"
end

function T.SetBorderColourMode(role,mode)
    local c=T.char
    if not c or InCombatLockdown() then return false end
    if not mode then mode,role=role,nil end -- Original single-palette API sets both states.
    if mode~="original" and mode~="finish" then return false end
    if role then
        if not paletteField[role] then return false end
        if T.GetBorderColourMode(role)==mode then return true end
        c[paletteField[role]]=mode
    else
        c.originalBorderColours=mode=="original" or nil
        c.restingBorderPalette,c.activeBorderPalette=nil,nil
    end
    T.RefreshClusterBorders()
    T.UpdateEditor()
    return true
end

function T.BorderHasCorners(style)
    return ornaments[style] ~= nil
end

T.fantasyCornerSizes = {"Small", "Medium", "Large", "Grand"}
local cornerReach = {Small=32, Medium=44, Large=56, Grand=80} -- physical pixels along each edge

function T.FantasyCornerSize()
    return cornerReach[T.char.fantasyCornerSize] and T.char.fantasyCornerSize or "Large"
end

function T.SetFantasyCornerSize(size)
    if InCombatLockdown() or not cornerReach[size] then return end
    T.char.fantasyCornerSize = size ~= "Large" and size or nil
    T.RefreshClusterBorders()
    T.UpdateEditor()
end

function T.GetBorderStyle()
    if T.borderStyleLabels[T.char.borderStyle] then return T.char.borderStyle end
    return T.char.simpleBorders and "Simple" or "Elaborate"
end

function T.SetBorderStyle(style)
    if InCombatLockdown() or not T.borderStyleLabels[style] then return end
    T.char.simpleBorders = nil
    T.char.borderStyle = style ~= "Elaborate" and style or nil
    T.Refresh()
end

-- The setting measures the inner edge of the line from the button grid in physical pixels.
-- Ornamented styles have a two-pixel bevel outside the rail.
function T.BorderOutset(width, gap, style)
    return gap + width + (T.BorderHasCorners(style or T.GetBorderStyle()) and 2 or 0)
end

local function newBorder(panel)
    local border = CreateFrame("Frame", nil, panel.stock or panel)
    border:SetAllPoints(panel)
    border:EnableMouse(false)
    border.edges, border.facets, border.etches = {}, {}, {}
    for i = 1, 4 do
        local edge = border:CreateTexture(nil, "ARTWORK")
        edge:SetColorTexture(1, 1, 1, 1)
        border.edges[i] = edge
        border.facets[i] = border:CreateLine(nil, "OVERLAY")
        border.etches[i] = border:CreateLine(nil, "OVERLAY")
    end
    panel.border = border
    return border
end

local function edge(strip, border, a, b, x, y, stroke, horizontal)
    strip:ClearAllPoints()
    strip:SetPoint(a, border, a, x, y)
    strip:SetPoint(b, border, b, -x, -y)
    if horizontal then strip:SetHeight(stroke) else strip:SetWidth(stroke) end
end

local function bevel(line, border, corner, reach, inset, stroke)
    local point, dx, dy = unpack(corner)
    line:SetStartPoint(point, border, dx*reach, dy*inset)
    line:SetEndPoint(point, border, dx*inset, dy*reach)
    line:SetThickness(stroke)
end

-- Draw full-coverage rails at their final pixel width. The stock dialog atlas
-- has too much transparent padding to remain legible at action-bar sizes.
local railSides = {
    {"TOPLEFT","TOPRIGHT",1,0,0,-1}, {"TOPRIGHT","BOTTOMRIGHT",0,-1,-1,0},
    {"BOTTOMLEFT","BOTTOMRIGHT",1,0,0,1}, {"TOPLEFT","BOTTOMLEFT",0,-1,1,0},
}
local gilding = {1, 0.77, 0.34}
local amber = {1, 0.54, 0.15}

local function setPiece(piece, path, tile, corner, left, right, top, bottom)
    local x, y, span = tile[2], tile[3], tile[4]
    piece:SetTexture(textureRoot .. path)
    if corner[2] < 0 then left, right = right, left end
    if corner[3] > 0 then top, bottom = bottom, top end
    piece:SetTexCoord(x+left*span, x+right*span, y+top*span, y+bottom*span)
end

local function fantasyArt(border)
    local art = CreateFrame("Frame", nil, border)
    art:SetAllPoints(border)
    art:EnableMouse(false)
    art.corners, art.rails, art.rims, art.highlights = {}, {}, {}, {}
    for i, corner in ipairs(corners) do
        local clasp = art:CreateTexture(nil, "OVERLAY", nil, 1)
        local horizontal = art:CreateTexture(nil, "OVERLAY")
        local vertical = art:CreateTexture(nil, "OVERLAY")
        local stone = art:CreateTexture(nil, "OVERLAY", nil, 2)
        clasp:SetPoint(corner[1], art, corner[1])
        horizontal:SetPoint(corner[1],clasp,corners[i%2==1 and i+1 or i-1][1])
        vertical:SetPoint(corner[1],clasp,corners[5-i][1])
        stone:SetAllPoints(clasp)
        art.corners[i] = {clasp=clasp, horizontal=horizontal, vertical=vertical, stone=stone}
        art.rims[i] = art:CreateTexture(nil, "BACKGROUND")
        art.rims[i]:SetColorTexture(0.12, 0.09, 0.07, 1)
        art.rails[i] = art:CreateTexture(nil, "ARTWORK")
        art.highlights[i] = art:CreateTexture(nil, "ARTWORK", nil, 1)
    end
    return art
end

local function railBand(texture, art, side, trim, inset, thickness)
    local start, finish, dx, dy, nx, ny = unpack(side)
    texture:ClearAllPoints()
    texture:SetPoint(start, art, start, dx*trim+nx*inset, dy*trim+ny*inset)
    texture:SetPoint(finish, art, finish, -dx*trim+nx*inset, -dy*trim+ny*inset)
    if dx == 0 then texture:SetWidth(thickness) else texture:SetHeight(thickness) end
end

local function sizeFantasy(art, reachX, reachY, claspSize, stroke, pixel, illustrated)
    -- Short panels shorten the scroll on the short edge and keep the clasp square.
    local clasp = math.min(claspSize, reachX, reachY)
    for _,corner in ipairs(art.corners) do
        corner.clasp:SetSize(clasp,clasp)
        corner.horizontal:SetShown(reachX > clasp)
        corner.vertical:SetShown(reachY > clasp)
        -- Each arm's source art is 3:1. Preserve its hearts and leaves even
        -- when a narrow utility panel has room for only a short sprig.
        if reachX>clasp then corner.horizontal:SetSize(reachX-clasp,illustrated and (reachX-clasp)/3 or clasp) end
        if reachY>clasp then corner.vertical:SetSize(illustrated and (reachY-clasp)/3 or clasp,reachY-clasp) end
    end
    for i, side in ipairs(railSides) do
        local reach = side[3] == 1 and reachX or reachY
        -- Keep a continuous fine rail under the freeform leaves, flames or
        -- heart trails. The ends of those ornaments sit at different heights.
        local trim=illustrated and clasp*.8 or reach-math.min(6*pixel,reach/5)
        railBand(art.rims[i], art, side, trim, pixel, stroke+2*pixel)
        railBand(art.rails[i], art, side, trim, 2*pixel, stroke)
        railBand(art.highlights[i], art, side, trim, 2*pixel, math.min(pixel, stroke))
    end
end

local function tintMetal(piece,finish,material,castGold,originalGain)
    -- The original Fantasy texture is pre-gilded. The newer castings are neutral metal.
    piece:SetDesaturated(castGold and finish~="Gold")
    if originalGain then piece:SetVertexColor(originalGain,originalGain,originalGain)
    elseif castGold and finish=="Gold" then piece:SetVertexColor(1,1,1)
    else piece:SetVertexColor(unpack(finish=="Gold" and gilding or finish=="Resting" and material.mid or material.light)) end
end

function T.TintClusterBorder(border, finish, style)
    style = style or border.style
    local simple, tile = style == "Simple", ornaments[style]
    local original=motifRails[style]~=nil and T.GetBorderColourMode(finish=="Resting" and "resting" or "active")=="original"
    local metal=finish=="Resting" and T.GetRestingBorderFinish() or finish
    if border.finish==finish and border.materialFinish==metal and border.style==style and border.originalColours==original then return end
    local material=finishes[metal] or finishes.Resting
    if not tile then
        if not material.gradient then
            material.gradient = {CreateColor(unpack(material.light)), CreateColor(unpack(material.mid)), CreateColor(unpack(material.shade))}
        end
        local light, mid, shade = unpack(material.gradient)
        if simple then light, shade = mid, mid end
        border.edges[1]:SetGradient("HORIZONTAL", light, mid)
        border.edges[2]:SetGradient("VERTICAL", shade, mid)
        border.edges[3]:SetGradient("HORIZONTAL", mid, shade)
        border.edges[4]:SetGradient("VERTICAL", mid, light)
    end
    local tint = metal == "Gold" and gilding or metal == "Silver" and material.light or material.mid
    local stoneTint = metal == "Gold" and amber or tint
    local path=original and "PanelMotifsColour" or tile and tile[1]
    local originalGain
    local r,g,b=unpack(tint)
    local hr,hg,hb=unpack(material.light)
    local dr,dg,db=.12,.09,.07
    if original then
        -- Equal gains on all channels preserve the artist's hues in either state.
        originalGain=finish=="Resting" and .80 or 1
        local railGain=finish=="Resting" and .72 or 1
        r,g,b=unpack(motifRails[style])
        dr,dg,db=r*.18,g*.18,b*.18
        hr,hg,hb=(r+(1-r)*.25)*railGain,(g+(1-g)*.25)*railGain,(b+(1-b)*.25)*railGain
        r,g,b=r*railGain,g*railGain,b*railGain
    end
    for i = 1, 4 do
        border.edges[i]:SetShown(not tile)
        border.facets[i]:SetShown(style == "Elaborate")
        border.etches[i]:SetShown(style == "Elaborate")
        if tile then
            local corner = border.art.corners[i]
            if border.art.style~=style or border.art.path~=path then
                setPiece(corner.clasp, path, tile, corners[i], 0, 0.25, 0, 0.25)
                setPiece(corner.horizontal, path, tile, corners[i], 0.25, 1, 0, 0.25)
                setPiece(corner.vertical, path, tile, corners[i], 0, 0.25, 0.25, 1)
                setPiece(corner.stone, path, tile, corners[i], 0.5, 0.75, 0.5, 0.75)
            end
            tintMetal(corner.clasp,metal,material,style=="Fantasy",originalGain)
            tintMetal(corner.horizontal,metal,material,style=="Fantasy",originalGain)
            tintMetal(corner.vertical,metal,material,style=="Fantasy",originalGain)
            if originalGain then corner.stone:SetVertexColor(originalGain,originalGain,originalGain)
            else corner.stone:SetVertexColor(unpack(stoneTint)) end
            border.art.rims[i]:SetColorTexture(dr,dg,db,1)
            border.art.rails[i]:SetColorTexture(r,g,b,1)
            border.art.highlights[i]:SetColorTexture(hr,hg,hb,.5)
        elseif not simple then
            border.facets[i]:SetColorTexture(unpack(material.light))
            border.etches[i]:SetColorTexture(unpack(material.mid))
        end
    end
    if border.art then
        if tile then border.art.style,border.art.path=style,path end
        border.art:SetShown(tile~=nil)
    end
    border.finish,border.materialFinish,border.style,border.simple,border.originalColours=finish,metal,style,simple,original
end

function T.DrawClusterBorder(panel, finish, width, gap, style)
    if not finishes[finish] then
        if panel.border then panel.border:Hide() end
        return
    end
    local border = panel.border or newBorder(panel)
    local level = math.max(panel:GetFrameLevel(), panel.nativeButtonLevel or 0) + 6
    if border:GetFrameLevel() ~= level then border:SetFrameLevel(level) end
    style = style or T.GetBorderStyle()
    local ornamented = T.BorderHasCorners(style)
    if ornamented and not border.art then border.art = fantasyArt(border) end
    T.TintClusterBorder(border, finish, style)

    -- Keep the metal the same screen-pixel thickness when a cluster is resized.
    local pixel = PixelUtil.GetPixelToUIUnitFactor() / panel:GetEffectiveScale()
    local stroke = width * pixel
    local outside = gap and T.BorderOutset(width,gap,style) or 0
    outside=math.max(outside,-math.min(panel:GetWidth(),panel:GetHeight())/(2*pixel)+width+1)
    if outside ~= (border.outerPixels or 0) or (outside ~= 0 and border.pixel ~= pixel) then
        border:ClearAllPoints()
        if outside == 0 then border:SetAllPoints(panel)
        else
            local margin = outside*pixel
            border:SetPoint("TOPLEFT", panel, "TOPLEFT", -margin, margin)
            border:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", margin, -margin)
        end
    end
    border.outerPixels = outside
    if ornamented then
        local reach = cornerReach[T.FantasyCornerSize()]*pixel
        -- Illustrated styles carry their symbol in the square clasp. Keep that
        -- symbol readable on the HUD without thickening the straight rails.
        local clasp=reach*(motifRails[style] and .46 or .25)
        if motifRails[style] then reach=reach*1.35 end
        local reachX = math.min(reach, panel:GetWidth()/2 + outside*pixel)
        local reachY = math.min(reach, panel:GetHeight()/2 + outside*pixel)
        if border.stroke ~= stroke or border.reachX ~= reachX or border.reachY ~= reachY
            or border.clasp ~= clasp or border.pixel ~= pixel or border.geometryStyle ~= style then
            sizeFantasy(border.art, reachX, reachY, clasp, stroke, pixel, motifRails[style])
        end
        border.clasp = clasp
        border.stroke, border.reachX, border.reachY, border.pixel, border.geometryStyle = stroke, reachX, reachY, pixel, style
        border:Show()
        return
    end
    local cut = border.simple and 0 or math.min((4+width)*pixel,(panel:GetWidth()+2*outside*pixel)/4,(panel:GetHeight()+2*outside*pixel)/4)
    if border.stroke ~= stroke or border.cut ~= cut or border.pixel ~= pixel or border.geometryStyle ~= border.style then
        local trim = border.simple and 0 or cut - stroke/4
        edge(border.edges[1], border, "TOPLEFT", "TOPRIGHT", trim, 0, stroke, true)
        edge(border.edges[2], border, "TOPRIGHT", "BOTTOMRIGHT", 0, -trim, stroke, false)
        edge(border.edges[3], border, "BOTTOMLEFT", "BOTTOMRIGHT", trim, 0, stroke, true)
        edge(border.edges[4], border, "TOPLEFT", "BOTTOMLEFT", 0, -trim, stroke, false)
        if not border.simple then
            for i, corner in ipairs(corners) do
                bevel(border.facets[i], border, corner, cut, stroke/2, stroke)
                bevel(border.etches[i], border, corner, cut, math.min(cut, stroke+pixel), pixel)
            end
        end
        border.stroke, border.cut, border.pixel, border.geometryStyle = stroke, cut, pixel, border.style
    end
    border:Show()
end
