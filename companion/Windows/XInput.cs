using System.Runtime.InteropServices;

namespace TartarusStickAngle;

internal static class XInput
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

    internal static bool Matches(int slot, ushort vendor, ushort product) =>
        slot is >= 0 and < 4 && GetExtendedCapabilities(1, (uint)slot, 0, out var caps) == 0 &&
        caps.Vendor == vendor && caps.Product == product;

    internal static int Find(ushort vendor, ushort product)
    {
        int result = -1;
        for (int i = 0; i < 4; i++)
        {
            if (!Matches(i, vendor, product)) continue;
            if (result >= 0) return -2; // Ambiguous hardware.
            result = i;
        }
        return result;
    }

    internal static bool Read(int slot, out PadReport report)
    {
        report = default;
        if (slot is < 0 or >= 4 || XInputGetState((uint)slot, out var s) != 0) return false;
        report = new(s.LeftX, s.LeftY, s.RightX, s.RightY, s.LeftTrigger, s.RightTrigger, s.Buttons);
        return true;
    }
}
