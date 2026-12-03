<#
.SYNOPSIS
    Records the shipped intro cutscene and encodes it to MP4 + GIF.

.DESCRIPTION
    Step 1 runs tools/record_cutscene.gd under Godot's Movie Maker, which writes one PNG per
    fixed 30 Hz frame. Step 2 encodes those frames twice: a 1280x720 H.264 MP4 (the 640x360
    frames are upscaled 2x with nearest, so the pixels stay square) and a 480x270 15 fps GIF.

    Godot is looked up on PATH first, then at the WinGet package path this project was built with.

.PARAMETER FrameDir
    Where the PNG sequence goes. Deleted at the end unless -KeepFrames is passed.

.PARAMETER OutDir
    Where intro_cutscene.mp4 / .gif are written. Defaults to screenshots/.

.PARAMETER SkipRecord
    Re-encode FrameDir without re-recording.

.EXAMPLE
    .\tools\make_cutscene_clip.ps1
#>
[CmdletBinding()]
param(
    [string]$ProjectDir = (Join-Path ([Environment]::GetFolderPath("Desktop")) "GitHub\games\PixelVFX-Arena"),
    [string]$FrameDir = (Join-Path $env:TEMP "cutscene_frames"),
    [string]$OutDir = "",
    [switch]$SkipRecord,
    [switch]$KeepFrames
)

$ErrorActionPreference = "Stop"
$project = (Resolve-Path $ProjectDir).Path
if (-not $OutDir) { $OutDir = Join-Path $project "screenshots" }

function Find-Godot {
    $cmd = Get-Command godot -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $pkg = "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
    $winget = Join-Path (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages") $pkg
    if (Test-Path $winget) { return $winget }
    throw "Godot not found: install it or add it to PATH."
}

function Find-Ffmpeg {
    $cmd = Get-Command ffmpeg -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw "ffmpeg not found: install it or add it to PATH."
}

function Invoke-Tool {
    param([string]$Exe, [string[]]$Arguments)
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$(Split-Path -Leaf $Exe) exited with $LASTEXITCODE" }
}

$godot = Find-Godot
$ffmpeg = Find-Ffmpeg
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

if (-not $SkipRecord) {
    if (Test-Path $FrameDir) { Remove-Item -Recurse -Force $FrameDir }
    New-Item -ItemType Directory -Force -Path $FrameDir | Out-Null
    # No --headless: the movie writer needs a window. The scene keeps its own timing.
    $movie = Join-Path $FrameDir "f.png"
    Invoke-Tool $godot @("--path", $project, "--write-movie", $movie, "--fixed-fps", "30", "--script", (Join-Path $PSScriptRoot "record_cutscene.gd"))
}

$frames = @(Get-ChildItem $FrameDir -Filter "f*.png")
if ($frames.Count -eq 0) { throw "no frames in $FrameDir" }
Write-Host "encoding $($frames.Count) frames"

$mp4 = Join-Path $OutDir "intro_cutscene.mp4"
$gif = Join-Path $OutDir "intro_cutscene.gif"
$palette = Join-Path $env:TEMP "cutscene_palette.png"
$source = @("-y", "-v", "error", "-framerate", "30", "-start_number", "0", "-i", (Join-Path $FrameDir "f%08d.png"))

# 640x360 -> 1280x720, nearest so a source pixel stays a square block.
$mp4Args = $source + @("-vf", "scale=1280:720:flags=neighbor", "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-movflags", "+faststart", $mp4)
Invoke-Tool $ffmpeg $mp4Args

$paletteArgs = $source + @("-vf", "fps=15,scale=480:270:flags=neighbor,palettegen=stats_mode=diff", $palette)
Invoke-Tool $ffmpeg $paletteArgs

$gifArgs = $source + @("-i", $palette, "-lavfi", "fps=15,scale=480:270:flags=neighbor[x];[x][1:v]paletteuse=dither=none", "-loop", "0", $gif)
Invoke-Tool $ffmpeg $gifArgs

Remove-Item -Force $palette -ErrorAction SilentlyContinue
if (-not $KeepFrames) { Remove-Item -Recurse -Force $FrameDir -ErrorAction SilentlyContinue }

foreach ($f in @($mp4, $gif)) {
    $mb = [math]::Round((Get-Item $f).Length / 1MB, 2)
    Write-Host "$(Split-Path -Leaf $f)  $mb MB"
}
