param(
    [long]$WindowHandle,
    [int]$ExpectedWidth,
    [int]$ExpectedHeight
)

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class MailboatHitTest {
    [StructLayout(LayoutKind.Sequential)]
    public struct Point {
        public int X;
        public int Y;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct Rect {
        public int Left, Top, Right, Bottom;
    }
    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")]
    public static extern IntPtr WindowFromPoint(Point point);
    [DllImport("user32.dll")]
    public static extern bool GetClientRect(IntPtr window, out Rect rect);
    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr window, out Rect rect);
    [DllImport("user32.dll")]
    public static extern bool ClientToScreen(IntPtr window, ref Point point);
    [DllImport("user32.dll")]
    public static extern int GetWindowRgnBox(IntPtr window, out Rect rect);
    [DllImport("user32.dll")]
    public static extern int GetWindowRgn(IntPtr window, IntPtr region);
    [DllImport("gdi32.dll")]
    public static extern IntPtr CreateRectRgn(int left, int top, int right, int bottom);
    [DllImport("gdi32.dll")]
    public static extern bool PtInRegion(IntPtr region, int x, int y);
    [DllImport("gdi32.dll")]
    public static extern bool DeleteObject(IntPtr region);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowText(IntPtr window, System.Text.StringBuilder title, int max);
}
'@

[MailboatHitTest]::SetProcessDPIAware() | Out-Null
$handle = [IntPtr]$WindowHandle
$client = New-Object 'MailboatHitTest+Rect'
$bounds = New-Object 'MailboatHitTest+Rect'
$region = New-Object 'MailboatHitTest+Rect'
[MailboatHitTest]::GetClientRect($handle, [ref]$client) | Out-Null
[MailboatHitTest]::GetWindowRect($handle, [ref]$bounds) | Out-Null
$regionKind = [MailboatHitTest]::GetWindowRgnBox($handle, [ref]$region)
$outside = [MailboatHitTest+Point]@{ X = ($client.Right * 30 / 560); Y = ($client.Bottom * 80 / 200) }
$inside = [MailboatHitTest+Point]@{ X = ($client.Right * 415 / 560); Y = ($client.Bottom * 178 / 200) }
[MailboatHitTest]::ClientToScreen($handle, [ref]$outside) | Out-Null
[MailboatHitTest]::ClientToScreen($handle, [ref]$inside) | Out-Null
$outsideWindow = [MailboatHitTest]::WindowFromPoint($outside).ToInt64()
$insideWindow = [MailboatHitTest]::WindowFromPoint($inside).ToInt64()
$nativeRegion = [MailboatHitTest]::CreateRectRgn(0, 0, 0, 0)
$hasNativeRegion = [MailboatHitTest]::GetWindowRgn($handle, $nativeRegion) -gt 0
$containsOutside = [MailboatHitTest]::PtInRegion($nativeRegion, ($outside.X - $bounds.Left), ($outside.Y - $bounds.Top))
$containsRestore = [MailboatHitTest]::PtInRegion($nativeRegion, ($inside.X - $bounds.Left), ($inside.Y - $bounds.Top))
[MailboatHitTest]::DeleteObject($nativeRegion) | Out-Null
if (-not $hasNativeRegion -or $containsOutside -or -not $containsRestore) {
    $windowTitle = New-Object System.Text.StringBuilder 256
    [MailboatHitTest]::GetWindowText([IntPtr]$insideWindow, $windowTitle, 256) | Out-Null
    Write-Output "Outside handle $outsideWindow, restore handle $insideWindow ($windowTitle), expected $WindowHandle. Region $regionKind bounds $($region.Left),$($region.Top)-$($region.Right),$($region.Bottom). Window $($bounds.Left),$($bounds.Top)-$($bounds.Right),$($bounds.Bottom). Client $($client.Right)x$($client.Bottom), Godot ${ExpectedWidth}x${ExpectedHeight}."
    exit 1
}
if ($insideWindow -ne $WindowHandle -or $outsideWindow -eq $WindowHandle) {
    Write-Output 'Win32 confirmed the hit region. The desktop did not resolve the live restore point to the companion window.'
} else {
    Write-Output 'Win32 confirmed both the hit region and live desktop hit testing.'
}
