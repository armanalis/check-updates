using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Linq;
using System.IO;
using System.Threading.Tasks;
using System.Windows.Forms;
using static Lang;

static class Program
{
    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        SelfUpdateApply.Repair();
        Application.Run(new MainForm());
    }
}

class MainForm : Form
{
    public const string RepoUrl = "https://github.com/armanalis/check-updates";
    static readonly string[] Spinner = { "◐", "◓", "◑", "◒" };

    readonly Label title = new Label { AutoSize = true, Font = new Font("Segoe UI", 15, FontStyle.Bold), Anchor = AnchorStyles.Left };
    readonly LinkLabel repo = new LinkLabel { Text = "github.com/armanalis/check-updates", AutoSize = true, Anchor = AnchorStyles.Right,
                                              LinkColor = SystemColors.GrayText, LinkBehavior = LinkBehavior.HoverUnderline };
    readonly Button checkBtn = new Button { AutoSize = true };
    readonly Button oneBtn = new Button { AutoSize = true };
    readonly Button allBtn = new Button { AutoSize = true };
    readonly Button settingsBtn = new Button { Text = "⚙", AutoSize = true, Font = new Font("Segoe UI Symbol", 10) };
    readonly Panel selfBar = new Panel { Dock = DockStyle.Top, Height = 40, Visible = false, Padding = new Padding(12, 6, 12, 6) };
    readonly Label selfLabel = new Label { AutoSize = true, Anchor = AnchorStyles.Left };
    readonly Button selfBtn = new Button { AutoSize = true, Anchor = AnchorStyles.Right };
    readonly ListView list = new ListView { View = View.Details, FullRowSelect = true, Dock = DockStyle.Fill, Font = new Font("Segoe UI", 10), ShowItemToolTips = true };
    readonly ContextMenuStrip menu = new ContextMenuStrip();
    readonly ToolTip tips = new ToolTip();
    readonly Timer spin = new Timer { Interval = 150 };

    Settings settings = Settings.Load();
    List<Pkg> all = new List<Pkg>();     // everything winget reported
    List<Pkg> pkgs = new List<Pkg>();    // what the list shows (after Settings)
    bool checkFailed;                    // winget gave no answer, so "All up to date" would be a guess
    readonly Dictionary<string, string> status = new Dictionary<string, string>();   // by package id
    readonly Dictionary<string, string> details = new Dictionary<string, string>();  // tooltip: raw winget output
    readonly HashSet<string> failed = new HashSet<string>();
    readonly Dictionary<string, double?> working = new Dictionary<string, double?>();
    int frame;
    string titleText = "";
    bool busy;
    string selfLatest;
    SiteRelease selfRelease;
    bool selfBusy;

