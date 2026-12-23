#!/usr/bin/env bash
#
# iniciar.sh
# Baixa a imagem Docker do MySQL, e inicializa seu container
#
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
#
# Assisted-by: ChatGPT (GPT 6)
#
# AVISO:
# Este script deve sempre ser executado precedido por sudo

CONTAINER="mysql-container"
VOLUME="mysql-data"
SENHA="fatech"

# Verifica se o container já existe
if docker container inspect "$CONTAINER" >/dev/null 2>&1; then
    echo "O container $CONTAINER já existe."
    docker start "$CONTAINER"
    exit 0
fi

# Cria o volume persistente
docker volume create "$VOLUME"

# Inicia o MySQL
docker run -d \
  --name "$CONTAINER" \
  -e MYSQL_ROOT_PASSWORD="$SENHA" \
  -p 3306:3306 \
  -v "$VOLUME":/var/lib/mysql \
  mysql:latest

echo "MySQL iniciado."
echo "Usuário: root"
echo "Para acessar: sudo docker exec -it $CONTAINER mysql -u root -p"
