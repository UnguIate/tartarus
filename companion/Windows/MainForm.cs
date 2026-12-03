using System.Drawing.Drawing2D;
using System.Globalization;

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

internal sealed class MainForm : Form
{
    private static readonly string settings = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Tartarus Deck", "forward-angle.txt");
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
        MinimumSize = new Size(560, 410);
        ClientSize = new Size(580, 390);
        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(16), ColumnCount = 1, RowCount = 5 };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        foreach (var style in new[] {new RowStyle(SizeType.Absolute, 48), new RowStyle(SizeType.Percent, 100),
            new RowStyle(SizeType.Absolute, 45), new RowStyle(SizeType.Absolute, 45), new RowStyle(SizeType.Absolute, 35)})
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
        layout.Controls.Add(new Label { AutoSize = true, Text = "Minimize to keep steering connected. Close the window to disconnect." }, 0, 4);
        try
        {
            if (File.Exists(settings) && decimal.TryParse(File.ReadAllText(settings), NumberStyles.Float,
                CultureInfo.InvariantCulture, out var saved)) degrees.Value = Math.Clamp(saved, degrees.Minimum, degrees.Maximum);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { notice = "Windows could not read the saved angle."; }
        bridge = new ControllerBridge((double)degrees.Value);
        degrees.ValueChanged += (_, _) =>
        {
            bridge.Angle = (double)degrees.Value;
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(settings)!);
                File.WriteAllText(settings + ".tmp", degrees.Value.ToString("0.0", CultureInfo.InvariantCulture));
                File.Move(settings + ".tmp", settings, true);
                notice = null;
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { notice = "Angle applied for this session. Windows could not save it."; }
        };
        calibrate.Click += (_, _) => { capture = capture == null ? new ForwardCalibration() : null; notice = null; };
        steering.Click += (_, _) =>
        {

            notice = null;
            bridge.SetSteering(!bridge.SteeringRequested);
        };
        Deactivate += (_, _) => { if (capture != null) capture = new ForwardCalibration(); };
        refresh.Tick += (_, _) => RefreshView();
        refresh.Start();
        FormClosed += (_, _) => { refresh.Stop(); refresh.Dispose(); bridge.Dispose(); };
        RefreshView();
    }

    private void RefreshView()
    {
        refresh.Interval = WindowState == FormWindowState.Minimized ? 250 : 32;
        if (WindowState == FormWindowState.Minimized) return;
        var state = bridge.State;
        if (!state.Connected) capture = null;
        bool requested = bridge.SteeringRequested;
        if (ContainsFocus && capture?.Observe(state.Raw) is double measured)
        {
            capture = null;
            degrees.Value = Math.Clamp((decimal)Math.Round(measured, 1), degrees.Minimum, degrees.Maximum);
            notice ??= $"Captured forward at {degrees.Value:0.0}°.";
        }
        status.Text = capture?.Prompt ?? (state.Message.Length > 0 ? state.Message :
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
