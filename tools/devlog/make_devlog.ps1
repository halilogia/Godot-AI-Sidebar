# Records the per-release devlog clips and exports them for Instagram.
#
#   powershell -File tools\devlog\make_devlog.ps1                    # every clip in clips.json
#   powershell -File tools\devlog\make_devlog.ps1 -Version 0.4.0     # the clip of one release
#   powershell -File tools\devlog\make_devlog.ps1 -Clip arena -Frame fit -Background solid
#
# Per clip: Godot movie writer (lossless PNG frames + WAV, native 640x360 @ 60 fps, scripted by
# record_version_clips.gd) -> ffmpeg-skill loudness.py (two-pass EBU R128, -14 LUFS, -1 dBTP)
# -> ffmpeg templates in tools\devlog\ffmpeg (nearest-neighbour only):
#   <v>_<id>_16x9.mp4   1920x1080, exact x3
#   <v>_<id>_reels.mp4  1080x1920 9:16; frame "fit" = full 640x360 at 1080x608 (x1.6875),
#                       "zoom" = centre 360x360 at exact x3; background "blur" or "solid" #0B0912
# -> ffmpeg-skill check.py --platform reels, ffprobe summary into <OutDir>\index.md.
# Needs a desktop session: the movie writer draws through a real window.

param(
    [string[]]$Clip = @(),
    [string]$Version = "",
    [ValidateSet("", "fit", "zoom")][string]$Frame = "",
    [ValidateSet("", "blur", "solid")][string]$Background = "",
    [string]$ProjectDir = (Join-Path ([Environment]::GetFolderPath("Desktop")) "GitHub\games\PixelVFX-Arena"),
    [string]$OutDir = (Join-Path ([Environment]::GetFolderPath("Desktop")) "GitHub\SecondBrain\devlog\PixelVFX-Arena"),
    [string]$GodotPath = "",
    [int]$Crf = 14,
    [switch]$KeepFrames
)

$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
$project = (Resolve-Path $ProjectDir).Path
$templates = Join-Path $here "ffmpeg"

. (Join-Path $here "..\find_godot.ps1")
$godot = Resolve-GodotBin $GodotPath
if (-not $godot) { throw "Godot binary not found (pass -GodotPath or set GODOT_BIN)" }

$skill = @("$HOME\.claude\skills\ffmpeg-skill", "$HOME\.gemini\config\skills\ffmpeg-skill") |
    Where-Object { Test-Path (Join-Path $_ "scripts\loudness.py") } | Select-Object -First 1
if (-not $skill) { throw "ffmpeg-skill not installed (npx ffmpeg-skill)" }
foreach ($tool in "ffmpeg", "ffprobe", "python") {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool not on PATH" }
}

$entries = Get-Content (Join-Path $here "clips.json") -Raw -Encoding UTF8 | ConvertFrom-Json
if ($Clip.Count -gt 0) { $entries = $entries | Where-Object { $Clip -contains $_.id } }
if ($Version) { $entries = $entries | Where-Object { $_.version -eq $Version.TrimStart("v") } }
if (-not $entries) { throw "no clip matches -Clip '$Clip' / -Version '$Version'" }
New-Item -ItemType Directory -Force $OutDir | Out-Null

# Native tools log progress on stderr; under "Stop" PowerShell 5.1 would turn that into a terminating error.
function Invoke-Native([string]$exe, [string[]]$argv) {
    $ErrorActionPreference = "Continue"
    & $exe @argv 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -notmatch "^frame=|^\s*$" } | Write-Host
    if ($LASTEXITCODE -ne 0) { throw "$exe exited $LASTEXITCODE" }
}

$encode = @("-c:v", "libx264", "-preset", "slow", "-tune", "animation", "-crf", "$Crf", "-r", "60",
    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
    "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-shortest", "-movflags", "+faststart")

$failed = 0

