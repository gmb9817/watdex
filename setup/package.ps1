param([switch]$Personal,[switch]$WithDial)
$ErrorActionPreference='Stop'
$src=Split-Path $PSScriptRoot
$name=if($Personal){'Watdex-Personal-0.9.2.exe'}else{'Watdex-Setup-0.9.2.exe'}
$apk=if($Personal){"$src\Watdex.apk"}else{"$src\.local\Watdex-standalone.apk"}
if(!(Test-Path -LiteralPath $apk)){throw 'Run build.ps1 (-Standalone for distribution) first.'}
$csc="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$flags=if($Personal){'/define:PERSONAL'}else{'/define:STANDALONE'}
$extra=@()
if($WithDial){
    if(!(Test-Path "$src\.local\Watdex-Dial.apk")){throw 'Build face/build.ps1 first.'}
    $name=$name.Replace('-0.9.2','-Dial-0.9.2')
    $extra=@('/define:DIAL',"/resource:$src\.local\Watdex-Dial.apk,Watdex-Dial.apk")
}
& $csc /nologo /optimize+ /target:winexe /codepage:65001 /platform:x64 $flags @extra "/out:$src\.local\$name" /r:System.IO.Compression.FileSystem.dll /r:System.IO.Compression.dll /r:System.Windows.Forms.dll /r:System.Drawing.dll "/resource:$apk,Watdex.apk" "/resource:$src\native\on-watch.sh,on-watch.sh" "$PSScriptRoot\Setup.cs" "$PSScriptRoot\Wizard.cs"
if($LASTEXITCODE){throw 'Windows installer build failed.'}
Get-FileHash -Algorithm SHA256 "$src\.local\$name"
