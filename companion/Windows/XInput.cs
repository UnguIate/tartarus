using System.Runtime.InteropServices;

namespace TartarusStickAngle;

internal class XInput
{
    [StructLayout(LayoutKind.Sequential)]
    private struct State
    {
        public uint Packet;
        public ushort Buttons;
        public byte LeftTrigger, RightTrigger;
        public short LeftX, LeftY, RightX, RightY;
    }

    [StructLayout(LayoutKind.Explicit, Size = 32)]
    private struct ExtendedCapabilities
    {
        [FieldOffset(20)] public ushort Vendor;
        [FieldOffset(22)] public ushort Product;
    }

    [DllImport("xinput1_4.dll", ExactSpelling = true)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern uint XInputGetState(uint slot, out State state);

    // XInput 1.4's read-only extended capabilities export is also used by SDL
    // to identify the vendor and product belonging to a particular user slot.
    [DllImport("xinput1_4.dll", EntryPoint = "#108", ExactSpelling = true)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern uint GetExtendedCapabilities(uint reserved, uint slot, uint flags, out ExtendedCapabilities capabilities);

    internal readonly record struct Devices(int Tartarus, int Xbox);
    private const ushort XboxVendor = 0x045e, XboxProduct = 0x028e;

    protected virtual bool Identity(int slot, out ushort vendor, out ushort product)
    {
        bool ok = GetExtendedCapabilities(1, (uint)slot, 0, out var caps) == 0;
        vendor = caps.Vendor;
        product = caps.Product;
        return ok;
    }

    // Lookup both devices in a single scan, marking duplicate identities as ambiguous.
    internal Devices Scan()
    {
        int source = -1, xbox = -1;
        for (int slot = 0; slot < 4; slot++)
        {
            if (!Identity(slot, out var vendor, out var product)) continue;
            if (vendor == ControllerBridge.TartarusVendor && product == ControllerBridge.TartarusProduct)
                source = source == -1 ? slot : -2;
            if (vendor == XboxVendor && product == XboxProduct)
                xbox = xbox == -1 ? slot : -2;
        }
        return new(source, xbox);
    }

    internal bool ReadTartarus(int slot, out PadReport report)
    {
        report = default;
        if (slot is < 0 or >= 4 || !Read(slot, out var sample)) return false;
        // A completely neutral report cannot steer or press anything. Verify the
        // identity of every non-neutral sample after reading it, including held keys.
        if (sample != default && (!Identity(slot, out var vendor, out var product) ||
            vendor != ControllerBridge.TartarusVendor || product != ControllerBridge.TartarusProduct))
            return false;
        report = sample;
        return true;
    }

    protected virtual bool Read(int slot, out PadReport report)
    {
        report = default;
        if (slot is < 0 or >= 4 || XInputGetState((uint)slot, out var s) != 0) return false;
        report = new(s.LeftX, s.LeftY, s.RightX, s.RightY, s.LeftTrigger, s.RightTrigger, s.Buttons);
        return true;
    }
}
