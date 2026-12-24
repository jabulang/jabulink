# Compila o Jabulink com a Jabu e roda só o binário.
FROM debian:bookworm-slim AS build
ARG JABU_VERSION=1.14.0
RUN apt-get update && apt-get install -y --no-install-recommends gcc libc6-dev curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL "https://github.com/jabulang/jabu/releases/download/v${JABU_VERSION}/jabu-${JABU_VERSION}-linux-x86_64.tar.gz" \
    | tar -xz -C /opt && ln -s /opt/jabu-${JABU_VERSION}-linux-x86_64/jabu /usr/local/bin/jabu
WORKDIR /app
# .env vem junto quando existe (a Discloud manda o .env no zip)
COPY jabu.json .env* ./
COPY src ./src
RUN touch .env && JABU_ENV=production jabu build src/main.jabu

# Só o binário (uns 80 KB) e o que ele precisa pra falar https.
FROM debian:bookworm-slim
ARG JABU_VERSION=1.14.0
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* && useradd --system --no-create-home jabulink
WORKDIR /app
COPY --from=build /app/build/main ./jabulink
COPY --from=build /app/.env ./
USER jabulink
ENV JABULINK_PORT=2333 JABU_VERSION=${JABU_VERSION}
EXPOSE 2333 8080
CMD ["./jabulink"]
