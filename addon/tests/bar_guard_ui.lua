local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local group,saved,auto="Primary",false,false
local calls={}
function T.BarGuardStatus()
    return group.." · "..(saved and "43 saved" or "No backup").." · Auto "..(auto and "on" or "off"),saved,auto
end
function T.BarGuardCommand(cmd)
    calls[#calls+1]=cmd
    if cmd=="save" then saved=true end
    if cmd=="on" or cmd=="off" then auto=cmd=="on" end
    return "Result of "..cmd
end

local menu
local function node()
    local t={}
    function t:CreateTitle(text) self.title=text end
    function t:CreateButton(text,run)
        self[text]=run or node()
        return self[text]
    end
    return t
end
MenuUtil={CreateContextMenu=function(owner,build) menu=node(); build(owner,menu) end}
T.OpenPanels(); scene:Click("Layouts")
local lib=TartarusDeckEditor.library
local function open()
    scene:Click("Protect action bars  ·  "..T.BarGuardStatus())
    assert(menu.title==T.BarGuardStatus())
    return menu
end

-- A backup works without any named layouts. Replacement requires a second choice.
assert(not lib.selected and not open()["Update saved bars"])
menu["Save current bars"]()
assert(not open()["Save current bars"] and lib.feedback:GetText()=="Result of save")
menu["Turn on automatic restore"]()
open()["Check for missing actions"]()
open()["Restore missing actions"]()
open()["Turn off automatic restore"]()
local update=open()["Update saved bars"]
assert(type(update)=="table" and #calls==5)
update["Replace with current bars"]()
assert(table.concat(calls,",")=="save,on,check,restore,off,replace")

local stale=open()["Update saved bars"]["Replace with current bars"]
group="Secondary"
stale()
assert(#calls==6 and lib.feedback:GetText():find("changed"))
local restore=open()["Restore missing actions"]
InCombatLockdown=function() return true end
restore()
lib:Update()
assert(#calls==6 and not lib.barGuard.enabled)
InCombatLockdown=function() return false end
scene:Click("Panels")
restore()
assert(#calls==6)
print("Per-spec action bar controls, confirmation and stale menu protections passed.")
