param([string]$Godot = "godot")

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$name = "YuspaceCalendarRangeTest-" + [guid]::NewGuid().ToString()
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
$stage = Join-Path $tempRoot $name
$originalAppData = $env:APPDATA
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    foreach ($directory in "app", "core", "ui", "assets", "widgets", "tests", "examples") {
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
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/theme_architecture.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS theme validation")) {
        throw "Theme architecture test failed."
    }
    $env:APPDATA = Join-Path $stage "data"
    foreach ($phase in "exercise", "restart", "fallback") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/theme_management.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS theme management: $phase")) {
            throw "Theme management test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "toolbar-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/toolbar.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS toolbar controls and layout")) {
        throw "Toolbar test failed."
    }
    $env:APPDATA = Join-Path $stage "library-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/widget_library.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS widget library search")) {
        throw "Widget library test failed."
    }
    $env:APPDATA = Join-Path $stage "light-theme-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/theme_light_coverage.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS light theme contrast")) {
        throw "Light theme test failed."
    }
    $env:APPDATA = Join-Path $stage "countdown-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/countdown.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS countdown: $phase")) {
            throw "Countdown test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "widget-settings-tabs-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/widget_settings_tabs.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS widget settings tabs")) {
        throw "Widget settings tabs test failed."
    }
    $env:APPDATA = Join-Path $stage "quick-notes-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/quick_notes.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS quick notes: $phase")) {
            throw "Quick Notes test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "smart-notes-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/smart_notes.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS smart notes: $phase")) {
            throw "Smart Notes test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "community-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/community_themes.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS community themes: $phase")) {
            throw "Community theme test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "data"
    foreach ($phase in "exercise", "restart", "fallback") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/widget_theme_inheritance.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS widget inheritance: $phase")) {
            throw "Widget inheritance test failed in phase $phase."
        }
    }
} finally {
    $env:APPDATA = $originalAppData
    $resolved = (Resolve-Path -LiteralPath $stage).ProviderPath
    if ((Split-Path -Parent $resolved) -eq $tempRoot -and (Split-Path -Leaf $resolved) -eq $name) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
