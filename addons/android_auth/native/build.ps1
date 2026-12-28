param([Parameter(Mandatory)][string]$JavaHome, [Parameter(Mandatory)][string]$AndroidJar,
      [ValidateSet("dev", "release")][string]$BuildMode = "dev")
$ErrorActionPreference = "Stop"
# Only these public OAuth client settings may enter the Android library.
$localPath = Join-Path $PSScriptRoot "../../../auth-client.local.json"
$local = if (Test-Path -LiteralPath $localPath) { Get-Content -Raw -LiteralPath $localPath | ConvertFrom-Json }
$settings = [ordered]@{}
foreach ($name in @("auth_url", "client_id", "api_origin", "web_origin")) {
    $value = [Environment]::GetEnvironmentVariable("SAFETY_FIRST_" + $name.ToUpperInvariant())
    if ([string]::IsNullOrWhiteSpace($value) -and $local) { $value = $local.$name }
    if ([string]::IsNullOrWhiteSpace($value)) { throw "Missing public client setting: $name" }
    if ($name -ne "client_id") {
        $uri = $null
        if (-not [Uri]::TryCreate($value, [UriKind]::Absolute, [ref]$uri) -or
            $uri.Scheme -ne "https" -or $uri.HostNameType -ne "Dns" -or
            $uri.UserInfo -or $uri.Query -or $uri.Fragment -or
            ($name -ne "auth_url" -and $uri.AbsolutePath -ne "/") -or
            ($name -eq "web_origin" -and -not $uri.IsDefaultPort)) {
            throw "Invalid HTTPS setting: $name"
        }
        $value = $uri.AbsoluteUri.TrimEnd("/")
    }
    $settings[$name] = $value
}
$settings.callback_path = "/mobile/callback/" + $BuildMode.ToLowerInvariant()
$hostName = ([Uri]$settings.web_origin).DnsSafeHost
$stage = Join-Path ([IO.Path]::GetTempPath()) ("safetyfirst-aar-" + [guid]::NewGuid().ToString("N"))
$classes = New-Item -ItemType Directory (Join-Path $stage "classes")
$archive = New-Item -ItemType Directory (Join-Path $stage "archive")
$configJson = $settings | ConvertTo-Json -Compress
$encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($configJson))
$source = @"
package dev.ligtas.safetyfirst.auth;
final class ClientSettings {
    static final String CALLBACK_PATH = "$($settings.callback_path)";
    static final String HOST = "$hostName";
    static final String ENCODED = "$encoded";
}
"@
$configJava = Join-Path $stage "ClientSettings.java"
[IO.File]::WriteAllText($configJava, $source)
& "$JavaHome/bin/javac" --release 11 -cp $AndroidJar -d $classes.FullName $configJava "$PSScriptRoot/CallbackActivity.java" "$PSScriptRoot/SessionStorage.java"
if ($LASTEXITCODE) { throw "Android auth Java compilation failed" }
& "$JavaHome/bin/jar" cf "$($archive.FullName)/classes.jar" -C $classes.FullName .
if ($LASTEXITCODE) { throw "Creating classes.jar failed" }
$manifest = Get-Content -Raw -LiteralPath "$PSScriptRoot/AndroidManifest.xml"
[IO.File]::WriteAllText((Join-Path $archive.FullName "AndroidManifest.xml"), $manifest.Replace("CALLBACK_HOST", $hostName).Replace("CALLBACK_PATH", $settings.callback_path))
& "$JavaHome/bin/jar" cf "$PSScriptRoot/auth.aar" -C $archive.FullName .
if ($LASTEXITCODE) { throw "Creating auth.aar failed" }
