# Jabulink

Servidor de áudio pra bots, feito em [Jabu](https://jabu.vinipires.dev). Fala a API v4 do Lavalink, então os clientes que você já usa funcionam trocando só o endereço, e roda com poucos MB de memória.

Está no começo: a 0.1 só liga, confere a senha e responde `/version`, `/v4/info` e `/v4/stats`. Ainda não toca música. O plano inteiro está em [ARQUITETURA.md](ARQUITETURA.md).

## Rodando

```
cp .env.example .env      # e troque a senha
jabu run
```

```
curl localhost:2333/v4/info -H "Authorization: sua-senha"
```

## Na Discloud

Suba a pasta zipada com o `discloud.config` que já vem aqui: o Jabulink roda como bot, com 100 MB, e os seus outros apps da Discloud com `VLAN=true` acham ele em `ws://jabulink:2333`.

Pra deixar aberto na internet, copie `deploy/discloud.site.config` por cima do `discloud.config`, troque o `ID`, ponha `JABULINK_PORT=8080` no `.env` e suba. Site na Discloud precisa de 512 MB.

## Configuração

| Variável | Padrão | O que é |
|---|---|---|
| `JABULINK_PASSWORD` | (obrigatória) | a senha que os bots mandam no header `Authorization` |
| `JABULINK_PORT` | `2333` | a porta |
| `JABULINK_NAME` | `jabulink` | nome nos logs |
