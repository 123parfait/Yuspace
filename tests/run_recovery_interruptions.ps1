param([string]$Godot = 'godot')
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$name = 'YuspaceCalendarRangeTest-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
$stage = Join-Path $tempRoot $name
$originalAppData = $env:APPDATA
$originalReady = $env:YUSPACE_TEST_READY
$originalGo = $env:YUSPACE_TEST_GO
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    foreach ($directory in 'app','core','ui','assets','widgets','tests','examples') {
        Copy-Item -LiteralPath (Join-Path $project $directory) -Destination $stage -Recurse
    }
    $config = [IO.File]::ReadAllText((Join-Path $project 'project.godot')).Replace('config/name="AI Desktop"', ('config/name="' + $name + '"'))
    [IO.File]::WriteAllText((Join-Path $stage 'project.godot'), $config)
    $cases = @(
        @('after_snapshots','unavailable'), @('after_prepared','prepared'),
        @('after_applying','applying'), @('after_apply','applying'), @('after_all_applied','applying'),
        @('after_validating','validating'), @('after_committed','committed'),
        @('after_rollback','rolling_back'), @('after_rolled_back','rolled_back')
    )
    foreach ($case in $cases) {
        $point = $case[0]
        $expected = $case[1]
        $env:APPDATA = Join-Path $stage ('d-' + $point)
        New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
        $env:YUSPACE_TEST_READY = Join-Path $stage ('ready-' + $point)
        $stdout = Join-Path $stage ('out-' + $point + '.txt')
        $stderr = Join-Path $stage ('err-' + $point + '.txt')
        $args = @('--headless','--path',('"' + $stage + '"'),'--script','res://tests/recovery_interrupt.gd','--','prepare',$point)
        $proc = Start-Process -FilePath $Godot -ArgumentList $args -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
        $limit = [DateTime]::UtcNow.AddSeconds(30)
        while (-not (Test-Path -LiteralPath $env:YUSPACE_TEST_READY) -and -not $proc.HasExited -and [DateTime]::UtcNow -lt $limit) {
            Start-Sleep -Milliseconds 100
            $proc.Refresh()
        }
        if (-not (Test-Path -LiteralPath $env:YUSPACE_TEST_READY)) {
            if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force; $proc.WaitForExit() }
            throw "Process did not reach $point. $([IO.File]::ReadAllText($stderr))"
        }
        Stop-Process -Id $proc.Id -Force
        $proc.WaitForExit()
        $data = Join-Path $env:APPDATA ('Godot/app_userdata/' + $name)
        $note = Join-Path $data 'notes/11111111111111111111111111111111.md'
        $expectedNote = $point -in @('after_snapshots','after_prepared','after_applying','after_rollback','after_rolled_back')
        if ((Test-Path -LiteralPath $note) -ne $expectedNote) { throw "Unexpected note state after $point." }
        $before = Get-ChildItem -LiteralPath $data -File -Recurse | Where-Object { $_.FullName -notmatch '[\\/]logs[\\/]' } | Sort-Object FullName | ForEach-Object { $_.FullName + ':' + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
        foreach ($attempt in 1..2) {
            $output = & $Godot --headless --path $stage --script res://tests/recovery_inspection.gd --quit-after 300 -- $expected 2>&1
            $log = $output -join [Environment]::NewLine
            if ($LASTEXITCODE -ne 0 -or $log -match '(SCRIPT ERROR|ERROR:)' -or !$log.Contains("PASS interrupted transaction remains blocked: $expected")) { throw "Startup inspection failed at $point : $log" }
        }
        $after = Get-ChildItem -LiteralPath $data -File -Recurse | Where-Object { $_.FullName -notmatch '[\\/]logs[\\/]' } | Sort-Object FullName | ForEach-Object { $_.FullName + ':' + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
        if (Compare-Object -ReferenceObject $before -DifferenceObject $after) { throw "Startup inspection changed managed data after $point." }
        if ($point -eq 'after_rollback') {
            Remove-Item -LiteralPath $env:YUSPACE_TEST_READY -Force
            $againArgs = @('--headless','--path',('"' + $stage + '"'),'--script','res://tests/recovery_interrupt.gd','--','rollback','after_rollback')
            $again = Start-Process -FilePath $Godot -ArgumentList $againArgs -WindowStyle Hidden -PassThru
            $limit = [DateTime]::UtcNow.AddSeconds(30)
            while (-not (Test-Path -LiteralPath $env:YUSPACE_TEST_READY) -and -not $again.HasExited -and [DateTime]::UtcNow -lt $limit) { Start-Sleep -Milliseconds 100; $again.Refresh() }
            if (-not (Test-Path -LiteralPath $env:YUSPACE_TEST_READY)) { if (-not $again.HasExited) { Stop-Process -Id $again.Id -Force; $again.WaitForExit() }; throw 'Repeated rollback did not reach its stop point.' }
            Stop-Process -Id $again.Id -Force
            $again.WaitForExit()
            $output = & $Godot --headless --path $stage --script res://tests/recovery_inspection.gd --quit-after 300 -- rolling_back 2>&1
            if ($LASTEXITCODE -ne 0 -or ($output -join "`n") -notmatch 'PASS interrupted transaction remains blocked: rolling_back') { throw 'Repeated rollback interruption was not blocked.' }
            $againFiles = Get-ChildItem -LiteralPath $data -File -Recurse | Where-Object { $_.FullName -notmatch '[\\/]logs[\\/]' } | Sort-Object FullName | ForEach-Object { $_.FullName + ':' + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
            if (Compare-Object -ReferenceObject $after -DifferenceObject $againFiles) { throw 'Repeated first rollback step changed business files unexpectedly.' }
            Write-Output 'PASS second real termination during rollback; startup remains blocked'
        }
        Write-Output "PASS real process termination: $point; startup blocked; data unchanged"
    }
    # Show that the process-local gate cannot stop a process that started first.
    $env:APPDATA = Join-Path $stage 'existing-writer'
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $env:YUSPACE_TEST_READY = Join-Path $stage 'writer-ready'
    $env:YUSPACE_TEST_GO = Join-Path $stage 'writer-go'
    $stdout = Join-Path $stage 'writer-out.txt'
    $stderr = Join-Path $stage 'writer-err.txt'
    $args = @('--headless','--path',('"' + $stage + '"'),'--script','res://tests/recovery_existing_writer.gd')
    $proc = Start-Process -FilePath $Godot -ArgumentList $args -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $limit = [DateTime]::UtcNow.AddSeconds(30)
    while (-not (Test-Path -LiteralPath $env:YUSPACE_TEST_READY) -and -not $proc.HasExited -and [DateTime]::UtcNow -lt $limit) { Start-Sleep -Milliseconds 100; $proc.Refresh() }
    if (-not (Test-Path -LiteralPath $env:YUSPACE_TEST_READY)) {
        if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force; $proc.WaitForExit() }
        throw 'Existing writer failed to start.'
    }
    $data = Join-Path $env:APPDATA ('Godot/app_userdata/' + $name)
    New-Item -ItemType Directory -Path (Join-Path $data 'yuspace_restore_transaction') | Out-Null
    [IO.File]::WriteAllText($env:YUSPACE_TEST_GO, 'go')
    if (-not $proc.WaitForExit(30000)) { Stop-Process -Id $proc.Id -Force; $proc.WaitForExit(); throw 'Existing writer did not exit.' }
    if (-not (Test-Path -LiteralPath (Join-Path $data 'tasks.json')) -or -not [IO.File]::ReadAllText($stdout).Contains('PASS pre-existing process can still write')) { throw "Could not reproduce the existing-writer safety boundary: $([IO.File]::ReadAllText($stdout)) $([IO.File]::ReadAllText($stderr))" }
    Write-Output 'PASS demonstrated boundary: an already-running process can write after a transaction marker appears'
} finally {
    $env:APPDATA = $originalAppData
    $env:YUSPACE_TEST_READY = $originalReady
    $env:YUSPACE_TEST_GO = $originalGo
    if (Test-Path -LiteralPath $stage) {
        $resolved = (Resolve-Path -LiteralPath $stage).ProviderPath
        if ((Split-Path -Parent $resolved) -eq $tempRoot -and (Split-Path -Leaf $resolved) -eq $name) { Remove-Item -LiteralPath $resolved -Recurse -Force }
    }
}
