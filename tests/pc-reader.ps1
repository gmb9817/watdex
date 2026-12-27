param([string]$Codex,[string]$Fixture)
$ErrorActionPreference='Stop'
$repo=Split-Path $PSScriptRoot
$jdk=if($env:WATDEX_JDK){$env:WATDEX_JDK}else{$env:JAVA_HOME}
if(!$jdk){throw 'Set JAVA_HOME to JDK 17.'}
if(!$Codex){$Codex=(Get-Command codex.exe).Source}
$Codex=(Resolve-Path -LiteralPath $Codex).Path
& "$repo\dependencies.ps1"
$cache=Join-Path $repo '.local'
$out=Join-Path $cache 'pc-reader-tests'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$cp="$out;$cache\okhttp-3.14.9.jar;$cache\okio-1.17.5.jar;$cache\json-20250517.jar"
& "$jdk\bin\javac.exe" -encoding UTF-8 -cp $cp -d $out "$repo\app\ChatScope.java" "$PSScriptRoot\PcReaderTest.java"
if($LASTEXITCODE){throw 'PC reader test failed to compile.'}
& node.exe "$PSScriptRoot\pc-reader.cjs" $Codex "$jdk\bin\java.exe" $cp $Fixture
if($LASTEXITCODE){throw 'PC reader test failed.'}
