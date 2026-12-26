using System.Diagnostics;
using System.Globalization;
using Microsoft.Win32;
using Velopack;

namespace Malton.Launcher;

internal sealed class LauncherWindow : Form
{
    private const string GameName = "MaltonReborn";
    private const string DiscordUrl = "https://discord.gg/87je7jgZ9S";
    private readonly UpdateManager updates;
    private readonly string gamePath = Path.Combine(AppContext.BaseDirectory, GameName + ".exe");
    private readonly Label status = new() { Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft };
    private readonly Label lastCheckLabel = new() { Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft };
    private readonly ProgressBar progress = new() { Dock = DockStyle.Fill, Visible = false };
    private readonly Button play;
    private readonly Button updateAction;
    private readonly Button notes;
    private readonly string checkRegistryKey;
    private UpdateInfo? available;
    private CancellationTokenSource? downloadCancellation;
    private bool checking;
    private bool downloading;
    private bool startingGame;
    private bool CanInstallUpdate => available != null || (updates.IsInstalled && updates.UpdatePendingRestart != null);
#if LOCAL_UPDATE_TEST
    private readonly bool verifyUpdateOnStartup;
    private readonly bool verifyPlayOnStartup;
#endif

    public LauncherWindow(UpdateManager updates, Uri feedUrl, string[] args)
    {
        this.updates = updates;
        checkRegistryKey = $@"Software\{updates.AppId ?? GameName}\Launcher";
#if LOCAL_UPDATE_TEST
        verifyUpdateOnStartup = args.Contains("--verify-update");
        verifyPlayOnStartup = args.Contains("--verify-play");
#endif
        Text = Program.WindowTitle;
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        StartPosition = FormStartPosition.CenterScreen;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        ClientSize = new Size(610, 270);
        AutoScaleMode = AutoScaleMode.Font;
        Font = new Font("Segoe UI", 10);
        BackColor = Color.FromArgb(22, 29, 24);
        ForeColor = Color.FromArgb(232, 238, 224);

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(24), ColumnCount = 1, RowCount = 6 };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 48));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 28));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 24));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 18));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 52));
        layout.Controls.Add(new Label
        {
            Text = "Malton Reborn", Dock = DockStyle.Fill, Font = new Font("Segoe UI Semibold", 25),
            TextAlign = ContentAlignment.MiddleLeft, UseMnemonic = false,
        }, 0, 0);
        layout.Controls.Add(new Label
        {
            Text = updates.IsInstalled ? $"Installed version {updates.CurrentVersion}" : "Unpackaged launcher",
            Dock = DockStyle.Fill, ForeColor = Color.FromArgb(171, 194, 160), TextAlign = ContentAlignment.MiddleLeft,
        }, 0, 1);
        lastCheckLabel.ForeColor = Color.FromArgb(171, 194, 160);
        ShowLastCheck(LoadLastCheck());
        layout.Controls.Add(lastCheckLabel, 0, 2);
        layout.Controls.Add(status, 0, 3);
        layout.Controls.Add(progress, 0, 4);

        var actions = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false, Padding = new Padding(0, 8, 0, 0) };
        play = AddButton(actions, "Play", primary: true);
        updateAction = AddButton(actions, "Check for updates");
        notes = AddButton(actions, "Release notes");
        var discord = AddButton(actions, "Discord");
        layout.Controls.Add(actions, 0, 5);
        Controls.Add(layout);
        AcceptButton = play;

        play.Click += async (_, _) => await PlayAsync();
        notes.Click += (_, _) => ReleaseNotes.Show(this, feedUrl);
        discord.Click += (_, _) => OpenDiscord();
        updateAction.Click += async (_, _) =>
        {
            if (downloadCancellation != null)
                downloadCancellation.Cancel();
            else if (CanInstallUpdate)
                await InstallAsync();
            else
                await CheckAsync();
        };
        Shown += async (_, _) =>
        {
            await CheckAsync();
#if LOCAL_UPDATE_TEST
            if (verifyUpdateOnStartup && CanInstallUpdate)
                await InstallAsync();
            if (verifyPlayOnStartup && play.Enabled)
                await PlayAsync();
#endif
        };
        FormClosing += (_, eventArgs) => eventArgs.Cancel = downloading;
        RefreshButtons();
    }

    private Button AddButton(FlowLayoutPanel actions, string text, bool primary = false)
    {
        var button = new Button
        {
            Text = text, AutoSize = true, MinimumSize = new Size(104, 36),
            Padding = new Padding(10, 0, 10, 0), Margin = new Padding(0, 0, 8, 0),
            FlatStyle = FlatStyle.Flat, BackColor = primary ? Color.FromArgb(168, 202, 143) : Color.FromArgb(40, 52, 43),
            ForeColor = primary ? Color.FromArgb(22, 29, 24) : ForeColor, UseVisualStyleBackColor = false,
        };
        actions.Controls.Add(button);
        return button;
    }

    private void RefreshButtons()
    {
        play.Enabled = !downloading && !startingGame && File.Exists(gamePath);
        updateAction.Enabled = downloadCancellation != null || (updates.IsInstalled && !checking && !downloading && !startingGame);
        updateAction.Text = downloadCancellation != null ? "Cancel download" : checking ? "Checking…"
            : downloading ? "Installing…" : CanInstallUpdate ? "Install update" : "Check for updates";
        notes.Enabled = !downloading;
    }

    private DateTimeOffset? LoadLastCheck()
    {
        try
        {
            string? value = Registry.GetValue($@"HKEY_CURRENT_USER\{checkRegistryKey}", "LastUpdateCheck", null) as string;
            return DateTimeOffset.TryParseExact(value, "O", CultureInfo.InvariantCulture, DateTimeStyles.None, out var checkedAt)
                ? checkedAt : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or System.Security.SecurityException)
        {
            Trace.TraceWarning("Could not read last update check: {0}", error);
            return null;
        }
    }

    private void RecordLastCheck()
    {
        var checkedAt = DateTimeOffset.UtcNow;
        ShowLastCheck(checkedAt);
        try
        {
            Registry.SetValue($@"HKEY_CURRENT_USER\{checkRegistryKey}", "LastUpdateCheck", checkedAt.ToString("O", CultureInfo.InvariantCulture));
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or System.Security.SecurityException)
        {
            Trace.TraceWarning("Could not save last update check: {0}", error);
        }
    }

    private void ShowLastCheck(DateTimeOffset? checkedAt)
    {
        lastCheckLabel.Text = checkedAt is { } time ? $"Last checked: {time.ToLocalTime():g}" : "Last checked: Never";
    }

    private void OpenDiscord()
    {
        try
        {
            using var browser = Process.Start(new ProcessStartInfo(DiscordUrl) { UseShellExecute = true });
        }
        catch (System.ComponentModel.Win32Exception)
        {
            MessageBox.Show(this, $"Couldn’t open Discord. Open this link in your browser:\n{DiscordUrl}", "Discord");
        }
    }

    private async Task CheckAsync()
    {
        if (!updates.IsInstalled)
        {
            status.Text = "Run the Velopack installer to enable updates.";
            return;
        }

        checking = true;
        status.Text = "Checking for updates…";
        RefreshButtons();
        try
        {
            available = await updates.CheckForUpdatesAsync().WaitAsync(TimeSpan.FromSeconds(10));
            RecordLastCheck();
            status.Text = available != null ? $"Version {available.TargetFullRelease.Version} is ready to download."
                : updates.UpdatePendingRestart != null ? "A downloaded update is ready to install."
                : "You have the latest version.";
        }
        catch (Exception error)
        {
            Trace.TraceWarning("Update check failed: {0}", error);
            status.Text = "Couldn’t check for updates. You can play the installed version or try again.";
        }
        finally
        {
            checking = false;
            RefreshButtons();
        }
    }

    private async Task InstallAsync()
    {
        if (GameIsRunning())
        {
            status.Text = "Close Malton Reborn before installing the update.";
            return;
        }

        downloading = true;
        RefreshButtons();
        try
        {
            VelopackAsset? target = available?.TargetFullRelease ?? updates.UpdatePendingRestart;
            if (target == null)
                return;

            if (available != null && updates.UpdatePendingRestart?.Version != target.Version)
            {
                using var cancellation = new CancellationTokenSource();
                downloadCancellation = cancellation;
                RefreshButtons();
                status.Text = $"Downloading version {target.Version}…";
                progress.Value = 0;
                progress.Visible = true;
                var report = new Progress<int>(percent => progress.Value = Math.Clamp(percent, 0, 100));
                await updates.DownloadUpdatesAsync(available, ((IProgress<int>)report).Report, cancellation.Token);
                downloadCancellation = null;
                RefreshButtons();
            }

            if (GameIsRunning())
            {
                status.Text = "Update downloaded. Close Malton Reborn, then choose Install update.";
                return;
            }

            status.Text = "Installing update…";
            updates.ApplyUpdatesAndRestart(target);
        }
        catch (OperationCanceledException)
        {
            status.Text = "Download canceled. You can still play the installed version.";
        }
        catch (Exception error)
        {
            Trace.TraceError("Update failed: {0}", error);
            status.Text = "Couldn’t install the update. You can play the installed version or try again.";
        }
        finally
        {
            downloadCancellation = null;
            progress.Visible = false;
            downloading = false;
            RefreshButtons();
        }
    }

    private async Task PlayAsync()
    {
        if (GameIsRunning())
        {
            status.Text = "Malton Reborn is already running.";
            return;
        }

        startingGame = true;
        RefreshButtons();
        try
        {
            var startInfo = new ProcessStartInfo(gamePath) { WorkingDirectory = AppContext.BaseDirectory };
#if LOCAL_UPDATE_TEST
            // Keep the test profile outside Velopack's replaceable application directory.
            startInfo.Environment["APPDATA"] = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "MaltonRebornLocalTestData");
            if (verifyPlayOnStartup)
            {
                startInfo.ArgumentList.Add("--headless");
                startInfo.ArgumentList.Add("--quit-after");
                startInfo.ArgumentList.Add("180");
            }
#endif
            using var game = Process.Start(startInfo)
                ?? throw new InvalidOperationException("The game process did not start.");
            Hide();
            await game.WaitForExitAsync();
            if (game.ExitCode == 0)
                Close();
            else
            {
                status.Text = $"The game exited with code {game.ExitCode}. You can try launching it again.";
                Show();
            }
        }
        catch (Exception error)
        {
            Trace.TraceError("Game did not start: {0}", error);
            status.Text = "Couldn’t start Malton Reborn. Check that the game files are installed.";
            Show();
        }
        finally
        {
            startingGame = false;
            if (!IsDisposed)
                RefreshButtons();
        }
    }

    private static bool GameIsRunning()
    {
        Process[] games = Process.GetProcessesByName(GameName);
        foreach (Process game in games)
            game.Dispose();
        return games.Length > 0;
    }
}