    public MainForm()
    {
        Lang.Choice = settings.Lang;
        Text = "Check Updates";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(920, 580);
        MinimumSize = new Size(620, 400);

        for (int i = 0; i < 4; i++) list.Columns.Add("", new[] { 280, 130, 130, 250 }[i]);
        list.Resize += (s, e) => list.Columns[3].Width = -2; // the status fills the rest of the window
        list.DoubleClick += async (s, e) => await UpdateSelected();
        list.ContextMenuStrip = menu;
        menu.Opening += (s, e) => BuildMenu(e);

        // header: title on the left; small repo link above the buttons on the right
        var buttons = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Margin = Padding.Empty, Anchor = AnchorStyles.Right };
        buttons.Controls.AddRange(new Control[] { checkBtn, oneBtn, allBtn, settingsBtn });
        var right = new TableLayoutPanel { AutoSize = true, ColumnCount = 1, Anchor = AnchorStyles.Right };
        right.Controls.Add(repo); right.Controls.Add(buttons);
        var header = new TableLayoutPanel { Dock = DockStyle.Top, AutoSize = true, ColumnCount = 2, Padding = new Padding(12, 8, 12, 8) };
        header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        header.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        header.Controls.Add(title, 0, 0); header.Controls.Add(right, 1, 0);
        var selfRow = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2 };
        selfRow.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        selfRow.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        selfRow.Controls.Add(selfLabel, 0, 0); selfRow.Controls.Add(selfBtn, 1, 0);
        selfBar.Controls.Add(selfRow);
        Controls.Add(list);
        Controls.Add(header);
        Controls.Add(selfBar);

        repo.LinkClicked += (s, e) => Process.Start(new ProcessStartInfo(RepoUrl) { UseShellExecute = true });
        checkBtn.Click += async (s, e) => { var self = CheckSelf(); await Check(); await self; };
        selfBtn.Click += async (s, e) => await InstallSelf();
        oneBtn.Click += async (s, e) => await UpdateSelected();
        allBtn.Click += async (s, e) =>
        {
            var todo = pkgs.Where(p => !p.IdTruncated && !p.Done).ToList();
            if (todo.Count == 0) return;
            if (MessageBox.Show(this, L("confirmMsg", todo.Count), L("confirmTitle"), MessageBoxButtons.OKCancel, MessageBoxIcon.Question) == DialogResult.OK)
                await UpdateMany(todo, elevated: false);
        };
        settingsBtn.Click += (s, e) =>
        {
            using (var f = new SettingsForm(settings))
                if (f.ShowDialog(this) == DialogResult.OK)
                {
                    settings = f.Result;
                    settings.Save();
                    Lang.Choice = settings.Lang;
                    ApplyTexts();
                    pkgs = all.Where(settings.Shows).ToList();
                    SetBusy(false, null);
                }
        };
        spin.Tick += (s, e) => { frame++; Render(); };
        Shown += async (s, e) => { var self = CheckSelf(); await Check(); await self; };
        ApplyTexts();
    }

    void ApplyTexts()
    {
        checkBtn.Text = L("check");
        oneBtn.Text = L("updateSelected");
        allBtn.Text = L("updateAll");
        tips.SetToolTip(settingsBtn, L("settings"));
        ShowSelfBar();
        string[] cols = { "colApp", "colInstalled", "colLatest", "colStatus" };
        for (int i = 0; i < 4; i++) list.Columns[i].Text = L(cols[i]);
    }

    void BuildMenu(CancelEventArgs e)
    {
        menu.Items.Clear();
        var p = list.SelectedItems.Count > 0 ? list.SelectedItems[0].Tag as Pkg : null;
        if (p == null || busy) { e.Cancel = true; return; }
        if (!p.IdTruncated && !p.Done)
        {
            menu.Items.Add(L("menuUpdate"), null, async (s, a) => await UpdateMany(new List<Pkg> { p }, elevated: false));
            menu.Items.Add(L("menuAdmin"), null, async (s, a) => await UpdateMany(new List<Pkg> { p }, elevated: true));
            menu.Items.Add(new ToolStripSeparator());
        }
        var hide = new ToolStripMenuItem(L("menuHide"), null, (s, a) => HideApp(p)) { ToolTipText = L("hideHelp") };
        menu.Items.Add(hide);
    }

    /// Same list Settings edits, so the user can bring it back there.
    void HideApp(Pkg p)
    {
        settings.Hidden.Add(p.Id);
        settings.Save();
        pkgs.Remove(p);
        status.Remove(p.Id); failed.Remove(p.Id);
        SetBusy(false, null);
    }

    async Task CheckSelf()
    {
        if (selfBusy) return;
        try
        {
            var remote = await System.Threading.Tasks.Task.Run(() => SelfUpdateApply.FetchSiteRelease());
            if (remote != null && SelfUpdate.Newer(remote.Version, SelfUpdate.CurrentVersion))
            {
                selfRelease = remote;
                selfLatest = remote.Version;
            }
            else { selfRelease = null; selfLatest = null; }
        }
        catch { selfRelease = null; selfLatest = null; }
        ShowSelfBar();
    }

    void ShowSelfBar()
    {
        selfBar.Visible = selfLatest != null;
        if (selfLatest == null) return;
        selfLabel.Text = selfBusy ? L("selfUpdating") : L("selfUpdate", selfLatest);
        selfBtn.Text = L("update");
        selfBtn.Enabled = !selfBusy && !busy;
        selfLabel.ForeColor = SystemColors.WindowText;
    }

    async Task InstallSelf()
    {
        if (selfRelease == null || selfBusy || busy) return;
        if (!SelfUpdateApply.IsWritable(Path.GetDirectoryName(Application.ExecutablePath)))
        {
            selfLabel.Text = L("selfFailed");
            selfLabel.ForeColor = Color.DarkOrange;
            return;
        }
        selfBusy = true;
        ShowSelfBar();
        SetBusy(true, L("selfUpdating"));
        var staged = Application.ExecutablePath + ".new";
        var release = selfRelease;
        try
        {
            await System.Threading.Tasks.Task.Run(() =>
            {
                SelfUpdateApply.DownloadExe(staged, pct =>
                {
                    try
                    {
                        if (IsHandleCreated && !IsDisposed)
                            BeginInvoke((Action)(() => { selfLabel.Text = L("selfUpdating") + " " + Pct(pct); }));
                    }
                    catch { }
                });
                SelfUpdateApply.Verify(staged, release);
            });
            SelfUpdateApply.ReplaceAndRestart(staged);
        }
        catch
        {
            try { if (File.Exists(staged)) File.Delete(staged); } catch { }
            selfBusy = false;
            selfLabel.Text = L("selfFailed");
            selfLabel.ForeColor = Color.DarkOrange;
            selfBtn.Text = L("selfRetry");
            selfBtn.Enabled = true;
            SetBusy(false, null);
        }
    }

    async Task Check()
    {
        SetBusy(true, L("checking"));
        status.Clear(); failed.Clear(); details.Clear();
        try { Show(await Winget.ListUpgrades()); }
        catch (Win32Exception) // winget missing
        {
            SetBusy(false, L("noWinget"));
            if (MessageBox.Show(this, L("noWingetMsg"), L("noWinget"), MessageBoxButtons.YesNo) == DialogResult.Yes)
                Process.Start(new ProcessStartInfo("ms-windows-store://pdp/?productid=9NBLGGH4NNS1") { UseShellExecute = true });
            return;
        }
        SetBusy(false, null);
    }

    void Show(List<Pkg> fresh)
    {
        checkFailed = fresh == null;
        all = fresh ?? new List<Pkg>();
        pkgs = all.Where(settings.Shows).ToList();
    }

    async Task UpdateSelected()
    {
        var p = list.SelectedItems.Count > 0 ? list.SelectedItems[0].Tag as Pkg : null;
        if (p == null || p.Done || busy) return;
        if (p.IdTruncated) { MessageBox.Show(this, L("truncatedMsg")); return; }
        await UpdateMany(new List<Pkg> { p }, elevated: false);
    }

    async Task UpdateMany(List<Pkg> todo, bool elevated)
    {
        if (busy) return;
        foreach (var p in todo) { status.Remove(p.Id); failed.Remove(p.Id); details.Remove(p.Id); }
        todo = todo.OrderBy(p => p.Id == "Microsoft.AppInstaller").ToList(); // winget itself last: its update stops winget
        for (int i = 0; i < todo.Count; i++)
        {
            var p = todo[i];
            SetBusy(true, L("updating", i, todo.Count));
            working[p.Id] = null;
            int code; string output = "";
            if (elevated) code = await Winget.UpgradeElevated(p);
            else (code, output) = await Winget.Upgrade(p, pct => BeginInvoke((Action)(() => working[p.Id] = pct)));
            working.Remove(p.Id);
            var f = Errors.Classify(code, output);
            if (f == Failure.None) status[p.Id] = L("confirming");
            else
            {
                status[p.Id] = "⚠ " + Errors.Message(f, code);
                failed.Add(p.Id);
                var lastLines = output.Replace("\r", "\n").Split('\n').Where(l => l.Trim().Length > 2).Reverse().Take(4).Reverse();
                details[p.Id] = Errors.Message(f, code) + "\n\n" + string.Join("\n", lastLines);
            }
        }
        // Ask winget again and believe only that answer. Failed rows keep their message.
        SetBusy(true, L("checking"));
        List<Pkg> fresh = null;
        try { fresh = await Winget.ListUpgrades(); }
        catch (Win32Exception) { } // winget can be missing for a moment after its own update
        foreach (var p in todo)
        {
            var outcome = Winget.Confirm(p, fresh);
            if (failed.Contains(p.Id) && outcome != Outcome.Updated && outcome != Outcome.NewerOut) continue;
            failed.Remove(p.Id); details.Remove(p.Id); status.Remove(p.Id);
            if (outcome == Outcome.StillOld)
            {
                status[p.Id] = "⚠ " + L("notApplied");
                details[p.Id] = L("notApplied");
                failed.Add(p.Id);
            }
            else if (outcome != Outcome.NewerOut) // else it is in the new list again, with its next update
            {
                p.Done = true;
                status[p.Id] = L(outcome == Outcome.Updated ? "updated" : "finished");
                if (!p.VersionKnown) settings.Applied[p.Id] = p.Available;
                p.Version = p.Available;
            }
        }
        settings.Save();
        Show(fresh);
        pkgs.AddRange(todo.Where(p => p.Done));
        SetBusy(false, null);
    }

    void SetBusy(bool on, string text)
    {
        busy = on;
        checkBtn.Enabled = oneBtn.Enabled = allBtn.Enabled = settingsBtn.Enabled = !on;
        if (selfBar.Visible) selfBtn.Enabled = !on && !selfBusy;
        if (on) spin.Start(); else spin.Stop();
        var n = pkgs.Count(p => !p.Done);
        titleText = text ?? (checkFailed ? L("checkFailed") : n == 0 ? L("allUpToDate") : n == 1 ? L("update1") : L("updates", n));
        var hidden = all.Count(p => settings.Hidden.Contains(p.Id));
        if (text == null && hidden > 0) titleText += L("hiddenCount", hidden); // hidden apps have updates too
        Render();
    }

    void Render()
    {
        var spinner = Spinner[frame % Spinner.Length];
        title.Text = busy ? spinner + " " + titleText : titleText;

        list.BeginUpdate();
        if (list.Items.Count != pkgs.Count || list.Items.Cast<ListViewItem>().Select(it => (Pkg)it.Tag).Except(pkgs).Any())
        {
            list.Items.Clear();
            foreach (var p in pkgs) list.Items.Add(new ListViewItem(new[] { p.Name, p.Version, p.Available, "" }) { Tag = p });
        }
        foreach (ListViewItem it in list.Items)
        {
            var p = (Pkg)it.Tag;
            string s;
            if (working.TryGetValue(p.Id, out var pct)) s = spinner + " " + (!pct.HasValue ? L("preparing") : pct >= 100 ? L("installing") : Pct(pct.Value));
            else if (!status.TryGetValue(p.Id, out s)) s = p.IdTruncated ? L("truncated") : L("doubleClick");
            if (it.SubItems[1].Text != p.Version) it.SubItems[1].Text = p.Version; // changes after an update
            if (it.SubItems[3].Text != s) it.SubItems[3].Text = s;
            it.ForeColor = p.Done ? Color.DarkGreen : failed.Contains(p.Id) ? Color.DarkOrange : SystemColors.WindowText;
            it.ToolTipText = details.TryGetValue(p.Id, out var d) ? d : "";
        }
        list.EndUpdate();
    }
}

