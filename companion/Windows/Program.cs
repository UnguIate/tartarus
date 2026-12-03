using System.Diagnostics;
using System.Runtime.InteropServices;

namespace TartarusStickAngle;

internal static class Program
{
    private const string ActivateEvent = @"Local\TartarusDeckCompanion-Open-1";
    [DllImport("user32.dll")] private static extern bool AllowSetForegroundWindow(int processId);

    private static bool OpenExisting()
    {
        for (int attempt = 0; attempt < 4; attempt++)
        {
            if (EventWaitHandle.TryOpenExisting(ActivateEvent, out var signal))
            {
                using (signal)
                using (var current = Process.GetCurrentProcess())
                {
                    foreach (var candidate in Process.GetProcessesByName(current.ProcessName))
                    {
                        using (candidate)
                        {
                            try
                            {
                                if (candidate.Id != current.Id && candidate.SessionId == current.SessionId)
                                    AllowSetForegroundWindow(candidate.Id);
                            }
                            catch (InvalidOperationException) { /* Concurrent exit. */ }
                        }
                    }
                    signal.Set();
                    return true;
                }
            }
            Thread.Sleep(35);
        }
        return false;
    }

    [STAThread]
    private static int Main(string[] args)
    {
        ApplicationConfiguration.Initialize();
        if (args is ["--check-offline", var report]) return Diagnostics.Run(report);
        using var single = new Mutex(true, @"Local\TartarusStickAngle-1532-02EB", out bool first);
        if (!first)
        {
            if (!OpenExisting())
                MessageBox.Show("Another Tartarus helper is already running. Open its window or exit that helper first.", "Tartarus Deck");
            return 0;
        }
        using var signal = new EventWaitHandle(false, EventResetMode.AutoReset, ActivateEvent);
        using var form = new MainForm();
        _ = form.Handle;
        var listener = ThreadPool.RegisterWaitForSingleObject(signal, (_, _) =>
        {
            try { form.BeginInvoke((Action)form.OpenSettings); }
            catch (InvalidOperationException) { /* The window closed before the request arrived. */ }
        }, null, Timeout.Infinite, false);
        try { Application.Run(form); }
        finally { listener.Unregister(null); }
        return 0;
    }
}
