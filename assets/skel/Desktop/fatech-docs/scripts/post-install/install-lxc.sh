#!/usr/bin/env bash
# Script: install-lxc.sh
# Version: 0.2.0
# Purpose: Instalação e configuração do LXC unprivileged no FaTech Linux
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
# Assisted-by: ChatGPT (OpenAI)
# AVISO: configura o LXC para o usuário que executou este script via sudo.
# Software: LXC (Linux Containers)
# Software-License: LGPL-2.1-or-later (default license; mixed licensing)
# Software-URL: https://linuxcontainers.org/lxc/

#read -r -p "Pressione ENTER para iniciar a instalação..."

cat <<'NOTICE'

AVISO: AppArmor

Os containers LXC usarão o perfil "unconfined", sem
confinamento individual pelo AppArmor.

Isso reduz uma camada de proteção.

Saiba mais:
https://github.com/hexadecimaximus/fatech-linux/issues/5
NOTICE

read -r -p "Pressione ENTER para continuar ou CTRL + C para sair..."

set -Eeuo pipefail
trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

if [[ $EUID -ne 0 ]]; then
    if ! command -v sudo >/dev/null 2>&1; then
        printf 'ERRO: sudo não está instalado.\n' >&2
        exit 1
    fi
    exec sudo -- "$0" "$@"
fi

TARGET_USER="${SUDO_USER:-}"

if [[ -z "$TARGET_USER" || "$TARGET_USER" == "root" ]]; then
    printf 'ERRO: execute o script como usuário comum, usando sudo.\n' >&2
    exit 1
fi

if ! id "$TARGET_USER" >/dev/null 2>&1; then
    printf 'ERRO: usuário %s não foi encontrado.\n' "$TARGET_USER" >&2
    exit 1
fi

TARGET_UID="$(id -u "$TARGET_USER")"
if (( TARGET_UID < 1000 )); then
    printf 'ERRO: %s não parece ser uma conta de usuário comum.\n' \
        "$TARGET_USER" >&2
    exit 1
fi

TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
TARGET_GROUP="$(id -gn "$TARGET_USER")"

if [[ -z "$TARGET_HOME" || ! -d "$TARGET_HOME" ]]; then
    printf 'ERRO: diretório pessoal de %s não foi encontrado.\n' \
        "$TARGET_USER" >&2
    exit 1
fi

run_stage() {
    local description="$1"
    shift

    trap - ERR
    set +e
    "$@"
    if [ $? -eq 0 ]; then
        set -e
        trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR
        printf 'OK: %s\n' "$description"
    else
        set -e
        trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR
        printf 'ERRO: %s. Instalação interrompida.\n' \
            "$description" >&2
        exit 1
    fi
}

stage_apt_update() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR
    apt-get update
)

stage_apt_install() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR
    apt-get install -y lxc lxc-templates uidmap bridge-utils apparmor \
        wget gnupg acl dbus-user-session
)

ensure_subid_range() {
    local file="$1"
    local option="$2"
    local min_key="$3"
    local max_key="$4"
    local existing min_value max_value start end

    existing="$(awk -F: -v user="$TARGET_USER" \
        '$1 == user && $3 >= 65536 { print $2 ":" $3; exit }' \
        "$file")"

    if [[ -n "$existing" ]]; then
        printf '%s\n' "$existing"
        return 0
    fi

    min_value="$(awk -v key="$min_key" \
        '$1 == key { print $2; exit }' /etc/login.defs)"
    max_value="$(awk -v key="$max_key" \
        '$1 == key { print $2; exit }' /etc/login.defs)"

    min_value="${min_value:-100000}"
    max_value="${max_value:-600100000}"

    start="$(awk -F: -v min="$min_value" '
        BEGIN { max = min - 1 }
        NF >= 3 && $2 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ {
            end = $2 + $3 - 1
            if (end > max) max = end
        }
        END { print max + 1 }
    ' "$file")"

    end=$((start + 65535))

    if (( end > max_value )); then
        printf 'ERRO: não há faixa livre de 65536 IDs em %s.\n' \
            "$file" >&2
        return 1
    fi

    usermod "$option" "${start}-${end}" "$TARGET_USER"
    printf '%s:65536\n' "$start"
}

