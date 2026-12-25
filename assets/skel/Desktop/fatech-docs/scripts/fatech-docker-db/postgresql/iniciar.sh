#!/usr/bin/env bash
#
# iniciar.sh
# Baixa a imagem Docker do PostgreSQL e inicializa seu container
#
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
#
# Assisted-by: ChatGPT (GPT 6)
# Assisted-by: Claude (Anthropic)
#
# USO:
#   sudo ./iniciar.sh
#
# OBSERVAÇÕES:
# - A senha abaixo só é aplicada na primeira vez, quando o volume ainda está
#   vazio. Para trocá-la depois, é preciso apagar o container e o volume
#   (isso APAGA os dados do banco):
#       sudo docker rm -f postgres-container
#       sudo docker volume rm postgres-data
# - O banco só aceita conexões do próprio computador (127.0.0.1).
# - Para parar o banco: sudo docker stop postgres-container

set -Eeuo pipefail
trap 'echo "ERRO: falha na linha ${LINENO} (comando: ${BASH_COMMAND})" >&2' ERR

IMAGEM="postgres:latest"
CONTAINER="postgres-container"
VOLUME="postgres-data"
PORTA="5432"
USUARIO="postgres"
SENHA="fatech"
ESPERA_MAXIMA=120   # segundos

# O Docker exige root: se necessário, o script pede sudo sozinho.
if [ "$(id -u)" -ne 0 ]; then
    exec sudo "$0" "$@"
fi

if ! command -v docker >/dev/null 2>&1; then
    echo "ERRO: o comando 'docker' não foi encontrado." >&2
    echo "Instale com: apt-get install docker.io docker-cli" >&2
    exit 1
fi

if ! docker info >/dev/null 2>&1; then
    echo "ERRO: o serviço do Docker não está ativo." >&2
    echo "Inicie com: systemctl start docker" >&2
    exit 1
fi

em_execucao() {
    [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || true)" = "true" ]
}

aguardar_banco() {
    local tentativas=$((ESPERA_MAXIMA / 2))
    local i
    echo "Aguardando o PostgreSQL ficar pronto (na primeira vez pode levar até ${ESPERA_MAXIMA} s)..."
    for ((i = 0; i < tentativas; i++)); do
        if ! em_execucao; then
            echo "ERRO: o container parou. Últimas linhas do log:" >&2
            docker logs --tail 20 "$CONTAINER" >&2 || true
            exit 1
        fi
        if docker exec "$CONTAINER" \
            pg_isready -q -h 127.0.0.1 -U "$USUARIO" >/dev/null 2>&1; then
            return 0
        fi
        sleep 2
    done
    echo "ERRO: o PostgreSQL não ficou pronto em ${ESPERA_MAXIMA} s." >&2
    echo "Veja o log com: docker logs $CONTAINER" >&2
    exit 1
}

if docker container inspect "$CONTAINER" >/dev/null 2>&1; then
    if em_execucao; then
        echo "O container $CONTAINER já está em execução."
    else
        echo "Iniciando o container existente $CONTAINER..."
        docker start "$CONTAINER" >/dev/null
        aguardar_banco
    fi
else
    echo "Baixando a imagem e criando o container (a primeira vez pode demorar)..."
    docker volume create "$VOLUME" >/dev/null
    # Volume em /var/lib/postgresql (caminho usado pelas imagens recentes)
    docker run -d \
        --name "$CONTAINER" \
        -e POSTGRES_USER="$USUARIO" \
        -e POSTGRES_PASSWORD="$SENHA" \
        -p "127.0.0.1:${PORTA}:5432" \
        -v "$VOLUME":/var/lib/postgresql \
        "$IMAGEM" >/dev/null
    aguardar_banco
fi

echo
echo "PostgreSQL pronto."
echo "Usuário: $USUARIO (senha padrão no início deste script)"
echo "Para acessar: sudo docker exec -it $CONTAINER psql -U $USUARIO"
echo "A partir do computador: host 127.0.0.1, porta $PORTA"
