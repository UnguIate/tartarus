namespace TartarusStickAngle;

// Offline fixtures for the same scan, sample and steering worker used on Windows.
internal static class BridgeDiagnostics
{
    private sealed class Input : XInput
    {
        public volatile bool Physical = true, Replaced, Duplicate;
        public volatile int XboxSlot = -1;
        public int CapabilityReads, StateReads, XboxSightings;
        private readonly object gate = new();
        private PadReport sample;
        public PadReport Sample { set { lock (gate) sample = value; } }

        protected override bool Identity(int slot, out ushort vendor, out ushort product)
        {
            Interlocked.Increment(ref CapabilityReads);
            if ((slot == 0 && Physical && !Replaced) || (slot == 3 && Duplicate))
            {
                vendor = ControllerBridge.TartarusVendor;
                product = ControllerBridge.TartarusProduct;
                return true;
            }
            if (slot == XboxSlot || (slot == 0 && Replaced))
            {
                Interlocked.Increment(ref XboxSightings);
                vendor = 0x045e;
                product = 0x028e;
                return true;
            }
            vendor = product = 0;
            return false;
        }

        protected override bool Read(int slot, out PadReport report)
        {
            Interlocked.Increment(ref StateReads);
            lock (gate) report = sample;
            return slot == 0 && Physical;
        }
    }

    private sealed class Output : IOutputPad
    {
        public int MovementReports, Disposals;
        public volatile bool Fail;
        public void Submit(PadReport report)
        {
            if (Fail) throw new IOException("Fixture output disconnected.");
            if (report.X != 0) Interlocked.Increment(ref MovementReports);
        }
        public void Dispose() => Interlocked.Increment(ref Disposals);
    }

    private static void Require(bool pass, string message)
    {
        if (!pass) throw new InvalidOperationException(message);
    }

    private static void WaitFor(Func<bool> condition, string message) => Require(SpinWait.SpinUntil(condition, 4000), message);

    public static void CheckInput(TextWriter log)
    {
        var input = new Input();
        var slots = new XInput.Devices(-1, -1);
        for (int poll = 0; poll < 250; poll++)
        {
            if (poll % 63 == 0) slots = input.Scan();
            Require(input.ReadTartarus(slots.Tartarus, out var report) && report == default, "Neutral sample was lost.");
        }
        Require(input.StateReads == 250 && input.CapabilityReads == 16, "Neutral input requested unexpected capabilities.");
        var held = new PadReport(0, 0, 1, 0, 0, 0, 0);
        input.Sample = held;
        for (int i = 0; i < 250; i++)
            Require(input.ReadTartarus(0, out var report) && report == held, "Held input was lost.");
        Require(input.CapabilityReads == 266, "Non-neutral input was not identified on every poll.");
        input.Replaced = true;
        Require(!input.ReadTartarus(0, out var rejected) && rejected == default, "Another controller supplied a report.");
        input.XboxSlot = 1;
        Require(input.Scan() == new XInput.Devices(-1, -2), "Ambiguous Xbox devices were accepted.");
        input.Replaced = false;
        input.Duplicate = true;
        Require(input.Scan() == new XInput.Devices(-2, 1), "Ambiguous physical devices were accepted.");
        log.WriteLine("250 steady neutral samples, 16 capability calls across four topology scans. All 250 held samples were identity-checked.");
    }

    public static void CheckWorker(TextWriter log)
    {
        var input = new Input();
        var output = new Output();
        using var bridge = new ControllerBridge(0, input, () => { input.XboxSlot = 1; return output; });
        bridge.SetPreviewVisible(true);
        WaitFor(() => bridge.State.Connected, "Worker did not detect a physical controller.");
        var moving = new PadReport(22000, 0, 0, 0, 0, 0, 0);
        input.Sample = moving;
        bridge.SetSteering(true);
        WaitFor(() => bridge.State.Message.StartsWith("Release"), "Worker attached with a deflected stick.");
        input.Sample = default;
        WaitFor(() => bridge.State.Steering, "Worker did not attach after centering.");
        input.Sample = moving;
        WaitFor(() => Volatile.Read(ref output.MovementReports) > 0, "Movement did not reach output.");
        WaitFor(() => Volatile.Read(ref input.XboxSightings) > 0, "Virtual output was never discovered.");
        input.XboxSlot = 2;
        WaitFor(() => !bridge.SteeringRequested && !bridge.State.Steering && Volatile.Read(ref output.Disposals) == 1,
            "Moving the virtual device to another slot should stop steering.");

        input.XboxSlot = -1;
        input.Physical = false;
        WaitFor(() => !bridge.State.Connected, "An unplugged source still appeared connected.");
        input.Sample = default;
        input.Physical = true;
        WaitFor(() => bridge.State.Connected, "Worker did not recover the source after reconnection.");
        Require(!bridge.SteeringRequested, "Reconnection re-enabled steering automatically.");
        bridge.SetSteering(true);
        WaitFor(() => bridge.State.Steering, "Worker failed to reattach on request.");
        output.Fail = true;
        input.Sample = moving;
        WaitFor(() => !bridge.SteeringRequested && !bridge.State.Steering && Volatile.Read(ref output.Disposals) == 2 &&
            bridge.State.Message == "Fixture output disconnected.", "A failed submit left steering active or hid its error.");
        log.WriteLine("Worker verified centering, steering, slot replacement, unplug, reconnect and driver failure with simulated devices.");
    }

    public static void CheckFile(TextWriter log)
    {
        string directory = Directory.CreateTempSubdirectory("TartarusDeck-angle-").FullName;
        string path = Path.Combine(directory, "forward-angle.txt");
        var settings = new ForwardAngleFile(path);
        try
        {
            Require(settings.Read() == null, "Missing settings produced an angle.");
            settings.Save(-10.9m);
            Require(settings.Read() == -10.9m, "Calibration did not round-trip.");
            using (var held = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
            {
                bool failed = false;
                try { settings.Save(0m); } catch (Exception e) when (e is IOException or UnauthorizedAccessException) { failed = true; }
                Require(failed && settings.Read() == -10.9m, "A failed save changed the previous calibration.");
            }
            Require(Directory.GetFiles(directory).Length == 1, "Failed save leaked its temporary file.");
            settings.Save(0m);
            Require(settings.Read() == 0m, "Retrying the same calibration failed.");
            foreach (string invalid in new[] { "not a number", new string('0', 1024) })
            {
                File.WriteAllText(path, invalid);
                bool rejected = false;
                try { settings.Read(); } catch (InvalidDataException) { rejected = true; }
                Require(rejected, "Invalid calibration file was accepted.");
            }
            log.WriteLine("Calibration file verified missing, round-trip, locked replacement, retry, invalid and oversized inputs.");
        }
        finally
        {
            File.Delete(path);
            Directory.Delete(directory);
        }
    }
}
