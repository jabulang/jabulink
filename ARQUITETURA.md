# Como o Jabulink é montado

O Jabulink é um servidor de áudio: o bot manda "toca isso no canal tal" e ele busca a música, decodifica, aplica os filtros, codifica em Opus e manda pra chamada de voz. O bot não gasta CPU nem memória com áudio. A ideia é a mesma do Lavalink e do NodeLink. O código é nosso, sem copiar nenhum dos dois.

## O que a gente quer ser melhor

| | Lavalink | NodeLink | Jabulink |
|---|---|---|---|
| Roda com | Java | Node 22+ | um binário, sem instalar nada |
| Memória parado | centenas de MB | dezenas de MB | menos de 10 MB (a 0.1 usa 2,4 MB) |
| Plugin que trava | derruba o servidor | derruba o servidor | morre sozinho, o servidor segue |
| Plataformas | Discord | Discord | Discord e Fluxer, e outras depois |

Pra quem já tem bot, trocar tem que ser só mudar o endereço: o Jabulink fala a API v4 do Lavalink (REST e WebSocket), então Shoukaku, Moonlink, Riffy, lavalink-client e os outros clientes funcionam sem mudar código.

## As partes

```
 bot (qualquer linguagem)
   │  REST /v4/...  e  WebSocket /v4/websocket   (API do Lavalink v4)
   ▼
 ┌──────────────── jabulink ────────────────┐
 │ controle   sessões, players, fila, eventos │  Jabu
 │ fontes     http, arquivo, rádio            │  Jabu
 │ plugins    processos separados (stdin)     │  qualquer linguagem
 │ áudio      decodifica, filtros, Opus       │  C, dentro da Jabu
 │ voz        Discord (UDP + DAVE)            │  C, dentro da Jabu
 │            Fluxer (LiveKit, WebRTC)        │
 └────────────────────────────────────────────┘
```

O que gasta CPU (decodificar, filtrar, codificar e mandar um pacote a cada 20 ms) fica em C, no runtime da Jabu, com os buffers reaproveitados: nada de criar memória nova a cada pacote. O resto, que é a parte que muda mais, fica em Jabu.

## Plataformas

- **Discord.** Gateway de voz por WebSocket, áudio por UDP com criptografia AEAD, e por cima o DAVE (criptografia ponta a ponta), obrigatório desde março de 2026. O DAVE usa MLS pra trocar as chaves; a gente embute a libdave, que o próprio Discord publica.
- **Fluxer.** A voz é toda pelo LiveKit (WebRTC): o bot recebe um token e um endereço e se conecta direto no servidor LiveKit. Não tem gateway de voz próprio. É mais pesado que o Discord (ICE, DTLS e SRTP), então vem depois.

No REST, o campo `voice` do player diz a plataforma. Pro Discord ele é igual ao do Lavalink (`token`, `endpoint`, `sessionId`). Pro Fluxer ele leva `platform: "fluxer"`, `url` e `token` do LiveKit.

## Fontes

No Jabulink mesmo ficam só as fontes sem risco: link HTTP (MP3, OGG, Opus, AAC, WAV, FLAC), arquivo local e rádio (Icecast/Shoutcast).

YouTube, Spotify, SoundCloud e companhia ficam em plugins:

- O **Spotify** não entrega áudio. O plugin dele lê os dados da música pela API oficial e procura a mesma música em outra fonte.
- O **YouTube** não tem API de stream. Quem toca de lá imita o app deles, contra os termos de uso, e quebra quando eles mudam. Por isso fica num plugin separado, por conta de quem usar, e não derruba o projeto se der problema.

## Plugins

Cada plugin é um programa separado, em qualquer linguagem (em Jabu é o mais leve). O Jabulink abre ele e conversa por stdin e stdout, uma linha de JSON por mensagem:

```
→ {"id": 1, "op": "search", "query": "ytsearch:jabuticaba"}
← {"id": 1, "tracks": [{"title": "...", "author": "...", "length": 215000, "uri": "https://..."}]}
→ {"id": 2, "op": "stream", "identifier": "abc123"}
← {"id": 2, "url": "https://...", "format": "opus"}
```

O plugin só diz onde está o áudio; quem baixa e toca é o Jabulink. Então um plugin não consegue mexer na memória do servidor, não vê a senha, e se travar o Jabulink fecha e abre ele de novo. Cada plugin diz no começo quais prefixos atende (`ytsearch:`, `spsearch:`...).

## Segurança

- Sem `JABULINK_PASSWORD` (8 caracteres ou mais) ele não liga. A senha é comparada sempre no mesmo tempo.
- Limite de pedidos por IP (120 por minuto na 0.1).
- Nenhum `eval`, e plugin não roda dentro do servidor.
- Fonte HTTP não aceita endereço da rede interna (`127.0.0.1`, `10.x`, `192.168.x`, `169.254.x`), pra ninguém usar o Jabulink pra chegar onde não devia.
- Na imagem Docker ele roda com um usuário sem permissão de root.

## Hospedagem na Discloud

Dois jeitos, os dois com o mesmo Dockerfile:

| | Como bot | Como site |
|---|---|---|
| Arquivo | `discloud.config` | `deploy/discloud.site.config` |
| RAM | 100 MB | 512 MB (mínimo de site) |
| Quem acessa | só os seus apps da Discloud, pela VLAN | qualquer um, com a senha |
| Endereço | `ws://jabulink:2333` | `wss://SEU-ID.discloud.app` |

Como bot é o mais econômico e o mais seguro, porque nada fica aberto na internet: o bot, também na Discloud com `VLAN=true`, conecta em `jabulink:2333`. Como site serve pra quando o bot está em outro lugar, ou pra oferecer o Jabulink pra outras pessoas. Nesse caso ponha `JABULINK_PORT=8080` no `.env`.

## O que a Jabu precisa ganhar

O Jabulink vai puxar a Jabu pra frente. Cada item entra na Jabu, não só no Jabulink, porque serve pra qualquer bot:

| Versão | O que entra | Pra quê |
|---|---|---|
| 1.15 | tipo `bytes`, texto pra bytes e volta | pacote de áudio e track codificada sem gastar 8 bytes por byte |
| 1.15 | servidor que atende várias conexões ao mesmo tempo, com WebSocket | `/v4/websocket` e vários bots juntos |
| 1.15 | timers (`a cada 20 ms`) e UDP | mandar áudio no ritmo certo |
| 1.16 | Opus (codifica e decodifica), MP3, OGG | o áudio em si |
| 1.16 | AEAD (AES-GCM e XChaCha20) e DAVE | entrar na voz do Discord |
| 1.17 | WebRTC mínimo pro LiveKit | Fluxer |

## Ordem do Jabulink

1. **0.1** (esta): servidor no ar, senha, `/version`, `/v4/info`, `/v4/stats` e o deploy na Discloud. Serve pra testar a hospedagem.
2. **0.2**: WebSocket com `ready` e `stats`, sessões e players pelo REST, `loadtracks` de HTTP e arquivo, e a track codificada no formato que os clientes do Lavalink entendem.
3. **0.3**: toca no Discord: volume, pausa, seek, os eventos de início e fim de música.
4. **0.4**: filtros (equalizador, timescale, karaokê, rotação, low pass) e crossfade.
5. **0.5**: plugins, com um plugin de exemplo em Jabu.
6. **0.6**: Fluxer.
