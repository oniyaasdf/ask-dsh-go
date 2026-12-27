#requires -Version 5.1
<#
.SYNOPSIS
  Build the Ask DSH Go Android app without Gradle (aapt2 + javac + d8 + apksigner).

.DESCRIPTION
  Requires JDK 17 and Android SDK Build-Tools + a platform android.jar.
  The app is a plain framework-only Android project (no AndroidX), so the
  platform build tools are enough.

.EXAMPLE
  ./scripts/build_apk.ps1 -AndroidSdk "$env:LOCALAPPDATA\Android\Sdk" -JdkHome "$env:JAVA_HOME"
#>
[CmdletBinding()]
param(
    [string]$AndroidSdk = "",
    [string]$JdkHome = "",
    [string]$OutDir = "",
    [string]$Keystore = "",
    [string]$KeystorePass = "android",
    [string]$KeyAlias = "askdshgo",
    [string]$KeyPass = "android",
    [int]$MinSdk = 28,
    [int]$TargetSdk = 35
)

$ErrorActionPreference = "Continue"

function Fail([string]$message) {
    Write-Host "ERROR: $message" -ForegroundColor Red
    exit 1
}

function Run-Tool([string]$exe, [string[]]$toolArgs) {
    Write-Host "> $exe $($toolArgs -join ' ')"
    & $exe @toolArgs 2>&1 | ForEach-Object { Write-Host $_ }
    if ($LASTEXITCODE -ne 0) {
        Fail "$exe failed with exit code $LASTEXITCODE"
    }
}

if (-not $AndroidSdk) {
    if ($env:ANDROID_HOME) { $AndroidSdk = $env:ANDROID_HOME }
    elseif ($env:ANDROID_SDK_ROOT) { $AndroidSdk = $env:ANDROID_SDK_ROOT }
}
if (-not $JdkHome) { $JdkHome = $env:JAVA_HOME }
if (-not $AndroidSdk -or -not (Test-Path $AndroidSdk)) { Fail "Android SDK not found. Pass -AndroidSdk or set ANDROID_HOME." }
if (-not $JdkHome -or -not (Test-Path $JdkHome)) { Fail "JDK 17 not found. Pass -JdkHome or set JAVA_HOME." }

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$appDir = Join-Path $repoRoot "app"
if (-not $OutDir) { $OutDir = Join-Path $repoRoot "dist" }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$OutDir = (Resolve-Path $OutDir).Path

# Child tools such as d8.bat read JAVA_HOME from the environment.
$env:JAVA_HOME = $JdkHome
if (($env:PATH -split ';') -notcontains (Join-Path $JdkHome "bin")) {
    $env:PATH = (Join-Path $JdkHome "bin") + ";" + $env:PATH
}

$java = Join-Path $JdkHome "bin\javac.exe"
$jar = Join-Path $JdkHome "bin\jar.exe"
$keytool = Join-Path $JdkHome "bin\keytool.exe"
foreach ($tool in @($java, $jar, $keytool)) {
    if (-not (Test-Path $tool)) { Fail "Missing JDK tool: $tool" }
}

$buildToolsDir = Get-ChildItem (Join-Path $AndroidSdk "build-tools") -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path (Join-Path $_.FullName "aapt2.exe") } |
    Sort-Object Name -Descending | Select-Object -First 1
if (-not $buildToolsDir) { Fail "No Android build-tools with aapt2.exe found under $AndroidSdk\build-tools" }
$bt = $buildToolsDir.FullName
$aapt2 = Join-Path $bt "aapt2.exe"
$d8 = Join-Path $bt "d8.bat"
$zipalign = Join-Path $bt "zipalign.exe"
$apksigner = Join-Path $bt "apksigner.bat"
foreach ($tool in @($aapt2, $d8, $zipalign, $apksigner)) {
    if (-not (Test-Path $tool)) { Fail "Missing build-tools file: $tool" }
}

$platforms = Get-ChildItem (Join-Path $AndroidSdk "platforms") -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path (Join-Path $_.FullName "android.jar") } |
    Sort-Object Name -Descending