stage_allocate_subids() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

    [[ -e /etc/subuid ]] || install -m 0644 /dev/null /etc/subuid
    [[ -e /etc/subgid ]] || install -m 0644 /dev/null /etc/subgid

    ensure_subid_range /etc/subuid --add-subuids \
        SUB_UID_MIN SUB_UID_MAX >/dev/null
    ensure_subid_range /etc/subgid --add-subgids \
        SUB_GID_MIN SUB_GID_MAX >/dev/null
)

stage_home_acl() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

    local uid_start

    uid_start="$(awk -F: -v user="$TARGET_USER" \
        '$1 == user && $3 >= 65536 { print $2; exit }' /etc/subuid)"
    [[ -n "$uid_start" ]]

    # Como o próprio usuário, para não criar diretórios pertencentes ao root.
    runuser -u "$TARGET_USER" -- mkdir -p "$TARGET_HOME/.local/share"
    runuser -u "$TARGET_USER" -- setfacl -m "u:${uid_start}:x" \
        "$TARGET_HOME" "$TARGET_HOME/.local" "$TARGET_HOME/.local/share"
)

stage_user_config() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

    local uid_range gid_range uid_start gid_start
    local config_dir config_file uid_line gid_line

    uid_range="$(awk -F: -v user="$TARGET_USER" \
        '$1 == user && $3 >= 65536 { print $2 ":" $3; exit }' \
        /etc/subuid)"
    gid_range="$(awk -F: -v user="$TARGET_USER" \
        '$1 == user && $3 >= 65536 { print $2 ":" $3; exit }' \
        /etc/subgid)"

    if [[ -z "$uid_range" || -z "$gid_range" ]]; then
        printf 'ERRO: não foi possível localizar os mapeamentos de IDs.\n' \
            >&2
        return 1
    fi

    uid_start="${uid_range%%:*}"
    gid_start="${gid_range%%:*}"

    config_dir="$TARGET_HOME/.config/lxc"
    config_file="$config_dir/default.conf"

    runuser -u "$TARGET_USER" -- mkdir -p "$config_dir"

    if [[ -L "$config_file" ]]; then
        printf 'ERRO: %s é um link simbólico; verifique-o manualmente.\n' \
            "$config_file" >&2
        return 1
    fi

    if [[ ! -e "$config_file" ]]; then
        if [[ -f /etc/lxc/default.conf ]]; then
            install -m 600 -o "$TARGET_USER" -g "$TARGET_GROUP" \
                /etc/lxc/default.conf "$config_file"
        else
            install -m 600 -o "$TARGET_USER" -g "$TARGET_GROUP" \
                /dev/null "$config_file"
        fi
    fi

    uid_line="lxc.idmap = u 0 ${uid_start} 65536"
    gid_line="lxc.idmap = g 0 ${gid_start} 65536"

    if grep -Eq '^[[:space:]]*lxc\.idmap[[:space:]]*=' "$config_file"; then
        if ! grep -Fqx "$uid_line" "$config_file" || \
           ! grep -Fqx "$gid_line" "$config_file"; then
            printf 'ERRO: já existem mapeamentos em %s.\n' \
                "$config_file" >&2
            printf 'Revise-os antes de executar novamente.\n' >&2
            return 1
        fi
    else
        printf '%s\n%s\n' "$uid_line" "$gid_line" >> "$config_file"
    fi

    # Usuário comum não carrega o perfil "generated"; remove também as opções
    # que dependem dele.
    sed -i '/^[[:space:]]*lxc\.apparmor\./d' "$config_file"
    printf '\nlxc.apparmor.profile = unconfined\n' >> "$config_file"

    chown "$TARGET_USER:$TARGET_GROUP" "$config_file"
    chmod 600 "$config_file"
)

