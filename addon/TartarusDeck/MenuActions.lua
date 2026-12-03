local _, T = ...

-- Binding names come from WoW. These square icons are also available before a menu is loaded.
local groups = {
    {"INV_Misc_Bag_08", "OPENALLBAGS", "TOGGLEBACKPACK", "TOGGLEBAG1", "TOGGLEBAG2", "TOGGLEBAG3", "TOGGLEBAG4", "TOGGLEREAGENTBAG1"},
    {"INV_Chest_Chain_04", "TOGGLECHARACTER0", "TOGGLECHARACTER4"},
    {"INV_Misc_ScrollUnrolled01", "TOGGLEQUESTLOG"},
    {"INV_Misc_Book_09", "TOGGLESPELLBOOK", "TOGGLEPETBOOK", "TOGGLETALENTS", "TOGGLESPECIALIZATION", "TOGGLELEGACYSYSTEM"},
    {"Trade_BlackSmithing", "TOGGLEPROFESSIONBOOK"},
    {"INV_Misc_Map_01", "TOGGLEWORLDMAP", "TOGGLEWORLDMAPSIZE", "TOGGLEMINIMAP", "TOGGLEBATTLEFIELDMINIMAP"},
    {"INV_Misc_GroupLooking", "TOGGLESOCIAL", "TOGGLEFRIENDSTAB", "TOGGLEWHOTAB", "TOGGLECHATTAB", "TOGGLERAIDTAB", "TOGGLELFGPARENT", "TOGGLEGROUPFINDER", "TOGGLEDUNGEONSANDRAIDS"},
    {"INV_Shirt_GuildTabard_01", "TOGGLEGUILDTAB", "TOGGLECHARACTER2"},
    {"INV_Misc_Coin_01", "TOGGLECURRENCY", "TOGGLESTORE"},
    {"Ability_Mount_RidingHorse", "TOGGLECOLLECTIONS", "TOGGLECOLLECTIONSMOUNTJOURNAL"},
    {"INV_Box_PetCarrier_01", "TOGGLECOLLECTIONSPETJOURNAL"},
    {"INV_Misc_Toy_07", "TOGGLECOLLECTIONSTOYBOX"},
    {"INV_Chest_Cloth_04", "TOGGLECOLLECTIONSWARDROBE"},
    {"INV_Misc_Book_11", "TOGGLEENCOUNTERJOURNAL", "TOGGLEACHIEVEMENT"},
    {"INV_BannerPVP_02", "TOGGLEWORLDSTATESCORES", "TOGGLEPVP"},
    {"INV_Misc_Gear_01", "TOGGLEGAMEMENU", "TOGGLECOOLDOWNVIEWERSETTINGS", "TOGGLEHOUSINGDASHBOARD"},
}
local icons, titles, frames, listed = {}, {}, {}, {}
local defaultIcon="Interface\\Icons\\INV_Misc_Gear_01"
for _,group in ipairs(groups) do
    for i=2,#group do icons[group[i]]="Interface\\Icons\\"..group[1] end
end
T.thumbDefaults={"OPENALLBAGS","TOGGLECHARACTER0","TOGGLEQUESTLOG"}
local familiar={OPENALLBAGS="Bags",TOGGLECHARACTER0="Character",TOGGLEQUESTLOG="Quest Log"}
local microBindings={
    CharacterMicroButton="TOGGLECHARACTER0", QuestLogMicroButton="TOGGLEQUESTLOG",
    ProfessionMicroButton="TOGGLEPROFESSIONBOOK", SpellbookMicroButton="TOGGLESPELLBOOK",
    TalentMicroButton="TOGGLETALENTS", AchievementMicroButton="TOGGLEACHIEVEMENT",
    GuildMicroButton="TOGGLEGUILDTAB", LFDMicroButton="TOGGLELFGPARENT",
    CollectionsMicroButton="TOGGLECOLLECTIONS", EJMicroButton="TOGGLEENCOUNTERJOURNAL",
    MainMenuMicroButton="TOGGLEGAMEMENU", HousingMicroButton="TOGGLEHOUSINGDASHBOARD",
}

