param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("gradient", "set", "current", "browse-file", "browse-folder", "scan-folder", "thumbs")]
    [string]$Action,
    [string]$Path = "",
    [string]$DataDir = "",
    [switch]$Force
)

$ErrorActionPreference = "Stop"

$helperCode = @'
using System;
using System.Runtime.InteropServices;

[ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface PondIDesktopWallpaper {
    void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID, [MarshalAs(UnmanagedType.LPWStr)] string wallpaper);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID);
}

[ComImport, Guid("C2CF3110-460E-4fc1-B9D0-8A1C0C9CC4BD")]
public class PondDesktopWallpaperClass {}

public static class PondWallpaperApi {
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool SystemParametersInfoW(uint uiAction, uint uiParam, string pvParam, uint fWinIni);

    public static string GetCurrent() {
        try {
            var dw = (PondIDesktopWallpaper)new PondDesktopWallpaperClass();
            return dw.GetWallpaper(null) ?? "";
        } catch {
            return "";
        }
    }

    public static void SetCurrent(string filePath) {
        try {
            var dw = (PondIDesktopWallpaper)new PondDesktopWallpaperClass();
            dw.SetWallpaper(null, filePath);
        } catch {
            SystemParametersInfoW(0x0014, 0, filePath, 0x01 | 0x02);
        }
    }
}
'@

if (-not ([System.Management.Automation.PSTypeName]"PondWallpaperApi").Type) {
    Add-Type -TypeDefinition $helperCode
}

$storageDir = if ($DataDir -and $DataDir.Trim().Length -gt 0) {
    $DataDir.Trim()
} else {
    Join-Path $env:TEMP "yasb-pond-wallpaper"
}
if (-not (Test-Path -LiteralPath $storageDir)) {
    New-Item -ItemType Directory -Path $storageDir -Force | Out-Null
}
$gradientPath = Join-Path $storageDir "pond-daylight-wallpaper.png"

function LerpColor([int[]]$a, [int[]]$b, [double]$t) {
    $r = [int][Math]::Round($a[0] + ($b[0] - $a[0]) * $t)
    $g = [int][Math]::Round($a[1] + ($b[1] - $a[1]) * $t)
    $bl = [int][Math]::Round($a[2] + ($b[2] - $a[2]) * $t)
    return @([Math]::Max(0, [Math]::Min(255, $r)), [Math]::Max(0, [Math]::Min(255, $g)), [Math]::Max(0, [Math]::Min(255, $bl)))
}

function Get-DaylightStops {
    $now = Get-Date
    $h = $now.Hour + ($now.Minute / 60.0) + ($now.Second / 3600.0)

    $frames = @(
        @{ h = 0.0;   c = @(@(7, 11, 25),   @(14, 26, 54),  @(27, 42, 74)) },
        @{ h = 4.5;   c = @(@(13, 19, 38),  @(36, 41, 74),  @(76, 63, 94)) },
        @{ h = 5.75;  c = @(@(46, 58, 89),  @(143, 106, 123), @(232, 168, 137)) },
        @{ h = 7.5;   c = @(@(73, 96, 112), @(137, 159, 176), @(231, 189, 167)) },
        @{ h = 11.5;  c = @(@(58, 124, 165),@(127, 179, 213), @(207, 230, 242)) },
        @{ h = 15.5;  c = @(@(74, 123, 160),@(150, 182, 206), @(232, 214, 190)) },
        @{ h = 17.75; c = @(@(44, 62, 94),  @(158, 99, 117),  @(235, 156, 108)) },
        @{ h = 19.0;  c = @(@(23, 34, 59),  @(60, 58, 99),    @(107, 76, 110)) },
        @{ h = 21.0;  c = @(@(11, 17, 36),  @(22, 35, 68),    @(35, 51, 87)) },
        @{ h = 24.0;  c = @(@(7, 11, 25),   @(14, 26, 54),    @(27, 42, 74)) }
    )

    $prev = $frames[0]
    $next = $frames[$frames.Length - 1]
    for ($i = 0; $i -lt $frames.Length - 1; $i++) {
        if ($h -ge $frames[$i].h -and $h -le $frames[$i + 1].h) {
            $prev = $frames[$i]
            $next = $frames[$i + 1]
            break
        }
    }

    $span = [Math]::Max(0.0001, $next.h - $prev.h)
    $t = [Math]::Max(0.0, [Math]::Min(1.0, ($h - $prev.h) / $span))

    return @(
        (LerpColor $prev.c[0] $next.c[0] $t),
        (LerpColor $prev.c[1] $next.c[1] $t),
        (LerpColor $prev.c[2] $next.c[2] $t)
    )
}

