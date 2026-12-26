// Language, settings and error reasons. No WinForms here, so tests can run on any OS.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;

public static class Lang
{
    /// "system" follows Windows' display language; "en" / "tr" force one.
    public static string Choice = "system";
    public static bool Turkish => Choice == "tr" || (Choice == "system" && CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "tr");

    static readonly Dictionary<string, (string en, string tr)> Strings = new Dictionary<string, (string, string)>
    {
        ["checking"] = ("Checking…", "Kontrol ediliyor…"),
        ["updates"] = ("{0} updates available", "{0} güncelleme var"),
        ["update1"] = ("1 update available", "1 güncelleme var"),
        ["hiddenCount"] = (" ({0} hidden)", " ({0} gizli)"),
        ["allUpToDate"] = ("All up to date", "Hepsi güncel"),
        ["checkFailed"] = ("Couldn't check. Look at your internet connection", "Kontrol edilemedi. İnternet bağlantına bak"),
        ["updating"] = ("Updating {0}/{1}", "Güncelleniyor {0}/{1}"),
        ["check"] = ("Check", "Kontrol Et"),
        ["updateAll"] = ("Update All", "Hepsini Güncelle"),
        ["updateSelected"] = ("Update Selected", "Seçileni Güncelle"),
        ["update"] = ("Update", "Güncelle"),
        ["settings"] = ("Settings", "Ayarlar"),
        ["colApp"] = ("App", "Uygulama"),
        ["colInstalled"] = ("Installed", "Yüklü"),
        ["colLatest"] = ("Latest", "Yeni"),
        ["colStatus"] = ("Status", "Durum"),
        ["preparing"] = ("Preparing…", "Hazırlanıyor…"),
        ["asAdmin"] = ("Installing as administrator…", "Yönetici olarak kuruluyor…"),
        ["installing"] = ("Installing…", "Kuruluyor…"),
        ["confirming"] = ("Installed, checking…", "Kuruldu, kontrol ediliyor…"),
        ["updated"] = ("✓ Updated", "✓ Güncellendi"),
        ["finished"] = ("✓ Installer finished", "✓ Kurulum bitti"),
        ["notApplied"] = ("Windows still has the old version. Close the app or restart the PC, then check again",
                          "Windows'ta hâlâ eski sürüm var. Uygulamayı kapat ya da bilgisayarı yeniden başlat, sonra tekrar kontrol et"),
        ["doubleClick"] = ("Update (double-click)", "Güncelle (çift tık)"),
        ["truncated"] = ("Update App Installer first", "Önce Uygulama Yükleyicisi'ni güncelle"),
        ["truncatedMsg"] = ("This PC has an old winget that shortens this app's ID, so it can't be updated from here. Update \"App Installer\" in the Microsoft Store, then check again.",
                            "Bu bilgisayardaki eski winget bu uygulamanın kimliğini kısaltıyor, bu yüzden buradan güncellenemiyor. Microsoft Store'da \"Uygulama Yükleyicisi\"ni güncelle, sonra tekrar kontrol et."),
        ["confirmTitle"] = ("Update All", "Hepsini Güncelle"),
        ["confirmMsg"] = ("Update {0} apps?\n\nSome apps may close while updating. Save any unsaved work first.",
                          "{0} uygulama güncellensin mi?\n\nBazı uygulamalar güncellenirken kapanabilir; kaydedilmemiş işin varsa önce kaydet."),
        ["noWinget"] = ("winget not found", "winget bulunamadı"),
        ["noWingetMsg"] = ("Check Updates uses Windows' App Installer (winget). Install it from the Microsoft Store?",
                           "Bu uygulama Windows'un 'Uygulama Yükleyicisi' (winget) ile çalışır. Microsoft Store'dan yüklemek ister misin?"),
        ["menuUpdate"] = ("Update", "Güncelle"),
        ["menuAdmin"] = ("Retry as Administrator", "Yönetici Olarak Dene"),
        ["menuHide"] = ("Hide from List", "Listeden Kaldır"),
        ["hideHelp"] = ("Hidden apps can be turned back on in Settings.", "Kaldırılan uygulamaları Ayarlar'dan geri açabilirsin."),
        ["failAdmin"] = ("Needs administrator rights. Right-click → Retry as Administrator", "Yönetici izni gerekiyor. Sağ tık → Yönetici Olarak Dene"),
        ["failInUse"] = ("App is open. Close it and retry", "Uygulama açık. Kapatıp tekrar dene"),
        ["failNetwork"] = ("Download failed. Check your internet connection", "İndirilemedi. İnternet bağlantını kontrol et"),
        ["failReinstall"] = ("The new version has a different installer. Uninstall the app, then install it again",
                             "Yeni sürümün kurulum türü farklı. Uygulamayı kaldırıp yeniden kur"),
        ["failHash"] = ("Download didn't match. Try again later", "İndirilen dosya doğrulanamadı. Sonra tekrar dene"),
        ["failCancelled"] = ("Cancelled", "İptal edildi"),
        ["failReboot"] = ("Restart your PC, then check again", "Bilgisayarı yeniden başlat, sonra tekrar kontrol et"),
        ["failDisk"] = ("Not enough disk space", "Diskte yer yok"),
        ["failBusy"] = ("Another install is running. Retry in a minute", "Başka bir kurulum sürüyor. Biraz sonra tekrar dene"),
        ["failNoUpdate"] = ("winget has no installable update for this app", "winget bu uygulama için kurulabilir bir güncelleme bulamadı"),
        ["failOther"] = ("Update failed", "Güncellenemedi"),
        ["whatToCheck"] = ("What to check", "Neler kontrol edilsin"),
        ["storeApps"] = ("Apps from the Microsoft Store", "Microsoft Store'dan yüklenen uygulamalar"),
        ["otherApps"] = ("Other apps (winget catalog)", "Diğer uygulamalar (winget kataloğu)"),
        ["language"] = ("Language", "Dil"),
        ["system"] = ("System", "Sistem"),
        ["hiddenApps"] = ("Hidden apps (untick to show again)", "Kaldırılan uygulamalar (tekrar göstermek için işareti kaldır)"),
        ["none"] = ("None", "Yok"),
        ["about"] = ("About", "Hakkında"),
        ["ok"] = ("OK", "Tamam"),
        ["cancel"] = ("Cancel", "İptal"),
        ["selfUpdate"] = ("Check Updates {0} is available", "Check Updates {0} çıktı"),
        ["selfUpdating"] = ("Updating Check Updates…", "Check Updates güncelleniyor…"),
        ["selfFailed"] = ("Couldn't update Check Updates", "Check Updates güncellenemedi"),
        ["selfRetry"] = ("Retry", "Tekrar Dene"),
    };