if (-not $platforms) { Fail "No Android platform (android.jar) found under $AndroidSdk\platforms" }
$preferredPlatform = $platforms | Where-Object { $_.Name -eq "android-$TargetSdk" } | Select-Object -First 1
if (-not $preferredPlatform) { $preferredPlatform = $platforms | Select-Object -First 1 }
$androidJar = Join-Path $preferredPlatform.FullName "android.jar"

$work = Join-Path $OutDir "build-apk"
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Path (Join-Path $work "gen"), (Join-Path $work "classes"), (Join-Path $work "dex") -Force | Out-Null

# 1. Compile resources
Run-Tool $aapt2 @("compile", "--dir", (Join-Path $appDir "res"), "-o", (Join-Path $work "res.zip"))

# 2. Link resources, generate R.java
Run-Tool $aapt2 @(
    "link",
    "-o", (Join-Path $work "base.apk"),
    "-I", $androidJar,
    "--manifest", (Join-Path $appDir "AndroidManifest.xml"),
    "--java", (Join-Path $work "gen"),
    "--min-sdk-version", "$MinSdk",
    "--target-sdk-version", "$TargetSdk",
    (Join-Path $work "res.zip"),
    "--auto-add-overlay"
)

# 3. Compile Java
$javaSources = @()
$javaSources += (Get-ChildItem (Join-Path $appDir "src") -Recurse -Filter "*.java" | ForEach-Object { $_.FullName })
$javaSources += (Get-ChildItem (Join-Path $work "gen") -Recurse -Filter "*.java" | ForEach-Object { $_.FullName })
$argFile = Join-Path $work "sources.txt"
$javaSources | ForEach-Object { '"' + ($_ -replace '\\', '/') + '"' } | Set-Content -Path $argFile -Encoding ASCII
Run-Tool $java @(
    "-source", "8", "-target", "8",
    "-encoding", "UTF-8",
    "-bootclasspath", $androidJar,
    "-classpath", $androidJar,
    "-d", (Join-Path $work "classes"),
    "@$argFile"
)

# 4. Dex
$classFiles = Get-ChildItem (Join-Path $work "classes") -Recurse -Filter "*.class" | ForEach-Object { $_.FullName }
$d8Args = @("--min-api", "$MinSdk", "--lib", $androidJar, "--output", (Join-Path $work "dex")) + $classFiles
Run-Tool $d8 $d8Args

# 5. Add classes.dex to the resource APK
$dexDir = Join-Path $work "dex"
Push-Location $dexDir
Run-Tool $jar @("uf", (Join-Path $work "base.apk"), "classes.dex")
Pop-Location

# 6. Align
Run-Tool $zipalign @("-f", "4", (Join-Path $work "base.apk"), (Join-Path $work "aligned.apk"))

# 7. Sign (generate a local debug keystore when none is supplied)
if (-not $Keystore) {
    $Keystore = Join-Path $OutDir "debug.keystore"
    if (-not (Test-Path $Keystore)) {
        Run-Tool $keytool @(
            "-genkeypair",
            "-keystore", $Keystore,
            "-alias", $KeyAlias,
            "-keyalg", "RSA", "-keysize", "2048",
            "-validity", "10000",
            "-storepass", $KeystorePass,
            "-keypass", $KeyPass,
            "-dname", "CN=Ask DSH Go, O=OpenSource, C=CN"
        )
    }
}
$finalApk = Join-Path $OutDir "AskDSHGo.apk"
if (Test-Path $finalApk) { Remove-Item $finalApk -Force }
Run-Tool $apksigner @(
    "sign",
    "--ks", $Keystore,
    "--ks-pass", "pass:$KeystorePass",
    "--key-pass", "pass:$KeyPass",
    "--ks-key-alias", $KeyAlias,
    "--out", $finalApk,
    (Join-Path $work "aligned.apk")
)
Run-Tool $apksigner @("verify", "--print-certs", $finalApk)
Write-Host "Built: $finalApk" -ForegroundColor Green
