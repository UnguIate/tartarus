using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace TartarusStickAngle;

// A single, opt-in shortcut. The form only starts this worker while WoW Forever
// is running. Recheck the foreground game at key-down, independently of polling.
internal sealed class WowShortcut : IDisposable
{
    private const int F4 = 0x73, Six = 0x36, AltDown = 0x20, KeyUp = 0x80;
    private const uint KeyScan = 0x08, Release = 0x02, Quit = 0x12;
    private readonly Thread thread;
    private readonly HookProc callback;
    private volatile uint threadId;
    private volatile bool stopping;
    private volatile string? problem;
    private bool captured;

    internal string? Problem => problem;

    internal static bool ReadOptIn(string path)
    {
        var file = new FileInfo(path);
        return file.Exists && file.Length == 2 && File.ReadAllText(path) == "on";
    }

    internal static void SaveOptIn(string path, bool enabled)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        File.WriteAllText(path, enabled ? "on" : "off");
    }

    // Match the game folder, not a particular install drive or window title.
    private static bool IsGamePath(string? path) =>
        path != null && path.EndsWith(@"\_forever_\Wow.exe", StringComparison.OrdinalIgnoreCase);

    private static bool IsGameProcess(Process process)
    {
        try { return IsGamePath(process.MainModule?.FileName); }
        catch (Exception e) when (e is Win32Exception or InvalidOperationException or NotSupportedException)
        {
            return false; // Another session, access denied or the game exited.
        }
    }

    internal static bool GameRunning()
    {
        var games = Process.GetProcessesByName("Wow");
        try { return games.Any(IsGameProcess); }
        finally { foreach (var game in games) game.Dispose(); }
    }

    private static nint ForegroundGame()
    {
        var window = GetForegroundWindow();
        if (window == 0 || GetWindowThreadProcessId(window, out int id) == 0) return 0;
        try
        {
            using var process = Process.GetProcessById(id);
            return IsGameProcess(process) ? window : 0;
        }
        catch (ArgumentException) { return 0; } // Foreground process exited.
    }

    // INPUT on Windows x64 contains an eight-byte-aligned union, sized for
    // MOUSEINPUT. Only the KEYBDINPUT scan and flags are needed for top-row 6.
    [StructLayout(LayoutKind.Explicit, Size = 40)]
    private struct Input
    {
        [FieldOffset(0)] public uint Type;
        [FieldOffset(10)] public ushort Scan;
        [FieldOffset(12)] public uint Flags;
        public static Input SixKey(bool up) => new() { Type = 1, Scan = 0x07, Flags = KeyScan | (up ? Release : 0) };
    }

    private static readonly Input[] tap = [Input.SixKey(false), Input.SixKey(true)];
    private static readonly Input[] release = [Input.SixKey(true)];
    private delegate nint HookProc(int code, nuint message, nint data);
    [DllImport("user32.dll", SetLastError = true)] private static extern nint SetWindowsHookExW(int kind, HookProc fn, nint module, uint tid);
    [DllImport("user32.dll")] private static extern bool UnhookWindowsHookEx(nint hook);
    [DllImport("user32.dll")] private static extern nint CallNextHookEx(nint hook, int code, nuint message, nint data);
    [DllImport("user32.dll")] private static extern uint SendInput(uint count, [In] Input[] input, int size);
    [DllImport("user32.dll")] private static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] private static extern nint GetForegroundWindow();
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(nint hwnd, out int pid);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern nint GetModuleHandleW(string? module);
    [DllImport("kernel32.dll")] private static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] private static extern bool PostThreadMessageW(uint tid, uint message, nuint wParam, nint lParam);
    [StructLayout(LayoutKind.Sequential, Size = 48)] private struct NativeMessage { }
    [DllImport("user32.dll")] private static extern bool PeekMessageW(out NativeMessage msg, nint window, uint min, uint max, uint remove);
    [DllImport("user32.dll", SetLastError = true)] private static extern int GetMessageW(out NativeMessage msg, nint window, uint min, uint max);

    internal WowShortcut()
    {
        callback = Handle;
        thread = new Thread(Pump) { IsBackground = true, Name = "WoW shortcut" };
        thread.Start();
    }

    // A dedicated message queue keeps rendering and controller work out of the hook.
    private void Pump()
    {
        PeekMessageW(out _, 0, 0, 0, 0);
        threadId = GetCurrentThreadId();
        nint hook = SetWindowsHookExW(13, callback, GetModuleHandleW(null), 0); // WH_KEYBOARD_LL
        try
        {
            if (hook == 0)
            {
                problem = $"WoW shortcut unavailable (Windows error {Marshal.GetLastWin32Error()}).";
                return;
            }
            while (!stopping && GetMessageW(out _, 0, 0, 0) > 0) { }
            if (!stopping) problem = "WoW shortcut stopped. Turn it off and back on to retry.";
        }
        finally
        {
            threadId = 0;
            if (hook != 0) UnhookWindowsHookEx(hook);
            GC.KeepAlive(callback);
        }
    }

    private nint Handle(int code, nuint message, nint data)
    {
        // Pass everything except F4 straight through, including our own 6.
        if (code == 0 && !stopping && Marshal.ReadInt32(data) == F4)
        {
            try
            {
                int flags = Marshal.ReadInt32(data, 8);
                if (Route(ref captured, flags, ForegroundGame, GetForegroundWindow,
                    key => GetAsyncKeyState(key) < 0, SendTap)) return 1;
            }
            catch (Exception)
            {
                // Never unwind a managed exception into Windows.
                problem = "WoW shortcut failed. Check the companion before using Alt+F4.";
                if (captured) return 1;
            }
        }
        return CallNextHookEx(0, code, message, data);
    }

    private static bool Route(ref bool held, int flags, Func<nint> game, Func<nint> foreground,
        Func<int, bool> down, Action send)
    {
        if (held)
        {
            if ((flags & KeyUp) != 0) held = false;
            return true; // Ignore repeat and the matching release even if focus changed.
        }
        if ((flags & (AltDown | KeyUp)) != AltDown) return false;
        if (down(0x10) || down(0x11) || down(0x5B) || down(0x5C)) return false; // Shift, Ctrl, Win
        nint target = game();
        if (target == 0) return false;
        held = true;
        if (!down(Six) && target == foreground()) send();
        return true; // Never fall back to closing the game if remapping failed.
    }

    private void SendTap()
    {
        // Physical Alt stays down. Send one complete 6 tap even for key-up bindings.
        bool ok = Submit(inputs => SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<Input>()));
        problem = ok ? null : "Windows could not send Alt+6. Check that WoW and the companion run at the same privilege level.";
    }

    private static bool Submit(Func<Input[], uint> send)
    {
        uint sent = send(tap);
        if (sent == 1) send(release); // A partial send must not leave 6 held.
        return sent == 2;
    }

    public void Dispose()
    {
        stopping = true;
        uint id = threadId;
        if (id != 0) PostThreadMessageW(id, Quit, 0, 0);
        thread.Join(1000);
    }

    // The checks use synthetic state and delegates. No Win32 hooks or real key events.
    internal static void CheckOffline()
    {
        string directory = Directory.CreateTempSubdirectory("TartarusDeck-shortcut-").FullName;
        string path = Path.Combine(directory, "wow-alt6.txt");
        try
        {
            if (ReadOptIn(path)) throw new Exception("Shortcut enabled by default.");
            SaveOptIn(path, true);
            if (!ReadOptIn(path)) throw new Exception("Shortcut setting did not persist.");
            SaveOptIn(path, false);
            if (ReadOptIn(path)) throw new Exception("Shortcut did not turn off.");
            File.WriteAllText(path, "unknown");
            if (ReadOptIn(path)) throw new Exception("Invalid shortcut setting enabled remapping.");
        }
        finally
        {
            File.Delete(path);
            Directory.Delete(directory);
        }

        if (!IsGamePath(@"D:\Games\_Forever_\Wow.exe") || IsGamePath(null) ||
            IsGamePath(@"D:\Games\_retail_\Wow.exe") || IsGamePath(@"D:\Games\_forever_\Wow.exe.bak"))
            throw new Exception("Unexpected game window match.");

        bool held = false;
        int taps = 0;
        bool F4Event(int flags, int hwnd = 9, int focus = 9, int modifier = 0) =>
            Route(ref held, flags, () => hwnd, () => focus, k => k == modifier, () => taps++);

        if (F4Event(0) || F4Event(KeyUp) || F4Event(AltDown, 0) || F4Event(AltDown | KeyUp))
            throw new Exception("Unrelated F4 event intercepted.");
        foreach (int mod in new[] { 0x10, 0x11, 0x5B, 0x5C })
            if (F4Event(AltDown, modifier:mod)) throw new Exception("Extra modifier intercepted.");
        if (!F4Event(AltDown) || !F4Event(AltDown) || !F4Event(0, 0) || !F4Event(KeyUp, 0) ||
            held || taps != 1 || F4Event(AltDown, 0))
            throw new Exception("WoW Alt+F4 repeat, release or focus transfer failed.");
        if (!F4Event(AltDown, focus:3) || !F4Event(KeyUp) ||
            !F4Event(AltDown, modifier:Six) || !F4Event(KeyUp) || taps != 1)
            throw new Exception("Unsafe output after focus change or simultaneous 6.");
        if (!F4Event(AltDown | 0x10) || !F4Event(AltDown | KeyUp) || taps != 2 || held)
            throw new Exception("Virtual key event or second press failed.");
        if (Marshal.SizeOf<Input>() != 40 || Marshal.SizeOf<NativeMessage>() != 48 ||
            tap.Length != 2 || tap[0].Type != 1 || tap[1].Type != 1 ||
            tap[0].Scan != 7 || tap[1].Scan != 7 || tap[0].Flags != 8 || tap[1].Flags != 10)
            throw new Exception("Unexpected Win64 keyboard packet.");
        var calls = new List<int>();
        if (Submit(x => { calls.Add(x.Length); return 1; }) || !calls.SequenceEqual([2,1]) ||
            Submit(_ => 0) || !Submit(_ => 2))
            throw new Exception("Partial-send release handling failed.");
    }
}
