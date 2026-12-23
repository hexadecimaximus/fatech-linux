#!/usr/bin/env bash
#
# iniciar.sh
# Baixa a imagem Docker do Oracle DB, e inicializa seu container
#
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
#
# Assisted-by: ChatGPT (GPT 6)
#
# AVISO:
# Este script deve sempre ser executado precedido por sudo
CONTAINER="oracle-container"
VOLUME="oracle-data"
USUARIO="system"
SENHA="Fatech2026!"

if sudo docker container inspect "$CONTAINER" >/dev/null 2>&1; then
    if [ "$(sudo docker inspect -f '{{.State.Running}}' "$CONTAINER")" != "true" ]; then
        sudo docker start "$CONTAINER" >/dev/null
    fi
else
    sudo docker volume create "$VOLUME" >/dev/null

    sudo docker run -d \
        --name "$CONTAINER" \
        -e ORACLE_PASSWORD="$SENHA" \
        -p 1521:1521 \
        -v "$VOLUME":/opt/oracle/oradata \
        gvenzl/oracle-free:latest
fi

echo "Oracle iniciado."
echo "Usuário: $USUARIO"
echo "Para acessar: sudo docker exec -it $CONTAINER sqlplus $USUARIO@//localhost:1521/FREEPDB1"
echo "Aguarde a inicialização do banco antes de acessar."
