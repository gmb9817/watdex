param([switch]$Preview,[switch]$Standalone,[string]$SigningDirectory,[string]$LinkFile,[switch]$RemoteTest,[string]$TestCodex)
if($RemoteTest -and ($Preview -or $Standalone -or $LinkFile -or $SigningDirectory)){throw 'RemoteTest uses a separate test identity.'}
if($Standalone -and ($Preview -or $LinkFile -or $SigningDirectory)){throw 'Standalone builds use a separate identity and no PC key.'}
$ErrorActionPreference='Stop'
$src=$PSScriptRoot
$work=Join-Path $src '.local'
$android=if ($env:ANDROID_HOME) {$env:ANDROID_HOME} else {Join-Path $env:LOCALAPPDATA 'Android\Sdk'}
$env:JAVA_HOME=if ($env:WATDEX_JDK) {$env:WATDEX_JDK} else {$env:JAVA_HOME}
if(!$env:JAVA_HOME){throw 'Set JAVA_HOME to a JDK 17 installation.'}
$bt=if ($env:WATDEX_TOOLS) {$env:WATDEX_TOOLS} else {Join-Path $android 'build-tools\36.0.0'}
$sdk=if ($env:WATDEX_ANDROID_JAR) {$env:WATDEX_ANDROID_JAR} else {Join-Path $android 'platforms\android-36\android.jar'}
foreach($file in @("$bt\aapt2.exe",$sdk,"$env:JAVA_HOME\bin\javac.exe")){
 if(!(Test-Path -LiteralPath $file)){throw "Missing build dependency $file"}
}
& "$src\dependencies.ps1"
$b=Join-Path $work ('build-'+[DateTime]::UtcNow.Ticks)
New-Item -ItemType Directory -Path $b,"$b\classes","$b\dex" -Force | Out-Null
$java="$env:JAVA_HOME\bin"
function Invoke-BuildStep($tool) { & $tool @args; if ($LASTEXITCODE) {throw "$tool exited $LASTEXITCODE"} }
function New-RandomToken {
 $data=New-Object byte[] 24
 $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
 $rng.GetBytes($data); $rng.Dispose()
 return [BitConverter]::ToString($data).Replace('-','').ToLowerInvariant()
}
function Get-BuildToken($file) {
 if (!(Test-Path -LiteralPath $file)) { [IO.File]::WriteAllText($file,(New-RandomToken)) }
 return [IO.File]::ReadAllText($file).Trim()
}
if(!$SigningDirectory){$SigningDirectory=if($Standalone){"$work\standalone"}elseif($RemoteTest){"$work\remote-test"}else{$work}}
if($Standalone -or $RemoteTest){New-Item -ItemType Directory -Force -Path $SigningDirectory | Out-Null}
if(!$LinkFile){$LinkFile="$src\pc\link.key"}
$link=if($Standalone -or $RemoteTest){''}elseif($Preview){'0'*48}else{Get-BuildToken $LinkFile}
if (!$Standalone -and !$RemoteTest -and $link -notmatch '^[0-9a-f]{48}$') {throw 'Bad key'}
[IO.File]::WriteAllText("$b\Link.java",'package dev.jimbot.watch; final class Link { static final String KEY="'+$link+'"; }')
$env:WATDEX_SIGN_PASS=Get-BuildToken "$SigningDirectory\watch-sign-pass"
try {
 if (!(Test-Path -LiteralPath "$SigningDirectory\jimbot.p12")){
  Invoke-BuildStep "$java\keytool.exe" -genkeypair -keystore "$SigningDirectory\jimbot.p12" -alias watdex -keyalg RSA -keysize 2048 -validity 7300 '-storepass:env' WATDEX_SIGN_PASS -dname "CN=Watdex Local" -noprompt
 }
 Invoke-BuildStep "$bt\aapt2.exe" compile --dir "$src\app\res" -o "$b\res.zip"
 $manifest=if($Preview){"$src\tests\AndroidManifest.xml"}elseif($RemoteTest){"$src\tests\RemoteTestManifest.xml"}else{"$src\app\AndroidManifest.xml"}
 Invoke-BuildStep "$bt\aapt2.exe" link -o "$b\watch.apk" --manifest $manifest -I $sdk --min-sdk-version 33 --target-sdk-version 36 "$b\res.zip"
 $sources = @(Get-ChildItem -LiteralPath "$src\app" -Filter '*.java' | ForEach-Object {$_.FullName})
 if($Preview){$sources+="$src\tests\Preview.java"}
 if($RemoteTest){
  $sources+="$src\tests\PcReader.java"
  New-Item -ItemType Directory -Path "$b\assets" | Out-Null
  & "$src\tests\pc-reader.ps1" -Codex $TestCodex -Fixture "$b\assets\pc-reader.json"
  Invoke-BuildStep "$java\jar.exe" uf "$b\watch.apk" -C $b assets/pc-reader.json
 }
 $lib1="$work\okhttp-3.14.9.jar"
 $lib2="$work\okio-1.17.5.jar"
 $markdown=@("$work\commonmark-0.24.0.jar","$work\commonmark-ext-gfm-tables-0.24.0.jar","$work\commonmark-ext-gfm-strikethrough-0.24.0.jar")
 $mdcp=$markdown -join ';'
 Invoke-BuildStep "$java\javac.exe" -encoding UTF-8 -source 8 -target 8 '-Xlint:-options' -classpath "$sdk;$lib1;$lib2;$mdcp" -d "$b\classes" @sources "$b\Link.java"
 Invoke-BuildStep "$java\javac.exe" -encoding UTF-8 -classpath "$b\classes;$mdcp" -d "$b" "$src\tests\MarkdownTest.java"
 Invoke-BuildStep "$java\java.exe" -cp "$b;$b\classes;$mdcp" dev.jimbot.watch.MarkdownTest
 Invoke-BuildStep "$java\jar.exe" cf "$b\code.jar" -C "$b\classes" .
 Invoke-BuildStep "$java\java.exe" -cp "$bt\lib\d8.jar" com.android.tools.r8.D8 --lib $sdk --min-api 33 --output "$b\dex" "$b\code.jar" $lib1 $lib2 @markdown
 Push-Location $b
 try {
  Invoke-BuildStep "$java\jar.exe" xf $markdown[0] org/commonmark/internal/util/entities.txt META-INF/LICENSE.txt
  Invoke-BuildStep "$java\jar.exe" uf "$b\watch.apk" org/commonmark/internal/util/entities.txt META-INF/LICENSE.txt
 } finally { Pop-Location }
 Invoke-BuildStep "$java\jar.exe" uf "$b\watch.apk" -C "$b\dex" classes.dex
 Invoke-BuildStep "$java\jar.exe" uf "$b\watch.apk" -C $src LICENSE -C $src THIRD_PARTY.md -C $src licenses
 Invoke-BuildStep "$bt\zipalign.exe" -f -p 4 "$b\watch.apk" "$b\aligned.apk"
 Invoke-BuildStep "$java\java.exe" -jar "$bt\lib\apksigner.jar" sign --ks "$SigningDirectory\jimbot.p12" --ks-pass env:WATDEX_SIGN_PASS --v4-signing-enabled false --out "$b\signed.apk" "$b\aligned.apk"
 Invoke-BuildStep "$java\java.exe" -jar "$bt\lib\apksigner.jar" verify --verbose "$b\signed.apk"
 Invoke-BuildStep "$java\javac.exe" -encoding UTF-8 -classpath "$b\classes" -d "$b" "$src\tests\PowerTest.java"
 Invoke-BuildStep "$java\java.exe" -cp "$b;$b\classes" dev.jimbot.watch.PowerTest
 Invoke-BuildStep "$java\javac.exe" -encoding UTF-8 -d "$b" "$src\app\Commands.java" "$src\tests\CommandTest.java"
 Invoke-BuildStep "$java\java.exe" -cp "$b" dev.jimbot.watch.CommandTest
 # Test a disposable bridge so standalone builds never need a personal link key.
 New-Item -ItemType Directory -Path "$b\pc","$b\tests" | Out-Null
 Copy-Item -LiteralPath "$src\pc\bridge.cjs","$src\pc\reader.cjs","$src\pc\session.cjs" -Destination "$b\pc"
 Copy-Item -LiteralPath "$src\tests\bridge.test.cjs" -Destination "$b\tests"
 [IO.File]::WriteAllText("$b\pc\link.key",(New-RandomToken))
 Invoke-BuildStep node.exe --test "$b\tests\bridge.test.cjs" "$src\tests\watch.test.cjs"
 $cp="$b;$work\json-20250517.jar"
 Invoke-BuildStep "$java\javac.exe" -encoding UTF-8 -cp $cp -d "$b" "$src\app\WatchMcp.java" "$src\tests\McpTest.java" "$src\app\TurnActivity.java" "$src\tests\ActivityTest.java"
 Invoke-BuildStep "$java\java.exe" -ea -cp $cp dev.jimbot.watch.ActivityTest
 Invoke-BuildStep node.exe "$src\tests\mcp.cjs" "$java\java.exe" $cp
 if($RemoteTest){Copy-Item "$b\signed.apk" "$work\Watdex-remote-test.apk" -Force}
 elseif($Preview){Copy-Item "$b\signed.apk" "$work\Watdex-preview.apk" -Force}
 elseif($Standalone){Copy-Item "$b\signed.apk" "$work\Watdex-standalone.apk" -Force}
 else{Copy-Item "$b\signed.apk" "$src\Watdex.apk" -Force}
}finally{Remove-Item Env:WATDEX_SIGN_PASS -ErrorAction SilentlyContinue}
