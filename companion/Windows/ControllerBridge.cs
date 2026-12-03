using Nefarius.ViGEm.Client;
using Nefarius.ViGEm.Client.Exceptions;
using Nefarius.ViGEm.Client.Targets;
using Nefarius.ViGEm.Client.Targets.Xbox360;

namespace TartarusStickAngle;

internal sealed record BridgeState(bool Connected, bool Steering, Stick Raw, Stick Corrected, string Message);

internal readonly record struct PadReport(short X, short Y, short RightX, short RightY, byte LT, byte RT, ushort Buttons)
{
    private static double Unit(short axis) => axis / (axis < 0 ? 32768.0 : 32767.0);
    public Stick LeftStick => new(Unit(X), Unit(Y));
    public PadReport WithLeftStick(Stick corrected) =>
        this with { X = Rotation.Axis(corrected.X), Y = Rotation.Axis(corrected.Y) };

    public void Send(IXbox360Controller target)
    {
        target.SetAxisValue(Xbox360Axis.LeftThumbX, X);
        target.SetAxisValue(Xbox360Axis.LeftThumbY, Y);
        target.SetAxisValue(Xbox360Axis.RightThumbX, RightX);
        target.SetAxisValue(Xbox360Axis.RightThumbY, RightY);
        target.SetSliderValue(Xbox360Slider.LeftTrigger, LT);
        target.SetSliderValue(Xbox360Slider.RightTrigger, RT);
        target.SetButtonsFull(Buttons);
        target.SubmitReport();
    }
}

internal interface IOutputPad : IDisposable
{
    void Submit(PadReport report);
}

internal sealed class VirtualPad : IOutputPad
{
    // ViGEmBus supplies the ordinary emulated Xbox 360 identity. Never override its USB IDs.
    private readonly ViGEmClient client;
    private readonly IXbox360Controller pad;
    public VirtualPad()
    {
        client = new ViGEmClient();
        try
        {
            pad = client.CreateXbox360Controller();
            pad.AutoSubmitReport = false;
            pad.Connect();
        }
        catch
        {
            // Connect can attach the target before notification registration fails.
            try { pad?.Disconnect(); } catch { /* Preserve the original driver error. */ }
            try { client.Dispose(); } finally { (pad as IDisposable)?.Dispose(); }
            throw;
        }
    }
    public void Submit(PadReport report) => report.Send(pad);
    public void Dispose()
    {
        try { try { Submit(default); } finally { pad.Disconnect(); } }
        finally
        {
            try { client.Dispose(); } finally { (pad as IDisposable)?.Dispose(); }
        }
    }
}

internal sealed class ControllerBridge : IDisposable
{
    internal const ushort TartarusVendor = 0x1532, TartarusProduct = 0x02eb;
    private readonly XInput input;
    private readonly Func<IOutputPad> openOutput;
    private const string AwaitCentre = "Release the stick to connect the corrected controller.";
    private readonly AutoResetEvent wake = new(false);
    private readonly Thread worker;
    private volatile bool stopping, requested, previewVisible;
    private double angle;
    private volatile BridgeState state = new(false, false, default, default, "Looking for your keypad…");
    public BridgeState State => state;
    public bool SteeringRequested => requested;
    public double Angle { get => Volatile.Read(ref angle); set => Volatile.Write(ref angle, value); }

    public ControllerBridge(double initialAngle) : this(initialAngle, new XInput(), () => new VirtualPad()) { }

    internal ControllerBridge(double initialAngle, XInput input, Func<IOutputPad> openOutput)
    {
        this.input = input;
        this.openOutput = openOutput;
        angle = initialAngle;
        worker = new Thread(Run) { IsBackground = true, Name = "Tartarus thumbstick" };
        worker.SetApartmentState(ApartmentState.MTA);
        worker.Start();
    }

    public void SetPreviewVisible(bool visible)
    {
        previewVisible = visible;
        wake.Set();
    }

    public void SetSteering(bool enable)
    {
        requested = enable;
        wake.Set();
    }

    // Before connecting we require an empty standard Xbox identity. Once attached we
    // expect exactly one. A just-connected device gets time to appear in XInput.
    internal static bool AllowsOutput(bool attached, int xboxSlot, long attachedFor) =>
        attached ? xboxSlot >= 0 || (xboxSlot == -1 && attachedFor < 2000) : xboxSlot == -1;

