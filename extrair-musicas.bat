@echo off
setlocal
title Extrator de Musicas
set "EXTRATOR_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:EXTRATOR_BAT,[Text.Encoding]::UTF8); Invoke-Expression $t.Substring($t.LastIndexOf('#INICIO-DO-SCRIPT'))"
set "RESULTADO=%ERRORLEVEL%"
echo.
pause
exit /b %RESULTADO%

#INICIO-DO-SCRIPT
# Daqui para baixo e PowerShell: o .bat acima le este trecho e o executa.
$ErrorActionPreference = 'Stop'
$pasta = Split-Path -Parent $env:EXTRATOR_BAT
$temp = $null

function Find-Entrada([string]$ext) {
    # Procura na pasta do .bat e, se nao houver, na pasta de cima.
    foreach ($dir in @($pasta, (Split-Path -Parent $pasta))) {
        if (-not $dir) { continue }
        $achados = @(Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Extension -eq $ext })
        if ($ext -eq '.txt') {
            $padrao = @($achados | Where-Object { $_.Name -eq 'musicas.txt' })
            if ($padrao.Count -eq 1) { return $padrao[0].FullName }
        }
        if ($achados.Count -eq 1) { return $achados[0].FullName }
        if ($achados.Count -gt 1) {
            throw "Há mais de um arquivo $ext em '$dir'. Deixe apenas um."
        }
    }
    throw "Nenhum arquivo $ext encontrado. Coloque-o na mesma pasta do .bat."
}

function Read-Texto([string]$arquivo) {
    # Aceita UTF-8 e, se nao for valido, ANSI (Bloco de Notas antigo).
    $bytes = [IO.File]::ReadAllBytes($arquivo)
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        return [Text.Encoding]::Unicode.GetString($bytes).TrimStart([char]0xFEFF)
    }
    try { $texto = (New-Object Text.UTF8Encoding($false, $true)).GetString($bytes) }
    catch { $texto = [Text.Encoding]::GetEncoding(1252).GetString($bytes) }
    return $texto.TrimStart([char]0xFEFF)
}

function Find-FFmpeg {
    $local = Join-Path $pasta 'ffmpeg.exe'
    if (Test-Path -LiteralPath $local) { return $local }
    $cmd = Get-Command ffmpeg -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Path }
    return $null
}

function Get-FFmpeg {
    $exe = Find-FFmpeg
    if ($exe) { return $exe }
    $ajuda = 'Instale o FFmpeg (https://ffmpeg.org/download.html) ou coloque o ffmpeg.exe na pasta do .bat.'
    Write-Host 'O FFmpeg, programa que corta o áudio, não foi encontrado.' -ForegroundColor Yellow
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw $ajuda }
    if ((Read-Host 'Instalar agora com o winget? (S/N)') -notmatch '^\s*s') { throw $ajuda }
    & winget install --id Gyan.FFmpeg --exact --source winget | Out-Host
    # O PATH novo so vale para janelas novas; recarrega nesta.
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
    $exe = Find-FFmpeg
    if (-not $exe) { throw "O FFmpeg ainda não foi encontrado. Feche esta janela e abra o .bat de novo. Se persistir: $ajuda" }
    return $exe
}

function ConvertTo-Segundos([string]$tempo) {
    $total = 0
    foreach ($parte in $tempo.Split(':')) { $total = $total * 60 + [int]$parte }
    return [double]$total
}

function Format-Numero([double]$n) {
    return $n.ToString('0.000', [Globalization.CultureInfo]::InvariantCulture)
}

function Get-NomeSeguro([string]$nome) {
    $nome = ($nome -replace '\s+[/\\|]\s+', ', ' -replace '[/\\|]', '-' -replace '\s*:\s*', ' - ' -replace '"', "'" -replace '[<>?*\x00-\x1f]', '').Trim()
    if ($nome.Length -gt 120) { $nome = $nome.Substring(0, 120) }
    return $nome.TrimEnd(' ', '.')
}

function Protect-Meta([string]$valor) {
    return $valor -replace '([=;#\\])', '\$1'
}

function Find-Corte([double]$t) {
    # Procura a pausa mais proxima do tempo informado (de 1 s antes a 2 s
    # depois) e devolve o meio dela. Sem pausa, usa o tempo do .txt.
    $inicio = [Math]::Max(0, $t - 1)
    $saida = & $ffmpeg -hide_banner -loglevel quiet -nostdin -ss (Format-Numero $inicio) -t 3 -i $mp3 -map 0:a:0 -af 'silencedetect=n=-35dB:d=0.2,ametadata=mode=print:file=-' -f null -
    $melhor = $t; $menor = [double]::MaxValue; $s = $null
    $inv = [Globalization.CultureInfo]::InvariantCulture
    foreach ($linha in $saida) {
        if ($linha -match 'silence_start=(-?[\d.]+)') { $s = [Math]::Max(0, [double]::Parse($matches[1], $inv)) }
        elseif ($linha -match 'silence_end=([\d.]+)' -and $null -ne $s) {
            $e = [double]::Parse($matches[1], $inv)
            $a = $inicio + $s; $b = $inicio + $e
            $dist = 0
            if ($t -lt $a) { $dist = $a - $t } elseif ($t -gt $b) { $dist = $t - $b }
            if ($dist -lt $menor) { $menor = $dist; $melhor = ($a + $b) / 2 }
            $s = $null
        }
    }
    return $melhor
}

