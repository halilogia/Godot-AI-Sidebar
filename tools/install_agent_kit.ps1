# Godot AI Sidebar - Manuel Kural & Skill Kurulum Aracı (Ajan-Bağımsız)
# Kullanım:
#   .\tools\install_agent_kit.ps1 -Project "C:\yol\OyunProjesi"
#   .\tools\install_agent_kit.ps1 -Project "C:\yol\OyunProjesi" -Target ".agent" -WithAddon
#   .\tools\install_agent_kit.ps1 -Project "C:\yol\OyunProjesi" -IncludeClaude

param(
    [Parameter(Mandatory = $true)]
    [string]$Project,

    [ValidateSet('.agents', '.agent')]
    [string]$Target = '.agents',

    [switch]$IncludeClaude,
    [switch]$WithAddon
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$AddonSrc = Join-Path $RepoRoot 'addons\godot_sidebar_ai'
$SkillsSrc = Join-Path $AddonSrc 'skills'
$RulesSrc = Join-Path $AddonSrc 'rules'

$projDir = (Resolve-Path -LiteralPath $Project).Path
if (-not (Test-Path -LiteralPath (Join-Path $projDir 'project.godot'))) {
    Write-Error "Bu klasorde project.godot bulunamadi: $projDir"
    exit 1
}

if ($WithAddon) {
    $addonDst = Join-Path $projDir 'addons\godot_sidebar_ai'
    New-Item -ItemType Directory -Force -Path $addonDst | Out-Null
    Copy-Item -Path (Join-Path $AddonSrc '*') -Destination $addonDst -Recurse -Force
    Write-Host "[OK] Addon kopyalandi -> $addonDst" -ForegroundColor Green
}

$targets = @($Target)
if ($IncludeClaude) { $targets += '.claude' }

foreach ($t in $targets) {
    $base = Join-Path $projDir $t
    $rulesDst = Join-Path $base 'rules'
    $skillsDst = Join-Path $base 'skills'
    New-Item -ItemType Directory -Force -Path $rulesDst, $skillsDst | Out-Null

    $ruleCount = 0
    if (Test-Path -LiteralPath $RulesSrc) {
        foreach ($f in Get-ChildItem -LiteralPath $RulesSrc -Filter '*.md' -File) {
            Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $rulesDst $f.Name) -Force
            $ruleCount++
        }
    }

    $skillCount = 0
    if (Test-Path -LiteralPath $SkillsSrc) {
        foreach ($d in Get-ChildItem -LiteralPath $SkillsSrc -Directory) {
            $dstDir = Join-Path $skillsDst $d.Name
            New-Item -ItemType Directory -Force -Path $dstDir | Out-Null
            Copy-Item -Path (Join-Path $d.FullName '*') -Destination $dstDir -Recurse -Force
            $skillCount++
        }
    }

    Write-Host "[OK] $t -> $ruleCount kural, $skillCount skill kuruldu ($base)" -ForegroundColor Cyan
}
