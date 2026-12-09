param([string]$Godot = "godot")

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$name = "YuspaceCalendarRangeTest-" + [guid]::NewGuid().ToString()
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
$stage = Join-Path $tempRoot $name
$originalAppData = $env:APPDATA
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    foreach ($directory in "app", "core", "ui", "assets", "widgets", "tests") {
        Copy-Item -LiteralPath (Join-Path $project $directory) -Destination $stage -Recurse
    }
    $config = [IO.File]::ReadAllText((Join-Path $project "project.godot"))
    $config = $config.Replace('config/name="AI Desktop"', ('config/name="' + $name + '"'))
    [IO.File]::WriteAllText((Join-Path $stage "project.godot"), $config)
    $env:APPDATA = Join-Path $stage "data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "seed", "exercise", "restart") {
        $output = & $Godot --headless --path $stage --script res://tests/calendar_event_ranges.gd --quit-after 1500 -- $phase 2>&1
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS calendar ranges: $phase")) {
            throw "Calendar range test failed in phase $phase."
        }
    }
} finally {
    $env:APPDATA = $originalAppData
    $resolved = (Resolve-Path -LiteralPath $stage).ProviderPath
    if ((Split-Path -Parent $resolved) -eq $tempRoot -and (Split-Path -Leaf $resolved) -eq $name) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
