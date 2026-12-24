<#
The launchers' look (2026-12-24, user: no white window; dark, GTA VI colours; settings easier to read). Dot-sourced by
Squeegeeta.ps1 before its window is made, and so by the Trainer and Wasteland, which are generated from it.

  $skin                  the colours
  SqTabs, SqCombo, SqHeader   a tab strip, a drop-down list and a title band drawn in them (Windows' own stay white)
  Set-SqSkin <control>   the colours on a window's buttons, boxes and scroll bars, whoever made them
#>
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
# (Once per process, as Squeegeeta.ps1's own types: Update + reload runs the updated script in the same process.)
if (-not ('SqSkin' -as [type])) {
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public static class SqSkin
{
    public static readonly Color Back = Color.FromArgb(18, 12, 34);
    public static readonly Color Page = Color.FromArgb(27, 19, 49);
    public static readonly Color Field = Color.FromArgb(42, 31, 73);
    public static readonly Color Hover = Color.FromArgb(58, 43, 98);
    public static readonly Color Pick = Color.FromArgb(122, 33, 98);
    public static readonly Color Border = Color.FromArgb(82, 65, 130);
    public static readonly Color Text = Color.FromArgb(242, 237, 250);
    public static readonly Color Muted = Color.FromArgb(182, 170, 212);
    public static readonly Color Pink = Color.FromArgb(255, 102, 170);
    public static readonly Color Orange = Color.FromArgb(255, 164, 84);
    public static readonly Color Teal = Color.FromArgb(76, 219, 205);
    public static readonly Color Play = Color.FromArgb(208, 26, 110);

    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);
    [DllImport("uxtheme.dll", CharSet = CharSet.Unicode)] static extern int SetWindowTheme(IntPtr hwnd, string app, string ids);
    [DllImport("uxtheme.dll", EntryPoint = "#135")] static extern int SetPreferredAppMode(int mode);
    [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr hwnd, int msg, IntPtr w, IntPtr l);

    /// Windows' dark scroll bars for this program (Windows 10 1903 and later; elsewhere they stay light).
    public static void DarkProgram()
    {
        try { if (Environment.OSVersion.Version.Build >= 18362) SetPreferredAppMode(2); } catch { }
    }
    public static void DarkBars(IntPtr hwnd) { try { SetWindowTheme(hwnd, "DarkMode_Explorer", null); } catch { } }
    /// A dark title bar (Windows 10 2004 and later), in the window's own colour on Windows 11.
    public static void DarkTitle(IntPtr hwnd)
    {
        try
        {
            int on = 1;
            DwmSetWindowAttribute(hwnd, 20, ref on, 4);
            int colour = ColorTranslator.ToWin32(Back);
            DwmSetWindowAttribute(hwnd, 35, ref colour, 4);
        }
        catch { }
    }
    /// The sunset: pink to orange.
    public static LinearGradientBrush Sunset(Rectangle r)
    {
        return new LinearGradientBrush(new Rectangle(r.X - 1, r.Y, Math.Max(2, r.Width + 2), Math.Max(1, r.Height)), Pink, Orange, 0f);
    }
}

public class SqTabs : TabControl
{
    public SqTabs()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        Multiline = true;
    }
    // (A control that paints itself is not given its font: the tabs' widths are measured by Windows with it.)
    void SendFont()
    {
        if (!IsHandleCreated) return;
        SqSkin.SendMessage(Handle, 0x30, Font.ToHfont(), (IntPtr)1);
        SqSkin.SendMessage(Handle, 0x1D, IntPtr.Zero, IntPtr.Zero);
    }
    protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); SendFont(); }
    protected override void OnFontChanged(EventArgs e) { base.OnFontChanged(e); SendFont(); }
    protected override void OnSelectedIndexChanged(EventArgs e) { base.OnSelectedIndexChanged(e); Invalidate(); }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.Clear(SqSkin.Back);
        if (TabCount == 0) return;
        var body = DisplayRectangle;
        body.Inflate(4, 4);
        using (var b = new SolidBrush(SqSkin.Page)) g.FillRectangle(b, body);
        for (int i = 0; i < TabCount; i++)
        {
            var r = GetTabRect(i);
            bool on = i == SelectedIndex;
            if (on)
            {
                using (var b = new SolidBrush(SqSkin.Page)) g.FillRectangle(b, r);
                var line = new Rectangle(r.X + 6, r.Bottom - 3, r.Width - 12, 3);
                using (var b = SqSkin.Sunset(line)) g.FillRectangle(b, line);
            }
            TextRenderer.DrawText(g, TabPages[i].Text, Font, r, on ? SqSkin.Text : SqSkin.Muted,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix);
        }
    }
}

