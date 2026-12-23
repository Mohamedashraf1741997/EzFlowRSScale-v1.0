# Installs EzFlow RS Base Shear Scale for the current user and adds it to the Tools menu of every ETABS 21, 22 and 23
# found on this PC (no admin needed). ETABS 21 gets the .NET Framework 4.8 build, ETABS 22-23 the .NET 8 build.
# Close ETABS first: it rewrites its settings when it exits.
# .\install.ps1            install or update
# .\install.ps1 -Uninstall remove
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'

$name   = 'EzFlowRSScale'
$menu   = 'EzFlow RS Base Shear Scale'
$target = Join-Path $env:LOCALAPPDATA 'Programs\EzFlow\RS Base Shear Scale'
$csi    = Join-Path $env:LOCALAPPDATA 'Computers and Structures'
$supported = 21..23

function Write-Fail($text) { Write-Host $text -ForegroundColor Red; exit 1 }

if (Get-Process -Name ETABS -ErrorAction SilentlyContinue) { Write-Fail 'Close ETABS first, then run this again.' }

# ETABS versions on this PC: from the registry and the program folders.
$found = @{}
foreach ($root in 'HKLM:\SOFTWARE\Computers and Structures, Inc.\ETABS', 'HKLM:\SOFTWARE\WOW6432Node\Computers and Structures, Inc.\ETABS') {
    Get-ChildItem $root -ErrorAction SilentlyContinue | ForEach-Object {
        $p = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).'Install Path'
        if ($_.PSChildName -match '^\d+$' -and $p -and (Test-Path (Join-Path $p 'ETABS.exe'))) { $found[[int]$_.PSChildName] = $true }
    }
}
foreach ($pf in @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ }) {
    Get-ChildItem (Join-Path $pf 'Computers and Structures') -Directory -Filter 'ETABS *' -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -match '^ETABS (\d+)$' -and (Test-Path (Join-Path $_.FullName 'ETABS.exe'))) { $found[[int]$Matches[1]] = $true }
    }
}
if ($Uninstall) {   # also clean versions that were uninstalled since
    Get-ChildItem $csi -Directory -Filter 'ETABS *' -ErrorAction SilentlyContinue | ForEach-Object { if ($_.Name -match '^ETABS (\d+)$') { $found[[int]$Matches[1]] = $true } }
}
$versions = @($found.Keys | Where-Object { $supported -contains $_ } | Sort-Object)
$other    = @($found.Keys | Where-Object { $supported -notcontains $_ } | Sort-Object)
if (-not $Uninstall -and $versions.Count -eq 0) {
    $msg = 'No ETABS 21, 22 or 23 found on this PC.'
    if ($other.Count) { $msg += ' Found: ETABS ' + ($other -join ', ') + ', which this plugin does not support.' }
    Write-Fail $msg
}

# Copy both builds.
if ($Uninstall) { Remove-Item $target -Recurse -Force -ErrorAction SilentlyContinue }
else {
    $dist = @("$PSScriptRoot\dist", "$PSScriptRoot") | Where-Object { Test-Path "$_\net48\$name.dll" } | Select-Object -First 1
    if (-not $dist) { Write-Fail "$name.dll not found. Extract the whole zip first (or run build.ps1)." }
    Remove-Item "$target\$name.dll" -Force -ErrorAction SilentlyContinue      # layout of version 1.0
    foreach ($fw in 'net48', 'net8') {
        if (-not (Test-Path "$dist\$fw\$name.dll")) { Write-Fail "$fw\$name.dll is missing from the package." }
        New-Item -ItemType Directory -Force "$target\$fw" | Out-Null
        Copy-Item "$dist\$fw\*" "$target\$fw" -Force
        Get-ChildItem "$target\$fw" -File | Unblock-File       # files downloaded from the internet may be blocked
    }
}