class SettingsForm : Form
{
    public Settings Result { get; private set; }
    readonly CheckBox store = new CheckBox { AutoSize = true };
    readonly CheckBox other = new CheckBox { AutoSize = true };
    readonly RadioButton sys = new RadioButton { AutoSize = true }, en = new RadioButton { Text = "English", AutoSize = true }, tr = new RadioButton { Text = "Türkçe", AutoSize = true };
    readonly CheckedListBox hidden = new CheckedListBox { CheckOnClick = true, Height = 140, Width = 400 };

    public SettingsForm(Settings current)
    {
        Text = L("settings");
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = MinimizeBox = false;
        StartPosition = FormStartPosition.CenterParent;
        AutoScaleMode = AutoScaleMode.Dpi;
        AutoSize = true; AutoSizeMode = AutoSizeMode.GrowAndShrink;
        Font = new Font("Segoe UI", 9.5f);

        store.Text = L("storeApps"); store.Checked = current.StoreApps;
        other.Text = L("otherApps"); other.Checked = current.OtherApps;
        sys.Text = L("system");
        (current.Lang == "en" ? en : current.Lang == "tr" ? tr : sys).Checked = true;
        foreach (var id in current.Hidden) hidden.Items.Add(id, true);

        var ok = new Button { Text = L("ok"), DialogResult = DialogResult.OK, AutoSize = true };
        var cancel = new Button { Text = L("cancel"), DialogResult = DialogResult.Cancel, AutoSize = true };
        AcceptButton = ok; CancelButton = cancel;
        var repo = new LinkLabel { Text = "github.com/armanalis/check-updates", AutoSize = true };
        repo.LinkClicked += (s, e) => Process.Start(new ProcessStartInfo(MainForm.RepoUrl) { UseShellExecute = true });
        var version = typeof(SettingsForm).Assembly.GetName().Version;

        Control Section(string title, params Control[] items)
        {
            var box = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, AutoSize = true, WrapContents = false, Margin = new Padding(0, 0, 0, 10) };
            box.Controls.Add(new Label { Text = title, AutoSize = true, Font = new Font(Font, FontStyle.Bold), Margin = new Padding(0, 0, 0, 4) });
            box.Controls.AddRange(items);
            return box;
        }
        var langRow = new FlowLayoutPanel { AutoSize = true, WrapContents = false };
        langRow.Controls.AddRange(new Control[] { sys, en, tr });
        var btnRow = new FlowLayoutPanel { AutoSize = true, FlowDirection = FlowDirection.RightToLeft, Anchor = AnchorStyles.Right };
        btnRow.Controls.AddRange(new Control[] { cancel, ok });

        var root = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, AutoSize = true, WrapContents = false, Padding = new Padding(16) };
        root.Controls.Add(Section(L("whatToCheck"), store, other));
        root.Controls.Add(Section(L("language"), langRow));
        root.Controls.Add(current.Hidden.Count > 0 ? Section(L("hiddenApps"), hidden) : Section(L("hiddenApps"), new Label { Text = L("none"), AutoSize = true }));
        root.Controls.Add(Section(L("about"), new Label { Text = $"Check Updates {version.Major}.{version.Minor}", AutoSize = true }, repo));
        root.Controls.Add(btnRow);
        Controls.Add(root);

        FormClosing += (s, e) =>
        {
            if (DialogResult != DialogResult.OK) return;
            var r = new Settings { Applied = current.Applied, StoreApps = store.Checked, OtherApps = other.Checked, Lang = en.Checked ? "en" : tr.Checked ? "tr" : "system" };
            foreach (var item in hidden.CheckedItems) r.Hidden.Add((string)item);
            Result = r;
        };
    }
}
