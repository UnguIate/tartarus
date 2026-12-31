using System.Drawing.Drawing2D;

namespace TartarusStickAngle;

internal sealed class StickView : Control
{
    public Stick Raw, Corrected;
    public StickView() { DoubleBuffered = true; Dock = DockStyle.Fill; BackColor = Color.FromArgb(23, 34, 44); }
    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        var g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        int radius = Math.Max(6, Math.Min((ClientSize.Height - Font.Height * 3) / 2, ClientSize.Width / 5));
        int cy = (ClientSize.Height - Font.Height * 2) / 2;
        Draw(ClientSize.Width / 4, Raw, "Physical", Color.FromArgb(120, 192, 255));
        Draw(3 * ClientSize.Width / 4, Corrected, "Corrected", Color.FromArgb(98, 225, 170));
        void Draw(int cx, Stick stick, string label, Color color)
        {
            using var grid = new Pen(Color.FromArgb(86, 105, 116));
            using var pen = new Pen(color, Math.Max(2, DeviceDpi / 40));
            using var brush = new SolidBrush(color);
            g.DrawEllipse(grid, cx-radius, cy-radius, 2*radius, 2*radius);
            g.DrawLine(grid, cx-radius, cy, cx+radius, cy);
            g.DrawLine(grid, cx, cy-radius, cx, cy+radius);
            var end = new PointF(cx+radius*(float)stick.X, cy-radius*(float)stick.Y);
            g.DrawLine(pen, cx, cy, end.X, end.Y);
            g.FillEllipse(brush, end.X-4, end.Y-4, 8, 8);
            var bounds = new Rectangle(cx-ClientSize.Width/4, cy+radius+3, ClientSize.Width/2, Font.Height*2);
            TextRenderer.DrawText(g, label, Font, bounds, color, TextFormatFlags.HorizontalCenter);
        }
    }
}

internal sealed partial class MainForm : Form
{
    private static readonly ForwardAngleFile settings = new(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Tartarus Deck", "forward-angle.txt"));
    private readonly StickView view = new();
    private readonly Label status = new() { AutoSize = true, Dock = DockStyle.Fill };
    private readonly NumericUpDown degrees = new() { Minimum = -180, Maximum = 180, DecimalPlaces = 1, Increment = .5M, Width = 82 };
    private readonly Button calibrate = new() { Text = "Set my forward", AutoSize = true };
    private readonly Button steering = new() { Text = "Enable steering", AutoSize = true };
    private readonly System.Windows.Forms.Timer refresh = new() { Interval = 32 };
    private readonly ControllerBridge bridge;
    private ForwardCalibration? capture;
    private string? notice;

    private const string Standby = "Calibrate here, or pair in WoW before enabling steering.";

    public MainForm()
    {
        Text = "Tartarus Deck Companion";
        Font = new Font("Segoe UI", 10);
        AutoScaleMode = AutoScaleMode.Dpi;
        StartPosition = FormStartPosition.CenterScreen;
        MinimumSize = new Size(560, 474);
        ClientSize = new Size(580, 454);
        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(16), ColumnCount = 1, RowCount = 7 };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        foreach (var style in new[] {new RowStyle(SizeType.Absolute, 48), new RowStyle(SizeType.Percent, 100),
            new RowStyle(SizeType.Absolute, 45), new RowStyle(SizeType.Absolute, 45),
            new RowStyle(SizeType.AutoSize), new RowStyle(SizeType.AutoSize), new RowStyle(SizeType.AutoSize)})
            layout.RowStyles.Add(style);
        Controls.Add(layout);
        layout.Controls.Add(status, 0, 0);
        layout.Controls.Add(view, 0, 1);
        var angles = new FlowLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(0, 5, 0, 0) };
        angles.Controls.Add(new Label { Text = "Forward offset (degrees clockwise)", AutoSize = true, Margin = new Padding(0, 5, 8, 0) });
        angles.Controls.Add(degrees);
        layout.Controls.Add(angles, 0, 2);
        var actions = new FlowLayoutPanel { Dock = DockStyle.Fill };
        actions.Controls.Add(calibrate);
        actions.Controls.Add(steering);
        layout.Controls.Add(actions, 0, 3);
        layout.Controls.Add(shortcutOption, 0, 4);
        layout.Controls.Add(new Label { AutoSize = true, Margin = new Padding(22, 0, 3, 12),
            Text = "Run /tdshield on in WoW to use your existing Alt+F4 action." }, 0, 5);
        layout.Controls.Add(new Label { AutoSize = true, Text = "Minimize or close to keep running in the tray. Use Exit companion to disconnect and quit." }, 0, 6);
        try
        {
            if (settings.Read() is decimal saved) degrees.Value = saved;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            notice = "Windows could not read the saved angle. Set your forward again to save it.";
        }
        bridge = new ControllerBridge((double)degrees.Value);
        degrees.ValueChanged += (_, _) => ApplyAngle();
        calibrate.Click += (_, _) => { capture = capture == null ? new ForwardCalibration() : null; notice = null; };
        steering.Click += (_, _) =>
        {
            notice = null;
            bridge.SetSteering(!bridge.SteeringRequested);
        };
        Deactivate += (_, _) => { if (capture != null) capture = new ForwardCalibration(); };
        refresh.Tick += (_, _) => RefreshView();
        SetUpTray();
        SetUpShortcut();
    }

    private void ApplyAngle()
    {
        bridge.Angle = (double)degrees.Value;
        try { settings.Save(degrees.Value); notice = null; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            notice = "Angle applied for this session. Windows could not save it.";
        }
    }

    private void RefreshView()
    {
        var state = bridge.State;
        refresh.Interval = state.Connected ? 32 : 250;
        if (!state.Connected) capture = null;
        bool requested = bridge.SteeringRequested;
        if (ContainsFocus && capture?.Observe(state.Raw) is double measured)
        {
            capture = null;
            var angle = Math.Clamp((decimal)Math.Round(measured, 1), degrees.Minimum, degrees.Maximum);
            // An unchanged value does not fire ValueChanged. Capturing again must retry a failed save.
            if (angle == degrees.Value) ApplyAngle();
            else degrees.Value = angle;
            notice ??= $"Captured forward at {degrees.Value:0.0}°.";
        }
        status.Text = capture?.Prompt ?? shortcutWarning ?? (state.Message.Length > 0 ? state.Message :
            notice ?? (state.Steering ? "Steering is connected. In WoW, type /tartarus pair to confirm." : Standby));
        calibrate.Enabled = state.Connected && !requested && !state.Steering;
        calibrate.Text = capture == null ? "Set my forward" : "Cancel calibration";
        degrees.Enabled = capture == null;
        steering.Enabled = state.Connected && capture == null;
        steering.Text = requested || state.Steering ? "Disconnect steering" : "Enable steering";
        if (view.Raw != state.Raw || view.Corrected != state.Corrected)
        {
            view.Raw = state.Raw; view.Corrected = state.Corrected;
            view.Invalidate();
        }
    }
}
