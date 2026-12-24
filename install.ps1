param([Parameter(Mandatory)][string]$Serial,[switch]$CheckOnly)
$ErrorActionPreference='Stop'
$adb=if($env:WATDEX_ADB){$env:WATDEX_ADB}
    elseif($env:ANDROID_HOME -and (Test-Path "$env:ANDROID_HOME\platform-tools\adb.exe")){"$env:ANDROID_HOME\platform-tools\adb.exe"}
    else{'adb.exe'}
function Invoke-WatdexDevice {
    & $adb -s $Serial @args
    if($LASTEXITCODE){throw 'ADB command failed. Check the selected device and its debugging connection.'}
}
$report=node.exe "$PSScriptRoot\native\watch.cjs" $Serial
if($LASTEXITCODE){throw 'Watch compatibility check failed.'}
$watch=$report | ConvertFrom-Json
if(!$watch.tested){Write-Warning 'Experimental target. Only the Galaxy Watch7 SM-L305N on API 37 has been tested.'}
$base='/data/local/tmp/jimbot-codex-0180'
$state=Invoke-WatdexDevice shell "if test -e $base || test -L $base; then echo existing; else echo new; fi"
$package=Invoke-WatdexDevice shell pm list packages dev.jimbot.watch
Write-Host "Galaxy Watch $($watch.model) (API $($watch.sdk), $($watch.arch)), runtime $state"
Write-Host 'Static checks passed. AArch64 executable support must still be verified during installation.'
if($CheckOnly){return}
$apk=Join-Path $PSScriptRoot 'Watdex.apk'
if(!(Test-Path -LiteralPath $apk)){throw 'Run build.ps1 first.'}
if($state -ne 'new' -or $package -contains 'package:dev.jimbot.watch'){
    throw 'Existing installation detected. For an APK update use adb install -r with the original signing key.'
}
& "$PSScriptRoot\dependencies.ps1" -WatchRuntime
Invoke-WatdexDevice shell "umask 077 && mkdir $base && mkdir $base/home $base/project $base/tmp"
foreach($tool in @('codex','codex-code-mode-host','bwrap')){
    $file=Join-Path $PSScriptRoot ".local\$tool-aarch64-unknown-linux-musl"
    Invoke-WatdexDevice push $file "$base/$tool"
    $remote=(Invoke-WatdexDevice shell "sha256sum $base/$tool").Split(' ')[0]
    if($remote -ne (Get-FileHash $file -Algorithm SHA256).Hash){throw "On-device verification failed for $tool"}
    Invoke-WatdexDevice shell "chmod 700 $base/$tool"
}
Invoke-WatdexDevice shell "cd $base/project && HOME=$base/home CODEX_HOME=$base/home TMPDIR=$base/tmp $base/codex --version"
Invoke-WatdexDevice shell "$base/codex-code-mode-host --help >/dev/null"
Invoke-WatdexDevice install $apk
Invoke-WatdexDevice push "$PSScriptRoot\native\on-watch.sh" "$base/on-watch.sh"
Invoke-WatdexDevice shell sh "$base/on-watch.sh" start
