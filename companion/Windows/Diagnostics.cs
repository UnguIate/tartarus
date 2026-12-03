namespace TartarusStickAngle;

internal static class Diagnostics
{
    public static int Run(string report)
    {
        using var log = File.CreateText(report);
        try
        {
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
            return 0;
        }
        catch (Exception e) { log.WriteLine(e.Message); return 1; }
    }
}
