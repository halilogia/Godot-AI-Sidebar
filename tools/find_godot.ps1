# Godot binary çözümleyici (typecheck.ps1 ve verify.ps1 ortak kullanır).
# Sıra: -GodotPath parametresi -> $env:GODOT_BIN / $env:GODOT_EXE -> kurulu en yeni kararlı sürüm
# (%LOCALAPPDATA%\Programs\Godot ve WinGet birlikte, sayısal karşılaştırma: 4.10 > 4.8) -> PATH -> Masaüstü.
# Kullanım: . "$PSScriptRoot\tools\find_godot.ps1"; $bin = Resolve-GodotBin $GodotPath

# Verilen köklerdeki resmî adlı Godot exe'lerinden en iyisi: kararlı > ön sürüm, yeni > eski,
# standart > mono, konsol > GUI (konsol sürümü stdout verir). Yoksa $null.
function Select-NewestGodot([string[]]$Roots, [int]$Depth = 2) {
    $pattern = '^Godot_v(\d+(?:\.\d+){1,3})-([a-z]+)\d*_(mono_)?win.*?(_console)?\.exe$'
    $best = $Roots | Where-Object { $_ -and (Test-Path -LiteralPath $_) } |
        ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -Depth $Depth -File -Filter "Godot_v*.exe" -ErrorAction SilentlyContinue } |
        ForEach-Object {
            if ($_.Name -match $pattern) {
                [pscustomobject]@{
                    Path     = $_.FullName
                    Stable   = $matches[2] -eq 'stable'
                    Version  = [version]$matches[1]
                    Standard = -not $matches[3]
                    Console  = [bool]$matches[4]
                }
            }
        } |
        Sort-Object Stable, Version, Standard, Console -Descending | Select-Object -First 1
    if ($best) { return $best.Path }
    return $null
}

function Resolve-GodotBin([string]$GodotPath = "") {
    $bin = $GodotPath

    if (-not $bin -and $env:GODOT_BIN) {
        $bin = $env:GODOT_BIN
    }

    if (-not $bin -and $env:GODOT_EXE) {
        $bin = $env:GODOT_EXE
    }

    if (-not $bin -and $env:LOCALAPPDATA) {
        $roots = @(Join-Path $env:LOCALAPPDATA "Programs\Godot")
        $wg = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
        $roots += @(Get-ChildItem -Path $wg -Directory -Filter "GodotEngine.GodotEngine*" -ErrorAction SilentlyContinue |
            ForEach-Object { $_.FullName })
        $bin = Select-NewestGodot $roots
    }

    if (-not $bin) {
        $cmd = Get-Command godot.exe, godot -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) {
            $bin = $cmd.Source
        }
    }

    if (-not $bin) {
        # Search Desktop dynamically without hardcoded user paths
        $desktopPath = [System.Environment]::GetFolderPath('Desktop')
        if ($desktopPath) {
            $bin = Select-NewestGodot @($desktopPath) 0
            if (-not $bin) {
                $found = Get-ChildItem -Path $desktopPath -Filter "Godot*.exe" -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
                if ($found) { $bin = $found.FullName }
            }
        }
    }

    if (-not $bin -or -not (Test-Path $bin)) {
        return $null
    }
    return $bin
}
