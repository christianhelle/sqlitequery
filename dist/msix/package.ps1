[CmdletBinding()]
param (
    [Parameter(Mandatory)]
    [string] $BuildDirectory,

    [Parameter(Mandatory)]
    [string] $PackageName,

    [Parameter(Mandatory)]
    [string] $Publisher,

    [Parameter(Mandatory)]
    [string] $Version,

    [Parameter(Mandatory)]
    [string] $OutputPath
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($PackageName) -or [string]::IsNullOrWhiteSpace($Publisher)) {
    throw "PackageName and Publisher must match the identity assigned to the app in Partner Center."
}

$versionParts = $Version.Split(".")
if ($versionParts.Count -eq 3) {
    if ([int]$versionParts[0] -eq 0) {
        $versionParts[0] = "1"
    }
    $Version = "$($versionParts -join '.').0"
}
if ($Version -notmatch "^[1-9]\d{0,4}\.\d{1,4}\.\d{1,4}\.\d{1,4}$" -or
    @($Version.Split(".") | Where-Object { [int]$_ -gt 65535 }).Count -gt 0 -or
    [int]$Version.Split(".")[3] -ne 0) {
    throw "Version must be a valid four-part Store package version with values no greater than 65535 and a fourth part of 0."
}

$buildPath = (Resolve-Path -LiteralPath $BuildDirectory).Path
$executablePath = Join-Path $buildPath "SQLiteQueryAnalyzer.exe"
if (-not (Test-Path -LiteralPath $executablePath -PathType Leaf)) {
    throw "Application executable not found: $executablePath"
}

$windowsKitsBin = Join-Path ${env:ProgramFiles(x86)} "Windows Kits\10\bin"
$makeAppx = Get-ChildItem -Path $windowsKitsBin -Filter "MakeAppx.exe" -File -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.Directory.Name -eq "x64" } |
    Sort-Object { [version]$_.Directory.Parent.Name } -Descending |
    Select-Object -First 1
if (-not $makeAppx) {
    throw "MakeAppx.exe was not found in the Windows 10/11 SDK."
}
$signTool = Join-Path $makeAppx.DirectoryName "SignTool.exe"
if (-not (Test-Path -LiteralPath $signTool -PathType Leaf)) {
    throw "SignTool.exe was not found beside MakeAppx.exe."
}

$outputFullPath = [System.IO.Path]::GetFullPath($OutputPath)
$outputDirectory = Split-Path -Parent $outputFullPath
New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null

$stagePath = Join-Path ([System.IO.Path]::GetTempPath()) "SQLiteQueryAnalyzerMsix-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $stagePath | Out-Null

try {
    Get-ChildItem -LiteralPath $buildPath -Force | Copy-Item -Destination $stagePath -Recurse -Force
    Remove-Item -LiteralPath (Join-Path $stagePath "vc_redist.x64.exe") -Force -ErrorAction SilentlyContinue

    $assetsPath = Join-Path $stagePath "Assets"
    New-Item -ItemType Directory -Path $assetsPath | Out-Null

    Add-Type -AssemblyName System.Drawing
    $iconPath = Join-Path $PSScriptRoot "..\..\src\resources\icon.ico"
    $icon = [System.Drawing.Icon]::new((Resolve-Path -LiteralPath $iconPath).Path)
    try {
        foreach ($size in @(44, 50, 150)) {
            $bitmap = [System.Drawing.Bitmap]::new($size, $size)
            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.Clear([System.Drawing.Color]::Transparent)
                $graphics.DrawIcon($icon, [System.Drawing.Rectangle]::new(0, 0, $size, $size))
                $assetName = switch ($size) {
                    44 { "Square44x44Logo.png" }
                    50 { "StoreLogo.png" }
                    150 { "Square150x150Logo.png" }
                }
                $bitmap.Save((Join-Path $assetsPath $assetName), [System.Drawing.Imaging.ImageFormat]::Png)
            }
            finally {
                $graphics.Dispose()
                $bitmap.Dispose()
            }
        }
    }
    finally {
        $icon.Dispose()
    }

    $manifestTemplate = Get-Content -LiteralPath (Join-Path $PSScriptRoot "AppxManifest.xml") -Raw
    $replacements = @{
        "__PACKAGE_NAME__" = [System.Security.SecurityElement]::Escape($PackageName)
        "__PACKAGE_PUBLISHER__" = [System.Security.SecurityElement]::Escape($Publisher)
        "__PACKAGE_VERSION__" = $Version
    }
    foreach ($placeholder in $replacements.Keys) {
        $manifestTemplate = $manifestTemplate.Replace($placeholder, $replacements[$placeholder])
    }
    [System.IO.File]::WriteAllText(
        (Join-Path $stagePath "AppxManifest.xml"),
        $manifestTemplate,
        [System.Text.UTF8Encoding]::new($false)
    )

    & $makeAppx.FullName pack /d $stagePath /p $outputFullPath /o
    if ($LASTEXITCODE -ne 0) {
        throw "MakeAppx.exe failed with exit code $LASTEXITCODE."
    }

    $signingCertificate = New-SelfSignedCertificate `
        -Type CodeSigningCert `
        -Subject $Publisher `
        -CertStoreLocation Cert:\CurrentUser\My
    try {
        & $signTool sign /fd SHA256 /sha1 $signingCertificate.Thumbprint $outputFullPath
        if ($LASTEXITCODE -ne 0) {
            throw "SignTool.exe failed with exit code $LASTEXITCODE."
        }
    }
    finally {
        Remove-Item -LiteralPath "Cert:\CurrentUser\My\$($signingCertificate.Thumbprint)" -Force
    }
}
finally {
    Remove-Item -LiteralPath $stagePath -Recurse -Force
}

Write-Host "Created MSIX package: $outputFullPath"
