// New winget versions print their progress bar only to a console, not to a program that reads their output.
// Windows can give winget a console without a window (ConPTY, Windows 10 1809+, the same minimum as winget itself).
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using Microsoft.Win32.SafeHandles;

static class HiddenConsole
{
    /// Runs the command and streams what it prints. Null = Windows could not start it this way, and nothing ran.
    public static (int code, string output)? Run(string command, Action<string> onChunk)
    {
        if (!CreatePipe(out var inRead, out var inWrite, IntPtr.Zero, 0)) return null;
        if (!CreatePipe(out var outRead, out var outWrite, IntPtr.Zero, 0)) return null;
        using (inWrite) using (outRead)
        {
            var made = CreatePseudoConsole(new Coord { X = 160, Y = 50 }, inRead, outWrite, 0, out var console);
            inRead.Dispose(); outWrite.Dispose(); // the console has its own copies
            if (made != 0) return null;

            var size = IntPtr.Zero;
            InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref size); // first call only returns the size
            var attributes = Marshal.AllocHGlobal(size);
            var start = new StartupInfoEx { Attributes = attributes };
            start.cb = Marshal.SizeOf(start);
            start.dwFlags = 0x100; // STARTF_USESTDHANDLES with no handles: write to the console, not to our own output
            var process = new ProcessInfo();
            var started = InitializeProcThreadAttributeList(attributes, 1, 0, ref size)
                && UpdateProcThreadAttribute(attributes, 0, (IntPtr)0x20016 /* PSEUDOCONSOLE */, console, (IntPtr)IntPtr.Size, IntPtr.Zero, IntPtr.Zero)
                && CreateProcess(null, new StringBuilder(command), IntPtr.Zero, IntPtr.Zero, false, 0x80000 /* EXTENDED_STARTUPINFO */, IntPtr.Zero, null, ref start, out process);
            if (started) DeleteProcThreadAttributeList(attributes);
            Marshal.FreeHGlobal(attributes);
            if (!started) { ClosePseudoConsole(console); return null; }

            // closing the console ends the read loop below
            var closing = Task.Run(() => { WaitForSingleObject(process.hProcess, uint.MaxValue); ClosePseudoConsole(console); });
            var all = new StringBuilder();
            using (var reader = new StreamReader(new FileStream(outRead, FileAccess.Read), Encoding.UTF8))
            {
                var buf = new char[4096];
                int n;
                while ((n = reader.Read(buf, 0, buf.Length)) > 0)
                {
                    var text = PlainText(new string(buf, 0, n));
                    all.Append(text);
                    onChunk?.Invoke(text);
                }
            }
            closing.Wait();
            GetExitCodeProcess(process.hProcess, out var code);
            CloseHandle(process.hThread); CloseHandle(process.hProcess);
            return (code, all.ToString());
        }
    }

    /// Removes the console's color and cursor codes.
    public static string PlainText(string s) => Regex.Replace(s, @"\x1B(\[[0-9;?]*[ -/]*[@-~]|\][^\x07\x1B]*(\x07|\x1B\\)?|[@-Z\\^_])", "");

    [StructLayout(LayoutKind.Sequential)] struct Coord { public short X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct ProcessInfo { public IntPtr hProcess, hThread; public int pid, tid; }
    [StructLayout(LayoutKind.Sequential)] struct StartupInfoEx
    {
        public int cb; public IntPtr reserved, desktop, title;
        public int x, y, width, height, columns, rows, fill, dwFlags; public short show, reserved2Size; public IntPtr reserved2, stdIn, stdOut, stdErr;
        public IntPtr Attributes;
    }
    [DllImport("kernel32")] static extern bool CreatePipe(out SafeFileHandle read, out SafeFileHandle write, IntPtr security, int size);
    [DllImport("kernel32")] static extern int CreatePseudoConsole(Coord size, SafeFileHandle input, SafeFileHandle output, uint flags, out IntPtr console);
    [DllImport("kernel32")] static extern void ClosePseudoConsole(IntPtr console);
    [DllImport("kernel32")] static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
    [DllImport("kernel32")] static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attribute, IntPtr value, IntPtr size, IntPtr old, IntPtr oldSize);
    [DllImport("kernel32")] static extern void DeleteProcThreadAttributeList(IntPtr list);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern bool CreateProcess(string app, StringBuilder command, IntPtr processSecurity, IntPtr threadSecurity,
        bool inherit, uint flags, IntPtr environment, string folder, ref StartupInfoEx start, out ProcessInfo process);
    [DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr handle, uint ms);
    [DllImport("kernel32")] static extern bool GetExitCodeProcess(IntPtr process, out int code);
    [DllImport("kernel32")] static extern bool CloseHandle(IntPtr handle);
}