# Add (or remove) the plugin in one ETABS version. Returns a line for the summary.
function Set-Registration([int]$v) {
    $dir      = Join-Path $csi "ETABS $v"
    $settings = Join-Path $dir "ETABSv$v.settings"
    $ini      = Join-Path $dir 'ETABS.ini'
    $path     = Join-Path $target $(if ($v -ge 22) { "net8\$name.dll" } else { "net48\$name.dll" })

    if (-not (Test-Path $settings) -and -not (Test-Path $ini)) {
        if ($Uninstall) { return $null }
        return "ETABS ${v}: open it once and close it, then run this again."
    }

    # ETABS keeps its plugin list in ETABSv<NN>.settings. Once that list exists, plugins written to ETABS.ini can be
    # dropped without being picked up, so write to the list directly and use ETABS.ini only when there is no list yet.
    $inSettings = $false
    if (Test-Path $settings) {
        $doc = New-Object Xml.XmlDocument; $doc.PreserveWhitespace = $true; $doc.Load($settings)
        $node = $doc.SelectSingleNode('/Settings/PlugIn')
        if ($node -and $node.InnerText.Contains('<ArrayOfString')) {
            $list = New-Object Xml.XmlDocument; $list.PreserveWhitespace = $true; $list.LoadXml($node.InnerText)
            foreach ($s in @($list.DocumentElement.ChildNodes)) { if ($s.InnerText -like "*<m_name>$name</m_name>*") { [void]$list.DocumentElement.RemoveChild($s) } }
            if (-not $Uninstall) {
                $s = $list.CreateElement('string')
                $s.InnerText = [string][char]0xFEFF + '<?xml version="1.0" encoding="utf-8"?><PlugIn><ClassID>S_PlugIn</ClassID><ClassVersion>1</ClassVersion>' +
                    "<m_name>$name</m_name><m_Path>$([Security.SecurityElement]::Escape($path))</m_Path><m_Text>$menu</m_Text>" +
                    '<m_found>true</m_found><m_Info /><m_Hide>false</m_Hide></PlugIn>'
                [void]$list.DocumentElement.AppendChild($s)
            }
            $node.InnerText = $list.OuterXml
            Copy-Item $settings "$settings.ezflow-backup" -Force
            $doc.Save($settings)
            $inSettings = $true
        }
    }

    if (Test-Path $ini) {
        # Rewrite only the [PlugIn] section; other plugins in it are kept.
        $lines = [IO.File]::ReadAllLines($ini)
        $start = -1
        for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq '[PlugIn]') { $start = $i; break } }
        if ($start -lt 0) { $lines += @('', '[PlugIn]', ' NumberPlugIns=0'); $start = $lines.Count - 2 }
        $end = $start + 1
        while ($end -lt $lines.Count -and -not $lines[$end].Trim().StartsWith('[')) { $end++ }

        $plugins = @(); $current = $null
        foreach ($l in $lines[($start + 1)..($end - 1)]) {
            if ($l.Trim() -eq '' -or $l -match '^\s*NumberPlugIns=') { continue }
            if ($l -match '^\s*PlugInName=(.*)$') { $current = @{ Name = $Matches[1].Trim(); Lines = @() }; $plugins += $current }
            if ($current) { $current.Lines += $l }
        }
        $kept = @($plugins | Where-Object { $_.Name -ne $name })
        $add  = -not $Uninstall -and -not $inSettings
        if ($add) { $kept += @{ Name = $name; Lines = @(" PlugInName=$name", " PlugInMenuText=$menu", " PlugInPath=$path") } }
        if ($add -or $kept.Count -ne $plugins.Count) {
            $section = @('[PlugIn]', " NumberPlugIns=$($kept.Count)") + @($kept | ForEach-Object { $_.Lines }) + ''
            $before = @(if ($start -gt 0) { $lines[0..($start - 1)] })
            $after  = @(if ($end -lt $lines.Count) { $lines[$end..($lines.Count - 1)] })
            Copy-Item $ini "$ini.ezflow-backup" -Force
            [IO.File]::WriteAllLines($ini, [string[]]($before + $section + $after))
        }
    }
    if ($Uninstall) { return "ETABS ${v}: removed." }
    return "ETABS ${v}: added. Open it and go to Tools > $menu"
}

$lines = @($versions | ForEach-Object { Set-Registration $_ } | Where-Object { $_ })
foreach ($l in $lines) { Write-Host $l -ForegroundColor $(if ($l -like '*run this again*') { 'Yellow' } else { 'Green' }) }
if ($other.Count -and -not $Uninstall) { Write-Host ('Skipped ETABS ' + ($other -join ', ') + ': not supported.') -ForegroundColor Yellow }
if ($Uninstall) { Write-Host 'Removed.' -ForegroundColor Green }
elseif ($lines | Where-Object { $_ -like '*added*' }) { Write-Host 'Installed.' -ForegroundColor Green }
