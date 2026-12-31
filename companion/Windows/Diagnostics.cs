using System.Runtime.InteropServices;

namespace TartarusStickAngle;

internal static class Diagnostics
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern nint GetModuleHandle(string? moduleName);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern nint FindResource(nint module, nint name, nint type);
    [DllImport("kernel32.dll")] private static extern nint LoadResource(nint module, nint resource);
    [DllImport("kernel32.dll")] private static extern nint LockResource(nint resource);
    [DllImport("kernel32.dll")] private static extern uint SizeofResource(nint module, nint resource);

    private static void CheckAppIcons()
    {
        // Verify the actual native Windows icon group. ExtractIcon alone would also
        // succeed when Windows silently resampled a single low-resolution frame.
        var module = GetModuleHandle(null);
        var group = FindResource(module, 32512, 14); // apphost group, RT_GROUP_ICON
        var data = group == 0 ? 0 : LockResource(LoadResource(module, group));
        if (data == 0) throw new Exception("The executable is missing its Windows icon group.");
        int count = Marshal.ReadInt16(data, 4);
        int[] sizes = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256];
        if (count != sizes.Length || SizeofResource(module, group) < 6 + 14 * count)
            throw new Exception("The executable has an incomplete Windows icon directory.");
        var found = new HashSet<int>();
        for (int i = 0; i < count; i++)
        {
            int header = 6 + i * 14;
            int side = Marshal.ReadByte(data, header);
            if (side != Marshal.ReadByte(data, header + 1) || !found.Add(side == 0 ? 256 : side))
                throw new Exception("Invalid or repeated native icon size.");
            int iconId = (ushort)Marshal.ReadInt16(data, header + 12);
            var iconData = FindResource(module, iconId, 3); // RT_ICON
            if (iconData == 0 || SizeofResource(module, iconData) != Marshal.ReadInt32(data, header + 8))
                throw new Exception("The executable has a missing icon frame.");
        }
        if (!found.SetEquals(sizes)) throw new Exception("The native icon sizes differ.");
        foreach (int side in sizes)
        {
            using var art = MainForm.LoadArt(side) ?? throw new Exception("Windows could not load the companion icon.");
            using var bmp = art.ToBitmap();
            bool gold = false, mint = false;
            for (int y = 0; y < bmp.Height; y++)
            for (int x = 0; x < bmp.Width; x++)
            {
                var c = bmp.GetPixel(x, y);
                if (c.A < 192) continue;
                gold |= c.R > 190 && c.G > 130 && c.R > c.B + 50;
                mint |= c.G > 150 && c.G > c.R + 40 && c.B > 110;
            }
            if (art.Width != side || art.Height != side || !gold || !mint || bmp.GetPixel(0, 0).A >= 100)
                throw new Exception($"Wrong artwork at {side} pixels.");
        }
    }

    public static int Run(string report)
    {
        using var log = File.CreateText(report);
        try
        {
            CheckAppIcons();
            log.WriteLine("All 10 native Windows icon dimensions, resources and gold/teal silhouettes passed.");
            WowShortcut.CheckOffline();
            log.WriteLine("WoW Forever Alt+F4 routing, modifier, focus, repeat and release checks passed without installing a hook or sending keys.");
            int cases = 0;
            foreach (int angle in new[] { -180, -90, -30, 0, 30, 90, 180 })
            foreach (double magnitude in new[] { 0, .03, .25, .5, .9, 1 })
            for (int i = 0; i < 360; i += 5)
            {
                double bearing = i * Math.PI / 180;
                var input = new Stick(magnitude * Math.Sin(bearing), magnitude * Math.Cos(bearing));
                var corrected = new Rotation(angle).Apply(input);
                double expected = (i - angle) * Math.PI / 180;
                if (Math.Abs(corrected.X - magnitude * Math.Sin(expected)) > 1e-10 ||
                    Math.Abs(corrected.Y - magnitude * Math.Cos(expected)) > 1e-10)
                    throw new Exception("Unexpected analogue direction or magnitude.");
                cases++;
            }
            foreach (int sign in new[] {-1, 1})
            {
                var calibration = new ForwardCalibration();
                var input = new Stick(sign * .5, Math.Sqrt(.75));
                if (calibration.Observe(input) != null) throw new Exception("Calibration started before centre.");
                calibration.Observe(default);
                double? measured = null;
                for (int i=0; i<18; i++) measured = calibration.Observe(input);
                if (measured == null || Math.Abs(measured.Value-sign*30) > 1e-6) throw new Exception("Forward capture failed.");
            }
            if (Rotation.Axis(-1) != short.MinValue || Rotation.Axis(1) != short.MaxValue) throw new Exception("Incorrect axis endpoints.");
            var source = new PadReport(12, 34, 55, -66, 32, 64, 0x1000);
            if (source.WithLeftStick(new(-1,1)) != (source with { X = short.MinValue, Y = short.MaxValue }))
                throw new Exception("Non-movement controls changed.");
            foreach ((bool connected, int slot, long elapsed, bool allowed) in new[] {
                (false,-1,0L,true),(false,0,0L,false),(false,-2,0L,false),
                (true,-1,500L,true),(true,-1,2000L,false),(true,1,3000L,true),(true,-2,100L,false)})
                if (ControllerBridge.AllowsOutput(connected, slot, elapsed) != allowed) throw new Exception("Unexpected controller pairing eligibility.");
            log.WriteLine($"{cases} direction and magnitude cases passed; forward capture, pass-through, axis endpoints and 7 attachment guards passed.");
            BridgeDiagnostics.CheckInput(log);
            BridgeDiagnostics.CheckWorker(log);
            BridgeDiagnostics.CheckFile(log);
            return 0;
        }
        catch (Exception e) { log.WriteLine(e.Message); return 1; }
    }
}
