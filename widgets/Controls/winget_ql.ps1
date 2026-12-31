param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("search", "list", "install", "uninstall", "extraApps", "browseFolder")]
    [string]$Action,

    [string]$Query = "",
    [string]$Id = "",
    [string]$IconDir = "",
    [string]$ScopesFile = ""
)

[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

function Parse-WingetTable {
    param([string[]]$Lines)

    $sepIdx = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match '^\-{10,}$') {
            $sepIdx = $i
            break
        }
    }
    if ($sepIdx -lt 1) {
        return @()
    }

    $header = $Lines[$sepIdx - 1]
    $idCol = $header.IndexOf("Id")
    $verCol = $header.IndexOf("Version")
    if ($idCol -le 0 -or $verCol -le $idCol) {
        return @()
    }

    $tailCols = @()
    foreach ($colName in @("Match", "Available", "Source")) {
        $p = $header.IndexOf($colName, $verCol)
        if ($p -gt $verCol) {
            $tailCols += $p
        }
    }
    $verEnd = if ($tailCols.Count -gt 0) { ($tailCols | Measure-Object -Minimum).Minimum } else { [int]::MaxValue }

    $items = @()
    for ($i = $sepIdx + 1; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line.Length -le $idCol) { continue }

        $name = $line.Substring(0, [Math]::Min($idCol, $line.Length)).Trim()
        $idEnd = [Math]::Min($verCol, $line.Length)
        if ($idEnd -le $idCol) { continue }
        $pkgId = $line.Substring($idCol, $idEnd - $idCol).Trim()

        $ver = ""
        if ($line.Length -gt $verCol) {
            $vEnd = [Math]::Min($verEnd, $line.Length)
            if ($vEnd -gt $verCol) {
                $ver = $line.Substring($verCol, $vEnd - $verCol).Trim()
            }
        }

        if (-not [string]::IsNullOrWhiteSpace($name) -and -not [string]::IsNullOrWhiteSpace($pkgId)) {
            $items += [PSCustomObject]@{
                name    = $name
                id      = $pkgId
                version = $ver
            }
        }
    }
    return $items
}

if ($Action -eq "search") {
    $q = ($Query -replace '[\r\n"]', ' ').Trim()
    if ($q.Length -lt 2) {
        Write-Output '{"items":[]}'
        exit 0
    }
    $raw = & winget search $q --source winget --accept-source-agreements 2>$null
    $parsed = @(Parse-WingetTable -Lines $raw | Select-Object -First 15)
    [PSCustomObject]@{ items = $parsed } | ConvertTo-Json -Depth 4 -Compress
    exit 0
}

if ($Action -eq "list") {
    $raw = & winget list --accept-source-agreements 2>$null
    $parsed = @(Parse-WingetTable -Lines $raw)
    [PSCustomObject]@{ items = $parsed } | ConvertTo-Json -Depth 4 -Compress
    exit 0
}

if ($Action -eq "install") {
    $safeId = $Id.Replace("'", "''")
    if ([string]::IsNullOrWhiteSpace($safeId)) { exit 1 }
    $cmd = "winget install --id '$safeId' -e --accept-package-agreements --accept-source-agreements; Write-Host ''; Read-Host 'Press Enter to close'"
    Start-Process powershell.exe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd)
    exit 0
}

if ($Action -eq "uninstall") {
    $safeId = $Id.Replace("'", "''")
    if ([string]::IsNullOrWhiteSpace($safeId)) { exit 1 }
    $cmd = "winget uninstall --id '$safeId' -e; Write-Host ''; Read-Host 'Press Enter to close'"
    Start-Process powershell.exe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd)
    exit 0
}

if ($Action -eq "browseFolder") {
    Add-Type -AssemblyName System.Windows.Forms
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $owner.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $owner.Location = New-Object System.Drawing.Point(-32000, -32000)
    $owner.ShowInTaskbar = $false

    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Select a folder to include in Quick Launch search scopes"
    $dlg.UseDescriptionForTitle = $true
    $dlg.ShowNewFolderButton = $false

    $folder = ""
    if ($dlg.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) {
        $folder = [string]$dlg.SelectedPath
    }
    $owner.Dispose()
    [PSCustomObject]@{ folder = $folder } | ConvertTo-Json -Compress
    exit 0
}