try {
    $txt = Find-Entrada '.txt'
    $mp3 = Find-Entrada '.mp3'
    $info = @{ album = [IO.Path]::GetFileNameWithoutExtension($mp3); ano = ''; genero = ''; artista = 'Vários Artistas' }
    $faixas = @()

    foreach ($linha in ((Read-Texto $txt) -split '\r?\n')) {
        $linha = $linha.Trim()
        if (-not $linha) { continue }
        if ($linha -match '^\[?((?:\d+:)?\d+:\d{2})\]?\s*[-\u2013\u2014|]?\s*(.+)$') {
            $segundos = ConvertTo-Segundos $matches[1]
            $resto = $matches[2]
            # "Titulo - Artista": separa no ultimo traco com espacos.
            if ($resto -match '^(.+)\s+[-\u2013\u2014]\s+(.+?)$') { $titulo = $matches[1].Trim(); $artista = $matches[2].Trim() }
            else {
                $titulo = $resto; $artista = ''
                Write-Host "Aviso: linha sem artista: $linha" -ForegroundColor Yellow
            }
            $faixas += New-Object PSObject -Property @{ T = $segundos; Titulo = $titulo; Artista = $artista }
        }
        elseif ($linha -match '^artista do [a\u00e1]lbum\s*:\s*(.+)$') { $info.artista = $matches[1] }
        elseif ($linha -match '^[a\u00e1]lbum\s*:\s*(.+)$') { $info.album = $matches[1] }
        elseif ($linha -match '^ano\s*:\s*(.+)$') { $info.ano = $matches[1] }
        elseif ($linha -match '^g[e\u00ea]nero\s*:\s*(.+)$') { $info.genero = $matches[1] }
        else { Write-Host "Aviso: linha ignorada: $linha" -ForegroundColor Yellow }
    }
    $total = $faixas.Count
    if ($total -eq 0) { throw "Nenhuma faixa encontrada em '$txt'. Formato: 0:00 Título - Artista" }
    for ($i = 1; $i -lt $total; $i++) {
        if ($faixas[$i].T -le $faixas[$i - 1].T) { throw "Tempo fora de ordem no .txt, na faixa $($i + 1): $($faixas[$i].Titulo)" }
    }

    $ffmpeg = Get-FFmpeg
    $destino = Join-Path $pasta 'musicas'
    [void][IO.Directory]::CreateDirectory($destino)
    $temp = Join-Path ([IO.Path]::GetTempPath()) ('extrator-' + [Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($temp)

    Write-Host "Áudio: $([IO.Path]::GetFileName($mp3))"
    Write-Host "Lista: $([IO.Path]::GetFileName($txt)) ($total faixas)"
    Write-Host "Álbum: $($info.album)"
    Write-Host ''

    # Reaproveita a capa do MP3 original, se houver.
    $capa = Join-Path $temp 'capa.img'
    & $ffmpeg -loglevel quiet -nostdin -y -i $mp3 -map 0:v:0 -c copy -frames:v 1 -f image2 -update 1 $capa
    $temCapa = (Test-Path -LiteralPath $capa) -and ((Get-Item -LiteralPath $capa).Length -gt 0)

    Write-Host 'Procurando as pausas entre as músicas...'
    foreach ($f in $faixas) {
        if ($f.T -eq 0) { $corte = 0.0 } else { $corte = Find-Corte $f.T }
        $f | Add-Member NoteProperty Corte $corte
    }

    $digitos = [Math]::Max(2, "$total".Length)
    $meta = Join-Path $temp 'meta.txt'
    for ($i = 0; $i -lt $total; $i++) {
        $f = $faixas[$i]
        $numero = ($i + 1).ToString("D$digitos")
        $artista = $f.Artista
        if (-not $artista) { $artista = $info.artista }

        $campos = @(';FFMETADATA1', "title=$(Protect-Meta $f.Titulo)", "artist=$(Protect-Meta $artista)",
            "album=$(Protect-Meta $info.album)", "album_artist=$(Protect-Meta $info.artista)", "track=$($i + 1)/$total", 'disc=1/1')
        if ($info.ano) { $campos += "date=$(Protect-Meta $info.ano)" }
        if ($info.genero) { $campos += "genre=$(Protect-Meta $info.genero)" }
        [IO.File]::WriteAllText($meta, (($campos -join "`n") + "`n"), (New-Object Text.UTF8Encoding($false)))

        $nome = (Get-NomeSeguro "$numero - $artista - $($f.Titulo)") + '.mp3'
        Write-Host "[$numero/$total] $artista - $($f.Titulo)"

        $argumentos = @('-hide_banner', '-loglevel', 'error', '-nostdin', '-y', '-ss', (Format-Numero $f.Corte))
        if ($i -lt $total - 1) { $argumentos += @('-t', (Format-Numero ($faixas[$i + 1].Corte - $f.Corte))) }
        $argumentos += @('-i', $mp3, '-f', 'ffmetadata', '-i', $meta)
        if ($temCapa) { $argumentos += @('-i', $capa) }
        $argumentos += @('-map', '0:a:0')
        if ($temCapa) { $argumentos += @('-map', '2:v:0', '-disposition:v:0', 'attached_pic', '-metadata:s:v:0', 'comment=Cover (front)') }
        # -c copy: corta sem recomprimir, entao nao ha perda de qualidade.
        $argumentos += @('-map_metadata', '1', '-c', 'copy', '-id3v2_version', '3', (Join-Path $destino $nome))
        & $ffmpeg $argumentos
        if ($LASTEXITCODE -ne 0) { throw "O FFmpeg falhou na faixa $numero ($($f.Titulo))." }
    }
    Write-Host ''
    Write-Host "Pronto! $total músicas em: $destino" -ForegroundColor Green
    $codigo = 0
}
catch {
    Write-Host ''
    Write-Host "ERRO: $($_.Exception.Message)" -ForegroundColor Red
    $codigo = 1
}
finally {
    if ($temp -and (Test-Path -LiteralPath $temp)) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
exit $codigo
