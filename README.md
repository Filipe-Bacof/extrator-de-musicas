# Extrator de músicas

Corta um MP3 longo (uma rádio, um álbum completo, um set) em uma faixa por música, no Windows, com título, artista, álbum, número da faixa, ano, gênero e capa preenchidos.

O corte não recomprime o áudio, então a qualidade é a mesma do arquivo original.

## Como usar

1. Coloque nesta pasta **um** arquivo `.mp3`, ao lado de `extrair-musicas.bat` e `musicas.txt`.
2. Confira a lista em `musicas.txt`.
3. Dê dois cliques em `extrair-musicas.bat`.

As faixas saem na pasta `musicas`, com nomes como `01 - Metallica - Seek And Destroy.mp3`. Rodar de novo substitui as faixas de mesmo nome.

Se o `.mp3` ou o `.txt` não estiver nesta pasta, o script procura na pasta de cima.

## Requisito: FFmpeg

Se o [FFmpeg](https://ffmpeg.org/download.html) não estiver instalado, o script oferece a instalação pelo `winget`. Outra opção é colocar o `ffmpeg.exe` nesta pasta.

## Formato do `musicas.txt`

```text
Album: GTA 6 - The Chamber 106.6
Ano: 2026
Genero: Metal
Artista do album: Vários Artistas

0:00 Seek And Destroy - Metallica
7:03 Panorama - Voivod
10:24 Master Of Puppets - Metallica
19:03 We Rock - Dio / Black Sabbath
23:33 Rotten To The Core - Overkill
28:42 Bonded By Blood - Exodus
33:38 Countess Bathory - Venom
38:44 Sober - Tool
43:59 Im Broken - Pantera
48:15 Payback - Slayer
51:27 Hammerhead - Flotsam and Jetsam
57:31 Symphony Of Destruction - Megadeth
1:01:37 Mutual Death Warrant - Power Trip
1:07:13 Raining Blood - Slayer
1:10:22 Sugar - System of a Down
1:13:05 I Am The Law - Anthrax
1:20:29 Over The Wall - Testament
1:24:50 I - Black Sabbath / Dio
1:29:56 Territory - Sepultura
1:36:51 Blood And Thunder - Mastodon
1:40:50 Freewheel Burning - Judas Priest
1:46:30 The Trooper - Iron Maiden
```

- Cada música usa uma linha: `tempo Título - Artista`, com o tempo de início em `m:ss` ou `h:mm:ss`.
- As linhas precisam estar em ordem de tempo. O número da faixa segue essa ordem.
- As quatro linhas do topo são opcionais e valem para todas as faixas. Sem `Album`, o script usa o nome do MP3.

## Como o ponto de corte é escolhido

Os tempos da lista só têm precisão de segundos. Por isso o script procura uma pausa entre 1 segundo antes e 2 segundos depois de cada tempo e corta no meio dela. Se não houver pausa, corta no tempo informado.

A capa vem do MP3 original, quando ele tem uma.

## Problemas comuns

| Mensagem | O que fazer |
| --- | --- |
| Há mais de um arquivo .mp3 | Deixe só um `.mp3` na pasta. |
| Tempo fora de ordem | Corrija o tempo da faixa indicada no `.txt`. |
| Linha ignorada | A linha não segue o formato `tempo Título - Artista`. |
| FFmpeg ainda não foi encontrado | Feche a janela e abra o `.bat` de novo. |
