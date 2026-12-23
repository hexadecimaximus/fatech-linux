#!/usr/bin/env bash
#
# iniciar.sh
# Baixa a imagem Docker do PostgreSQL, e inicializa seu container
#
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
#
# Assisted-by: ChatGPT (GPT 6)
#
# AVISO:
# Este script deve sempre ser executado precedido por sudo

CONTAINER="postgres-container"
VOLUME="postgres-data"
USUARIO="postgres"
SENHA="fatech"

if docker container inspect "$CONTAINER" >/dev/null 2>&1; then
    if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER")" != "true" ]; then
        docker start "$CONTAINER" >/dev/null
    fi
else
    docker volume create "$VOLUME" >/dev/null

    docker run -d \
        --name "$CONTAINER" \
        -e POSTGRES_USER="$USUARIO" \
        -e POSTGRES_PASSWORD="$SENHA" \
        -p 5432:5432 \
        -v "$VOLUME":/var/lib/postgresql \
        postgres:latest
fi

echo "PostgreSQL iniciado."
echo "Usuário: $USUARIO"
echo "Para acessar: sudo docker exec -it $CONTAINER psql -h localhost -U $USUARIO"
