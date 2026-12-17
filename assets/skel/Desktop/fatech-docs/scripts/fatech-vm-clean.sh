#!/usr/bin/env bash
# ==============================================================================
# fatech-vm-clean.sh — limpa a VM do FaTech logo antes de exportar para .ova
#
# Remove o que é específico desta máquina (machine-id, chaves SSH, históricos,
# logs, caches, redes Wi-Fi salvas...) para que cada aluno que importar o .ova
# receba um sistema "virgem". Rode DENTRO da VM, como último passo.
#
# Uso:  sudo ./fatech-vm-clean.sh [opções]
#   -n, --dry-run   só mostra o que seria feito, sem alterar nada
#   -y, --yes       não pede confirmação
#       --no-zero   pula o fstrim/zerar espaço livre e swap (mais rápido,
#                   mas o .ova fica maior)
#       --poweroff  sincroniza e desliga a VM ao final (recomendado)
#       --force     permite rodar fora de uma máquina virtual (PERIGOSO)
#   -h, --help      esta ajuda
#
# Dica: encerre a sessão gráfica do usuário, entre em um TTY (Ctrl+Alt+F3) como
# root e rode de lá. Shells e navegadores reescrevem histórico/cache ao fechar.
# ==============================================================================
set -Eeuo pipefail
shopt -s nullglob dotglob

# Raiz alternativa: SÓ para testes em uma árvore falsa (FATECH_CLEAN_ROOT=/dir).
# Com ela definida, nada que dependa do sistema vivo (systemctl, apt, dd...) roda.
R="${FATECH_CLEAN_ROOT:-}"
LIVE=1; [[ -z "${R}" ]] || LIVE=0

DRY=0; YES=0; ZERO=1; POWEROFF=0; FORCE=0
removed=0; truncated=0
manual=()

say()  { printf '\n>>> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }
warn() { printf 'AVISO: %s\n' "$*" >&2; }
die()  { printf 'ERRO: %s\n' "$*" >&2; exit 1; }
usage(){ sed -n '2,/^# ====/p' "$0" | sed 's/^# \{0,1\}//;/^====/d'; }

while (( $# )); do
    case "$1" in
        -n|--dry-run) DRY=1 ;;
        -y|--yes)     YES=1 ;;
        --no-zero)    ZERO=0 ;;
        --poweroff)   POWEROFF=1 ;;
        --force)      FORCE=1 ;;
        -h|--help)    usage; exit 0 ;;
        *) die "opção desconhecida: $1 (use --help)" ;;
    esac
    shift
done

# ----------------------------------------------------------------------------
# Auxiliares: todas respeitam --dry-run
# ----------------------------------------------------------------------------
remove() {   # remove CAMINHO...   (ignora o que não existe)
    local p
    for p in "$@"; do
        [[ -e "${p}" || -L "${p}" ]] || continue
        if (( DRY )); then
            note "[dry-run] remover   ${p}"
        else
            rm -rf --one-file-system -- "${p}"
        fi
        removed=$((removed + 1))
    done
}

wipe() {     # wipe ARQUIVO...   (esvazia, mantendo o arquivo)
    local p
    for p in "$@"; do
        [[ -f "${p}" && -s "${p}" ]] || continue
        if (( DRY )); then
            note "[dry-run] esvaziar  ${p}"
        else
            truncate -s 0 -- "${p}"
        fi
        truncated=$((truncated + 1))
    done
}

act() {      # act "descrição" comando args...
    local desc="$1"; shift
    if (( DRY )); then
        note "[dry-run] ${desc}"
    else
        "$@"
    fi
}

# ----------------------------------------------------------------------------
# 0. Verificações de segurança
# ----------------------------------------------------------------------------
if (( LIVE )); then
    [[ ${EUID} -eq 0 ]] || die "execute como root (sudo)."
    if (( ! FORCE )) && ! systemd-detect-virt --quiet 2>/dev/null; then
        die "esta máquina NÃO parece ser virtual; abortando para não apagar chaves e machine-id de um host real (use --force só se tiver certeza)."
    fi
    if (( ! DRY && ! YES )); then
        echo "Isto vai apagar chaves SSH, históricos, logs, caches, redes Wi-Fi salvas"
        echo "e o machine-id DESTA máquina (${HOSTNAME:-?}). Não há como desfazer."
        read -r -p "Digite LIMPAR para continuar: " ans
        [[ "${ans}" == "LIMPAR" ]] || die "cancelado."
    fi
fi
(( DRY )) && say "MODO SIMULAÇÃO (--dry-run): nada será alterado."

# ----------------------------------------------------------------------------
# 1. Serviços que reescrevem arquivos durante a limpeza
# ----------------------------------------------------------------------------
if (( LIVE )); then
    say "Parando o journald para limpar os logs sem que ele os recrie"
    act "parar systemd-journald (e seus sockets)" \
        systemctl stop systemd-journald.socket systemd-journald-dev-log.socket \
                       systemd-journald-audit.socket systemd-journald.service || true
fi

