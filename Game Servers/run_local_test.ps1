# Runs Lobby Test as a host plus joiners, all headless (no windows, no focus
# stealing), and checks they can all talk to each other through the server.
#
#   .\run_local_test.ps1                                 # against the live Worker
#   .\run_local_test.ps1 -Url ws://127.0.0.1:8787        # against "npx wrangler dev"
#   .\run_local_test.ps1 -Players 2
param(
  [string]$Url = "",
  [int]$Players = 3,
  [string]$Godot = $env:GODOT_EXE
)

$ErrorActionPreference = "Stop"
$project = Join-Path $PSScriptRoot "Lobby Test"

if (-not $Godot) {
  $candidates = @(
    "$env:USERPROFILE\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64_console.exe",
    "$env:USERPROFILE\OneDrive\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64_console.exe",
    "$env:USERPROFILE\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe",
    "$env:USERPROFILE\Downloads\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe"
  )
  $Godot = $candidates | Where-Object { Test-Path $_ -PathType Leaf } | Select-Object -First 1
}
if (-not $Godot) { throw "Could not find Godot 4.8. Set GODOT_EXE to its full path." }

$work = Join-Path ([IO.Path]::GetTempPath()) ("lobby-test-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory $work | Out-Null
$codeFile = Join-Path $work "code.txt"

# First run: let Godot register the RoomRelayPeer class.
if (-not (Test-Path (Join-Path $project ".godot\global_script_class_cache.cfg"))) {
  & $Godot --headless --path $project --import 2>&1 | Out-Null
}

$common = @("--players=$Players", "--codefile=$codeFile")
if ($Url) { $common += "--url=$Url" }

$procs = @()
for ($i = 0; $i -lt $Players; $i++) {
  $role = if ($i -eq 0) { "host" } else { "join" }
  $name = if ($i -eq 0) { "host" } else { "join$i" }
  $out = Join-Path $work "$name.json"
  $argv = @("--headless", "--path", "`"$project`"", "--", "--auto=$role", "--out=`"$out`"") + ($common | ForEach-Object { "`"$_`"" })
  $procs += [pscustomobject]@{
    Name = $name
    Out  = $out
    Log  = Join-Path $work "$name.log"
    P    = Start-Process -FilePath $Godot -ArgumentList $argv -WindowStyle Hidden -PassThru `
             -RedirectStandardOutput (Join-Path $work "$name.log") -RedirectStandardError (Join-Path $work "$name.err")
  }
  if ($i -eq 0) { Start-Sleep -Milliseconds 300 }
}

$procs | ForEach-Object { if (-not $_.P.WaitForExit(60000)) { $_.P.Kill() } }

$allOk = $true
foreach ($p in $procs) {
  if (Test-Path $p.Out) {
    $r = Get-Content -Raw $p.Out | ConvertFrom-Json
    $heard = ($r.heard_hello_from.PSObject.Properties | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ", "
    $pkts = ($r.position_packets.PSObject.Properties | ForEach-Object { "$($_.Name):$($_.Value)" }) -join ", "
    "{0,-6} ok={1} id={2} room={3} heard=[{4}] position packets=[{5}] {6}s {7}" -f $p.Name, $r.ok, $r.my_id, $r.room, $heard, $pkts, $r.seconds, $r.why
    if (-not $r.ok) { $allOk = $false }
  } else {
    "{0,-6} wrote no result. Log:" -f $p.Name
    Get-Content $p.Log -Tail 20 -ErrorAction SilentlyContinue
    Get-Content ($p.Log -replace '\.log$', '.err') -Tail 20 -ErrorAction SilentlyContinue
    $allOk = $false
  }
}
if ($allOk) { "PASS: all $Players players connected and talked to each other." } else { "FAIL (logs in $work)" }
