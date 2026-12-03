namespace TartarusStickAngle;

internal readonly record struct Stick(double X, double Y)
{
    public double Magnitude => Math.Sqrt(X * X + Y * Y);
    public double Bearing => Math.Atan2(X, Y) * 180 / Math.PI;
}

internal readonly struct Rotation(double degrees)
{
    private readonly double cos = Math.Cos(degrees * Math.PI / 180);
    private readonly double sin = Math.Sin(degrees * Math.PI / 180);

    public Stick Apply(Stick input)
    {
        double x = input.X * cos - input.Y * sin;
        double y = input.X * sin + input.Y * cos;
        // A controller with a square gate can exceed the output square after rotation.
        double scale = Math.Max(1, Math.Max(Math.Abs(x), Math.Abs(y)));
        return new(x / scale, y / scale);
    }

    public static short Axis(double value) =>
        (short)Math.Round(Math.Clamp(value, -1, 1) * (value < 0 ? 32768 : 32767));
}

internal sealed class ForwardCalibration
{
    private bool centered;
    private readonly List<Stick> samples = new();
    public string Prompt => centered ? "Hold the stick in your natural forward direction." : "Let the thumbstick return to center.";

    // Called at the display sample rate. Use unit vectors so grip pressure has no weight.
    public double? Observe(Stick input)
    {
        double length = input.Magnitude;
        if (!centered)
        {
            centered = length < 0.25;
            return null;
        }
        if (length < 0.55)
        {
            samples.Clear();
            return null;
        }
        var direction = new Stick(input.X / length, input.Y / length);
        if (samples.Count > 0 && direction.X * samples[0].X + direction.Y * samples[0].Y < 0.996194698)
            samples.Clear(); // More than five degrees of movement starts a fresh sample.
        samples.Add(direction);
        if (samples.Count < 18) return null;
        return new Stick(samples.Average(p => p.X), samples.Average(p => p.Y)).Bearing;
    }
}