# ----------------------------------------------------------------------------
# 2. Contas de usuário (/root e /home/*)
# ----------------------------------------------------------------------------
say "Limpando dados pessoais (root e usuários em /home)"
homes=("${R}/root")
for h in "${R}/home"/*/; do homes+=("${h%/}"); done

for home in "${homes[@]}"; do
    [[ -d "${home}" ]] || continue
    note "home: ${home#"${R}"}"
    # Segredos e históricos: removidos.
    remove "${home}/.ssh" \
           "${home}/.bash_history" "${home}/.zsh_history" "${home}/.python_history" \
           "${home}/.node_repl_history" "${home}/.mysql_history" "${home}/.psql_history" \
           "${home}/.sqlite_history" "${home}/.lesshst" "${home}/.viminfo" \
           "${home}/.wget-hsts" "${home}/.sudo_as_admin_successful" \
           "${home}/.netrc" "${home}/.git-credentials" \
           "${home}/.Xauthority" "${home}/.ICEauthority" \
           "${home}/.xsession-errors" "${home}/.xsession-errors.old" \
           "${home}/.local/share/fish/fish_history" \
           "${home}/.local/share/recently-used.xbel" \
           "${home}/.local/share/Trash" \
           "${home}/.local/share/xorg"/*.log* \
           "${home}/.cache"/*
    # Itens sensíveis que NÃO apago sozinho (podem ser parte do desenho da imagem).
    for item in .gnupg .gitconfig .config/gh .aws .docker .mozilla .thunderbird \
                .config/chromium .config/google-chrome .config/BraveSoftware \
                .local/share/keyrings; do
        [[ -e "${home}/${item}" ]] && manual+=("${home#"${R}"}/${item}")
    done
done

# ----------------------------------------------------------------------------
# 3. Rede: redes salvas (Wi-Fi tem senha em texto), leases e regras por MAC
# ----------------------------------------------------------------------------
say "Limpando vestígios de rede"
remove "${R}/etc/NetworkManager/system-connections"/* \
       "${R}/var/lib/NetworkManager"/*.lease \
       "${R}/var/lib/NetworkManager"/*.leases \
       "${R}/var/lib/NetworkManager/secret_key" \
       "${R}/var/lib/NetworkManager/seen-bssids" \
       "${R}/var/lib/NetworkManager/timestamps" \
       "${R}/var/lib/dhcp"/*.leases \
       "${R}/var/lib/dhcpcd"/* \
       "${R}/etc/udev/rules.d/70-persistent-net.rules" \
       "${R}/etc/udev/rules.d/75-persistent-net-generator.rules"

# ----------------------------------------------------------------------------
# 4. APT
# ----------------------------------------------------------------------------
say "Limpando caches do APT (será preciso 'apt update' depois)"
if (( LIVE )); then
    act "apt-get clean" apt-get clean
fi
remove "${R}/var/cache/apt"/*.bin "${R}/var/cache/apt/archives"/*.deb \
       "${R}/var/lib/apt/lists"/*_*

# ----------------------------------------------------------------------------
# 5. Temporários, crash dumps e correio
# ----------------------------------------------------------------------------
say "Limpando temporários, crash dumps e correio"
self="$(readlink -f -- "$0" 2>/dev/null || true)"
for dir in "${R}/tmp" "${R}/var/tmp"; do
    for p in "${dir}"/*; do
        case "${p##*/}" in
            systemd-private-*|.X11-unix|.ICE-unix|.font-unix|.XIM-unix|.Test-unix) continue ;;
        esac
        [[ "$(readlink -f -- "${p}" 2>/dev/null)" == "${self}" ]] && continue
        remove "${p}"
    done
