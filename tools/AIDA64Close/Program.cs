using System.Diagnostics;
using System.Runtime.InteropServices;

internal static class Program
{
    private const uint WmClose = 0x0010;
    private const uint SmtoAbortIfHung = 0x0002;

    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern IntPtr SendMessageTimeout(
        IntPtr hWnd, uint message, IntPtr wParam, IntPtr lParam,
        uint flags, uint timeout, out IntPtr result);

    [STAThread]
    private static void Main()
    {
        // Find all AIDA64 processes; never terminate them forcibly.
        var processes = Process.GetProcessesByName("aida64");
        if (processes.Length == 0)
            return;

        var processIds = processes.Select(p => (uint)p.Id).ToHashSet();
        var windows = new List<IntPtr>();

        EnumWindows((hWnd, _) =>
        {
            GetWindowThreadProcessId(hWnd, out uint ownerPid);
            if (processIds.Contains(ownerPid))
                windows.Add(hWnd);

            return true;
        }, IntPtr.Zero);

        // Ask every AIDA64 top-level window to close normally.
        foreach (IntPtr hWnd in windows)
        {
            SendMessageTimeout(
                hWnd, WmClose, IntPtr.Zero, IntPtr.Zero,
                SmtoAbortIfHung, 2000, out _);
        }

        // Give AIDA64 time to finish its own shutdown sequence.
        Thread.Sleep(2000);

        // Intentionally do not call Kill(): if AIDA64 remains in the tray
        // or ignores WM_CLOSE, leave it running rather than force-stop it.
    }
}
