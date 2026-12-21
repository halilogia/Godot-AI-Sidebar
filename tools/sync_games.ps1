# ==============================================================================
# Godot AI Sidebar - Tum Mevcut Godot Oyunlarini Tarama ve Guncelleme Otomasyonu
# ==============================================================================
# Kullanim:
#   .\tools\sync_games.ps1
#   .\tools\sync_games.ps1 -GamesRoot "C:\...\games" -DryRun
#   .\tools\sync_games.ps1 -IncludeClaude
#   .\tools\sync_games.ps1 -InitThreeForge
# ==============================================================================

param(
    [string]$GamesRoot = (Join-Path (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))) 'games'),
    [switch]$IncludeClaude,
    [switch]$InitThreeForge,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$AddonSrc = Join-Path $RepoRoot 'addons\godot_sidebar_ai'
$KitInstaller = Join-Path $PSScriptRoot 'install_agent_kit.ps1'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $AddonSrc)) {
    Write-Error "Kaynak eklenti bulunamadi: $AddonSrc"
    exit 1
}
if (-not (Test-Path -LiteralPath $GamesRoot)) {
    Write-Error "Oyunlar klasoru bulunamadi: $GamesRoot"
    exit 1
}

function Enable-SidebarPlugin([string]$ProjectGodotPath) {
    $content = [System.IO.File]::ReadAllText($ProjectGodotPath, [System.Text.Encoding]::UTF8)
    $pluginCfg = 'res://addons/godot_sidebar_ai/plugin.cfg'
    if ($content.Contains($pluginCfg)) { return $false }

    if ($content -match '(?ms)\[editor_plugins\].*?enabled=PackedStringArray\((.*?)\)') {
        $existing = $matches[1].Trim()
        $rep = if ($existing.Length -gt 0) {
            "[editor_plugins]`nenabled=PackedStringArray($existing, `"$pluginCfg`")"
        } else {
            "[editor_plugins]`nenabled=PackedStringArray(`"$pluginCfg`")"
        }
        $content = [regex]::Replace($content, '(?ms)\[editor_plugins\].*?enabled=PackedStringArray\(.*?\)', $rep)
    } elseif ($content.Contains('[editor_plugins]')) {
        $content = $content.Replace('[editor_plugins]', "[editor_plugins]`nenabled=PackedStringArray(`"$pluginCfg`")")
    } else {
        $content = $content.TrimEnd() + "`n`n[editor_plugins]`n`nenabled=PackedStringArray(`"$pluginCfg`")`n"
    }
    [System.IO.File]::WriteAllText($ProjectGodotPath, $content, $Utf8NoBom)
    return $true
}

$projects = Get-ChildItem -Path $GamesRoot -Filter 'project.godot' -Recurse -Depth 3 -ErrorAction SilentlyContinue | Where-Object {
    $_.FullName -notmatch '\\(archives|archive|_ref|\.godot|addons|node_modules|\.observatory-worktrees|builds)\\'
} | Sort-Object FullName

$stats = @{ Total = 0; AddonAdded = 0; AddonUpdated = 0; AddonLinked = 0; PluginEnabled = 0; KitSynced = 0; ThreeForgeInit = 0 }

foreach ($pg in $projects) {
    $stats.Total++
    $projDir = $pg.DirectoryName
    $relName = $projDir.Substring($GamesRoot.Length).TrimStart('\')
    $addonDst = Join-Path $projDir 'addons\godot_sidebar_ai'

    $addonState = 'skipped'
    if (Test-Path -LiteralPath $addonDst) {
        $item = Get-Item -LiteralPath $addonDst -Force
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            $addonState = 'linked'
            $stats.AddonLinked++
        } else {
            $addonState = 'updated'
            $stats.AddonUpdated++
            if (-not $DryRun) {
                $cfgBak = $null
                $cfgPath = Join-Path $addonDst 'config.json'
                if (Test-Path -LiteralPath $cfgPath) {
                    $cfgBak = [System.IO.File]::ReadAllText($cfgPath, [System.Text.Encoding]::UTF8)
                }
                Copy-Item -Path (Join-Path $AddonSrc '*') -Destination $addonDst -Recurse -Force
                if ($null -ne $cfgBak) {
                    [System.IO.File]::WriteAllText($cfgPath, $cfgBak, $Utf8NoBom)
                }
            }
        }
    } else {
        $addonState = 'added'
        $stats.AddonAdded++
        if (-not $DryRun) {
            New-Item -ItemType Directory -Force -Path $addonDst | Out-Null
            Copy-Item -Path (Join-Path $AddonSrc '*') -Destination $addonDst -Recurse -Force
        }
    }

    $enabledNow = $false
    $forgeTag = ''
    if (-not $DryRun) {
        $enabledNow = Enable-SidebarPlugin $pg.FullName
        if ($enabledNow) { $stats.PluginEnabled++ }
        $kitArgs = @{ Project = $projDir }
        if ($IncludeClaude) { $kitArgs['IncludeClaude'] = $true }
        & $KitInstaller @kitArgs | Out-Null
        $stats.KitSynced++

        if ($InitThreeForge) {
            $forgeManifest = Join-Path $projDir 'art\three_forge\three_forge.json'
            $forgeCli = Join-Path $PSScriptRoot 'three_forge\cli.mjs'
            if (-not (Test-Path -LiteralPath $forgeManifest)) {
                if (Test-Path -LiteralPath $forgeCli) {
                    & node $forgeCli init $projDir | Out-Null
                    if ($LASTEXITCODE -eq 0) {
                        $stats.ThreeForgeInit++
                        $forgeTag = ', three_forge init'
                    } else {
                        $forgeTag = ', three_forge failed'
                    }
                } else {
                    $forgeTag = ', three_forge cli missing'
                }
            }
        }
    }

    $modeTag = if ($DryRun) { 'DRYRUN' } else { 'OK' }
    $enTag = if ($enabledNow) { ', plugin enabled' } else { '' }
    Write-Host ("[{0,-6}] {1} (addon: {2}{3}{4})" -f $modeTag, $relName, $addonState, $enTag, $forgeTag)
}

Write-Host "`nOzet: $($stats.Total) oyun tarandi | Eklendi: $($stats.AddonAdded) | Guncellendi: $($stats.AddonUpdated) | Linkli: $($stats.AddonLinked) | Etkinlestirildi: $($stats.PluginEnabled) | Kural+Skill: $($stats.KitSynced) | ThreeForge: $($stats.ThreeForgeInit)" -ForegroundColor Green