done
remove "${R}/var/crash"/* "${R}/var/lib/systemd/coredump"/* "${R}/var/mail"/* "${R}/var/spool/mail"/*

# ----------------------------------------------------------------------------
# 6. Logs e journal
# ----------------------------------------------------------------------------
say "Limpando logs e journal"
remove "${R}/var/log/journal"/*
remove "${R}/var/log"/*.gz "${R}/var/log"/*.xz "${R}/var/log"/*.[0-9] \
       "${R}/var/log"/*.old "${R}/var/log"/*-[0-9]*
# o que sobra em /var/log (inclusive subpastas) é esvaziado, mantendo os arquivos
while IFS= read -r -d '' f; do
    case "${f}" in   # já removidos acima (importa no --dry-run)
        */var/log/journal/*|*.gz|*.xz|*.old|*.[0-9]|*-[0-9]*) continue ;;
    esac
    wipe "${f}"
done < <(find "${R}/var/log" -type f -size +0 -print0 2>/dev/null)

# ----------------------------------------------------------------------------
# 7. Chaves de host do SSH (regeneradas no primeiro boot)
# ----------------------------------------------------------------------------
say "Chaves de host do SSH"
if [[ -x "${R}/usr/sbin/sshd" || -d "${R}/etc/ssh" ]]; then
    remove "${R}/etc/ssh"/ssh_host_*
    unit="${R}/etc/systemd/system/fatech-regen-ssh-hostkeys.service"
    if (( DRY )); then
        note "[dry-run] instalar e habilitar fatech-regen-ssh-hostkeys.service"
    else
        install -d -m 0755 "${R}/etc/systemd/system/multi-user.target.wants"
        cat > "${unit}" <<'UNIT'
[Unit]
Description=Regenerar chaves de host do SSH (FaTech)
Before=ssh.service sshd.service
ConditionPathExists=!/etc/ssh/ssh_host_ed25519_key

[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A

[Install]
WantedBy=multi-user.target
UNIT
        chmod 0644 "${unit}"
        ln -sf /etc/systemd/system/fatech-regen-ssh-hostkeys.service \
               "${R}/etc/systemd/system/multi-user.target.wants/fatech-regen-ssh-hostkeys.service"
    fi
    note "chaves novas serão geradas no primeiro boot"
else
    note "openssh-server não instalado; nada a fazer"
fi

# ----------------------------------------------------------------------------
# 8. Identidade da máquina (machine-id e estado único do systemd)
# ----------------------------------------------------------------------------
say "machine-id e estado único do systemd"
wipe "${R}/etc/machine-id"
remove "${R}/var/lib/dbus/machine-id" \
       "${R}/var/lib/systemd/random-seed" \
       "${R}/var/lib/systemd/credential.secret"
if [[ -e "${R}/etc/machine-id" ]]; then
    if (( DRY )); then
        note "[dry-run] link /var/lib/dbus/machine-id -> /etc/machine-id"
    else
        install -d -m 0755 "${R}/var/lib/dbus"
        ln -sf /etc/machine-id "${R}/var/lib/dbus/machine-id"
    fi
fi
note "um machine-id novo será gerado no primeiro boot"

# ----------------------------------------------------------------------------
# 9. Zerar swap e espaço livre (deixa o .ova bem menor ao comprimir)
# ----------------------------------------------------------------------------
if (( LIVE && ZERO )); then
    say "Zerando swap e espaço livre (pode demorar)"

    while read -r name type _; do
        [[ -n "${name}" && "${name}" != /dev/zram* ]] || continue
        uuid="$(blkid -s UUID  -o value "${name}" 2>/dev/null || true)"
        label="$(blkid -s LABEL -o value "${name}" 2>/dev/null || true)"
        if (( DRY )); then
            note "[dry-run] zerar e recriar swap ${name} (UUID preservado)"
            continue
        fi
        swapoff "${name}"
        if [[ "${type}" == file ]]; then
            size="$(stat -c %s "${name}")"
            dd if=/dev/zero of="${name}" bs=1M count=$((size / 1048576)) conv=notrunc status=none || true
            chmod 600 "${name}"
        else
            dd if=/dev/zero of="${name}" bs=1M status=none 2>/dev/null || true
        fi
        mkswap ${uuid:+-U "${uuid}"} ${label:+-L "${label}"} "${name}" >/dev/null
        swapon "${name}" || true
        note "swap ${name} zerada"
    done < <(swapon --noheadings --raw --show=NAME,TYPE 2>/dev/null || true)

    act "fstrim -av" fstrim -av || true

    while read -r mnt; do
        fill="${mnt%/}/.fatech-zero.fill"
        if (( DRY )); then
            note "[dry-run] preencher com zeros e apagar ${fill}"
            continue
        fi
        trap 'rm -f "${fill}"' EXIT INT TERM
        note "zerando espaço livre em ${mnt}"
        dd if=/dev/zero of="${fill}" bs=1M conv=fsync status=none 2>/dev/null || true   # termina com "sem espaço"
        sync
        rm -f "${fill}"
        trap - EXIT INT TERM
    done < <(findmnt -rn -t ext4,ext3,xfs,btrfs -o TARGET 2>/dev/null || true)
elif (( LIVE )); then
    say "Pulando zeragem de swap/espaço livre (--no-zero)"
fi

# ----------------------------------------------------------------------------
# Resumo
# ----------------------------------------------------------------------------
say "Resumo"
note "itens removidos: ${removed} | arquivos esvaziados: ${truncated}"
if (( ${#manual[@]} )); then
    echo
    warn "revise MANUALMENTE (podem conter dados pessoais ou senhas):"
    printf '      %s\n' "${manual[@]}" >&2
fi
echo
note "Lembretes que o script não resolve:"
note " - senhas e contas de usuário (troque/ documente as senhas padrão da imagem)"
note " - hostname, se o da imagem não for o desejado"
note " - authorized_keys foram apagadas: não haverá login SSH por chave na VM importada"

# ----------------------------------------------------------------------------
# Desligar
# ----------------------------------------------------------------------------
if (( LIVE && POWEROFF && ! DRY )); then
    say "Desligando. Depois disso, exporte para .ova SEM ligar a VM de novo."
    sync
    # -f: encerra sem rodar o desligamento normal dos serviços, então nenhum shell
    # reescreve histórico e o journald não recria logs; os discos são desmontados.
    exec systemctl poweroff -f
elif (( LIVE && ! DRY )); then
    echo
    note "Pronto. Desligue agora SEM abrir novas sessões (ex.: 'sync; systemctl poweroff -f')"
    note "e exporte para .ova. Ligar a VM de novo recria histórico, logs e machine-id."
fi
