
$ErrorActionPreference = "Stop"

# ==========================================
# Vintage Story Chat Client - Auto Publisher
# ==========================================

$root = $PSScriptRoot
$releaseFolder = Join-Path $root "release"

$zipName = "chatclient-v0.1-alpha.zip"
$zipPath = Join-Path $root $zipName

$tag = "v0.1-alpha"
$releaseName = "Vintage Story Chat Client $tag"
$repo = "excellentguitar/vintagestorychatclient"

$api = "https://api.github.com/repos/$repo"

Write-Host "`n=== Vintage Story Chat Client Publisher ===" -ForegroundColor Cyan

try {

    # ==========================================
    # 1. Check GitHub token
    # ==========================================

    Write-Host "`n[1/7] Checking configuration..."

    if ([string]::IsNullOrWhiteSpace($env:GH_TOKEN)) {
        throw "GH_TOKEN is missing."
    }

    $headers = @{
        Authorization = "Bearer $env:GH_TOKEN"
        Accept = "application/vnd.github+json"
        "X-GitHub-Api-Version" = "2022-11-28"
    }

    $mainScript = Join-Path $root "chatclient.ps1"
    $readmeMd = Join-Path $root "README.md"
    $batchFile = Join-Path $releaseFolder "chatclient.bat"

    foreach ($file in @($mainScript, $readmeMd, $batchFile)) {
        if (!(Test-Path $file)) {
            throw "Required file missing: $file"
        }
    }

    # ==========================================
    # 2. Prepare release files
    # ==========================================

    Write-Host "[2/7] Preparing release files..."

    Copy-Item $mainScript `
        (Join-Path $releaseFolder "chatclient.ps1") -Force

    Copy-Item $readmeMd `
        (Join-Path $releaseFolder "README.txt") -Force

    Write-Host "Updated chatclient.ps1"
    Write-Host "Updated README.txt"

    # ==========================================
    # 3. Commit and push ALL project changes
    # ==========================================

    Write-Host "[3/7] Updating GitHub source..."

    Push-Location $root

    try {

        git add -A

        if ($LASTEXITCODE -ne 0) {
            throw "Git add failed."
        }

        # Keep generated ZIP out of source commits
        git reset -- $zipName 2>$null

        git diff --cached --quiet
        $diffExit = $LASTEXITCODE

        if ($diffExit -eq 1) {

            git commit -m "Update Vintage Story Chat Client"

            if ($LASTEXITCODE -ne 0) {
                throw "Git commit failed."
            }

        }
        elseif ($diffExit -eq 0) {

            Write-Host "No new source changes."

        }
        else {
            throw "Git change check failed."
        }

        Write-Host "Force pushing main..."

        git push --force origin main

        if ($LASTEXITCODE -ne 0) {
            throw "Git force push failed."
        }

    }
    finally {
        Pop-Location
    }

    # ==========================================
    # 4. Build and validate ZIP
    # ==========================================

    Write-Host "[4/7] Building release ZIP..."

    Remove-Item $zipPath -Force -ErrorAction SilentlyContinue

    Compress-Archive `
        -Path "$releaseFolder\*" `
        -DestinationPath $zipPath `
        -Force

    if (!(Test-Path $zipPath)) {
        throw "ZIP creation failed."
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem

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

    Write-Host "ZIP successfully built and validated."

    # ==========================================
    # 5. Find or create GitHub release
    # ==========================================

    Write-Host "[5/7] Checking GitHub release..."

    $release = $null

    try {

        $release = Invoke-RestMethod `
            -Uri "$api/releases/tags/$tag" `
            -Headers $headers

        Write-Host "Existing release found: $tag"

    }
    catch {

        Write-Host "Release not found. Creating $tag..."

    }

    if (!$release) {

        $releaseBody = @{
            tag_name = $tag
            name = $releaseName
            body = "Vintage Story Chat Client $tag.`n`nThis is an early development pre-release."
            draft = $false
            prerelease = $true
            target_commitish = "main"
        } | ConvertTo-Json

        $release = Invoke-RestMethod `
            -Method Post `
            -Uri "$api/releases" `
            -Headers $headers `
            -ContentType "application/json" `
            -Body $releaseBody

        Write-Host "Pre-release created successfully."

    }
    else {

        # Ensure existing release remains a pre-release

        $updateBody = @{
            name = $releaseName
            prerelease = $true
            draft = $false
        } | ConvertTo-Json

        $release = Invoke-RestMethod `
            -Method Patch `
            -Uri "$api/releases/$($release.id)" `
            -Headers $headers `
            -ContentType "application/json" `
            -Body $updateBody

        Write-Host "Existing release updated as pre-release."

    }

    $releaseId = $release.id

    if (!$releaseId) {
        throw "Could not obtain GitHub release ID."
    }

    # ==========================================
    # 6. Upload and replace release ZIP
    # ==========================================

    Write-Host "[6/7] Uploading release ZIP..."

    # Upload temporary copy first

    $tempZipName = "replacement-$([guid]::NewGuid().ToString('N')).zip"

    $tempUploadUrl = "https://uploads.github.com/repos/$repo/releases/$releaseId/assets?name=$tempZipName"

    $tempUpload = Invoke-RestMethod `
        -Method Post `
        -Uri $tempUploadUrl `
        -Headers $headers `
        -ContentType "application/zip" `
        -InFile $zipPath

    if (!$tempUpload.id) {
        throw "Temporary upload failed."
    }

    Write-Host "Temporary upload confirmed."

    # Remove previous versions of the ZIP

    $oldAssets = @(
        $release.assets | Where-Object {
            $_.name -eq $zipName
        }
    )

    foreach ($asset in $oldAssets) {

        Write-Host "Removing previous release ZIP..."

        Invoke-RestMethod `
            -Method Delete `
            -Uri "$api/releases/assets/$($asset.id)" `
            -Headers $headers

    }

    # Upload final correctly named ZIP

    $finalUploadUrl = "https://uploads.github.com/repos/$repo/releases/$releaseId/assets?name=$([uri]::EscapeDataString($zipName))"

    $finalUpload = Invoke-RestMethod `
        -Method Post `
        -Uri $finalUploadUrl `
        -Headers $headers `
        -ContentType "application/zip" `
        -InFile $zipPath

    if (!$finalUpload.id) {
        throw "Final ZIP upload failed."
    }

    # Delete temporary upload

    Invoke-RestMethod `
        -Method Delete `
        -Uri "$api/releases/assets/$($tempUpload.id)" `
        -Headers $headers

    # ==========================================
    # 7. Publish confirmation
    # ==========================================

    Write-Host "`n========================================" -ForegroundColor Green
    Write-Host " PUBLISH SUCCESSFUL!" -ForegroundColor Green
    Write-Host "========================================"

    Write-Host "Version: $tag"
    Write-Host "Type: PRE-RELEASE"
    Write-Host "Asset: $zipName"
    Write-Host "Size: $([math]::Round((Get-Item $zipPath).Length / 1KB, 1)) KB"

    Write-Host "`nGitHub Release:"
    Write-Host "https://github.com/$repo/releases/tag/$tag" -ForegroundColor Cyan

}
catch {

    Write-Host "`nPUBLISH FAILED: $($_.Exception.Message)" -ForegroundColor Red

    Write-Host "Local ZIP: $zipPath" -ForegroundColor Yellow

    exit 1

}
