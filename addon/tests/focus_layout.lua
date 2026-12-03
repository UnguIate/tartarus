-- Run from wow-tartarus-deck with Lua 5.1.
local T, combat = {}, false
function InCombatLockdown() return combat end
for _, file in ipairs({"Layout","Zones","FocusLayout"}) do
    assert(loadfile("TartarusDeck/"..file..".lua"))("TartarusDeck", T)
end
local function panel(x,y,scale)
    return {layoutX=x, layoutY=y, zoom=scale, IsVisible=function() return true end}
end
local function near(a,b) assert(math.abs(a-b)<0.0001, ("%f != %f"):format(a,b)) end
local row={Shift=panel(-760,0,1), Base=panel(-560,0,2.5), Ctrl=panel(-70,0,.75), Alt=panel(105,0,1.25)}
T.db={wow={pad=true}}; T.char={layout="native", dynamic={mode="split", static="Alt"}, bars=true, active="wow",clusterLayout={}}
T.Refresh=function() end
local saved=T.char.clusterLayout
saved.NativeFocusCenter={x=87,y=20,scale=2}
saved.NativeDynamic={x=120,y=7,scale=1.4}
saved.NativeMouse={x=550,y=-340,scale=1}
for k,p in pairs(row) do _G["TartarusDeckNative"..k]=p end
TartarusDeckNativePad=panel(250,-120,0.95)
assert(T.CopyArrangement():find("Focus"))
near(saved.NativeDynamic.x,row.Base.layoutX); near(saved.NativeDynamic.scale,2.5)
near(saved.NativeStatic.scale,row.Alt.zoom); near(saved.NativeDynamicPad.scale,.95)
near(saved.NativeFocusCenter.x,87); near(saved.NativeMouse.x,550)
assert(T.CopyArrangement():find("already match"))
saved.NativeStatic.x=580 -- A later independent move survives Undo.
assert(T.UndoArrangementCopy():find("Kept panels"))
near(saved.NativeStatic.x,580); near(saved.NativeDynamic.x,120)
assert(not saved.NativeDynamicPad)
T.char.layout="dynamic"
TartarusDeckNativeDynamic=row.Base; TartarusDeckNativeStatic=row.Alt
TartarusDeckNativeDynamicPad=panel(40,-20,1.15)
assert(T.CopyArrangement():find("Native zones"))
near(saved.NativeBase.scale,2.5); near(saved.NativePad.x,40)
assert(saved.NativePadShift==nil and saved.NativeBase~=saved.NativeDynamic)
T.UndoArrangementCopy()
TartarusDeckNativeStatic=nil
assert(T.CopyArrangement():find("Show the source") and not saved.NativeBase and not T.char.arrangementUndo)
combat=true
assert(T.CopyArrangement():find("after combat") and not saved.NativeBase)
print("Focus and Native arrangement copying, independent edits and undo passed.")
