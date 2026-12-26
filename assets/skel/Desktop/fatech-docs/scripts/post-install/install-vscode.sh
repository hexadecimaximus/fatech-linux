#!/usr/bin/env bash
# Instalador do Visual Studio Code
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
# versão 0.2.0
# Assisted-by: ChatGPT (OpenAI)
# Distribuição oficial: Microsoft
# Termos de licença do programa:
#   Microsoft Software License Terms
#   Proprietário; gratuito para uso, redistribuição sujeita
#   às condições da licença.
#   https://code.visualstudio.com/license

set -Eeuo pipefail

trap 'echo "ERRO: falha na linha ${LINENO}." >&2' ERR

SCRIPT_PATH="$(readlink -f "$0")"

# Solicita privilégios administrativos.
if [[ $EUID -ne 0 ]]; then
    exec sudo bash "$SCRIPT_PATH" "$@"
fi

# O instalador foi preparado para sistemas amd64.
ARQUITETURA="$(dpkg --print-architecture)"

if [[ "$ARQUITETURA" != "amd64" ]]; then
    echo "Este instalador foi preparado para sistemas amd64."
    exit 1
fi

URL_DEB="https://go.microsoft.com/fwlink/?LinkID=760868"
URL_CHAVE="https://packages.microsoft.com/keys/microsoft.asc"

DIRETORIO_CHAVES="/usr/share/keyrings"
ARQUIVO_CHAVE="$DIRETORIO_CHAVES/microsoft.gpg"
ARQUIVO_REPOSITORIO="/etc/apt/sources.list.d/vscode.sources"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "=== Instalador do Visual Studio Code ==="

# Atualiza a lista de pacotes antes da instalação.
echo "[1/6] Atualizando lista de pacotes..."
apt update

# Instala ferramentas necessárias.
echo "[2/6] Instalando dependências..."
apt install -y wget gpg ca-certificates debconf

# Prepara o diretório e instala a chave GPG.
echo "[3/6] Configurando chave GPG..."

install -d -m 0755 "$DIRETORIO_CHAVES"

wget -qO "$TMP_DIR/microsoft.asc" "$URL_CHAVE"

gpg --dearmor \
    --output "$TMP_DIR/microsoft.gpg" \
    "$TMP_DIR/microsoft.asc"

install -m 0644 "$TMP_DIR/microsoft.gpg" "$ARQUIVO_CHAVE"

# Configura o repositório oficial da Microsoft.
echo "[4/6] Configurando repositório APT..."

cat > "$TMP_DIR/vscode.sources" <<EOF
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64
Signed-By: $ARQUIVO_CHAVE
EOF

install -m 0644 "$TMP_DIR/vscode.sources" "$ARQUIVO_REPOSITORIO"

# Evita que o pacote .deb tente configurar novamente
# o repositório e a chave GPG automaticamente.
echo "code code/add-microsoft-repo boolean false" |
    debconf-set-selections

# Baixa o pacote oficial.
echo "[5/6] Baixando Visual Studio Code..."

wget -q --show-progress \
    -O "$TMP_DIR/code.deb" \
    "$URL_DEB"

# Instala o pacote e suas dependências.
echo "Instalando Visual Studio Code..."
apt install -y "$TMP_DIR/code.deb"

# Atualiza a lista de pacotes após a instalação.
echo "[6/6] Atualizando lista de pacotes..."
apt update

echo
echo "Visual Studio Code instalado com sucesso!"
echo "Execute o aplicativo com: code"
