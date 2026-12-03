namespace TartarusStickAngle;

internal static class Program
{
    [STAThread]
    private static int Main(string[] args)
    {
        if (args is ["--check-offline", var report]) return Diagnostics.Run(report);
        ApplicationConfiguration.Initialize();
        using var single = new Mutex(true, @"Local\TartarusStickAngle-1532-02EB", out bool first);
        if (!first)
        {
            MessageBox.Show("A Tartarus companion is already running. Open its window or exit the existing companion before starting this one.",
                "Tartarus Deck");
            return 0;
        }
        Application.Run(new MainForm());
        return 0;
    }
}
