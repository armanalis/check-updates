// Downloads the new CheckUpdates.exe from the website and replaces this running copy.
using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Text;
using System.Windows.Forms;

static class SelfUpdateApply
{
    public static SiteRelease FetchSiteRelease()
    {
        ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
        using (var wc = new WebClient())
        {
            wc.CachePolicy = new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
            return SelfUpdate.ParseRelease(wc.DownloadString(SelfUpdate.VersionUrl));
        }
    }

    public static void DownloadExe(string dest, Action<int> progress)
    {
        ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
        var done = new System.Threading.ManualResetEvent(false);
        Exception error = null;
        using (var wc = new WebClient())
        {
            wc.CachePolicy = new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
            wc.DownloadProgressChanged += (s, e) => progress(e.ProgressPercentage);
            wc.DownloadFileCompleted += (s, e) =>
            {
                error = e.Error;
                done.Set();
            };
            wc.DownloadFileAsync(new Uri(SelfUpdate.ExeUrl), dest);
            if (!done.WaitOne(TimeSpan.FromMinutes(2))) throw new TimeoutException("download");
        }
        if (error != null) throw error;
    }

    public static void Verify(string path, SiteRelease release)
    {
        var bytes = File.ReadAllBytes(path);
        if (!SelfUpdate.LooksLikeExe(bytes)) throw new InvalidDataException("not an exe");
        if (SelfUpdate.Sha256Hex(path) != release.Windows) throw new InvalidDataException("hash mismatch");
        var info = FileVersionInfo.GetVersionInfo(path);
        var got = info.FileVersion ?? info.ProductVersion ?? "";
        if (!SelfUpdate.Newer(got, SelfUpdate.CurrentVersion) || SelfUpdate.Newer(release.Version, got))
            throw new InvalidDataException("version mismatch");
    }

    /// If a previous update left the old exe beside a missing current file, put it back.
    public static void Repair()
    {
        var current = Application.ExecutablePath;
        var bak = current + ".old";
        var staged = current + ".new";
        try { if (File.Exists(staged)) File.Delete(staged); } catch { }
        try
        {
            if (File.Exists(current) && File.Exists(bak)) File.Delete(bak);
            else if (!File.Exists(current) && File.Exists(bak)) File.Move(bak, current);
        }
        catch { }
    }

    /// Windows cannot overwrite a running exe, so a helper waits for this process to exit, swaps the file, and reopens it.
    public static void ReplaceAndRestart(string staged)
    {
        var current = Application.ExecutablePath;
        var dir = Path.GetDirectoryName(current);
        if (!IsWritable(dir)) throw new UnauthorizedAccessException(dir);

        var ps1 = Path.Combine(Path.GetTempPath(), "check-updates-apply-" + Guid.NewGuid().ToString("N") + ".ps1");
        File.WriteAllText(ps1, @"
param([int]$WaitPid, [string]$Current, [string]$Staged)
$deadline = (Get-Date).AddSeconds(30)
while ((Get-Process -Id $WaitPid -ErrorAction SilentlyContinue) -and ((Get-Date) -lt $deadline)) {
  Start-Sleep -Milliseconds 200
}
$Old = $Current + '.old'
$ErrorActionPreference = 'Stop' # else a locked file is ignored and the backup is deleted
try {
  if (Test-Path -LiteralPath $Old) { Remove-Item -LiteralPath $Old -Force }
  Move-Item -LiteralPath $Current -Destination $Old -Force
  Move-Item -LiteralPath $Staged -Destination $Current -Force
  $p = Start-Process -FilePath $Current -PassThru
  Start-Sleep -Seconds 2
  if ($p.HasExited) { throw 'new exe exited' }
  Remove-Item -LiteralPath $Old -Force -ErrorAction SilentlyContinue
} catch {
  if (Test-Path -LiteralPath $Old) { Move-Item -LiteralPath $Old -Destination $Current -Force }
  Start-Process -FilePath $Current
}
Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue
", new UTF8Encoding(true));

        int pid = Process.GetCurrentProcess().Id;
        Process.Start(new ProcessStartInfo
        {
            FileName = "powershell.exe",
            Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + ps1 + "\" -WaitPid " + pid
                + " -Current \"" + current + "\" -Staged \"" + staged + "\"",
            UseShellExecute = false,
            CreateNoWindow = true
        });
        Application.Exit();
    }

    public static bool IsWritable(string dir)
    {
        try
        {
            var probe = Path.Combine(dir, "cu-write-test");
            File.WriteAllText(probe, "ok");
            File.Delete(probe);
            return true;
        }
        catch { return false; }
    }
}