    private void Run()
    {
        IOutputPad? output = null;
        PadReport? last = null;
        long attachedAt = 0, nextScan = 0;
        var devices = new XInput.Devices(-1, -1);
        int observedOutput = -1;
        string message = "";
        double currentAngle = Angle;
        var rotation = new Rotation(currentAngle);
        void Disconnect()
        {
            var old = output;
            output = null;
            last = null;
            observedOutput = -1;
            old?.Dispose();
        }
        try
        {
            while (!stopping)
            {
                if (!previewVisible && !requested && output == null)
                {
                    wake.WaitOne();
                    continue;
                }
                int interval = 250;
                bool present = false;
                try
                {
                    long now = Environment.TickCount64;
                    bool scan = now >= nextScan;
                    if (scan)
                    {
                        nextScan = now + 250;
                        devices = input.Scan();
                    }
                    present = input.ReadTartarus(devices.Tartarus, out var raw);
                    if (!present)
                    {
                        requested = false;
                        Disconnect();
                        message = devices.Tartarus == -2 ? "Connect one Tartarus V2 Pro at a time." : "Waiting for a Tartarus V2 Pro in analogue stick mode.";
                    }
                    else
                    {
                        if (!requested)
                        {
                            if (output != null) { Disconnect(); message = ""; }
                            if (!state.Connected || message == AwaitCentre) message = "";
                        }
                        else if (output == null && raw.LeftStick.Magnitude > .25)
                        {
                            message = AwaitCentre;
                        }
                        else if (scan || output == null)
                        {
                            if (!scan)
                            {
                                // Enabling between scheduled scans must detect a newly attached
                                // controller before we create any virtual output.
                                var latest = input.Scan();
                                if (latest.Tartarus != devices.Tartarus) { nextScan = 0; continue; }
                                devices = latest;
                            }
                            int xbox = devices.Xbox;
                            if (!AllowsOutput(output != null, xbox, now - attachedAt) ||
                                (observedOutput >= 0 && xbox != observedOutput))
                            {
                                requested = false;
                                Disconnect();
                                message = xbox == -1 ? "Windows could not expose the virtual controller. Check the driver and XInput slots."
                                    : "Disconnect other Xbox 360 controllers or emulators, then enable steering again.";
                            }
                            else if (output == null)
                            {
                                output = openOutput();
                                attachedAt = now;
                                message = "";
                            }
                            else if (xbox >= 0) observedOutput = xbox;
                        }
                        interval = output == null ? 32 : 4;
                    }
                    double degrees = Angle;
                    if (currentAngle != degrees) { currentAngle = degrees; rotation = new Rotation(degrees); }
                    var corrected = rotation.Apply(raw.LeftStick);
                    if (output != null)
                    {
                        var report = raw.WithLeftStick(corrected);
                        if (report != last) { output.Submit(report); last = report; }
                    }
                    // Hidden windows only consume connection state. Skip allocating a new UI snapshot
                    // for each movement report while the worker streams unchanged-format output.
                    Publish(present, output != null, previewVisible ? raw.LeftStick : default,
                        previewVisible ? corrected : default, message);
                }
                catch (Exception problem)
                {
                    requested = false;
                    try { Disconnect(); } catch { /* Device may already have disappeared. */ }
                    var cause = problem.GetBaseException();
                    message = cause is VigemBusNotFoundException or VigemBusVersionMismatchException
                        ? "To enable steering, run Companion Setup and select the ViGEmBus driver." : cause.Message;
                    Publish(present, false, default, default, message);
                }
                wake.WaitOne(interval);
            }
        }
        finally { try { Disconnect(); } catch { /* Windows can remove devices during shutdown. */ } }
    }

    private void Publish(bool connected, bool steering, Stick raw, Stick corrected, string message)
    {
        var old = state;
        if (old.Connected != connected || old.Steering != steering || old.Raw != raw || old.Corrected != corrected || old.Message != message)
            state = new(connected, steering, raw, corrected, message);
    }

    public void Dispose()
    {
        stopping = true;
        wake.Set();
        worker.Join();
        wake.Dispose();
    }
}
