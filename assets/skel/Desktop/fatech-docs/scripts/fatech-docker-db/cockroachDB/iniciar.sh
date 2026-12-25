#!/usr/bin/env bash
#
# iniciar.sh
# Baixa a imagem Docker do Cockroach DB, e inicializa seu container
#
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
#
# Assisted-by: ChatGPT (GPT 6)
#
# AVISO:
# Este script deve sempre ser executado precedido por sudo

CONTAINER="cockroach-container"
VOLUME="cockroach-data"

# Verifica se o container já existe
if docker container inspect "$CONTAINER" >/dev/null 2>&1; then
    echo "O container $CONTAINER já existe."
    docker start "$CONTAINER"
    exit 0
fi

# Cria o volume persistente
docker volume create "$VOLUME"

# Inicia o CockroachDB
docker run -d \
  --name "$CONTAINER" \
  -p 26257:26257 \
  -p 8080:8080 \
  -v "$VOLUME":/cockroach/cockroach-data \
  cockroachdb/cockroach:v24.1.0 \
  start-single-node --insecure

echo "CockroachDB iniciado."
echo "Painel de administração: http://localhost:8080"
echo "Para acessar: sudo docker exec -it $CONTAINER ./cockroach sql --insecure"