foreach ($e in $entries) {
    $tag = "v$($e.version)_$($e.id)"
    $work = Join-Path $env:TEMP "pvfx_devlog\$($e.id)"
    if (Test-Path $work) { Remove-Item -Recurse -Force $work }
    New-Item -ItemType Directory -Force $work | Out-Null
    Write-Host "== $tag : recording" -ForegroundColor Cyan
    # The Godot binary is a GUI-subsystem exe: $LASTEXITCODE stays empty, so success is the script's own marker.
    $ErrorActionPreference = "Continue"
    $log = & $godot --path $project --resolution 1280x720 --write-movie (Join-Path $work "f.png") --fixed-fps 60 `
        --script (Join-Path $here "record_version_clips.gd") -- $e.id 2>&1 | ForEach-Object { "$_" } | Out-String
    $ErrorActionPreference = "Stop"
    $log -split "`n" | Where-Object { $_ -match "ERROR|SCRIPT|WARNING|\[devlog\]|frames at" } | ForEach-Object { Write-Host $_.TrimEnd() }
    if ($log -notmatch "\[devlog\] clip '$($e.id)' done") { throw "$tag recording did not finish" }
    $frames = (Get-ChildItem $work -Filter "f*.png").Count
    if ($frames -lt 60) { throw "$tag recorded only $frames frames" }

    Write-Host "== $tag : loudness ($frames frames)" -ForegroundColor Cyan
    $wav = Join-Path $work "norm.wav"
    Invoke-Native "python" @((Join-Path $skill "scripts\loudness.py"), (Join-Path $work "f.wav"), "-o", $wav,
        "-I", "-14", "--tp", "-1", "--overwrite")

    $fr = if ($Frame) { $Frame } elseif ($e.reels.frame) { $e.reels.frame } else { "fit" }
    $bg = if ($Background) { $Background } elseif ($e.reels.background) { $e.reels.background } else { "blur" }
    $inputs = @("-y", "-v", "error", "-stats", "-framerate", "60", "-i", (Join-Path $work "f%08d.png"), "-i", $wav)
    $outs = [ordered]@{
        "$($tag)_16x9.mp4"  = Join-Path $templates "raw_16x9.fc"
        "$($tag)_reels.mp4" = Join-Path $templates "reels_$($fr)_$($bg).fc"
    }
    foreach ($name in $outs.Keys) {
        Write-Host "== $tag : $name" -ForegroundColor Cyan
        $dest = Join-Path $OutDir $name
        Invoke-Native "ffmpeg" ($inputs + @("-/filter_complex", $outs[$name], "-map", "[v]", "-map", "1:a") + $encode + @($dest))
    }
    Write-Host "== $tag : platform check (reels)" -ForegroundColor Cyan
    try { Invoke-Native "python" @((Join-Path $skill "scripts\check.py"), (Join-Path $OutDir "$($tag)_reels.mp4"), "--platform", "reels") }
    catch { Write-Warning "$tag reels check: $_"; $failed++ }
    if (-not $KeepFrames) { Remove-Item -Recurse -Force $work }
}

# index.md covers every clip in the folder, so re-recording one release keeps the others listed.
$report = @("# PixelVFX Arena devlog", "", "| Dosya | Çözünürlük | fps | Ses | Süre | Boyut |", "| --- | --- | --- | --- | --- | --- |")
foreach ($f in Get-ChildItem $OutDir -Filter "v*_*.mp4" | Sort-Object Name) {
    $p = & ffprobe -v error -show_entries "stream=codec_type,width,height,r_frame_rate,channels:format=duration,size" -of json $f.FullName | ConvertFrom-Json
    $v = $p.streams | Where-Object { $_.codec_type -eq "video" }
    $a = $p.streams | Where-Object { $_.codec_type -eq "audio" }
    $report += "| $($f.Name) | $($v.width)x$($v.height) | $($v.r_frame_rate) | $($a.channels) ch | " +
        ("{0:N1} s | {1:N1} MB |" -f [double]$p.format.duration, ([double]$p.format.size / 1MB))
}
$report += "", "Kaynak: tools/devlog/make_devlog.ps1, $(Get-Date -Format 'yyyy-MM-dd HH:mm')."
$report | Set-Content (Join-Path $OutDir "index.md") -Encoding UTF8
$report | Select-Object -Skip 2 | ForEach-Object { Write-Host $_ }
if ($failed) { Write-Warning "$failed reels file(s) failed check.py"; exit 1 }
