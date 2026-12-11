# Draw the application icon before compiling the generated Flutter runner.
param([string]$Path = 'windows/runner/resources/app_icon.ico')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class IconNative {
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr hIcon);
}
'@
$bitmap = [System.Drawing.Bitmap]::new(64,64)
$g = [System.Drawing.Graphics]::FromImage($bitmap)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.Clear([System.Drawing.Color]::FromArgb(35,30,55))
$amber = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255,194,110))
$violet = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(178,150,245))
$g.FillPolygon($violet,[System.Drawing.Point[]]@(
    [System.Drawing.Point]::new(15,31),[System.Drawing.Point]::new(32,39),
    [System.Drawing.Point]::new(49,31),[System.Drawing.Point]::new(49,45),
    [System.Drawing.Point]::new(32,53),[System.Drawing.Point]::new(15,45)))
$g.FillPolygon($amber,[System.Drawing.Point[]]@(
    [System.Drawing.Point]::new(5,25),[System.Drawing.Point]::new(32,11),
    [System.Drawing.Point]::new(59,25),[System.Drawing.Point]::new(32,39)))
$pen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,194,110),3)
$g.DrawLine($pen,55,28,55,43)
$h = $bitmap.GetHicon()
$icon = [System.Drawing.Icon]::FromHandle($h)
try {
    $stream = [System.IO.File]::Create([System.IO.Path]::GetFullPath($Path))
    try { $icon.Save($stream) } finally { $stream.Dispose() }
} finally {
    $icon.Dispose()
    [void][IconNative]::DestroyIcon($h)
    $pen.Dispose(); $amber.Dispose(); $violet.Dispose(); $g.Dispose(); $bitmap.Dispose()
}