    public static string L(string key, params object[] args)
    {
        if (!Strings.TryGetValue(key, out var s)) return key;
        var text = Turkish ? s.tr : s.en;
        return args.Length == 0 ? text : string.Format(text, args);
    }

    public static string Pct(double p) => Turkish ? $"%{(int)p}" : $"{(int)p}%";
}

/// Saved as simple "key=value" lines in %APPDATA%\CheckUpdates\settings.txt.
public class Settings
{
    public string Lang = "system";
    public bool StoreApps = true, OtherApps = true;
    public SortedSet<string> Hidden = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
    // app id → version we installed, for apps whose installed version Windows doesn't know. winget lists them forever.
    public Dictionary<string, string> Applied = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

    public static string DefaultPath =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "CheckUpdates", "settings.txt");

    public static Settings Parse(string text)
    {
        var s = new Settings();
        foreach (var line in text.Replace("\r", "").Split('\n'))
        {
            var i = line.IndexOf('=');
            if (i <= 0) continue;
            string k = line.Substring(0, i).Trim(), v = line.Substring(i + 1).Trim();
            if (k == "lang" && (v == "system" || v == "en" || v == "tr")) s.Lang = v;
            else if (k == "store") s.StoreApps = v != "0";
            else if (k == "other") s.OtherApps = v != "0";
            else if (k == "hide" && v.Length > 0) s.Hidden.Add(v);
            else if (k == "applied" && v.Contains("|")) s.Applied[v.Substring(0, v.IndexOf('|'))] = v.Substring(v.IndexOf('|') + 1);
        }
        return s;
    }

    public string Serialize() =>
        $"lang={Lang}\nstore={(StoreApps ? 1 : 0)}\nother={(OtherApps ? 1 : 0)}\n" + string.Concat(Hidden.Select(h => $"hide={h}\n"))
        + string.Concat(Applied.Select(a => $"applied={a.Key}|{a.Value}\n"));

    public static Settings Load(string path = null)
    {
        try { return Parse(File.ReadAllText(path ?? DefaultPath)); } catch { return new Settings(); }
    }

    public void Save(string path = null)
    {
        path = path ?? DefaultPath;
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        File.WriteAllText(path, Serialize());
    }

    /// What the main list shows: not hidden, not already installed by us, and its source is switched on.
    public bool Shows(Pkg p) =>
        !Hidden.Contains(p.Id) && !(!p.VersionKnown && Applied.TryGetValue(p.Id, out var v) && v == p.Available) && (p.Source.Equals("msstore", StringComparison.OrdinalIgnoreCase) ? StoreApps : OtherApps);
}

