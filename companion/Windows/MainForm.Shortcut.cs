namespace TartarusStickAngle;

internal sealed partial class MainForm
{
    private static readonly string shortcutFile = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Tartarus Deck", "wow-alt6.txt");
    private readonly CheckBox shortcutOption = new() { AutoSize = true, Anchor = AnchorStyles.Left,
        Text = "Send Alt+6 for Alt+F4 in WoW Forever" };
    private readonly ToolStripMenuItem shortcutMenu = new("WoW Forever · Alt+F4 → Alt+6");
    // Keep this independent of the preview timer. That timer stops when the app is in the tray.
    private readonly System.Windows.Forms.Timer shortcutTimer = new() { Interval = 1500 };
    private WowShortcut? shortcut;
    private string? shortcutWarning;
    private string? preferenceWarning;

    private void SetUpShortcut()
    {
        try
        {
            shortcutOption.Checked = WowShortcut.ReadOptIn(shortcutFile);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            preferenceWarning = "Could not read the WoW shortcut setting. Alt+F4 forwarding is off.";
        }

        shortcutMenu.Click += (_, _) => shortcutOption.Checked = !shortcutOption.Checked;
        shortcutTimer.Tick += (_, _) => SyncShortcut();
        shortcutOption.CheckedChanged += (_, _) =>
        {
            try
            {
                WowShortcut.SaveOptIn(shortcutFile, shortcutOption.Checked);
                preferenceWarning = null;
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                preferenceWarning = "WoW shortcut changed for this session only. Windows could not save the setting.";
            }
            SyncShortcut();
        };
        SyncShortcut();
    }

    private void SyncShortcut()
    {
        if (resourcesDisposed) return;
        shortcutMenu.Checked = shortcutTimer.Enabled = shortcutOption.Checked;
        if (shortcutOption.Checked && WowShortcut.GameRunning())
            shortcut ??= new WowShortcut();
        else
        {
            shortcut?.Dispose();
            shortcut = null;
        }
        string? issue = shortcut?.Problem ?? preferenceWarning;
        if (issue != null && issue != shortcutWarning && tray.Visible)
            tray.ShowBalloonTip(5000, Text, issue, ToolTipIcon.Warning);
        shortcutWarning = issue;
    }
}