public class SqCombo : ComboBox
{
    bool over;
    public SqCombo()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        DropDownStyle = ComboBoxStyle.DropDownList;
        DrawMode = DrawMode.OwnerDrawFixed;
        ItemHeight = 20;
        MaxDropDownItems = 24;
        BackColor = SqSkin.Field;
        ForeColor = SqSkin.Text;
    }
    protected override void OnMouseEnter(EventArgs e) { over = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { over = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
    protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }
    protected override void OnSelectedIndexChanged(EventArgs e) { base.OnSelectedIndexChanged(e); Invalidate(); }
    protected override void OnDropDownClosed(EventArgs e) { base.OnDropDownClosed(e); Invalidate(); }
    // The open list is as wide as its longest choice.
    protected override void OnDropDown(EventArgs e)
    {
        int w = Width;
        foreach (var item in Items) w = Math.Max(w, TextRenderer.MeasureText(item.ToString(), Font).Width + 28);
        DropDownWidth = w;
        base.OnDropDown(e);
    }
    // The wheel scrolls the page; it does not change a closed list's choice on the way past.
    protected override void OnMouseWheel(MouseEventArgs e)
    {
        if (DroppedDown) { base.OnMouseWheel(e); return; }
        var h = e as HandledMouseEventArgs;
        if (h != null) h.Handled = true;
        var page = Parent as ScrollableControl;
        if (page != null && page.AutoScroll) page.AutoScrollPosition = new Point(0, -page.AutoScrollPosition.Y - e.Delta);
    }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        var r = ClientRectangle;
        using (var b = new SolidBrush(over ? SqSkin.Hover : SqSkin.Field)) g.FillRectangle(b, r);
        using (var p = new Pen(Focused || DroppedDown ? SqSkin.Pink : SqSkin.Border)) g.DrawRectangle(p, 0, 0, r.Width - 1, r.Height - 1);
        var words = new Rectangle(6, 0, r.Width - 28, r.Height);
        TextRenderer.DrawText(g, SelectedItem == null ? "" : SelectedItem.ToString(), Font, words, Enabled ? SqSkin.Text : SqSkin.Muted,
            TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix);
        int x = r.Width - 14, y = r.Height / 2;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (var p = new Pen(over || DroppedDown ? SqSkin.Orange : SqSkin.Muted, 1.8f)) g.DrawLines(p, new[] { new Point(x - 4, y - 2), new Point(x, y + 2), new Point(x + 4, y - 2) });
    }
    protected override void OnDrawItem(DrawItemEventArgs e)
    {
        if (e.Index < 0) return;
        bool at = (e.State & DrawItemState.Selected) != 0;
        using (var b = new SolidBrush(at ? SqSkin.Pick : SqSkin.Field)) e.Graphics.FillRectangle(b, e.Bounds);
        var words = new Rectangle(e.Bounds.X + 6, e.Bounds.Y, e.Bounds.Width - 8, e.Bounds.Height);
        TextRenderer.DrawText(e.Graphics, Items[e.Index].ToString(), Font, words, e.Index == SelectedIndex && !at ? SqSkin.Orange : SqSkin.Text,
            TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix);
    }
}

