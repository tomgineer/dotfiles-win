<#
.SYNOPSIS
Converts an audio file to Opus (48 kbps mono).
#>
function make-opus {
    param(
        [Parameter(Mandatory = $true)]
        [string]$file
    )

    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        Write-Error "File not found: $file"
        return
    }

    $inputFile = (Resolve-Path -LiteralPath $file).Path
    $outputFile = [System.IO.Path]::ChangeExtension($inputFile, ".opus")

    ffmpeg -hide_banner -i $inputFile -c:a libopus -b:a 48k -ac 1 $outputFile
}

<#
.SYNOPSIS
Starts the audio.cpp server with the web UI, management interface, and CUDA backend.
#>
function run-audio {
    & "X:\Apps\audio.cpp\audiocpp_server.exe" `
        --ui `
        --ui-management `
        --backend cuda
}


<#
.SYNOPSIS
Merges all matching *-partN.mp3 files into a single Opus file (48 kbps, mono, 48 kHz).
#>
function merge-tts {
    $part1 = Get-ChildItem -File -Filter "*-part1.mp3" |
        Select-Object -First 1

    if (-not $part1) {
        throw "No *-part1.mp3 found."
    }

    $name = $part1.BaseName -replace '-part1$', ''
    $output = Join-Path $part1.DirectoryName "$name.opus"
    $pattern = '^' + [regex]::Escape($name) + '-part(\d+)\.mp3$'

    $parts = @(
        Get-ChildItem -LiteralPath $part1.DirectoryName -File |
            Where-Object { $_.Name -match $pattern } |
            Sort-Object {
                [int][regex]::Match(
                    $_.Name, $pattern
                ).Groups[1].Value
            }
    )

    if (Test-Path -LiteralPath $output) {
        throw "Output already exists: $output"
    }

    for ($i = 0; $i -lt $parts.Count; $i++) {
        $expected = $i + 1
        $actual = [int][regex]::Match(
            $parts[$i].Name, $pattern
        ).Groups[1].Value

        if ($actual -ne $expected) {
            throw "Missing or duplicate part: $expected"
        }
    }

    $inputs = @()
    $filters = @()
    $labels = @()

    for ($i = 0; $i -lt $parts.Count; $i++) {
        $inputs += @("-i", $parts[$i].FullName)

        $filters += "[$($i):a:0]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=mono[a$i]"
        $labels += "[a$i]"
    }

    $filters += "$($labels -join '')concat=n=$($parts.Count):v=0:a=1[out]"

    & ffmpeg -hide_banner -n `
        @inputs `
        -filter_complex ($filters -join ";") `
        -map "[out]" `
        -c:a libopus `
        -b:a 48k `
        -ac 1 `
        $output

    if ($LASTEXITCODE -ne 0) {
        throw "FFmpeg merge failed."
    }

    Write-Host "Created: $output ($($parts.Count) parts)" -ForegroundColor Green
}
