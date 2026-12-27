param([switch]$WatchRuntime)
$ErrorActionPreference='Stop'
$cache=Join-Path $PSScriptRoot '.local'
New-Item -ItemType Directory -Force -Path $cache | Out-Null

function Get-WatdexAsset([string]$Uri,[string]$Digest) {
    $path=Join-Path $cache ($Uri.Split('/')[-1])
    if (!(Test-Path -LiteralPath $path)) {
        Write-Host "Downloading $([IO.Path]::GetFileName($path))"
        Invoke-WebRequest -Uri $Uri -OutFile "$path.partial"
        if ((Get-FileHash -LiteralPath "$path.partial" -Algorithm SHA256).Hash -ne $Digest) {
            throw "Download verification failed for $Uri"
        }
        Move-Item -LiteralPath "$path.partial" -Destination $path
    }
    if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $Digest) {
        throw "Checksum mismatch. Inspect $path before retrying."
    }
    return $path
}
if($WatchRuntime){
    $release='https://github.com/openai/codex/releases/download/rust-v0.180.0'
    $archives=[ordered]@{
        'codex'='4ed8e88d543f90fb5d695303f739f3ec50a515cf1d8cf04f6c24e3d5c9b7409c'
        'codex-code-mode-host'='e8bf862489d767f387807ddfd3b1c2c5fd51ecfba38d9fc432a35c83b92590e8'
        'bwrap'='0073979f7e22ab2bb449634f522b5391c0be719f88d0948cdc6c14c309f0230c'
    }
    foreach($tool in $archives.Keys){
        $name="$tool-aarch64-unknown-linux-musl"
        $archive=Get-WatdexAsset "$release/$name.tar.gz" $archives[$tool]
        tar.exe -xf $archive -C $cache $name
        if($LASTEXITCODE){throw "Could not extract $name"}
    }
    return
}
$central='https://repo.maven.apache.org/maven2'
$libraries=[ordered]@{
    'org/json/json/20250517/json-20250517.jar'='3EA61B2A06E31EDF1C91134FE9106B0EBB16628BE169F3DB75BC7A2B06B45796'
    'com/squareup/okhttp3/okhttp/3.14.9/okhttp-3.14.9.jar'='2570FAB55515CBF881D7A4CEEF49FC515490BC027057E666776A2832465AECA0'
    'com/squareup/okio/okio/1.17.5/okio-1.17.5.jar'='19A7FF48D86D3CF4497F7F250FBF295F430C13A528DD5B7B203F821802B886AD'
    'org/commonmark/commonmark/0.24.0/commonmark-0.24.0.jar'='679338E0B7FC15C02D275D598654B01A149893BC28A87992E90123C8D06AF25B'
    'org/commonmark/commonmark-ext-gfm-tables/0.24.0/commonmark-ext-gfm-tables-0.24.0.jar'='B54DC332F931E6D07C2766144C087B08F3693677E368151A67020B4E95BB4B99'
    'org/commonmark/commonmark-ext-gfm-strikethrough/0.24.0/commonmark-ext-gfm-strikethrough-0.24.0.jar'='7385CB637F04DC4CBDA4DDCA9C2FCD2AF7AC536A50E4C8D2C77F4748BB14BF41'
}
foreach($entry in $libraries.Keys){Get-WatdexAsset "$central/$entry" $libraries[$entry] | Out-Null}