if ($Action -eq "extraApps") {
    $hasDrawing = $false
    if (-not [string]::IsNullOrWhiteSpace($IconDir)) {
        try {
            Add-Type -AssemblyName System.Drawing -ErrorAction Stop
            if (-not (Test-Path $IconDir)) {
                New-Item -ItemType Directory -Path $IconDir -Force | Out-Null
            }
            $hasDrawing = $true
        } catch {
            $hasDrawing = $false
        }
    }

    function Get-CachedExeIconUrl {
        param([string]$TargetExe, [string]$IconLoc)
        if (-not $hasDrawing) { return "" }
        $src = ""
        if (-not [string]::IsNullOrWhiteSpace($IconLoc)) {
            $cleanLoc = ($IconLoc -split ',')[0].Trim().Trim('"')
            if ($cleanLoc -and (Test-Path -LiteralPath $cleanLoc)) { $src = $cleanLoc }
        }
        if (-not $src -and -not [string]::IsNullOrWhiteSpace($TargetExe) -and (Test-Path -LiteralPath $TargetExe)) {
            $src = $TargetExe
        }
        if (-not $src) { return "" }

        $hash = [System.BitConverter]::ToString(
            [System.Security.Cryptography.MD5]::Create().ComputeHash([System.Text.Encoding]::UTF8.GetBytes($src.ToLowerInvariant()))
        ).Replace("-", "").Substring(0, 16)
        $pngPath = Join-Path $IconDir "$hash.png"
        if (-not (Test-Path -LiteralPath $pngPath)) {
            try {
                $ic = [System.Drawing.Icon]::ExtractAssociatedIcon($src)
                if ($ic) {
                    $bmp = $ic.ToBitmap()
                    $bmp.Save($pngPath, [System.Drawing.Imaging.ImageFormat]::Png)
                    $bmp.Dispose()
                    $ic.Dispose()
                }
            } catch {
                return ""
            }
        }
        if (Test-Path -LiteralPath $pngPath) {
            return ([System.Uri]$pngPath).AbsoluteUri
        }
        return ""
    }

    $results = @()
    $seenNames = @{}
    $seenPaths = @{}

    # 1. Scan configured Search Scopes (defaulting to Windows Desktop & Start Menu if none given)
    $scopeList = @()
    if (-not [string]::IsNullOrWhiteSpace($ScopesFile) -and (Test-Path -LiteralPath $ScopesFile)) {
        try {
            $parsedScopes = Get-Content -LiteralPath $ScopesFile -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($parsedScopes -is [System.Array]) {
                $scopeList = @($parsedScopes)
            } elseif ($parsedScopes) {
                $scopeList = @([string]$parsedScopes)
            }
        } catch {}
    } else {
        $scopeList = @(
            "~\Desktop",
            "C:\Users\Public\Desktop",
            "~\AppData\Roaming\Microsoft\Windows\Start Menu",
            "C:\ProgramData\Microsoft\Windows\Start Menu"
        )
    }

    $defaultBuiltInRoots = @(
        "$env:USERPROFILE\AppData\Roaming\Microsoft\Windows\Start Menu".ToLowerInvariant(),
        "C:\ProgramData\Microsoft\Windows\Start Menu".ToLowerInvariant()
    )

    $wsh = $null
    try { $wsh = New-Object -ComObject WScript.Shell } catch {}

    foreach ($rawScope in $scopeList) {
        if ([string]::IsNullOrWhiteSpace($rawScope)) { continue }
        $expanded = [string]$rawScope
        if ($expanded -eq "~") {
            $expanded = $env:USERPROFILE
        } elseif ($expanded.StartsWith("~\") -or $expanded.StartsWith("~/")) {
            $expanded = Join-Path $env:USERPROFILE $expanded.Substring(2)
        }
        $expanded = [Environment]::ExpandEnvironmentVariables($expanded).Trim()
        if (-not (Test-Path -LiteralPath $expanded -PathType Container)) { continue }

        # Scan .lnk shortcuts recursively inside the scope
        $links = Get-ChildItem -LiteralPath $expanded -Filter "*.lnk" -Recurse -ErrorAction SilentlyContinue
        foreach ($lnk in $links) {
            $dispName = [System.IO.Path]::GetFileNameWithoutExtension($lnk.Name).Trim()
            if ([string]::IsNullOrWhiteSpace($dispName) -or $dispName -match '(?i)\buninstall\b') { continue }
            $target = ""
            $iconLoc = ""
            if ($wsh) {
                try {
                    $sc = $wsh.CreateShortcut($lnk.FullName)
                    $target = [string]$sc.TargetPath
                    $iconLoc = [string]$sc.IconLocation
                } catch {}
            }
            $nKey = $dispName.ToLowerInvariant()
            $pKey = if ($target) { $target.ToLowerInvariant() } else { $lnk.FullName.ToLowerInvariant() }
            if ($seenNames.ContainsKey($nKey) -or $seenPaths.ContainsKey($pKey)) { continue }
            $seenNames[$nKey] = $true
            $seenPaths[$pKey] = $true
            $icUrl = Get-CachedExeIconUrl -TargetExe $target -IconLoc $iconLoc
            $results += [PSCustomObject]@{
                name   = $dispName
                launch = $lnk.FullName
                target = $target
                icon   = $icUrl
            }
        }

        # For custom user folders (outside Start Menu), also scan .exe executables (depth <= 2) for portable apps
        $normScope = $expanded.TrimEnd('\').ToLowerInvariant()
        if ($defaultBuiltInRoots -notcontains $normScope) {
            $exes = Get-ChildItem -LiteralPath $expanded -Filter "*.exe" -Depth 2 -ErrorAction SilentlyContinue
            foreach ($ex in $exes) {
                $exePath = $ex.FullName
                $pKey = $exePath.ToLowerInvariant()
                if ($seenPaths.ContainsKey($pKey)) { continue }
                $dispName = ""
                try {
                    $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($exePath)
                    if (-not [string]::IsNullOrWhiteSpace($vi.FileDescription)) {
                        $dispName = $vi.FileDescription.Trim()
                    } elseif (-not [string]::IsNullOrWhiteSpace($vi.ProductName)) {
                        $dispName = $vi.ProductName.Trim()
                    }
                } catch {}
                if ([string]::IsNullOrWhiteSpace($dispName)) {
                    $dispName = [System.IO.Path]::GetFileNameWithoutExtension($ex.Name).Trim()
                }
                if ([string]::IsNullOrWhiteSpace($dispName) -or $dispName -match '(?i)\buninstall\b|setup|helper|crash|update|elevate') { continue }
                $nKey = $dispName.ToLowerInvariant()
                if ($seenNames.ContainsKey($nKey)) { continue }
                $seenNames[$nKey] = $true
                $seenPaths[$pKey] = $true
                $icUrl = Get-CachedExeIconUrl -TargetExe $exePath -IconLoc ""
                $results += [PSCustomObject]@{
                    name   = $dispName
                    launch = $exePath
                    target = $exePath
                    icon   = $icUrl
                }
            }
        }
    }

    # 2. Windows Registry App Paths (HKLM + HKCU)
    $regRoots = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\*",
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\*"
    )
    $apEntries = Get-ItemProperty $regRoots -ErrorAction SilentlyContinue
    foreach ($ap in $apEntries) {
        $rawExe = [string]$ap.'(default)'
        if ([string]::IsNullOrWhiteSpace($rawExe)) { continue }
        $exe = $rawExe.Trim().Trim('"')
        $exe = [Environment]::ExpandEnvironmentVariables($exe)
        if (-not $exe.ToLowerInvariant().EndsWith(".exe")) { continue }
        if (-not (Test-Path -LiteralPath $exe)) { continue }
        $pKey = $exe.ToLowerInvariant()
        if ($seenPaths.ContainsKey($pKey)) { continue }

        $dispName = ""
        try {
            $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($exe)
            if (-not [string]::IsNullOrWhiteSpace($vi.FileDescription)) {
                $dispName = $vi.FileDescription.Trim()
            } elseif (-not [string]::IsNullOrWhiteSpace($vi.ProductName)) {
                $dispName = $vi.ProductName.Trim()
            }
        } catch {}
        if ([string]::IsNullOrWhiteSpace($dispName)) {
            $dispName = [System.IO.Path]::GetFileNameWithoutExtension($exe)
        }
        if ($dispName -match '(?i)\buninstall\b|setup|helper|crash|update') { continue }

        $nKey = $dispName.ToLowerInvariant()
        if ($seenNames.ContainsKey($nKey)) { continue }
        $seenNames[$nKey] = $true
        $seenPaths[$pKey] = $true
        $icUrl = Get-CachedExeIconUrl -TargetExe $exe -IconLoc ""
        $results += [PSCustomObject]@{
            name   = $dispName
            launch = $exe
            target = $exe
            icon   = $icUrl
        }
    }

    [PSCustomObject]@{ items = $results } | ConvertTo-Json -Depth 4 -Compress
    exit 0
}
