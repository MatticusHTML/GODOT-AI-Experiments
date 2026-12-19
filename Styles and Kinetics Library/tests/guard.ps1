# usage: powershell -File tests/guard.ps1 <demo> <shots 0|1> [limitMB]
param([string]$demo, [int]$shots = 0, [int]$limit = 2500)
$G = "C:\Users\Matthew\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64_console.exe"
$P = "C:\Users\Matthew\Desktop\Cursor & Github\GODOT-AI-Experiments\Styles and Kinetics Library"
$out = "C:/Users/Matthew/AppData/Local/Temp/claude/s/679508294698/scratchpad/look"
$log = "C:\Users\Matthew\AppData\Local\Temp\claude\s\679508294698\scratchpad\run_$demo.log"
if ($shots -eq 1) { $a = @("--audio-driver","Dummy","--rendering-driver","d3d12","--fixed-fps","60","--position","6000,6000","--resolution","1280x720","--path","`"$P`"","-s","tests/look.gd","--","--demo=$demo","`"--out=$out`"") }
else { $a = @("--headless","--audio-driver","Dummy","--fixed-fps","60","--path","`"$P`"","-s","tests/look.gd","--","--demo=$demo","--noshots") }
$p = Start-Process -FilePath $G -ArgumentList $a -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$peak = 0
$sw = [Diagnostics.Stopwatch]::StartNew()
while (-not $p.HasExited) {
  Start-Sleep -Milliseconds 500
  $q = Get-Process -Id $p.Id -ErrorAction SilentlyContinue; if ($q) { $mb = [math]::Round($q.PagedMemorySize64/1MB); if ($mb -gt $peak) { $peak = $mb } }
  if ($peak -gt $limit) { Stop-Process -Id $p.Id -Force; "KILLED over limit ${limit}MB"; break }
  if ($sw.Elapsed.TotalSeconds -gt 150) { Stop-Process -Id $p.Id -Force; "KILLED timeout"; break }
}
"peak private MB: $peak"
Get-Content $log | Where-Object { $_ -match "STATE|SHOT|DONE|ERROR|SCRIPT" } | Select-Object -First 30