public class SiteRelease
{
    public string Version, Windows;
}

/// In-app updates: the website publishes version.json next to CheckUpdates.exe.
public static class SelfUpdate
{
    public const string Site = "https://check-updates.armanalis.workers.dev";
    public static string VersionUrl => Site + "/version.json";
    public static string ExeUrl => Site + "/CheckUpdates.exe";

    public static string CurrentVersion
    {
        get
        {
            var v = typeof(SelfUpdate).Assembly.GetName().Version;
            return v.Build > 0 ? v.Major + "." + v.Minor + "." + v.Build : v.Major + "." + v.Minor;
        }
    }

    /// Reads {"version":"1.3"}. Anything else is ignored, so a bad deploy cannot push a random download.
    public static string ParseVersion(string json)
    {
        if (string.IsNullOrEmpty(json)) return null;
        var m = System.Text.RegularExpressions.Regex.Match(json, "\"version\"\\s*:\\s*\"([0-9]+(?:\\.[0-9]+)*)\"");
        return m.Success ? m.Groups[1].Value : null;
    }

    public static string ParseHash(string json, string key)
    {
        if (string.IsNullOrEmpty(json) || string.IsNullOrEmpty(key)) return null;
        var m = System.Text.RegularExpressions.Regex.Match(json, "\"" + key + "\"\\s*:\\s*\"([0-9a-fA-F]{64})\"");
        return m.Success ? m.Groups[1].Value.ToLowerInvariant() : null;
    }

    public static SiteRelease ParseRelease(string json)
    {
        var version = ParseVersion(json);
        var hash = ParseHash(json, "windows");
        if (version == null || hash == null) return null;
        return new SiteRelease { Version = version, Windows = hash };
    }

    public static string Sha256Hex(string path)
    {
        using (var sha = System.Security.Cryptography.SHA256.Create())
        using (var fs = File.OpenRead(path))
            return BitConverter.ToString(sha.ComputeHash(fs)).Replace("-", "").ToLowerInvariant();
    }

    public static int[] Parts(string s)
    {
        if (string.IsNullOrEmpty(s)) return new int[0];
        var bits = s.Split('.');
        var outp = new System.Collections.Generic.List<int>();
        foreach (var b in bits)
        {
            int n;
            var digits = new string(b.TakeWhile(char.IsDigit).ToArray());
            if (digits.Length == 0 || !int.TryParse(digits, out n)) break;
            outp.Add(n);
            if (digits.Length != b.Length) break;
        }
        return outp.ToArray();
    }

