local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
EditModeManagerFrame=CreateFrame("Frame",nil,UIParent)
C_ActionBar.GetActionTexture=function(slot) if slot==1 then return 132333 end end
for _,id in ipairs({"sweetie","dpad"}) do
    assert(T.Select(id,true))
    local p=T.db[id]
    p.separatePadLayers=true
    for _,layer in ipairs(T.padModifiers) do
        p.padLayers[layer]=true
        p.binds[layer].Up="ACTIONBUTTON1"
    end
    for _,ways in ipairs({8,4}) do
        assert(T.SetPadWays(p,ways))
        T.Refresh(); T.PaintBars()
        local pad=TartarusDeckNativePad
        assert(pad:IsVisible())
        for _,layer in ipairs(T.padModifiers) do
            local group=_G["TartarusDeckNativePad"..layer]
            assert(group:IsVisible())
            for i=1,ways do
                local button=group.stock.mirrors[i]
                assert(button:IsVisible() and not button.background:IsShown())
                assert(button.tartarusBezel:IsShown() and button.cooldown)
                if button.key=="Up" then assert(button.icon.texture==132333) end
            end
            if ways==4 then assert(not group.stock.mirrors[5]:IsShown()) end
        end
        T.editingBlizzard=true; T.Refresh()
        for _,layer in ipairs(T.padModifiers) do
            local group=_G["TartarusDeckPreviewNativePad"..layer]
            assert(group and group:IsVisible() and group.used==ways)
            for i=1,ways do assert(not group.cells[i].background:IsShown()) end
        end
        T.editingBlizzard=false; T.CloseEditPreviews(); T.Refresh()
    end
end
print("All modifier D-pads have transparent empty slots and retain their icon, bezel and cooldown in both digital presets.")