function Scan-ImageFolder([string]$folder) {
    if (-not $folder -or -not (Test-Path -LiteralPath $folder -PathType Container)) {
        return @()
    }
    $exts = @(".png", ".jpg", ".jpeg", ".bmp", ".webp")
    $items = Get-ChildItem -LiteralPath $folder -File -ErrorAction SilentlyContinue | Where-Object {
        $exts -contains $_.Extension.ToLowerInvariant()
    } | Sort-Object Name | Select-Object -ExpandProperty FullName
    return @($items)
}

switch ($Action) {
    "current" {
        $cur = [PondWallpaperApi]::GetCurrent()
        Write-Output (@{ current = $cur; gradientPath = $gradientPath } | ConvertTo-Json -Compress)
    }
    "gradient" {
        $cur = [PondWallpaperApi]::GetCurrent()
        if (-not $Force) {
            if ($cur -and ($cur.ToLowerInvariant() -ne $gradientPath.ToLowerInvariant())) {
                Write-Output (@{ status = "PAUSED_EXTERNAL"; current = $cur; gradientPath = $gradientPath } | ConvertTo-Json -Compress)
                exit 0
            }
        }

        Add-Type -AssemblyName System.Drawing
        Add-Type -AssemblyName System.Windows.Forms
        $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        $w = [Math]::Max(1280, [Math]::Min(3840, [int]$bounds.Width))
        $h = [Math]::Max(720, [Math]::Min(2160, [int]$bounds.Height))

        $stops = Get-DaylightStops
        $bmp = New-Object System.Drawing.Bitmap $w, $h
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $rect = New-Object System.Drawing.Rectangle 0, 0, $w, $h

        $c0 = [System.Drawing.Color]::FromArgb($stops[0][0], $stops[0][1], $stops[0][2])
        $c1 = [System.Drawing.Color]::FromArgb($stops[1][0], $stops[1][1], $stops[1][2])
        $c2 = [System.Drawing.Color]::FromArgb($stops[2][0], $stops[2][1], $stops[2][2])

        $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $c0, $c2, [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
        $cb = New-Object System.Drawing.Drawing2D.ColorBlend 3
        $cb.Positions = [float[]]@(0.0, 0.55, 1.0)
        $cb.Colors = [System.Drawing.Color[]]@($c0, $c1, $c2)
        $brush.InterpolationColors = $cb
        $g.FillRectangle($brush, $rect)

        $tmpPath = "$gradientPath.tmp.png"
        $bmp.Save($tmpPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $brush.Dispose()
        $g.Dispose()
        $bmp.Dispose()

        Move-Item -LiteralPath $tmpPath -Destination $gradientPath -Force
        [PondWallpaperApi]::SetCurrent($gradientPath)

        Write-Output (@{ status = "APPLIED"; current = $gradientPath; prev = $cur; gradientPath = $gradientPath } | ConvertTo-Json -Compress)
    }
    "set" {
        if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
            Write-Output (@{ status = "NOT_FOUND"; path = $Path } | ConvertTo-Json -Compress)
            exit 0
        }
        $resolved = (Resolve-Path -LiteralPath $Path).Path
        [PondWallpaperApi]::SetCurrent($resolved)
        Write-Output (@{ status = "APPLIED"; current = $resolved } | ConvertTo-Json -Compress)
    }
    "browse-file" {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.Application]::EnableVisualStyles()
        $owner = New-Object System.Windows.Forms.Form
        $owner.TopMost = $true
        $owner.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
        $owner.ShowInTaskbar = $false
        $owner.Size = New-Object System.Drawing.Size 1, 1
        $owner.Opacity = 0

        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = "Select Wallpaper Image(s)"
        $dlg.Filter = "Images (*.png;*.jpg;*.jpeg;*.bmp;*.webp)|*.png;*.jpg;*.jpeg;*.bmp;*.webp|All files (*.*)|*.*"
        $dlg.Multiselect = $true
        $dlg.InitialDirectory = [Environment]::GetFolderPath("MyPictures")

        $res = $dlg.ShowDialog($owner)
        $files = if ($res -eq [System.Windows.Forms.DialogResult]::OK) { @($dlg.FileNames) } else { @() }
        $dlg.Dispose()
        $owner.Dispose()
        Write-Output (@{ files = $files } | ConvertTo-Json -Compress)
    }
    "browse-folder" {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.Application]::EnableVisualStyles()
        $owner = New-Object System.Windows.Forms.Form
        $owner.TopMost = $true
        $owner.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
        $owner.ShowInTaskbar = $false
        $owner.Size = New-Object System.Drawing.Size 1, 1
        $owner.Opacity = 0

        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = "Select Wallpaper Folder"
        $dlg.SelectedPath = [Environment]::GetFolderPath("MyPictures")
        $dlg.ShowNewFolderButton = $false

        $res = $dlg.ShowDialog($owner)
        $folder = if ($res -eq [System.Windows.Forms.DialogResult]::OK) { $dlg.SelectedPath } else { "" }
        $dlg.Dispose()
        $owner.Dispose()

        $files = if ($folder) { Scan-ImageFolder $folder } else { @() }
        Write-Output (@{ folder = $folder; files = $files } | ConvertTo-Json -Compress)
    }
    "scan-folder" {
        $files = Scan-ImageFolder $Path
        Write-Output (@{ folder = $Path; files = $files } | ConvertTo-Json -Compress)
    }
    "thumbs" {
        Add-Type -AssemblyName System.Drawing
        $thumbDir = Join-Path $storageDir "pond-wp-thumbs"
        if (-not (Test-Path -LiteralPath $thumbDir)) {
            New-Item -ItemType Directory -Path $thumbDir -Force | Out-Null
        }

        $paths = @()
        if ($Path -and (Test-Path -LiteralPath $Path -PathType Leaf)) {
            try {
                $cfg = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($cfg.items) {
                    foreach ($it in $cfg.items) {
                        if ($it.path) { $paths += [string]$it.path }
                    }
                }
            } catch {}
        }

        $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
        $incDir = Join-Path $scriptDir "assets\wallpapers"
        if (Test-Path -LiteralPath $incDir -PathType Container) {
            $paths += (Scan-ImageFolder $incDir)
        }

        $sha = [System.Security.Cryptography.SHA256]::Create()
        $jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" } | Select-Object -First 1
        $encParams = New-Object System.Drawing.Imaging.EncoderParameters 1
        $encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]82)

        $tw = 368
        $th = 207
        $thumbs = @{}

        foreach ($p in ($paths | Select-Object -Unique)) {
            if (-not $p -or -not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
            try {
                $fi = Get-Item -LiteralPath $p
                $keyBytes = [Text.Encoding]::UTF8.GetBytes(($p.ToLowerInvariant() + "|" + $fi.LastWriteTimeUtc.Ticks))
                $hashBytes = $sha.ComputeHash($keyBytes)
                $hash = ([BitConverter]::ToString($hashBytes) -replace "-", "").Substring(0, 16).ToLowerInvariant()
                $thumbPath = Join-Path $thumbDir ($hash + ".jpg")

                if (-not (Test-Path -LiteralPath $thumbPath -PathType Leaf)) {
                    $src = [System.Drawing.Image]::FromFile($p)
                    try {
                        $srcW = [double]$src.Width
                        $srcH = [double]$src.Height
                        $targetRatio = [double]$tw / [double]$th
                        $srcRatio = $srcW / [Math]::Max(1.0, $srcH)
                        if ($srcRatio -gt $targetRatio) {
                            $cropH = $srcH
                            $cropW = $srcH * $targetRatio
                            $cropX = ($srcW - $cropW) / 2.0
                            $cropY = 0.0
                        } else {
                            $cropW = $srcW
                            $cropH = $srcW / $targetRatio
                            $cropX = 0.0
                            $cropY = ($srcH - $cropH) / 2.0
                        }
                        $dst = New-Object System.Drawing.Bitmap $tw, $th
                        $g = [System.Drawing.Graphics]::FromImage($dst)
                        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                        $dstRect = New-Object System.Drawing.Rectangle 0, 0, $tw, $th
                        $g.DrawImage($src, $dstRect, [float]$cropX, [float]$cropY, [float]$cropW, [float]$cropH, [System.Drawing.GraphicsUnit]::Pixel)
                        $dst.Save($thumbPath, $jpegCodec, $encParams)
                        $g.Dispose()
                        $dst.Dispose()
                    } finally {
                        $src.Dispose()
                    }
                }
                $thumbs[$p.ToLowerInvariant()] = $thumbPath
            } catch {}
        }

        $sha.Dispose()
        Write-Output (@{ thumbs = $thumbs } | ConvertTo-Json -Compress)
    }
}