    /// "1.3" > "1.2", and "1.3" == "1.3.0".
    public static bool Newer(string a, string b)
    {
        var x = Parts(a); var y = Parts(b);
        if (x.Length == 0 || y.Length == 0) return false;
        for (int i = 0; i < Math.Max(x.Length, y.Length); i++)
        {
            int p = i < x.Length ? x[i] : 0, q = i < y.Length ? y[i] : 0;
            if (p != q) return p > q;
        }
        return false;
    }

    public static bool LooksLikeExe(byte[] bytes) =>
        bytes != null && bytes.Length > 1024 && bytes[0] == (byte)'M' && bytes[1] == (byte)'Z';
}

public enum Failure { None, NeedsAdmin, InUse, Network, Hash, Cancelled, Reboot, Disk, Busy, NoUpdate, Reinstall, Other }

public static class Errors
{
    /// Maps winget's exit code (see winget's returnCodes docs) and output text to a reason the user can act on.
    public static Failure Classify(int code, string output)
    {
        switch ((uint)code)
        {
            case 0: return Failure.None;
            case 0x800704C7:                                     // ERROR_CANCELLED, e.g. UAC prompt declined
            case 0x8A15010C: return Failure.Cancelled;           // cancelled in the installer
            case 0x80070005:                                     // E_ACCESSDENIED
            case 0x8A150019: return Failure.NeedsAdmin;          // command requires administrator
            case 0x8A150011:                                     // installer hash mismatch
            case 0x8A15002E: return Failure.Hash;                // download size mismatch
            case 0x8A150010:                                     // no installer for this system
            case 0x8A15002B: return Failure.NoUpdate;            // no applicable upgrade
            case 0x8A15008E:                                     // new version uses another install technology
            case 0x8A150114: return Failure.Reinstall;           // installer can't upgrade
            case 0x8A150101:                                     // package in use
            case 0x8A150103:                                     // file in use
            case 0x8A150111: return Failure.InUse;               // package in use by another app
            case 0x8A150102: return Failure.Busy;                // another install in progress
            case 0x8A150105: return Failure.Disk;                // disk full
            case 0x8A150008:                                     // download failed
            case 0x8A150086:                                     // empty download
            case 0x8A150107: return Failure.Network;             // no network
            case 0x8A150109:                                     // reboot required to finish
            case 0x8A15010A:                                     // reboot required before the install
            case 0x8A15010B: return Failure.Reboot;              // PC will restart
        }
        var o = (output ?? "").ToLowerInvariant();
        if (o.Contains("administrator") || o.Contains("access is denied") || o.Contains("elevation")) return Failure.NeedsAdmin;
        if (o.Contains("currently running") || o.Contains("in use")) return Failure.InUse;
        if (o.Contains("internet") || o.Contains("network") || o.Contains("could not resolve")) return Failure.Network;
        if (o.Contains("hash does not match")) return Failure.Hash;
        if (o.Contains("cancel")) return Failure.Cancelled;
        return Failure.Other;
    }

    public static string Message(Failure f, int code)
    {
        switch (f)
        {
            case Failure.NeedsAdmin: return Lang.L("failAdmin");
            case Failure.InUse: return Lang.L("failInUse");
            case Failure.Network: return Lang.L("failNetwork");
            case Failure.Hash: return Lang.L("failHash");
            case Failure.Cancelled: return Lang.L("failCancelled");
            case Failure.Reboot: return Lang.L("failReboot");
            case Failure.Disk: return Lang.L("failDisk");
            case Failure.Busy: return Lang.L("failBusy");
            case Failure.NoUpdate: return Lang.L("failNoUpdate");
            case Failure.Reinstall: return Lang.L("failReinstall");
            default: return Lang.L("failOther") + $" (0x{code:X8})";
        }
    }
}
