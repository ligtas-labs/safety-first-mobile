param([Parameter(Mandatory)][string]$JavaHome, [Parameter(Mandatory)][string]$AndroidJar)
$ErrorActionPreference = "Stop"
$stage = Join-Path ([IO.Path]::GetTempPath()) ("safetyfirst-aar-" + [guid]::NewGuid().ToString("N"))
$classes = New-Item -ItemType Directory (Join-Path $stage "classes")
$archive = New-Item -ItemType Directory (Join-Path $stage "archive")
& "$JavaHome/bin/javac.exe" --release 11 -cp $AndroidJar -d $classes.FullName "$PSScriptRoot/CallbackActivity.java" "$PSScriptRoot/SessionStorage.java"
if ($LASTEXITCODE) { throw "Android auth Java compilation failed" }
& "$JavaHome/bin/jar.exe" cf "$($archive.FullName)/classes.jar" -C $classes.FullName .
if ($LASTEXITCODE) { throw "Creating classes.jar failed" }
Copy-Item -LiteralPath "$PSScriptRoot/AndroidManifest.xml" -Destination $archive.FullName
& "$JavaHome/bin/jar.exe" cf "$PSScriptRoot/auth.aar" -C $archive.FullName .
if ($LASTEXITCODE) { throw "Creating auth.aar failed" }