stage_network_config() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

    local network_file=/etc/default/lxc-net

    [[ -e "$network_file" ]] || \
        install -m 0644 /dev/null "$network_file"

    if grep -Eq '^[[:space:]]*USE_LXC_BRIDGE=' "$network_file"; then
        sed -i 's/^[[:space:]]*USE_LXC_BRIDGE=.*/USE_LXC_BRIDGE="true"/' \
            "$network_file"
    else
        printf '\nUSE_LXC_BRIDGE="true"\n' >> "$network_file"
    fi

    if grep -Eq '^[[:space:]]*LXC_BRIDGE=' "$network_file"; then
        sed -i 's/^[[:space:]]*LXC_BRIDGE=.*/LXC_BRIDGE="lxcbr0"/' \
            "$network_file"
    else
        printf 'LXC_BRIDGE="lxcbr0"\n' >> "$network_file"
    fi

    install -d -m 755 /etc/lxc
    [[ -e /etc/lxc/lxc-usernet ]] || \
        install -m 0644 /dev/null /etc/lxc/lxc-usernet

    if ! awk -v user="$TARGET_USER" \
        '$1 == user && $2 == "veth" && $3 == "lxcbr0" { found = 1 }
        END { exit !found }' /etc/lxc/lxc-usernet; then
        printf '%s veth lxcbr0 10\n' "$TARGET_USER" \
            >> /etc/lxc/lxc-usernet
    fi
)

stage_systemd_delegation() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

    local dropin_dir=/etc/systemd/system/user@.service.d
    local dropin_file="$dropin_dir/90-lxc-delegate.conf"

    install -d -m 755 "$dropin_dir"

    if [[ -e "$dropin_file" ]]; then
        if ! grep -Eq '^[[:space:]]*Delegate=yes[[:space:]]*$' \
            "$dropin_file"; then
            printf 'ERRO: configuração existente em %s.\n' \
                "$dropin_file" >&2
            return 1
        fi
    else
        cat > "$dropin_file" <<'CONFIG'
[Service]
Delegate=yes
CONFIG
        chmod 0644 "$dropin_file"
    fi

    systemctl daemon-reload
)

stage_enable_services() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

    systemctl enable --now apparmor.service
    systemctl enable --now lxc-net.service
)

stage_verify() (
    set -Eeuo pipefail
    trap 'printf "ERRO: falha na linha %s.\n" "$LINENO" >&2' ERR

    command -v lxc-create >/dev/null
    command -v newuidmap >/dev/null
    command -v newgidmap >/dev/null
    grep -q "^${TARGET_USER}:" /etc/subuid
    grep -q "^${TARGET_USER}:" /etc/subgid
    grep -Fq 'lxc.idmap = u 0 ' "$TARGET_HOME/.config/lxc/default.conf"
    grep -Fq 'lxc.idmap = g 0 ' "$TARGET_HOME/.config/lxc/default.conf"
    grep -Fqx 'lxc.apparmor.profile = unconfined' \
        "$TARGET_HOME/.config/lxc/default.conf"
    systemctl is-active --quiet apparmor.service
    systemctl is-active --quiet lxc-net.service
)

run_stage 'Atualização da lista de pacotes' stage_apt_update
run_stage 'Instalação dos pacotes LXC' stage_apt_install
run_stage 'Alocação de subuids e subgids' stage_allocate_subids
run_stage 'Permissões de acesso (ACL)' stage_home_acl
run_stage 'Configuração do usuário' stage_user_config
run_stage 'Configuração da rede LXC' stage_network_config
run_stage 'Delegação de cgroups no systemd' stage_systemd_delegation
run_stage 'Ativação dos serviços' stage_enable_services
run_stage 'Verificação da instalação' stage_verify

printf '\nLXC configurado para o usuário: %s\n' "$TARGET_USER"
printf 'REINICIE o sistema antes de usar o LXC.\n'
printf 'Depois, sem sudo, crie e inicie um container unprivileged.\n'
