$ErrorActionPreference = "Stop"

# ==========================================
# Vintage Story Chat Client - Auto Publisher
# ==========================================

$root = $PSScriptRoot
$releaseFolder = Join-Path $root "release"
$zipName = "chatclient-v0.1-alpha.zip"
$zipPath = Join-Path $root $zipName
$tag = "v0.1-alpha"
$repo = "excellentguitar/vintagestorychatclient"

Write-Host "`n=== Vintage Story Chat Client Publisher ===" -ForegroundColor Cyan

try {
    # ==========================================
    # Check GitHub token
    # ==========================================

    if ([string]::IsNullOrWhiteSpace($env:GH_TOKEN)) {
        throw "GH_TOKEN is missing. Set your GitHub token first."
    }

    $headers = @{
        Authorization = "Bearer $env:GH_TOKEN"
        Accept = "application/vnd.github+json"
        "X-GitHub-Api-Version" = "2022-11-28"
    }

    # ==========================================
    # 1. Validate source files
    # ==========================================

    Write-Host "`n[1/7] Checking source files..."

    $mainScript = Join-Path $root "chatclient.ps1"
    $readmeMd = Join-Path $root "README.md"

    if (!(Test-Path $mainScript)) {
        throw "Main chatclient.ps1 not found."
    }

    if (!(Test-Path $readmeMd)) {
        throw "README.md not found."
    }

    if (!(Test-Path $releaseFolder)) {
        throw "Release folder not found."
    }

    $batchFile = Join-Path $releaseFolder "chatclient.bat"

    if (!(Test-Path $batchFile)) {
        throw "Missing release file: chatclient.bat"
    }

    # ==========================================
    # 2. Prepare release files
    # ==========================================

    Write-Host "[2/7] Preparing release files..."

    Copy-Item $mainScript `
        (Join-Path $releaseFolder "chatclient.ps1") -Force

    Copy-Item $readmeMd `
        (Join-Path $releaseFolder "README.txt") -Force

    Write-Host "Copied chatclient.ps1"
    Write-Host "Copied README.md as README.txt"

    # ==========================================
    # 3. Build and validate ZIP
    # ==========================================

    Write-Host "[3/7] Building release ZIP..."

    Remove-Item $zipPath -Force -ErrorAction SilentlyContinue

    Compress-Archive `
        -Path "$releaseFolder\*" `
        -DestinationPath $zipPath `
        -Force

    if (!(Test-Path $zipPath)) {
        throw "ZIP creation failed."
    }

    $archive = [System.IO.Compression.ZipFile]::OpenRead($zipPath)

    try {
        $entries = @($archive.Entries | ForEach-Object FullName)

        foreach ($file in @(
            "chatclient.ps1",
            "chatclient.bat",
            "README.txt"
        )) {
            if ($file -notin $entries) {
                throw "ZIP is missing $file"
            }
        }
    }
    finally {
        $archive.Dispose()
    }

    Write-Host "ZIP validated successfully."

    # ==========================================
    # 4. Commit and push source
    # ==========================================

    Write-Host "[4/7] Updating GitHub source..."

    Push-Location $root

    try {
        git add -- chatclient.ps1

        if ($LASTEXITCODE -ne 0) {
            throw "Git add failed."
        }

        git diff --cached --quiet
        $diffExit = $LASTEXITCODE

        if ($diffExit -eq 1) {
            git commit -m "Update Vintage Story Chat Client"

            if ($LASTEXITCODE -ne 0) {
                throw "Git commit failed."
            }
        }
        elseif ($diffExit -eq 0) {
            Write-Host "Source already committed."
        }
        else {
            throw "Could not check Git changes."
        }

        git push

        if ($LASTEXITCODE -ne 0) {
            throw "Git push failed."
        }
    }
    finally {
        Pop-Location
    }

    # ==========================================
    # 5. Retrieve GitHub release
    # ==========================================

    Write-Host "[5/7] Finding GitHub release..."

    $api = "https://api.github.com/repos/$repo"

    $release = Invoke-RestMethod `
        -Uri "$api/releases/tags/$tag" `
        -Headers $headers

    $releaseId = $release.id

    if (!$releaseId) {
        throw "Release $tag was not found."
    }

    # ==========================================
    # 6. Replace release ZIP
    # ==========================================

    Write-Host "[6/7] Updating release ZIP..."

    $oldAssets = @(
        $release.assets | Where-Object {
            $_.name -eq $zipName
        }
    )

    # Upload temporary asset first
    $tempZipName = "replacement-$([guid]::NewGuid().ToString('N')).zip"

    $uploadUrl = "https://uploads.github.com/repos/$repo/releases/$releaseId/assets?name=$tempZipName"

    $uploaded = Invoke-RestMethod `
        -Method Post `
        -Uri $uploadUrl `
        -Headers $headers `
        -ContentType "application/zip" `
        -InFile $zipPath

    if (!$uploaded.id) {
        throw "GitHub did not confirm temporary upload."
    }

    Write-Host "Temporary upload successful."

    # Delete previous ZIP assets
    foreach ($asset in $oldAssets) {
        Write-Host "Removing previous ZIP..."

        Invoke-RestMethod `
            -Method Delete `
            -Uri "$api/releases/assets/$($asset.id)" `
            -Headers $headers
    }

    # Upload final ZIP with correct filename
    $finalUploadUrl = "https://uploads.github.com/repos/$repo/releases/$releaseId/assets?name=$([uri]::EscapeDataString($zipName))"

    $finalUpload = Invoke-RestMethod `
        -Method Post `
        -Uri $finalUploadUrl `
        -Headers $headers `
        -ContentType "application/zip" `
        -InFile $zipPath

    if (!$finalUpload.id) {
        throw "GitHub did not confirm final ZIP upload."
    }

    # Remove temporary asset
    Invoke-RestMethod `
        -Method Delete `
        -Uri "$api/releases/assets/$($uploaded.id)" `
        -Headers $headers

    # ==========================================
    # 7. Success
    # ==========================================

    Write-Host "`n========================================" -ForegroundColor Green
    Write-Host " PUBLISH SUCCESSFUL!" -ForegroundColor Green
    Write-Host "========================================"

    Write-Host "Release: $tag"
    Write-Host "Asset: $zipName"
    Write-Host "Size: $([math]::Round((Get-Item $zipPath).Length / 1KB, 1)) KB"
    Write-Host "URL: https://github.com/$repo/releases/tag/$tag"

}
catch {
    Write-Host "`nPUBLISH FAILED: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Your local ZIP is preserved at: $zipPath" -ForegroundColor Yellow
    exit 1
}