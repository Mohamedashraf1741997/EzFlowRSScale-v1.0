# Builds both plugin builds into .\dist
#   dist\net48  ETABS 21           (.NET Framework 4.8, ETABSv1.dll)
#   dist\net8   ETABS 22 and 23    (.NET 8, CSiAPIv1.dll)
# The .NET 8 build compiles against CSiAPIv1.dll from any CSI product of 2024 or later (ETABS 22/23, SAFE 22, SAP2000 26).
param([string]$CsiApi8Dir, [string]$EtabsDir = "$env:ProgramFiles\Computers and Structures\ETABS 21")
$ErrorActionPreference = 'Stop'
$name = 'EzFlowRSScale'
if (-not $CsiApi8Dir) {
    $CsiApi8Dir = Get-ChildItem "$env:ProgramFiles\Computers and Structures" -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(ETABS (2[2-9])|SAFE (2[2-9])|SAP2000 (2[6-9]))$' -and (Test-Path "$($_.FullName)\CSiAPIv1.dll") } |
        Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
    if (-not $CsiApi8Dir) { throw 'CSiAPIv1.dll for .NET 8 not found. Install ETABS 22+ (or SAFE 22+), or pass -CsiApi8Dir.' }
}
if (-not (Test-Path "$EtabsDir\ETABSv1.dll")) { throw "ETABSv1.dll not found in $EtabsDir. Pass -EtabsDir (ETABS 21 folder)." }
dotnet build "$PSScriptRoot\src\$name.csproj" -c Release -nologo -v q "-p:CsiApi8Dir=$CsiApi8Dir" "-p:EtabsDir=$EtabsDir"
if ($LASTEXITCODE) { throw 'Build failed.' }
Remove-Item "$PSScriptRoot\dist" -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$PSScriptRoot\dist\net48", "$PSScriptRoot\dist\net8" | Out-Null
Copy-Item "$PSScriptRoot\src\bin\Release\net48\$name.dll" "$PSScriptRoot\dist\net48"
Copy-Item "$PSScriptRoot\src\bin\Release\net8.0-windows\$name.dll", "$PSScriptRoot\src\bin\Release\net8.0-windows\$name.deps.json", "$PSScriptRoot\src\bin\Release\net8.0-windows\$name.runtimeconfig.json" "$PSScriptRoot\dist\net8" -ErrorAction SilentlyContinue
Write-Host "Built: $PSScriptRoot\dist" -ForegroundColor Green
