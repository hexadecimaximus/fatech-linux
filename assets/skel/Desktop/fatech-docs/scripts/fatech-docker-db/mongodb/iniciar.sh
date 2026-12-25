#!/usr/bin/env bash
#
# iniciar.sh
# Baixa a imagem Docker do MongoDB, e inicializa seu container
#
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
#
# Assisted-by: ChatGPT (GPT 6)
#
# AVISO:
# Este script deve sempre ser executado precedido por sudo

CONTAINER="mongo-container"
VOLUME="mongo-data"
USUARIO="admin"
SENHA="fatech"

# Verifica se o container já existe
if docker container inspect "$CONTAINER" >/dev/null 2>&1; then
    echo "O container $CONTAINER já existe."
    docker start "$CONTAINER"
    exit 0
fi

# Cria o volume persistente
docker volume create "$VOLUME"

# Inicia o MongoDB
docker run -d \
  --name "$CONTAINER" \
  -e MONGO_INITDB_ROOT_USERNAME="$USUARIO" \
  -e MONGO_INITDB_ROOT_PASSWORD="$SENHA" \
  -p 27017:27017 \
  -v "$VOLUME":/data/db \
  mongo:latest

echo "MongoDB iniciado."
echo "Usuário: $USUARIO"
echo "Para acessar: sudo docker exec -it $CONTAINER mongosh -u $USUARIO --authenticationDatabase admin"
