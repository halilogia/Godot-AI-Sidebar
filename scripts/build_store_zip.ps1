# Builds a clean Godot Asset Store ZIP strictly from a git ref (commit or tag).
# Contains ONLY: addons/godot_sidebar_ai/ (without skills/godot-threejs-forge/),
# LICENSE, and README.md (sourced from docs/store_readme.md).
param(
    [string]$Ref = "HEAD",
    [string]$OutPath = "",
    [string]$ReadmePath = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Push-Location $repoRoot
try {
    $commit = (git rev-parse --verify "$Ref^{commit}" 2>$null)
    if ($LASTEXITCODE -ne 0 -or -not $commit) {
        throw "Invalid git ref: $Ref"
    }
    $commit = $commit.Trim()

    # Check whether docs/store_readme.md exists in the target ref (PS 5.1 safe)
    $hasRefReadme = $false
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $null = git cat-file -e "${commit}:docs/store_readme.md" 2>$null
    if ($LASTEXITCODE -eq 0) {
        $hasRefReadme = $true
    }
    $ErrorActionPreference = $prevEap
    if (-not $hasRefReadme -and -not $ReadmePath) {
        throw "docs/store_readme.md is not present in ref '$Ref' ($commit). Commit it first or pass -ReadmePath."
    }

    $tempRoot = Join-Path ([IO.Path]::GetTempPath()) ("godot-ai-sidebar-store-" + [guid]::NewGuid().ToString("N"))
    $rawZip = Join-Path $tempRoot "raw.zip"
    $stageDir = Join-Path $tempRoot "stage"
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

    try {
        # 1. Export strictly from git archive (never the dirty working tree)
        $archivePaths = @("addons/godot_sidebar_ai", "LICENSE")
        if ($hasRefReadme -and -not $ReadmePath) {
            $archivePaths += "docs/store_readme.md"
        }
        Write-Host "[store-zip] Exporting from $Ref ($commit)..." -ForegroundColor Cyan
        & git archive --format=zip --output="$rawZip" $commit -- @archivePaths
        if ($LASTEXITCODE -ne 0) {
            throw "git archive failed for ref '$Ref'"
        }

        Expand-Archive -Path $rawZip -DestinationPath $stageDir -Force

        # 2. Place store-specific README.md at package root
        $targetReadme = Join-Path $stageDir "README.md"
        if ($ReadmePath) {
            Copy-Item -Path (Resolve-Path $ReadmePath).Path -Destination $targetReadme -Force
        } else {
            $docsDir = Join-Path $stageDir "docs"
            $refReadme = Join-Path $docsDir "store_readme.md"
            Move-Item -Path $refReadme -Destination $targetReadme -Force
            if ((Test-Path $docsDir) -and (Get-ChildItem -Path $docsDir -Force).Count -eq 0) {
                Remove-Item -Path $docsDir -Force
            }
        }

        # 3. Remove Three.js Forge skill from the store package only
        $addonStage = Join-Path (Join-Path $stageDir "addons") "godot_sidebar_ai"
        $forgeSkill = Join-Path (Join-Path $addonStage "skills") "godot-threejs-forge"
        if (Test-Path $forgeSkill) {
            Remove-Item -Path $forgeSkill -Recurse -Force
            Write-Host "[store-zip] Removed skills/godot-threejs-forge/ from staging." -ForegroundColor Yellow
        }

        # 4. Validate required files and license/version metadata
        $pluginCfgPath = Join-Path $addonStage "plugin.cfg"
        $licensePath = Join-Path $stageDir "LICENSE"
        if (-not (Test-Path $pluginCfgPath)) { throw "Missing addons/godot_sidebar_ai/plugin.cfg" }
        if (-not (Test-Path $licensePath)) { throw "Missing LICENSE" }
        if (-not (Test-Path $targetReadme)) { throw "Missing README.md" }

        $pluginCfgText = Get-Content -Path $pluginCfgPath -Raw -Encoding UTF8
        if ($pluginCfgText -notmatch 'version\s*=\s*"([^"]+)"') {
            throw "Could not parse version from plugin.cfg"
        }
        $version = $Matches[1]

        $licenseText = Get-Content -Path $licensePath -Raw -Encoding UTF8
        if ($licenseText -notmatch 'Copyright\s*\(C\)\s*\d{4}') {
            throw "LICENSE does not contain a copyright line with year."
        }

        # 5. Audit staged files for mandatory references to excluded repo files
        $textExts = @(".md", ".gd", ".tscn", ".cfg", ".json", ".ps1", ".sh", ".txt", ".tres", ".mjs")
        $patterns = @(
            @{ Name = "three_forge/"; Regex = "three_forge/" },
            @{ Name = "godot-threejs-forge"; Regex = "godot-threejs-forge" },
            @{ Name = "mcp_proxy"; Regex = "mcp_proxy" },
            @{ Name = "docs/media/"; Regex = "docs/media/" },
            @{ Name = "game_shot.ps1"; Regex = "game_shot\.ps1" }
        )

        $violations = New-Object System.Collections.Generic.List[string]
        $filesToScan = Get-ChildItem -Path $stageDir -Recurse -File | Where-Object {
            $textExts -contains $_.Extension.ToLowerInvariant()
        }

        foreach ($file in $filesToScan) {
            $rel = $file.FullName.Substring($stageDir.Length + 1).Replace('\', '/')
            $lines = Get-Content -Path $file.FullName -Encoding UTF8
            for ($i = 0; $i -lt $lines.Count; $i++) {
                $line = $lines[$i]
                $trimmed = $line.TrimStart()

                foreach ($pat in $patterns) {
                    if ($line -match $pat.Regex) {
                        # Allow pure code comments in .gd / .ps1 mentioning game_shot.ps1 as a historical/sibling note
                        $isComment = ($file.Extension -in @(".gd", ".ps1") -and ($trimmed.StartsWith("#") -or $trimmed.StartsWith("##")))
                        if ($pat.Name -eq "game_shot.ps1" -and $isComment) {
                            continue
                        }
                        # Allow explicitly optional references to game_shot.ps1 in documentation
                        $isOptionalDoc = ($pat.Name -eq "game_shot.ps1" -and $file.Extension -eq ".md" -and (
                            $line -match "(?i)optional|full repository|isteğe bağlı|tam repo" -or
                            ($i -gt 0 -and $lines[$i - 1] -match "(?i)optional|full repository|isteğe bağlı|tam repo") -or
                            ($i -gt 1 -and $lines[$i - 2] -match "(?i)optional|full repository|isteğe bağlı|tam repo")
                        ))
                        if ($isOptionalDoc) {
                            continue
                        }
                        $violations.Add("${rel}:$($i + 1) [$($pat.Name)]: $($trimmed)")
                    }
                }
            }
        }

        if ($violations.Count -gt 0) {
            Write-Host "[store-zip] AUDIT FAILED — forbidden references found:" -ForegroundColor Red
            foreach ($v in $violations) {
                Write-Host "  - $v" -ForegroundColor Red
            }
            throw "Store package audit failed with $($violations.Count) violation(s)."
        }

        # 6. Verify only allowed top-level entries exist
        $topEntries = Get-ChildItem -Path $stageDir -Force | Select-Object -ExpandProperty Name | Sort-Object
        $expectedTop = @("addons", "LICENSE", "README.md") | Sort-Object
        $diff = Compare-Object -ReferenceObject $expectedTop -DifferenceObject $topEntries
        if ($diff) {
            throw "Unexpected top-level entries in package: $($topEntries -join ', ')"
        }

        # 7. Write final ZIP
        if (-not $OutPath) {
            $OutPath = Join-Path ([IO.Path]::GetTempPath()) "godot-ai-sidebar-store-v$version.zip"
        }
        $outDir = Split-Path -Parent $OutPath
        if ($outDir -and -not (Test-Path $outDir)) {
            New-Item -ItemType Directory -Path $outDir -Force | Out-Null
        }
        if (Test-Path $OutPath) {
            Remove-Item -Path $OutPath -Force
        }
        $outFullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutPath)

        Add-Type -AssemblyName System.IO.Compression
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $stagedFiles = @(Get-ChildItem -Path $stageDir -Recurse -File)
        $zip = [System.IO.Compression.ZipFile]::Open($outFullPath, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($file in $stagedFiles) {
                $entryName = $file.FullName.Substring($stageDir.Length + 1).Replace('\', '/')
                [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $entryName, [System.IO.Compression.CompressionLevel]::Optimal)
            }
        } finally {
            $zip.Dispose()
        }

        # Re-open the written ZIP and verify portable entry names and layout
        $verifyZip = [System.IO.Compression.ZipFile]::OpenRead($outFullPath)
        try {
            $entryNames = @($verifyZip.Entries | ForEach-Object { $_.FullName })
        } finally {
            $verifyZip.Dispose()
        }
        $badSeparator = @($entryNames | Where-Object { $_.Contains('\') })
        if ($badSeparator.Count -gt 0) {
            throw "ZIP contains backslash entry names (e.g. $($badSeparator[0]))"
        }
        $unexpectedEntries = @($entryNames | Where-Object {
            $_ -notmatch '^(addons/.+|LICENSE|README\.md)$' -or $_ -match '(^|/)\.{1,2}(/|$)' -or $_ -match '//'
        })
        if ($unexpectedEntries.Count -gt 0) {
            throw "ZIP contains unexpected entries: $($unexpectedEntries -join ', ')"
        }
        if ($entryNames.Count -ne $stagedFiles.Count) {
            throw "ZIP entry count ($($entryNames.Count)) does not match staged file count ($($stagedFiles.Count))"
        }

        $sizeKb = [math]::Round((Get-Item $OutPath).Length / 1KB, 1)
        Write-Host "[store-zip] SUCCESS: $OutPath ($sizeKb KB, v$version, ref=$commit)" -ForegroundColor Green
    } finally {
        if (Test-Path $tempRoot) {
            Remove-Item -Path $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
} finally {
    Pop-Location
}
