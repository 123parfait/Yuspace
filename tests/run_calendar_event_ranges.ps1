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
    $env:APPDATA = Join-Path $stage "live-preview-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/live_preview_prototype.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS live preview prototype")) {
        throw "Live Preview prototype test failed."
    }
    $env:APPDATA = Join-Path $stage "tasks-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/tasks.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS tasks: $phase")) {
            throw "Tasks test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "advanced-tasks-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "seed", "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/tasks_advanced.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS advanced tasks: $phase")) {
            throw "Advanced tasks test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "habits-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/habits.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS habits: $phase")) {
            throw "Habit test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "quick-links-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/quick_links.gd --quit-after 2000 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS quick links: $phase")) {
            throw "Quick Links test failed in phase $phase."
        }
    }
    if ($IsWindows -or $env:OS -eq "Windows_NT") {
        $env:APPDATA = Join-Path $stage "local-links-data"
        New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
        foreach ($phase in "exercise", "restart") {
            $ErrorActionPreference = "Continue"
            $output = & $Godot --headless --path $stage --script res://tests/local_links.gd --quit-after 2000 -- $phase 2>&1
            $ErrorActionPreference = "Stop"
            $log = $output -join [Environment]::NewLine
            Write-Output $log
            if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS local links: $phase")) {
                throw "Local links test failed in phase $phase."
            }
        }
    }
    $env:APPDATA = Join-Path $stage "quick-links-corrupt-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/quick_links_corrupt.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS quick links corrupt protection")) {
        throw "Quick Links corrupt-file test failed."
    }
    $env:APPDATA = Join-Path $stage "data-library-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/data_library.gd --quit-after 2500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS data library: $phase")) {
            throw "Data Library test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "dialog-geometry-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/dialog_geometry.gd --quit-after 10000 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS dialog geometry and footer interactions")) {
        throw "Dialog geometry test failed."
    }
    $env:APPDATA = Join-Path $stage "backup-export-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/backup_export.gd --quit-after 2000 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS backup export validation")) {
        throw "Backup export test failed."
    }
    $env:APPDATA = Join-Path $stage "workspaces-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "exercise", "restart") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/workspaces.gd --quit-after 2500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS workspaces: $phase")) {
            throw "Workspaces test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "backup-security-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/backup_security.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS backup hostile ZIP checks")) {
        throw "Backup security test failed."
    }
    $env:APPDATA = Join-Path $stage "backup-immutable-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/backup_immutable.gd --quit-after 2000 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS backup immutable snapshot")) {
        throw "Backup immutable snapshot test failed."
    }
    $env:APPDATA = Join-Path $stage "recovery-gate-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    foreach ($phase in "seed", "blocked", "clean") {
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/recovery_gate.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS recovery gate: $phase")) {
            throw "Recovery gate test failed in phase $phase."
        }
    }
    foreach ($phase in "success", "snapshot", "stage_write", "failure", "journal", "stage_corrupt", "rollback_corrupt", "invalid_path", "changed", "interrupted", "rollback_damaged") {
        $env:APPDATA = Join-Path $stage "rt-$phase"
        New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
        $ErrorActionPreference = "Continue"
        $output = & $Godot --headless --path $stage --script res://tests/restore_transaction.gd --quit-after 1500 -- $phase 2>&1
        $ErrorActionPreference = "Stop"
        $log = $output -join [Environment]::NewLine
        Write-Output $log
        if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS restore transaction: $phase")) {
            throw "Restore transaction test failed in phase $phase."
        }
    }
    $env:APPDATA = Join-Path $stage "data-library-corrupt-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/data_library_corrupt.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS data library corrupt protection")) {
        throw "Data Library corrupt-file test failed."
    }
    $env:APPDATA = Join-Path $stage "habits-corrupt-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/habits_corrupt.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS habits corrupt protection")) {
        throw "Habit corrupt-file test failed."
    }
    $env:APPDATA = Join-Path $stage "tasks-corrupt-data"
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $ErrorActionPreference = "Continue"
    $output = & $Godot --headless --path $stage --script res://tests/tasks_load_error.gd --quit-after 1500 2>&1
    $ErrorActionPreference = "Stop"
    $log = $output -join [Environment]::NewLine
    Write-Output $log
    if ($LASTEXITCODE -ne 0 -or $log -match "(SCRIPT ERROR|ERROR:)" -or !$log.Contains("PASS tasks corrupted-file protection")) {
        throw "Tasks corrupted-file test failed."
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
    & (Join-Path $PSScriptRoot 'run_recovery_interruptions.ps1') -Godot $Godot
    if ($LASTEXITCODE -ne 0) { throw 'Real-process recovery interruption tests failed.' }
} finally {
    $env:APPDATA = $originalAppData
    $resolved = (Resolve-Path -LiteralPath $stage).ProviderPath
    if ((Split-Path -Parent $resolved) -eq $tempRoot -and (Split-Path -Leaf $resolved) -eq $name) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
