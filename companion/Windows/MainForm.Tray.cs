using System.Runtime.InteropServices;

namespace TartarusStickAngle;

internal sealed partial class MainForm
{
    private readonly NotifyIcon tray = new();
    private readonly ContextMenuStrip trayMenu = new();
    private Icon? trayArt, windowArt;
    private bool exiting, resourcesDisposed;
    private FormWindowState restoreState = FormWindowState.Normal;

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern nint FindWindow(string className, string? windowName);
    [DllImport("user32.dll")] private static extern uint GetDpiForWindow(nint hwnd);
    [DllImport("user32.dll")] private static extern int GetSystemMetricsForDpi(int index, uint dpi);

    internal static Icon? LoadArt(int size) => Icon.ExtractIcon(Application.ExecutablePath, 0, size);

    private void UpdateTrayArt()
    {
        uint dpi = GetDpiForWindow(FindWindow("Shell_TrayWnd", null));
        int size = GetSystemMetricsForDpi(49, dpi > 0 ? dpi : (uint)DeviceDpi); // SM_CXSMICON
        if (size < 1 || trayArt?.Width == size) return;
        var next = LoadArt(size);
        if (next == null) return;
        tray.Icon = next;
        trayArt?.Dispose();
        trayArt = next;
    }

    private void SetUpTray()
    {
        windowArt = LoadArt(Math.Max(32, DeviceDpi / 3));
        Icon = windowArt;
        trayMenu.Items.Add("Open companion", null, (_, _) => OpenSettings());
        trayMenu.Items.Add(shortcutMenu);
        var disconnect = trayMenu.Items.Add("Disconnect steering", null, (_, _) => bridge.SetSteering(false));
        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add("Exit companion", null, (_, _) => { exiting = true; Close(); });
        trayMenu.Opening += (_, _) => disconnect.Enabled = bridge.SteeringRequested || bridge.State.Steering;
        tray.ContextMenuStrip = trayMenu;
        tray.Text = "Tartarus Deck Companion";
        tray.DoubleClick += (_, _) => OpenSettings();
        UpdateTrayArt();
        // Keep a reachable shell menu even if the taskbar cannot report its DPI yet.
        if (tray.Icon == null) tray.Icon = windowArt ?? SystemIcons.Application;
        tray.Visible = true;
        Resize += (_, _) =>
        {
            if (WindowState == FormWindowState.Minimized && Visible) HideToTray();
            else if (Visible) restoreState = WindowState;
        };
        FormClosing += (_, e) =>
        {
            if (exiting || e.CloseReason != CloseReason.UserClosing) return;
            e.Cancel = true;
            HideToTray();
        };
        VisibleChanged += (_, _) =>
        {
            if (resourcesDisposed) return;
            bridge.SetPreviewVisible(Visible);
            refresh.Enabled = Visible;
            if (Visible) RefreshView();
        };
    }

    private void HideToTray()
    {
        capture = null;
        Hide();
    }

    internal void OpenSettings()
    {
        if (exiting || IsDisposed || Disposing) return;
        if (WindowState == FormWindowState.Minimized) WindowState = restoreState;
        Show();
        Activate();
    }

    protected override void WndProc(ref Message m)
    {
        base.WndProc(ref m);
        if ((m.Msg == 0x007E || m.Msg == 0x001A || m.Msg == 0x02E0) && tray?.Visible == true)
            UpdateTrayArt(); // Display, shell setting or per-monitor DPI changed.
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing && !resourcesDisposed)
        {
            resourcesDisposed = true;
            exiting = true;
            refresh.Stop();
            shortcutTimer.Dispose();
            shortcut?.Dispose();
            tray.Visible = false;
            tray.Dispose();
            trayMenu.Dispose();
            refresh.Dispose();
            bridge?.Dispose();
            Icon = null;
            trayArt?.Dispose();
            windowArt?.Dispose();
        }
        base.Dispose(disposing);
    }
}