/// The band at the top: the window's title ("Name | what it is"), in the sunset, over a line of it.
public class SqHeader : Panel
{
    public SqHeader()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        Height = 50;
        Dock = DockStyle.Top;
    }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.Clear(SqSkin.Back);
        var form = FindForm();
        var parts = (form == null ? "" : form.Text).Split(new[] { '|' }, 2);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (var big = new Font("Segoe UI Black", 17f, FontStyle.Italic))
        using (var small = new Font("Segoe UI", 9.5f))
        {
            var size = g.MeasureString(parts[0].Trim(), big);
            using (var b = SqSkin.Sunset(new Rectangle(12, 6, (int)size.Width, (int)size.Height))) g.DrawString(parts[0].Trim(), big, b, 12, 6);
            if (parts.Length > 1) using (var b = new SolidBrush(SqSkin.Teal)) g.DrawString(parts[1].Trim(), small, b, 16 + size.Width, 17);
        }
        var line = new Rectangle(0, Height - 3, Width, 3);
        using (var b = new LinearGradientBrush(new Rectangle(-1, 0, Width + 2, 3), SqSkin.Play, SqSkin.Teal, 0f))
        {
            b.InterpolationColors = new ColorBlend { Colors = new[] { Color.FromArgb(96, 52, 190), SqSkin.Play, SqSkin.Orange, SqSkin.Teal }, Positions = new[] { 0f, 0.4f, 0.75f, 1f } };
            g.FillRectangle(b, line);
        }
    }
}
'@
}
[SqSkin]::DarkProgram()

function Set-SqWindowSkin($Form) {
    $Form.BackColor = [SqSkin]::Back; $Form.ForeColor = [SqSkin]::Text
    if ($Form.IsHandleCreated) { [SqSkin]::DarkTitle($Form.Handle) } else { $Form.Add_HandleCreated({ [SqSkin]::DarkTitle($this.Handle) }) }
}
function Set-SqBarSkin($Control) {
    if ($Control.IsHandleCreated) { [SqSkin]::DarkBars($Control.Handle) } else { $Control.Add_HandleCreated({ [SqSkin]::DarkBars($this.Handle) }) }
}
# (What already has colours of its own, as notes and headings do, keeps them.)
function Set-SqSkin($Control) {
    foreach ($c in $Control.Controls) {
        if ($c -is [System.Windows.Forms.Button]) {
            $main = $c.Tag -eq 'primary'
            $c.FlatStyle = 'Flat'; $c.UseVisualStyleBackColor = $false; $c.ForeColor = $(if ($main) { [System.Drawing.Color]::White } else { [SqSkin]::Text })
            $c.BackColor = $(if ($main) { [SqSkin]::Play } else { [SqSkin]::Field })
            $c.FlatAppearance.BorderColor = $(if ($main) { [SqSkin]::Pink } else { [SqSkin]::Border })
            $c.FlatAppearance.MouseOverBackColor = $(if ($main) { [System.Drawing.Color]::FromArgb(232, 52, 134) } else { [SqSkin]::Hover })
            $c.FlatAppearance.MouseDownBackColor = [SqSkin]::Pick
        } elseif ($c -is [System.Windows.Forms.TextBox]) {
            $c.ForeColor = [SqSkin]::Text
            if ($c.Multiline) { $c.BackColor = [SqSkin]::Page; Set-SqBarSkin $c } else { $c.BackColor = [SqSkin]::Field; $c.BorderStyle = 'FixedSingle' }
        } elseif ($c -is [System.Windows.Forms.TabPage]) {
            $c.UseVisualStyleBackColor = $false; $c.BackColor = [SqSkin]::Page; $c.ForeColor = [SqSkin]::Text; Set-SqBarSkin $c
        }
        if ($c.Controls.Count) { Set-SqSkin $c }
    }
}
