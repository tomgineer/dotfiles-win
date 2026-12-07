<#
.SYNOPSIS
Displays common AI image dimensions grouped by aspect ratio.
#>
function dim {

    $square   = @("768 x 768", "1024 x 1024", "1536 x 1536")
    $wide169  = @("1280 x 720", "1536 x 864", "1920 x 1080")
    $ratio43  = @("1024 x 768", "1152 x 864", "1440 x 1080")
    $vertical = @("720 x 1280", "864 x 1536", "1080 x 1920")

    $h = "─" * 13

    Write-Host ""
    Write-Host "┌$h┬$h┬$h┬$h┐" -ForegroundColor Blue

    Write-Host "│" -NoNewline -ForegroundColor Blue
    Write-Host ("{0,-13}" -f " Square") -NoNewline -ForegroundColor Gray
    Write-Host "│" -NoNewline -ForegroundColor Blue
    Write-Host ("{0,-13}" -f " 16:9") -NoNewline -ForegroundColor Gray
    Write-Host "│" -NoNewline -ForegroundColor Blue
    Write-Host ("{0,-13}" -f " 4:3") -NoNewline -ForegroundColor Gray
    Write-Host "│" -NoNewline -ForegroundColor Blue
    Write-Host ("{0,-13}" -f " Vertical") -NoNewline -ForegroundColor Gray
    Write-Host "│" -ForegroundColor Blue

    Write-Host "├$h┼$h┼$h┼$h┤" -ForegroundColor Blue

    for ($i = 0; $i -lt 3; $i++) {

        Write-Host "│" -NoNewline -ForegroundColor Blue
        Write-Host ("{0,-13}" -f (" " + $square[$i])) -NoNewline -ForegroundColor Gray
        Write-Host "│" -NoNewline -ForegroundColor Blue
        Write-Host ("{0,-13}" -f (" " + $wide169[$i])) -NoNewline -ForegroundColor Gray
        Write-Host "│" -NoNewline -ForegroundColor Blue
        Write-Host ("{0,-13}" -f (" " + $ratio43[$i])) -NoNewline -ForegroundColor Gray
        Write-Host "│" -NoNewline -ForegroundColor Blue
        Write-Host ("{0,-13}" -f (" " + $vertical[$i])) -NoNewline -ForegroundColor Gray
        Write-Host "│" -ForegroundColor Blue
    }

    Write-Host "└$h┴$h┴$h┴$h┘" -ForegroundColor Blue
}

<#
.SYNOPSIS
    Converts a UTF-8 text file to Greek speech using Pocket TTS.
#>
function make-tts {
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$File
    )

    $inputFile = (Resolve-Path -LiteralPath $File -ErrorAction Stop).Path
    $outputFile = [IO.Path]::ChangeExtension($inputFile, ".opus")
    $tempWav = [IO.Path]::ChangeExtension($inputFile, ".tts-temp.wav")

    $text = [IO.File]::ReadAllText($inputFile, [Text.Encoding]::UTF8)

    if ([string]::IsNullOrWhiteSpace($text)) {
        throw "Input file is empty."
    }

    & "X:\Factory\Pocket TTS\pocket-tts.exe" generate `
        --config "hf://myned-ai/pocket-tts-greek/greek.yaml" `
        --voice "hf://myned-ai/pocket-tts-greek/voices/spyros.wav" `
        "--text=$text" `
        --output-path $tempWav

    if ($LASTEXITCODE -ne 0 -or !(Test-Path $tempWav)) {
        throw "Pocket TTS generation failed."
    }

    & ffmpeg -hide_banner -loglevel error -y `
        -i $tempWav `
        -c:a libopus -b:a 48k -ac 1 `
        $outputFile

    if ($LASTEXITCODE -ne 0) {
        throw "Opus encoding failed."
    }

    Remove-Item $tempWav -Force

    Write-Host "Created: $outputFile" -ForegroundColor Green
}

<#
.SYNOPSIS
    Converts all TXT files in the current directory to Opus using make-tts.
#>
function make-tts-bulk {
    $files = @(Get-ChildItem -File -Filter "*.txt")

    foreach ($file in $files) {
        $outputFile = [IO.Path]::ChangeExtension($file.FullName, ".opus")

        if (Test-Path -LiteralPath $outputFile) {
            Write-Host "Skipping: $($file.Name)" -ForegroundColor Yellow
            continue
        }

        Write-Host "Processing: $($file.Name)" -ForegroundColor Cyan

        try {
            make-tts $file.FullName
        }
        catch {
            Write-Warning "Failed: $($file.Name) - $_"
        }
    }

    Write-Host "Bulk conversion completed." -ForegroundColor Green
}