-- Common Game Menu pages that have no separate WoW keybinding.
local pages={
    SETTINGS={label=GAMEMENU_OPTIONS or "Settings",icon="INV_Misc_Gear_01",
        available=function() return SettingsPanel and SettingsPanel.Open end,open=function() SettingsPanel:Open() end},
    KEYBINDINGS={label=KEY_BINDINGS or "Key Bindings",icon="INV_Misc_Key_03",
        available=function() return Settings and Settings.OpenToCategory and Settings.KEYBINDINGS_CATEGORY_ID end,
        open=function() Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID) end},
    MACROS={label=MACROS or "Macros",icon="INV_Misc_Book_09",
        available=function() return ShowMacroFrame and not (C_GameRules and C_GameRules.IsGameRuleActive(Enum.GameRule.MacrosDisabled)) end,
        open=function() if not DISALLOW_FRAME_TOGGLING then ShowMacroFrame() end end},
    SUPPORT={label=GAMEMENU_SUPPORT or "Support",icon="INV_Misc_QuestionMark",
        available=function() return ToggleHelpFrame end,open=function() ToggleHelpFrame(G_GameMenuFrameContextKey) end},
    WHATSNEW={label=GAMEMENU_NEW_BUTTON or "What's New",icon="INV_Misc_Book_11",
        available=function() return C_SplashScreen and GameRulesUtil and GameRulesUtil.ShouldShowSplashScreen() end,
        open=function() C_SplashScreen.RequestLatestSplashScreen(true) end},
    ADDONS={label=ADDONS or "AddOns",icon="INV_Misc_Gear_01",
        available=function() return AddonList and (not GameRulesUtil or GameRulesUtil.ShouldShowAddOns())
            and not (C_AddOns and C_AddOns.GetScriptsDisallowedForBeta and C_AddOns.GetScriptsDisallowedForBeta()) end,
        open=function() ShowUIPanel(AddonList) end},
    EDITMODE={label=HUD_EDIT_MODE_MENU or "Edit Mode",icon="Trade_Engineering",
        available=function() return EditModeManagerFrame and EditModeManagerFrame.CanEnterEditMode end,
        open=function() if EditModeManagerFrame:CanEnterEditMode() then ShowUIPanel(EditModeManagerFrame) end end},
}
for id,page in pairs(pages) do
    local command="TARTARUSDECK_MENU_"..id
    icons[command]="Interface\\Icons\\"..page.icon
    _G["BINDING_NAME_"..command]=page.label
end
function TartarusDeck_OpenGamePanel(id)
    local page=pages[id]
    if page and page.available() and not (Kiosk and Kiosk.IsEnabled()) then page.open() end
end

function T.MenuIcon(command, fallback)
    return icons[command] or ((listed[command] or fallback) and defaultIcon)
end

-- A menu exposed under an unrelated add-on binding category can have no native artwork.
function T.ExtraThumbMenu(id,p,key,layer,command)
    local extras = T.SpecThumbExtras(id, p)
    return command and extras and extras[layer.."/"..key]==command
end

function T.MenuTitle(command)
    return familiar[command] or titles[command] or _G["BINDING_NAME_"..command] or command
end

function T.MenuFrame(command)
    return frames[command]
end

function T.RefreshMenuCatalog()
    listed,titles,frames={},{},{}
    local registered={}
    if GetNumBindings and GetBinding then
        for i=1,GetNumBindings() do
            local command,category=GetBinding(i)
            if command then
                registered[command]=true
                if icons[command] or category=="BINDING_HEADER_INTERFACE" or (category and category==BINDING_HEADER_INTERFACE) then
                    listed[command]=true
                end
            end
        end
    end
    -- Include actual micro-menu buttons even when this version has no named binding for one.
    if MicroMenu and MicroMenu.GetChildren then
        for _,button in ipairs({MicroMenu:GetChildren()}) do
            local name=not button:IsForbidden() and button:GetName()
            if name and button.layoutIndex and button:IsObjectType("Button") then
                local command=microBindings[name]
                if not registered[command] then command="CLICK "..name..":LeftButton" end
                frames[command],listed[command]=button,true
                -- Forever registers Group Finder under its own binding name.
                -- Existing saved micro-button clicks still use the same frame.
                if name=="LFDMicroButton" and registered.TOGGLEGROUPFINDER then
                    frames.TOGGLEGROUPFINDER=button
                end
                if not _G["BINDING_NAME_"..command] then
                    local label=button.tooltipText or name:gsub("MicroButton$",""):gsub("(%l)(%u)","%1 %2")
                    titles[command]=(label:match("^[^\n]+") or name):gsub("%s*%([^()]*%)$","")
                end
            end
        end
    end
    for id,page in pairs(pages) do
        local command="TARTARUSDECK_MENU_"..id
        if page.available() then listed[command]=true
        else listed[command],registered[command]=nil,nil end
    end
    return registered
end

function T.MenuChoices(includeAll)
    local registered=T.RefreshMenuCatalog()
    local items,seen={},{}
    local function add(command)
        if seen[command] then return end
        local title=T.MenuTitle(command)
        local native=_G["BINDING_NAME_"..command] or ""
        items[#items+1]={command=command,label=title,search=(title.." "..native.." "..command):lower()}
        seen[command]=true
    end
    for _,command in ipairs(T.thumbDefaults) do if registered[command] then add(command) end end
    local commands={}
    for command in pairs(listed) do commands[#commands+1]=command end
    if includeAll then
        for command in pairs(registered) do
            if not listed[command] and not command:match("^HEADER") then commands[#commands+1]=command end
        end
    end
    table.sort(commands,function(a,b)
        local left,right=T.MenuTitle(a),T.MenuTitle(b)
        if left==right then return a<b end
        return left<right
    end)
    for _,command in ipairs(commands) do add(command) end
    return items
end
