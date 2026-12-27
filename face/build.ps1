param([string]$SigningDirectory)
$ErrorActionPreference='Stop'
$src=Split-Path $PSScriptRoot
$cache=Join-Path $src '.local'
if(!$SigningDirectory){$SigningDirectory=$cache}
$android=if($env:ANDROID_HOME){$env:ANDROID_HOME}else{Join-Path $env:LOCALAPPDATA 'Android\Sdk'}
$jdk=if($env:WATDEX_JDK){$env:WATDEX_JDK}else{$env:JAVA_HOME}
$bt=if($env:WATDEX_TOOLS){$env:WATDEX_TOOLS}else{Join-Path $android 'build-tools\36.0.0'}
$sdk=if($env:WATDEX_ANDROID_JAR){$env:WATDEX_ANDROID_JAR}else{Join-Path $android 'platforms\android-36\android.jar'}
function Invoke-FaceBuild($exe){ & $exe @args; if($LASTEXITCODE){throw "Dial build failed at $exe"} }
$stage=Join-Path $cache ('dial-'+[DateTime]::UtcNow.Ticks)
New-Item -ItemType Directory -Path $stage | Out-Null
Copy-Item -LiteralPath "$PSScriptRoot\res" -Destination $stage -Recurse
Invoke-FaceBuild "$jdk\bin\java.exe" '-Djava.awt.headless=true' '-Dfile.encoding=UTF-8' "$PSScriptRoot\FaceAssets.java" "$stage\res\drawable-nodpi" "$cache\face-preview"
Invoke-FaceBuild "$bt\aapt2.exe" compile --dir "$stage\res" -o "$stage\res.zip"
Invoke-FaceBuild "$bt\aapt2.exe" link -o "$stage\dial.apk" --manifest "$PSScriptRoot\AndroidManifest.xml" -I $sdk --min-sdk-version 33 --target-sdk-version 36 "$stage\res.zip"
Invoke-FaceBuild "$bt\zipalign.exe" -f -p 4 "$stage\dial.apk" "$stage\aligned.apk"
$env:WATDEX_DIAL_PASS=[IO.File]::ReadAllText("$SigningDirectory\watch-sign-pass").Trim()
try{
 Invoke-FaceBuild "$jdk\bin\java.exe" -jar "$bt\lib\apksigner.jar" sign --ks "$SigningDirectory\jimbot.p12" --ks-pass env:WATDEX_DIAL_PASS --v4-signing-enabled false --out "$stage\signed.apk" "$stage\aligned.apk"
 Invoke-FaceBuild "$jdk\bin\java.exe" -jar "$bt\lib\apksigner.jar" verify --verbose "$stage\signed.apk"
 Copy-Item "$stage\signed.apk" "$cache\Watdex-Dial.apk" -Force
}finally{Remove-Item Env:WATDEX_DIAL_PASS -ErrorAction SilentlyContinue}
