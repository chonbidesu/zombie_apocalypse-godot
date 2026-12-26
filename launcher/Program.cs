using Velopack;

namespace Malton.Launcher;

internal static class Program
{
#if LOCAL_UPDATE_TEST
    private const string FeedUrl = "http://127.0.0.1:48731/";
    internal const string WindowTitle = "Malton Reborn (Local Update Test)";
#else
    private const string FeedUrl = "https://maltonreborn.jaredscratch.ca/updates/windows-beta/";
    internal const string WindowTitle = "Malton Reborn";
#endif

    [STAThread]
    private static void Main(string[] args)
    {
        VelopackApp.Build().SetAutoApplyOnStartup(false).Run();

        using var instance = new Mutex(true, @"Local\MaltonRebornLauncher", out bool firstInstance);
        if (!firstInstance)
            return;

        ApplicationConfiguration.Initialize();
        using var window = new LauncherWindow(new UpdateManager(FeedUrl), new Uri(FeedUrl), args);
        Application.Run(window);
    }
}
