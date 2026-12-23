#!/usr/bin/env bash
#
# iniciar.sh
# Baixa a imagem Docker do Apache Cassandra, e inicializa seu container
#
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
#
# Assisted-by: ChatGPT (GPT 6)
#
# AVISO:
# Este script deve sempre ser executado precedido por sudo

CONTAINER="cassandra-container"
VOLUME="cassandra-data"

# Verifica se o container já existe
if docker container inspect "$CONTAINER" >/dev/null 2>&1; then
    echo "O container $CONTAINER já existe."
    docker start "$CONTAINER"
    exit 0
fi

# Cria o volume persistente
docker volume create "$VOLUME"

# Inicia o Cassandra
docker run -d \
  --name "$CONTAINER" \
  -p 9042:9042 \
  -v "$VOLUME":/var/lib/cassandra \
  cassandra:latest

echo "Cassandra iniciado."
echo "Para acessar: sudo docker exec -it $CONTAINER cqlsh"
