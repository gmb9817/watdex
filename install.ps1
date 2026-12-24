param([Parameter(Mandatory)][string]$Serial,[switch]$CheckOnly)
$ErrorActionPreference='Stop'
$adb=if($env:JIMBOT_ADB){$env:JIMBOT_ADB}
    elseif($env:ANDROID_HOME -and (Test-Path "$env:ANDROID_HOME\platform-tools\adb.exe")){"$env:ANDROID_HOME\platform-tools\adb.exe"}
    else{'adb.exe'}
function Invoke-WatdexDevice {
    & $adb -s $Serial @args
    if($LASTEXITCODE){throw 'ADB command failed. Check the selected device and its debugging connection.'}
}
$model=(Invoke-WatdexDevice shell getprop ro.product.model).Trim()
$arch=(Invoke-WatdexDevice shell uname -m).Trim()
# The 32-bit Android shell on the tested watch reports armv8l even though the
# kernel runs the standalone AArch64 musl executable. Also check the binary below.
if($model -ne 'SM-L305N' -or $arch -notin @('armv8l','aarch64')){throw "Unsupported target $model ($arch). Tested on SM-L305N only."}
$base='/data/local/tmp/jimbot-codex-0180'
$state=Invoke-WatdexDevice shell "if test -e $base || test -L $base; then echo existing; else echo new; fi"
$package=Invoke-WatdexDevice shell pm list packages dev.jimbot.watch
$apk=Join-Path $PSScriptRoot 'JimBot.apk'
if(!(Test-Path -LiteralPath $apk)){throw 'Run build.ps1 first.'}
Write-Host "Watch $model ($arch), runtime $state"
if($CheckOnly){return}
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
Invoke-WatdexDevice install $apk
Invoke-WatdexDevice push "$PSScriptRoot\native\on-watch.sh" "$base/on-watch.sh"
Invoke-WatdexDevice shell sh "$base/on-watch.sh" start
