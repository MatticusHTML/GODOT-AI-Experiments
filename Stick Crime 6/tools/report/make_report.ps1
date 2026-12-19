# Builds the "Project So Far" report: plays scripted scenes of the game in an off-screen Godot window,
# records each one with Godot's movie writer, turns them into MP4s and GIFs with ffmpeg, and writes the page.
# Called by "The Project So Far.bat"; you can also run it by hand:
#   powershell -ExecutionPolicy Bypass -File tools\report\make_report.ps1 -Godot <path to Godot exe> [-Clips carhit,crowd]
param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [string]$Out = "",
    [string[]]$Clips = @()
)
$ErrorActionPreference = "Stop"
$game = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
if ($Out -eq "") {
    if (Test-Path "D:\GODOT - Hard Drive Assetts") { $Out = "D:\GODOT - Hard Drive Assetts\Stick Crime 6 - Project So Far" }
    else { $Out = Join-Path ([Environment]::GetFolderPath("MyVideos")) "Stick Crime 6 - Project So Far" }
}
$all = @("menu", "explore", "melee", "guns", "carhit", "carhit_slowmo", "crowd", "explosion", "driving", "cops", "life", "talk", "critters", "map")
if ($Clips.Count -eq 0) { $Clips = $all }
$work = Join-Path $Out "_work_copy"
$raw = Join-Path $Out "_raw"
$media = Join-Path $Out "media"
New-Item -ItemType Directory -Force $Out, $raw, $media | Out-Null

# ffmpeg: on PATH, or where winget puts it
$ff = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ff) {
    $ff = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter ffmpeg.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $ff) {
    Write-Host "ffmpeg is needed to turn the recordings into videos. Install it with:  winget install Gyan.FFmpeg"
    exit 1
}

# 1. a copy of the game with its own save folder and an off-screen window that never takes focus
Write-Host "Copying the game to $work ..."
robocopy $game $work /MIR /XD design tools .git /NFL /NDL /NJH /NJS /NP | Out-Null
$pg = Join-Path $work "project.godot"
$t = [IO.File]::ReadAllText($pg)
$t = $t.Replace('config/name="Stick Crime 6"', 'config/name="Stick Crime 6 Report Copy"')
$t = $t.Replace("[display]`n", "[display]`n`nwindow/size/no_focus=true`nwindow/size/initial_position_type=0`nwindow/size/initial_position=Vector2i(6000, 6000)`n")
$t = $t.Replace("[display]`r`n", "[display]`r`n`r`nwindow/size/no_focus=true`r`nwindow/size/initial_position_type=0`r`nwindow/size/initial_position=Vector2i(6000, 6000)`r`n")
[IO.File]::WriteAllText($pg, $t)
if (-not (Test-Path (Join-Path $work "assets\anim\stick_rig.scn"))) {
    Write-Host "The baked animation files are missing (assets\anim). Run tools\bake_anims.gd first, see the README."
    exit 1
}
Write-Host "Importing ..."
$p = Start-Process -FilePath $Godot -ArgumentList @("--headless", "--path", "`"$work`"", "--import") -WindowStyle Hidden -PassThru -Wait
# 2. record each scene
$i = 0
foreach ($c in $Clips) {
    $i++
    Write-Host ("[{0}/{1}] recording {2} ..." -f $i, $Clips.Count, $c)
    $avi = Join-Path $raw "$c.avi"
    Remove-Item $avi -ErrorAction SilentlyContinue
    $args = @("--path", "`"$work`"", "--position", "6000,6000", "--write-movie", "`"$avi`"", "--fixed-fps", "30",
        "-s", "res://tests/showcase.gd", "--", "--clip=$c", "--shots=`"$raw`"")
    $proc = Start-Process -FilePath $Godot -ArgumentList $args -WindowStyle Minimized -PassThru
    $proc.PriorityClass = "BelowNormal"
    if (-not $proc.WaitForExit(240000)) { $proc.Kill(); Write-Host "  (took too long, skipped)"; continue }
    if (-not (Test-Path $avi)) { Write-Host "  (no recording made)"; continue }
    # cut off the seconds where the world loads and the scene gets set up (the scene writes when it really starts)
    $start = "0"
    $mark = Join-Path $raw "$c.start"
    if (Test-Path $mark) { $start = (Get-Content $mark -Raw).Trim(); Remove-Item $mark }
    # MP4 for the page, a small GIF for previews, a poster picture
    & $ff -y -loglevel error -i $avi -ss $start -c:v libx264 -pix_fmt yuv420p -crf 21 -preset medium -c:a aac -b:a 128k -movflags +faststart (Join-Path $media "$c.mp4")
    & $ff -y -loglevel error -ss $start -i $avi -vf "fps=15,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer" (Join-Path $media "$c.gif")
    $poster = Join-Path $raw "$c.png"
    if (Test-Path $poster) { Copy-Item $poster (Join-Path $media "$c.png") -Force }
    else { & $ff -y -loglevel error -ss 2 -i $avi -frames:v 1 (Join-Path $media "$c.png") }
}
# 3. the page
Copy-Item (Join-Path $PSScriptRoot "report.html") (Join-Path $Out "index.html") -Force
$stamp = Get-Date -Format "MMMM d, yyyy h:mm tt"
$html = [IO.File]::ReadAllText((Join-Path $Out "index.html")).Replace("{{BUILT}}", $stamp)
[IO.File]::WriteAllText((Join-Path $Out "index.html"), $html)
Write-Host "Done: $Out\index.html"
