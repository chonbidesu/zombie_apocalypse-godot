namespace Malton.Launcher;

internal static class ReleaseNotes
{
    private const string Heading = "Malton Reborn release history";
    private static readonly HttpClient Web = new()
    {
        Timeout = TimeSpan.FromSeconds(8),
        MaxResponseContentBufferSize = 128 * 1024,
    };

    internal static void Show(Form owner, Uri feedUrl)
    {
        using var dialog = new Form
        {
            Text = "Malton Reborn release notes", ClientSize = new Size(650, 490), MinimumSize = new Size(460, 330),
            StartPosition = FormStartPosition.CenterParent, ShowInTaskbar = false, MinimizeBox = false,
            Font = owner.Font, BackColor = owner.BackColor, ForeColor = owner.ForeColor,
        };
        using var stop = new CancellationTokenSource();
        string bundled = ReadBundled();
        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(16), RowCount = 3, ColumnCount = 1 };
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 30));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 42));
        var status = new Label { Text = "Checking for newer release notes…", Dock = DockStyle.Fill };
        var history = new RichTextBox
        {
            Text = bundled, ReadOnly = true, Dock = DockStyle.Fill, DetectUrls = false,
            AccessibleName = "Release notes history", BackColor = Color.FromArgb(32, 42, 35), ForeColor = owner.ForeColor,
        };
        var close = new Button { Text = "Close", DialogResult = DialogResult.Cancel, Anchor = AnchorStyles.Right, AutoSize = true };
        layout.Controls.Add(status, 0, 0);
        layout.Controls.Add(history, 0, 1);
        layout.Controls.Add(close, 0, 2);
        dialog.Controls.Add(layout);
        dialog.CancelButton = close;
        dialog.Shown += async (_, _) =>
        {
            string? latest = await FetchLatestAsync(feedUrl, ReadLatestVersion(bundled), stop.Token);
            if (stop.IsCancellationRequested)
                return;

            if (latest != null && latest != history.Text)
                history.Text = latest;
            status.Text = latest == null ? "Showing the history included with your installed version." : "Showing the history from the Malton Reborn website.";
        };
        dialog.FormClosed += (_, _) => stop.Cancel();
        dialog.ShowDialog(owner);
        stop.Cancel();
    }

    internal static string ReadBundled()
    {
        using var reader = new StreamReader(typeof(ReleaseNotes).Assembly.GetManifestResourceStream("Malton.ReleaseNotes.txt")!);
        return reader.ReadToEnd();
    }

    internal static async Task<string?> FetchLatestAsync(Uri feedUrl, Version? installedNotes, CancellationToken stop)
    {
        try
        {
            string notes = await Web.GetStringAsync(new Uri(feedUrl, "release-notes.txt"), stop);
            Version? latest = ReadLatestVersion(notes);
            return latest != null && (installedNotes == null || latest >= installedNotes) ? notes : null;
        }
        catch (Exception error) when (error is HttpRequestException or OperationCanceledException)
        {
            return null;
        }
    }

    internal static Version? ReadLatestVersion(string notes)
    {
        using var reader = new StringReader(notes);
        if (reader.ReadLine() != Heading)
            return null;

        string? line;
        do { line = reader.ReadLine(); } while (line != null && string.IsNullOrWhiteSpace(line));
        return Version.TryParse(line, out Version? version) ? version : null;
    }
}
