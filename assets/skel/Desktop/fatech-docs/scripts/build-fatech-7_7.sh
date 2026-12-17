#!/usr/bin/env bash
#
# build-fatech-7_7.sh — gera uma ISO live (BIOS + UEFI) baseada em Debian,
# usando debootstrap + SquashFS + GRUB.
#
# SPDX-License-Identifier: MIT
#
# Origem: rascunho gerado por IA (Gemini), reformado com ajuda do Claude
# (Anthropic) e reformado/refinado com ajuda do ChatGPT (GPT-6).
# Revise tudo antes de confiar: use apenas em VM ou em um host de build dedicado.
#
# Versão simples:
#   - usa o kernel do próprio Debian (pacote linux-image-<arch>);
#   - o branding (os-release, issue, issue.net) é aplicado com dpkg-divert,
#     então as atualizações do apt não sobrescrevem os arquivos;
#   - cria o usuário da sessão live (padrão: fatech / fatech) com o shell fish
#     (o root continua com o bash);
#   - procura recursos visuais opcionais em assets/, separados por finalidade;
#     o script NÃO cria esses diretórios: o mantenedor deve prepará-los;
#   - aceita pacotes .deb locais opcionais em debfiles/.
#
# Estrutura opcional esperada (o script apenas procura; não cria):
#   assets/wallpapers/         wallpapers XFCE (.png/.jpg/.jpeg/.svg)
#   assets/grub/               iso.png (GRUB da ISO), installed.png (GRUB instalado)
#   assets/lightdm/            fundo LightDM (.png/.jpg/.jpeg; primeiro arquivo)
#   assets/calamares/branding/ conteúdo de branding do Calamares
#   assets/branding/           recursos gerais em /usr/share/pixmaps/fatech/
#   assets/skel/               arquivos copiados para /etc/skel (documentação, dotfiles)
#   debfiles/                  pacotes .deb locais
#
# Requisitos: host Debian (ou derivado), executado como root.
#
# Uso:
#   sudo ./build-fatech-7_7.sh
#   sudo DEBIAN_RELEASE=trixie DISTRO_VERSION=1.0.0-rc-2 RELEASE_NAME=rc2 ./build-fatech-7_7.sh
#
set -Eeuo pipefail
trap 'echo "ERRO: falha na linha ${LINENO} (comando: ${BASH_COMMAND})" >&2' ERR

# ==============================================================================
# CONFIGURAÇÕES (todas podem ser sobrescritas por variável de ambiente)
# ==============================================================================
DISTRO_NAME="${DISTRO_NAME:-FaTech}"      # nome de exibição (sem aspas, $, \ ou crase)
DISTRO_ID="${DISTRO_ID:-fatech}"           # minúsculas/números/hífen: hostname e nome da ISO
DISTRO_VERSION="${DISTRO_VERSION:-1.0.0}"
DEBIAN_VERSION="${DEBIAN_VERSION:-13}"       # número da versão-base (Trixie = 13)
RELEASE_NAME="${RELEASE_NAME:-rc2}"      # nome de personagem folclórico; substitua quando necessário
DISTRO_URL="${DISTRO_URL:-}"              # opcional: página do projeto (vai para o os-release)
DEBIAN_RELEASE="${DEBIAN_RELEASE:-trixie}"
ARCH="${ARCH:-amd64}"

# ATENÇÃO: "debian.org" é o site, não um espelho de pacotes.
MIRROR="${MIRROR:-http://deb.debian.org/debian}"
SECURITY_MIRROR="${SECURITY_MIRROR:-http://deb.debian.org/debian-security}"
COMPONENTS="${COMPONENTS:-main contrib non-free non-free-firmware}"

# Parâmetros do live-config (idioma, teclado, fuso, usuário do live)
LIVE_LOCALE="${LIVE_LOCALE:-pt_BR.UTF-8}"
LIVE_KEYBOARD="${LIVE_KEYBOARD:-br}"
LIVE_TIMEZONE="${LIVE_TIMEZONE:-America/Sao_Paulo}"
LIVE_USER="${LIVE_USER:-fatech}"
LIVE_PASSWORD="${LIVE_PASSWORD:-fatech}"   # senha PÚBLICA: serve só para a sessão live em VM

# Pacotes (listas separadas por espaço)
LIVE_PACKAGES="live-boot live-config"
# Base: instalador e módulos do GRUB (BIOS e UEFI).
BASE_PACKAGES="calamares grub-common grub-pc-bin grub-efi-amd64-bin efibootmgr squashfs-tools rsync"
DESKTOP_PACKAGES="xorg xfce4 xfce4-goodies lightdm lightdm-gtk-greeter network-manager network-manager-gnome"
# FaTech: ferramentas e configurações adicionais. Com --no-install-recommends,
# itens como ca-certificates e locales precisam ser pedidos explicitamente.
FATECH_PACKAGES="sudo vim curl wget ca-certificates locales keyboard-configuration console-setup fish"

# Diretórios e saída
BASE_DIR="$(pwd)"
ASSETS_DIR="${ASSETS_DIR:-${BASE_DIR}/assets}"       # recursos visuais opcionais
WALLPAPERS_DIR="${ASSETS_DIR}/wallpapers"
GRUB_ASSETS_DIR="${ASSETS_DIR}/grub"
LIGHTDM_ASSETS_DIR="${ASSETS_DIR}/lightdm"
CALAMARES_ASSETS_DIR="${ASSETS_DIR}/calamares"
CALAMARES_BRANDING_DIR="${CALAMARES_ASSETS_DIR}/branding"
BRANDING_ASSETS_DIR="${ASSETS_DIR}/branding"
SKEL_ASSETS_DIR="${ASSETS_DIR}/skel"
DEBFILES_DIR="${DEBFILES_DIR:-${BASE_DIR}/debfiles}" # pacotes .deb locais opcionais
WORK_DIR="${BASE_DIR}/work"
CHROOT_DIR="${WORK_DIR}/chroot"
ISO_DIR="${WORK_DIR}/iso"
CACHE_DIR="${BASE_DIR}/cache"                    # cache do debootstrap (acelera rebuilds)
OUTPUT_ISO="${BASE_DIR}/${DISTRO_ID}-${DISTRO_VERSION}_deb${DEBIAN_VERSION}_${RELEASE_NAME}.iso"
LOG_FILE="${BASE_DIR}/build-${DISTRO_ID}.log"
MIN_FREE_GB="${MIN_FREE_GB:-10}"
SQUASHFS_COMP="${SQUASHFS_COMP:-xz}"             # xz = menor; zstd = bem mais rápido para testes

# ==============================================================================
# FUNÇÕES AUXILIARES
# ==============================================================================
say()  { printf '\n>>> %s\n' "$*"; }
warn() { printf 'AVISO: %s\n' "$*" >&2; }
die()  { printf 'ERRO: %s\n' "$*" >&2; exit 1; }

# Lista os pontos de montagem abaixo de um diretório, do mais profundo ao mais raso.
mounts_under() {
    findmnt -rn -o TARGET | awk -v p="${1%/}/" 'index($0, p) == 1' | sort -r
}

umount_chroot() {
    local m
    while read -r m; do
        [[ -n "$m" ]] || continue
        umount "$m" 2>/dev/null || umount -l "$m" 2>/dev/null || true
    done < <(mounts_under "${CHROOT_DIR}")
}

# Remove o diretório de trabalho SEM nunca atravessar um bind mount.
# (rm -rf sobre um /dev montado dentro do chroot apagaria os dispositivos do host.)
safe_clean_workdir() {
    [[ -n "${WORK_DIR}" && "${WORK_DIR}" == "${BASE_DIR}/work" ]] || die "WORK_DIR inesperado: '${WORK_DIR}'"
    umount_chroot
    if [[ -n "$(mounts_under "${WORK_DIR}")" ]]; then
        die "ainda existem sistemas montados em ${WORK_DIR}; desmonte-os manualmente antes de continuar."
    fi
    rm -rf --one-file-system "${WORK_DIR}"
}

cleanup() {
    local rc=$?
    umount_chroot
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# ==============================================================================
# VERIFICAÇÕES INICIAIS
# ==============================================================================
[[ $EUID -eq 0 ]] || die "execute como root (sudo ./build-fatech-7_7.sh)."
[[ -r /etc/debian_version ]] || die "o host precisa ser Debian ou derivado (o script usa apt-get e debootstrap)."
[[ "${ARCH}" == "amd64" ]] || die "este script só monta GRUB para amd64 (ARCH='${ARCH}')."
[[ "${DISTRO_ID}" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "DISTRO_ID inválido: use minúsculas, números e hífen."
[[ "${DEBIAN_VERSION}" =~ ^[0-9]+$ ]] || die "DEBIAN_VERSION inválida: use apenas números."
[[ "${RELEASE_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "RELEASE_NAME inválido: use minúsculas, números e hífen."
[[ "${DISTRO_NAME}" != *[\"\$\`\\]* ]] || die 'DISTRO_NAME não pode conter aspas, $, crase ou barra invertida.'
[[ "${DISTRO_VERSION}" =~ ^[A-Za-z0-9][A-Za-z0-9._+~-]*$ ]] || die "DISTRO_VERSION inválida: use letras, números e . _ + ~ -"
[[ -z "${DISTRO_URL}" || "${DISTRO_URL}" == http*://* ]] || die "DISTRO_URL deve começar com http:// ou https://"
[[ "${DISTRO_URL}" != *[[:space:]\"\$\`\\]* ]] || die 'DISTRO_URL não pode conter espaços, aspas, $, crase ou barra invertida.'
[[ "${LIVE_USER}" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "LIVE_USER inválido: use minúsculas, números, _ e -."
[[ -n "${LIVE_PASSWORD}" ]] || die "LIVE_PASSWORD não pode ser vazio."

# Registra tudo em arquivo (útil para diagnosticar falhas)
exec > >(tee -a "${LOG_FILE}") 2>&1
say "Log em ${LOG_FILE}"

avail_kb="$(df --output=avail -k "${BASE_DIR}" | tail -n1 | tr -d ' ')"
if (( avail_kb < MIN_FREE_GB * 1024 * 1024 )); then
    die "pouco espaço livre em ${BASE_DIR}: $((avail_kb / 1024 / 1024)) GB (mínimo ${MIN_FREE_GB} GB)."
fi

# Os diretórios de recursos são responsabilidade do mantenedor. O script
# apenas os procura; não cria assets/, seus subdiretórios nem debfiles/.
say "Verificando diretórios opcionais do mantenedor..."
for asset_dir in "${WALLPAPERS_DIR}" "${GRUB_ASSETS_DIR}" \
                 "${LIGHTDM_ASSETS_DIR}" "${CALAMARES_BRANDING_DIR}" \
                 "${BRANDING_ASSETS_DIR}" "${SKEL_ASSETS_DIR}"; do
    if [[ -d "${asset_dir}" ]]; then
        echo "    encontrado: ${asset_dir}"
    else
        echo "    ausente: ${asset_dir} (etapa correspondente será ignorada)"
    fi
done
if [[ -d "${DEBFILES_DIR}" ]]; then
    echo "    encontrado: ${DEBFILES_DIR}"
else
    echo "    ausente: ${DEBFILES_DIR} (pacotes .deb locais serão ignorados)"
fi

# ==============================================================================
# 1. DEPENDÊNCIAS DO HOST E PREPARAÇÃO
# ==============================================================================
say "1/8 Instalando dependências no host..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq debootstrap squashfs-tools xorriso mtools \
    grub-common grub-pc-bin grub-efi-amd64-bin debian-archive-keyring

say "2/8 Preparando diretórios de trabalho..."
safe_clean_workdir
mkdir -p "${CHROOT_DIR}" "${ISO_DIR}/live" "${ISO_DIR}/boot/grub" "${CACHE_DIR}"

# ==============================================================================
# 2. DEBOOTSTRAP
# ==============================================================================
say "3/8 Executando debootstrap (${DEBIAN_RELEASE}, ${ARCH})..."
debootstrap --arch="${ARCH}" --cache-dir="${CACHE_DIR}" --include=ca-certificates \
    "${DEBIAN_RELEASE}" "${CHROOT_DIR}" "${MIRROR}"

# ------------------------------------------------------------------------------
# Pacotes .deb próprios (opcionais): copia apenas arquivos .deb diretamente
# encontrados em debfiles/ para instalação posterior dentro do chroot.
# ------------------------------------------------------------------------------
say "Verificando pacotes .deb locais..."
shopt -s nullglob
local_debs=("${DEBFILES_DIR}"/*.deb)
shopt -u nullglob
if [[ -d "${DEBFILES_DIR}" && ${#local_debs[@]} -gt 0 ]]; then
    install -d -m 0755 "${CHROOT_DIR}/tmp/debfiles"
    install -m 0644 "${local_debs[@]}" "${CHROOT_DIR}/tmp/debfiles/"
    echo "    ${#local_debs[@]} pacote(s) .deb encontrado(s) em ${DEBFILES_DIR}/"
else
    echo "    nenhum pacote .deb encontrado em ${DEBFILES_DIR}/; instalação local ignorada"
fi

# ------------------------------------------------------------------------------
# Recursos visuais opcionais. Cada origem tem uma finalidade explícita.
# Os diretórios de origem são criados/preenchidos pelo mantenedor, nunca aqui.
# ------------------------------------------------------------------------------
say "Instalando recursos visuais opcionais..."

WALLPAPER_DEFAULT=""
LOGIN_BG=""
GRUB_BG=""
ISO_GFX=""
BG_DIR="${CHROOT_DIR}/usr/share/backgrounds/fatech"

# Wallpapers: todos os arquivos compatíveis ficam disponíveis no XFCE.
install_wallpapers() {
    local files=() f base
    [[ -d "${WALLPAPERS_DIR}" ]] || { echo "    wallpapers: diretório ausente; ignorado"; return 0; }
    shopt -s nullglob nocaseglob
    files=("${WALLPAPERS_DIR}"/*.{png,jpg,jpeg,svg})
    shopt -u nullglob nocaseglob
    (( ${#files[@]} )) || { echo "    wallpapers: diretório vazio/sem formatos aceitos; ignorado"; return 0; }

    install -d -m 0755 "${BG_DIR}"
    install -m 0644 "${files[@]}" "${BG_DIR}/"
    for f in "${files[@]}"; do
        base="${f##*/}"
        if [[ "${base,,}" == padrao.* && "${base}" =~ ^[A-Za-z0-9._-]+$ ]]; then
            WALLPAPER_DEFAULT="${base}"
            break
        fi
    done
    if [[ -z "${WALLPAPER_DEFAULT}" ]]; then
        base="${files[0]##*/}"
        if [[ "${base}" =~ ^[A-Za-z0-9._-]+$ ]]; then
            WALLPAPER_DEFAULT="${base}"
        else
            warn "nome de wallpaper inválido (${base}); nenhum será definido como padrão."
        fi
    fi
    echo "    wallpapers: ${#files[@]} arquivo(s); padrão: ${WALLPAPER_DEFAULT:-não definido}"
}

# LightDM: utiliza o primeiro arquivo encontrado como fundo do greeter.
install_lightdm_background() {
    local files=() ext
    [[ -d "${LIGHTDM_ASSETS_DIR}" ]] || { echo "    LightDM: diretório ausente; ignorado"; return 0; }
    shopt -s nullglob nocaseglob
    files=("${LIGHTDM_ASSETS_DIR}"/*.{png,jpg,jpeg})
    shopt -u nullglob nocaseglob
    (( ${#files[@]} )) || { echo "    LightDM: nenhum PNG/JPG/JPEG; ignorado"; return 0; }
    ext="${files[0]##*.}"; ext="${ext,,}"
    install -d -m 0755 "${BG_DIR}"
    install -m 0644 "${files[0]}" "${BG_DIR}/login.${ext}"
    LOGIN_BG="login.${ext}"
    echo "    LightDM: ${files[0]##*/}"
}

# GRUB do sistema instalado e GRUB do menu da ISO usam arquivos distintos.
install_grub_backgrounds() {
    # Para o GRUB instalado, aceitamos installed.png (nome recomendado) ou
    # grub.png (nome alternativo). O arquivo é copiado para dentro do sistema.
    local installed_bg=""
    if [[ -f "${GRUB_ASSETS_DIR}/installed.png" ]]; then
        installed_bg="${GRUB_ASSETS_DIR}/installed.png"
    elif [[ -f "${GRUB_ASSETS_DIR}/grub.png" ]]; then
        installed_bg="${GRUB_ASSETS_DIR}/grub.png"
    fi

    if [[ -n "${installed_bg}" ]]; then
        install -d -m 0755 "${BG_DIR}"
        install -m 0644 "${installed_bg}" "${BG_DIR}/grub.png"
        GRUB_BG="grub.png"
        echo "    GRUB instalado: ${installed_bg##*/} -> /usr/share/backgrounds/fatech/grub.png"
    else
        echo "    GRUB instalado: assets/grub/installed.png (ou grub.png) ausente; ignorado"
    fi

    if [[ -f "${GRUB_ASSETS_DIR}/iso.png" ]]; then
        install -m 0644 "${GRUB_ASSETS_DIR}/iso.png" "${ISO_DIR}/boot/grub/fatech.png"
        # As quebras de linha são reais; GRUB precisa receber cada comando
        # em sua própria linha, não uma sequência literal de caracteres \n.
        ISO_GFX=$'insmod all_video\ninsmod gfxterm\ninsmod png\nset gfxmode=auto\nterminal_output gfxterm\nbackground_image /boot/grub/fatech.png\n'
        echo "    GRUB da ISO: iso.png -> /boot/grub/fatech.png"
    else
        echo "    GRUB da ISO: assets/grub/iso.png ausente; ignorado"
    fi
}

# Branding geral: disponibiliza os arquivos em um local próprio do FaTech.
install_general_branding() {
    [[ -d "${BRANDING_ASSETS_DIR}" ]] || { echo "    branding geral: diretório ausente; ignorado"; return 0; }
    local files=()
    shopt -s dotglob nullglob
    files=("${BRANDING_ASSETS_DIR}"/*)
    shopt -u dotglob nullglob
    (( ${#files[@]} )) || { echo "    branding geral: diretório vazio; ignorado"; return 0; }
    install -d -m 0755 "${CHROOT_DIR}/usr/share/pixmaps/fatech"
    cp -a "${files[@]}" "${CHROOT_DIR}/usr/share/pixmaps/fatech/"
    echo "    branding geral: ${#files[@]} item(ns) em /usr/share/pixmaps/fatech/"
}

# Atualiza um campo "chave: valor" do branding.desc, preservando a indentação e
# o alinhamento da linha original. O valor vai entre aspas duplas (YAML) e é
# passado por ENVIRON, então &, / ou | no valor não causam problema.
set_branding_field() {
    local file="$1" key="$2" value="$3" tmp
    if ! grep -Eq "^[[:space:]]*${key}:" "${file}"; then
        warn "branding.desc: campo '${key}' não encontrado; mantido como está"
        return 0
    fi
    tmp="$(mktemp)"
    BRANDING_VALUE="\"${value}\"" awk -v key="${key}" '
        !done && match($0, "^[[:space:]]*" key ":[[:space:]]*") {
            print substr($0, 1, RLENGTH) ENVIRON["BRANDING_VALUE"]
            done = 1
            next
        }
        { print }
    ' "${file}" > "${tmp}"
    cat "${tmp}" > "${file}"     # preserva dono e permissões do arquivo
    rm -f "${tmp}"
}

# Sincroniza o branding.desc (cópia temporária; o original em assets/ não muda)
# com as variáveis do início do script. Só mexe nos campos de texto: imagens,
# slideshow e demais campos continuam como o mantenedor definiu.
patch_calamares_branding_desc() {
    local desc="$1"
    local url="${DISTRO_URL:-https://www.debian.org/}"   # Debian-like: sem URL, usa a do Debian
    if [[ ! -f "${desc}" ]]; then
        warn "assets/calamares/branding/branding.desc ausente; nome e versão do instalador não foram atualizados"
        return 0
    fi
    set_branding_field "${desc}" componentName        "${DISTRO_ID}"
    set_branding_field "${desc}" productName          "${DISTRO_NAME}"
    set_branding_field "${desc}" shortProductName     "${DISTRO_NAME}"
    set_branding_field "${desc}" version              "${DISTRO_VERSION}"
    set_branding_field "${desc}" shortVersion         "${DISTRO_VERSION}"
    set_branding_field "${desc}" versionedName        "${DISTRO_NAME} ${DISTRO_VERSION} (${RELEASE_NAME^})"
    set_branding_field "${desc}" shortVersionedName   "${DISTRO_NAME} ${DISTRO_VERSION}"
    set_branding_field "${desc}" bootloaderEntryName  "${DISTRO_NAME}"
    set_branding_field "${desc}" productUrl           "${url}"
    echo "    Calamares: branding.desc sincronizado (${DISTRO_NAME} ${DISTRO_VERSION}, ${RELEASE_NAME^})"
}

# Branding do Calamares: apenas prepara os arquivos em uma área temporária.
# A instalação/configuração é feita dentro do chroot depois de instalar o pacote.
install_calamares_branding() {
    [[ -d "${CALAMARES_BRANDING_DIR}" ]] || { echo "    Calamares: assets/calamares/branding/ ausente; ignorado"; return 0; }
    local files=()
    shopt -s dotglob nullglob
    files=("${CALAMARES_BRANDING_DIR}"/*)
    shopt -u dotglob nullglob
    (( ${#files[@]} )) || { echo "    Calamares: diretório vazio; ignorado"; return 0; }
    install -d -m 0755 "${CHROOT_DIR}/tmp/fatech-calamares-branding"
    cp -a "${files[@]}" "${CHROOT_DIR}/tmp/fatech-calamares-branding/"
    echo "    Calamares: ${#files[@]} item(ns) preparados para instalação no chroot"
    patch_calamares_branding_desc "${CHROOT_DIR}/tmp/fatech-calamares-branding/branding.desc"
}

# /etc/skel: tudo que estiver em assets/skel/ é copiado, com a mesma estrutura,
# para o /etc/skel do chroot. Isso acontece ANTES de o usuário live ser criado
# (useradd -m copia o skel) e o Calamares também usa o skel nos usuários que cria.
install_skel_files() {
    [[ -d "${SKEL_ASSETS_DIR}" ]] || { echo "    skel: assets/skel/ ausente; ignorado"; return 0; }
    local files=()
    shopt -s dotglob nullglob
    files=("${SKEL_ASSETS_DIR}"/*)
    shopt -u dotglob nullglob
    (( ${#files[@]} )) || { echo "    skel: diretório vazio; ignorado"; return 0; }
    install -d -m 0755 "${CHROOT_DIR}/etc/skel"
    cp -a --no-preserve=ownership "${files[@]}" "${CHROOT_DIR}/etc/skel/"
    echo "    skel: ${#files[@]} item(ns) copiados para /etc/skel"
}

install_wallpapers
install_lightdm_background
install_grub_backgrounds
install_general_branding
install_calamares_branding
install_skel_files

# ==============================================================================
# 3. CONFIGURAÇÃO DENTRO DO CHROOT
# ==============================================================================
say "4/8 Montando sistemas virtuais e configurando o chroot..."
# make-rslave impede que desmontagens dentro do chroot se propaguem para o host.
mount --bind /dev "${CHROOT_DIR}/dev"
mount --make-rslave "${CHROOT_DIR}/dev"
mount --bind /dev/pts "${CHROOT_DIR}/dev/pts"
mount --make-rslave "${CHROOT_DIR}/dev/pts"
mount -t proc proc "${CHROOT_DIR}/proc"
mount -t sysfs sysfs "${CHROOT_DIR}/sys"
# tmpfs no lugar do bind do /run do host: assim o systemctl dentro do chroot
# não enxerga (nem tenta controlar) o systemd do host.
mount -t tmpfs tmpfs "${CHROOT_DIR}/run"

# Heredoc entre aspas: nada é expandido aqui; as variáveis chegam por env.
cat > "${CHROOT_DIR}/tmp/configure_chroot.sh" <<'CHROOT_EOF'
#!/usr/bin/env bash
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive LC_ALL=C HOME=/root
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
shopt -s nullglob

# Prepara um arquivo para ser substituído por uma versão própria. O dpkg-divert
# move o original para <arquivo>.debian e faz o dpkg instalar, em futuras
# atualizações do pacote dono, a versão do Debian nesse novo caminho. Assim o
# nosso arquivo nunca é sobrescrito pelo apt.
divert_file() {
    local target="$1"
    mkdir -p "$(dirname "$target")"
    if [[ -z "$(dpkg-divert --listpackage "$target")" ]]; then
        dpkg-divert --local --rename --divert "${target}.debian" --add "$target"
    fi
}

# Impede que serviços tentem iniciar dentro do chroot
cat > /usr/sbin/policy-rc.d <<'EOF_POLICY'
#!/bin/sh
exit 101
EOF_POLICY
chmod 0755 /usr/sbin/policy-rc.d

# Repositórios (no trixie o debootstrap pode criar debian.sources; removemos)
rm -f /etc/apt/sources.list.d/debian.sources
cat > /etc/apt/sources.list <<EOF_SRC
deb ${MIRROR} ${DEBIAN_RELEASE} ${COMPONENTS}
deb ${MIRROR} ${DEBIAN_RELEASE}-updates ${COMPONENTS}
deb ${SECURITY_MIRROR} ${DEBIAN_RELEASE}-security ${COMPONENTS}
EOF_SRC

apt-get update

echo ">>> [chroot] Ferramentas live..."
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends ${LIVE_PACKAGES}

echo ">>> [chroot] Kernel do Debian (linux-image-${ARCH})..."
apt-get install -y "linux-image-${ARCH}"

echo ">>> [chroot] Pacotes da base (instalador)..."
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends ${BASE_PACKAGES}

# Branding próprio do Calamares: os pacotes já foram instalados, portanto
# settings.conf e a estrutura de /etc/calamares já podem existir.
if [[ -d /tmp/fatech-calamares-branding ]]; then
    install -d -m 0755 "/etc/calamares/branding/${DISTRO_ID}"
    cp -a /tmp/fatech-calamares-branding/. "/etc/calamares/branding/${DISTRO_ID}/"
    if [[ -f /etc/calamares/settings.conf ]] \
       && grep -Eq '^[[:space:]]*branding:' /etc/calamares/settings.conf; then
        sed -i -E "s|^[[:space:]]*branding:.*|branding: ${DISTRO_ID}|" /etc/calamares/settings.conf
        echo ">>> [chroot] Branding do Calamares instalado e selecionado (${DISTRO_ID})."
    else
        echo "AVISO [chroot]: branding copiado, mas settings.conf não possui chave 'branding:'; seleção manual necessária." >&2
    fi
fi

echo ">>> [chroot] Desktop..."
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends ${DESKTOP_PACKAGES}

echo ">>> [chroot] Pacotes específicos do FaTech..."
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends ${FATECH_PACKAGES}

# Pacotes .deb fornecidos pelo mantenedor. Usamos apt-get install com os
# caminhos dos arquivos locais: assim o APT resolve dependências dos .deb
# junto com os pacotes dos repositórios, em vez de dpkg -i seguido de uma
# tentativa de reparo que poderia remover o pacote recém-desempacotado.
local_debs=(/tmp/debfiles/*.deb)
kernel_deb_found=false
if (( ${#local_debs[@]} )); then
    echo ">>> [chroot] ${#local_debs[@]} pacote(s) .deb local(is) encontrado(s):"
    for deb in "${local_debs[@]}"; do
        echo "    - ${deb##*/}"
        dpkg-deb -f "$deb" Package Version Architecture || {
            echo "ERRO [chroot]: arquivo .deb inválido: ${deb##*/}" >&2
            exit 1
        }
        if [[ "${deb##*/}" == linux-kernel*.deb ]]; then
            kernel_deb_found=true
        fi
    done

    echo ">>> [chroot] Instalando pacotes .deb locais e resolvendo dependências..."
    apt-get install -y --no-install-recommends "${local_debs[@]}"

    if [[ "${kernel_deb_found}" == true ]]; then
        echo ">>> [chroot] Pacote linux-kernel*.deb detectado; regenerando configuração do GRUB..."
        install -d -m 0755 /boot/grub
        grub-mkconfig -o /boot/grub/grub.cfg
    fi
else
    echo ">>> [chroot] Nenhum .deb local encontrado em /tmp/debfiles; etapa ignorada."
fi

echo ">>> [chroot] Usuário ${LIVE_USER}..."
# Só entram no -G os grupos que existem (o useradd falha se algum não existir).
grupos=()
for g in sudo audio video cdrom floppy dip plugdev netdev bluetooth scanner lpadmin; do
    if getent group "$g" >/dev/null; then grupos+=("$g"); fi
done
useradd -m -s /bin/bash -G "$(IFS=,; echo "${grupos[*]}")" "${LIVE_USER}"
echo "${LIVE_USER}:${LIVE_PASSWORD}" | chpasswd

# Shell: usuários comuns (UID >= 1000) usam o fish; o root continua com o bash.
if grep -qx /usr/bin/fish /etc/shells; then
    for u in $(awk -F: '$3>=1000 && $3<60000 {print $1}' /etc/passwd); do
        usermod -s /usr/bin/fish "$u"
    done
else
    echo "AVISO [chroot]: fish não está em /etc/shells; os usuários ficam com o bash." >&2
fi
usermod -s /bin/bash root

# Remove o usuário da sessão live no primeiro boot do sistema INSTALADO.
cat > /etc/systemd/system/fatech-remove-live-user.service <<EOF_SVC
[Unit]
Description=Remove o usuario da sessao live do sistema instalado
ConditionKernelCommandLine=!boot=live
ConditionPathExists=/home/${LIVE_USER}
Before=display-manager.service

[Service]
Type=oneshot
ExecStart=/usr/sbin/userdel -r ${LIVE_USER}
ExecStartPost=/bin/systemctl disable fatech-remove-live-user.service

[Install]
WantedBy=multi-user.target
EOF_SVC
systemctl enable fatech-remove-live-user.service

# Define o fish como shell dos usuários comuns criados no instalador (primeiro boot
# do sistema instalado). Não depende do userShell do Calamares.
cat > /usr/local/sbin/fatech-set-fish-shell <<'EOF_SHELLSCRIPT'
#!/bin/sh
[ -x /usr/bin/fish ] || exit 0
awk -F: '$3>=1000 && $3<60000 && $7=="/bin/bash" {print $1}' /etc/passwd | while read -r u; do
    usermod -s /usr/bin/fish "$u"
done
EOF_SHELLSCRIPT
chmod 0755 /usr/local/sbin/fatech-set-fish-shell

cat > /etc/systemd/system/fatech-default-shell.service <<'EOF_SVC_SHELL'
[Unit]
Description=Define o fish como shell padrao dos usuarios criados no instalador
ConditionKernelCommandLine=!boot=live
ConditionPathExists=!/var/lib/fatech/default-shell-done
Before=display-manager.service
After=local-fs.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/fatech-set-fish-shell
ExecStartPost=/bin/mkdir -p /var/lib/fatech
ExecStartPost=/bin/touch /var/lib/fatech/default-shell-done

[Install]
WantedBy=multi-user.target
EOF_SVC_SHELL
systemctl enable fatech-default-shell.service

# Shell padrão do fish para contas criadas depois com o adduser (opcional)
if [[ -f /etc/adduser.conf ]] && grep -qx /usr/bin/fish /etc/shells; then
    divert_file /etc/adduser.conf
    cp /etc/adduser.conf.debian /etc/adduser.conf
    sed -i -E 's|^#?DSHELL=.*|DSHELL=/usr/bin/fish|' /etc/adduser.conf
fi

# Atalho do instalador na Área de Trabalho do usuário da live
installer_desktop=/usr/share/applications/calamares-install-debian.desktop
if [[ ! -f "${installer_desktop}" ]]; then
    installer_desktop="$(grep -l -E '^Exec=.*calamares' /usr/share/applications/*.desktop 2>/dev/null | head -n1 || true)"
fi
if [[ -n "${installer_desktop}" && -f "${installer_desktop}" ]]; then
    install -d -o "${LIVE_USER}" -g "${LIVE_USER}" -m 0755 "/home/${LIVE_USER}/Desktop"
    install -o "${LIVE_USER}" -g "${LIVE_USER}" -m 0755 "${installer_desktop}" \
        "/home/${LIVE_USER}/Desktop/instalar-${DISTRO_ID}.desktop"
    sed -i -E "/^(Name|Comment)(\[[^]]+\])?=/ s/Debian/${DISTRO_NAME}/g" \
        "/home/${LIVE_USER}/Desktop/instalar-${DISTRO_ID}.desktop"
else
    echo "AVISO [chroot]: atalho do instalador não encontrado em /usr/share/applications." >&2
fi

# Remove a cópia duplicada do atalho que o Calamares cria na Área de Trabalho da live.
cat > /usr/local/bin/fatech-clean-desktop <<'EOF_CLEAN'
#!/bin/sh
for i in 1 2 3 4 5; do
    rm -f "$HOME/Desktop/calamares-install-debian.desktop"
    sleep 2
done
EOF_CLEAN
chmod 0755 /usr/local/bin/fatech-clean-desktop

cat > /etc/xdg/autostart/fatech-clean-desktop.desktop <<'EOF_AUTO'
[Desktop Entry]
Type=Application
Name=FaTech: limpa atalho duplicado
Exec=/usr/local/bin/fatech-clean-desktop
NoDisplay=true
EOF_AUTO

echo ">>> [chroot] Branding (dpkg-divert)..."

# /etc/os-release costuma ser um link para /usr/lib/os-release; desviamos o
# arquivo real, e o link continua apontando para o nosso.
os_release="$(readlink -f /etc/os-release)"
divert_file "${os_release}"
cat > "${os_release}" <<EOF_OSREL
PRETTY_NAME="${DISTRO_NAME} ${DISTRO_VERSION}"
NAME="${DISTRO_NAME}"
VERSION_ID="${DISTRO_VERSION}"
VERSION="${DISTRO_VERSION} (${DEBIAN_RELEASE})"
VERSION_CODENAME=${DEBIAN_RELEASE}
ID=${DISTRO_ID}
ID_LIKE=debian
EOF_OSREL
if [[ -n "${DISTRO_URL}" ]]; then
    echo "HOME_URL=\"${DISTRO_URL}\"" >> "${os_release}"
fi

# Mensagens de login (os "\n" e "\l" do issue são interpretados pelo getty)
divert_file /etc/issue
cat > /etc/issue <<EOF_ISSUE
${DISTRO_NAME} ${DISTRO_VERSION} \\n \\l

EOF_ISSUE

divert_file /etc/issue.net
echo "${DISTRO_NAME} ${DISTRO_VERSION}" > /etc/issue.net

# Wallpaper padrão do XFCE (só se houver imagem). Os nomes de monitor variam
# entre máquinas e VMs, então listamos os mais comuns; se nenhum casar, a
# imagem continua disponível no seletor de papel de parede.
if [[ -n "${WALLPAPER_DEFAULT}" ]]; then
    xfce_xml=/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml
    divert_file "${xfce_xml}"
    {
        echo '<?xml version="1.0" encoding="UTF-8"?>'
        echo '<channel name="xfce4-desktop" version="1.0">'
        echo '  <property name="backdrop" type="empty">'
        echo '    <property name="screen0" type="empty">'
        for mon in monitor0 monitor1 monitorVirtual-1 monitorVirtual1 monitorVGA-1 \
                   monitorLVDS-1 monitoreDP-1 monitorHDMI-1 monitorDP-1 monitorDVI-1; do
cat <<EOF_MON
      <property name="${mon}" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="5"/>
          <property name="last-image" type="string" value="/usr/share/backgrounds/fatech/${WALLPAPER_DEFAULT}"/>
        </property>
      </property>
EOF_MON
        done
        echo '    </property>'
        echo '  </property>'
        echo '</channel>'
    } > "${xfce_xml}"
fi

# Fundo da tela de login do LightDM (só se houver imagem)
if [[ -n "${LOGIN_BG}" ]]; then
    divert_file /etc/lightdm/lightdm-gtk-greeter.conf
    cat > /etc/lightdm/lightdm-gtk-greeter.conf <<EOF_GREETER
[greeter]
background=/usr/share/backgrounds/fatech/${LOGIN_BG}
EOF_GREETER
fi

# GRUB do sistema instalado: um drop-in em /etc/default/grub.d evita editar
# /etc/default/grub (que pertence ao pacote do GRUB).
mkdir -p /etc/default/grub.d
cat > /etc/default/grub.d/10-distro.cfg <<EOF_GRUB
GRUB_DISTRIBUTOR="${DISTRO_NAME}"
GRUB_CMDLINE_LINUX_DEFAULT="quiet"
EOF_GRUB
if [[ -n "${GRUB_BG}" ]]; then
    echo "GRUB_BACKGROUND=\"/usr/share/backgrounds/fatech/${GRUB_BG}\"" >> /etc/default/grub.d/10-distro.cfg
fi

# Força menu do GRUB com texto claro sobre fundo preto (o tema do Debian usa ciano/azul)
cat > /etc/grub.d/06_fatech_colors <<'EOF_GRUBCOLORS'
#!/bin/sh
cat <<'EOT'
set menu_color_normal=white/black
set menu_color_highlight=black/white
set color_normal=white/black
set color_highlight=black/white
EOT
EOF_GRUBCOLORS
chmod 0755 /etc/grub.d/06_fatech_colors

# Calamares: origem do sistema e limpeza dos pacotes live após a instalação
mkdir -p /etc/calamares/modules
divert_file /etc/calamares/modules/unpackfs.conf
divert_file /etc/calamares/modules/packages.conf
cat > /etc/calamares/modules/unpackfs.conf <<'EOF_UNPACK'
---
unpack:
    - source: "/run/live/medium/live/filesystem.squashfs"
      sourcefs: "squashfs"
      destination: ""
EOF_UNPACK

# try_remove ignora pacotes ausentes (remove falharia se algum não existir)
cat > /etc/calamares/modules/packages.conf <<'EOF_PKGS'
---
backend: apt
operations:
  - try_remove:
      - 'calamares'
      - 'calamares-settings-debian'
      - 'live-boot'
      - 'live-boot-initramfs-tools'
      - 'live-config'
      - 'live-config-systemd'
      - 'live-tools'
      - 'squashfs-tools'
EOF_PKGS

# O usuário da sessão live não deve ir para o sistema instalado (a senha é pública).
divert_file /etc/calamares/modules/removeuser.conf
cat > /etc/calamares/modules/removeuser.conf <<EOF_RMUSER
---
username: ${LIVE_USER}
EOF_RMUSER
if [[ -f /etc/calamares/settings.conf ]] && ! grep -q removeuser /etc/calamares/settings.conf; then
    echo "AVISO [chroot]: o módulo removeuser não consta no settings.conf do Calamares;" >&2
    echo "                o usuário ${LIVE_USER} (senha pública) ficará no sistema instalado." >&2
fi

# users.conf do Calamares: senhas sem exigência de complexidade (uso em VM) e
# fish como shell padrão dos usuários criados no instalador.
# As regras de senha existentes no arquivo do pacote são removidas e substituídas
# pelas nossas (o pacote do Debian já traz essas chaves, então só "acrescentar"
# quando elas não existem nunca chega a valer).
users_conf=/etc/calamares/modules/users.conf
if [[ -f "${users_conf}" ]]; then
    divert_file "${users_conf}"

    awk '
      /^passwordRequirements:/ { skip=1; next }
      skip && /^[[:space:]]+/ { next }
      { skip=0 }
      /^allowWeakPasswords(Default)?:/ { next }
      { print }
    ' "${users_conf}.debian" > "${users_conf}"
    cat >> "${users_conf}" <<'EOF_WEAK_PASSWORDS'

# FaTech: permite senhas simples em ambientes de laboratório.
allowWeakPasswords: true
allowWeakPasswordsDefault: true
passwordRequirements:
    minLength: -1
    maxLength: -1
    libpwquality:
        - dictcheck=0
        - minlen=0
        - minclass=0
EOF_WEAK_PASSWORDS
    echo ">>> [chroot] users.conf: política de senhas fracas habilitada."

    if grep -qx /usr/bin/fish /etc/shells; then
        sed -i -E '/^[#[:space:]]*userShell:/d' "${users_conf}"
        echo 'userShell: /usr/bin/fish' >> "${users_conf}"
    else
        echo "AVISO [chroot]: fish não está em /etc/shells; usuários do instalador ficam com o bash." >&2
    fi
else
    echo "AVISO [chroot]: ${users_conf} não encontrado; o Calamares usará as regras de senha padrão." >&2
fi

echo "${DISTRO_ID}" > /etc/hostname

# Limpeza final
apt-get autoremove -y
apt-get clean
rm -f /usr/sbin/policy-rc.d
: > /etc/machine-id                  # cada instalação/boot gera o seu próprio
rm -f /var/lib/dbus/machine-id
rm -f /etc/resolv.conf               # veio do host; o NetworkManager recria
rm -rf /var/tmp/* /root/.bash_history /tmp/debfiles /tmp/fatech-calamares-branding
CHROOT_EOF
chmod +x "${CHROOT_DIR}/tmp/configure_chroot.sh"

chroot "${CHROOT_DIR}" /usr/bin/env -i \
    TERM="${TERM:-xterm}" \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    DEBIAN_RELEASE="${DEBIAN_RELEASE}" ARCH="${ARCH}" \
    MIRROR="${MIRROR}" SECURITY_MIRROR="${SECURITY_MIRROR}" COMPONENTS="${COMPONENTS}" \
    DISTRO_NAME="${DISTRO_NAME}" DISTRO_ID="${DISTRO_ID}" \
    DISTRO_VERSION="${DISTRO_VERSION}" DISTRO_URL="${DISTRO_URL}" \
    LIVE_USER="${LIVE_USER}" LIVE_PASSWORD="${LIVE_PASSWORD}" \
    WALLPAPER_DEFAULT="${WALLPAPER_DEFAULT}" LOGIN_BG="${LOGIN_BG}" GRUB_BG="${GRUB_BG}" \
    LIVE_PACKAGES="${LIVE_PACKAGES}" BASE_PACKAGES="${BASE_PACKAGES}" \
    DESKTOP_PACKAGES="${DESKTOP_PACKAGES}" FATECH_PACKAGES="${FATECH_PACKAGES}" \
    /tmp/configure_chroot.sh
rm -f "${CHROOT_DIR}/tmp/configure_chroot.sh"

# Desmonta tudo antes de gerar o SquashFS
umount_chroot
if [[ -n "$(mounts_under "${CHROOT_DIR}")" ]]; then
    die "o chroot ainda tem sistemas montados; abortando antes de gerar o SquashFS."
fi

# ==============================================================================
# 4. KERNEL, INITRD E SQUASHFS
# ==============================================================================
say "5/8 Copiando kernel e initrd para a estrutura da ISO..."
shopt -s nullglob
kernels=("${CHROOT_DIR}"/boot/vmlinuz-*)
(( ${#kernels[@]} )) || die "nenhum kernel encontrado em /boot do chroot."
if (( ${#kernels[@]} > 1 )); then
    warn "mais de um kernel no chroot (${#kernels[@]}); usando o de versão mais alta."
fi
KERNEL_IMG="$(printf '%s\n' "${kernels[@]}" | sort -V | tail -n1)"
KVER="${KERNEL_IMG##*/vmlinuz-}"
INITRD_IMG="${CHROOT_DIR}/boot/initrd.img-${KVER}"
[[ -f "${INITRD_IMG}" ]] || die "initrd não encontrado para o kernel ${KVER}."
install -m 0644 "${KERNEL_IMG}" "${ISO_DIR}/live/vmlinuz"
install -m 0644 "${INITRD_IMG}" "${ISO_DIR}/live/initrd"
echo "    kernel: ${KVER}"

say "6/8 Gerando filesystem.squashfs (pode levar alguns minutos)..."
squash_opts=(-comp "${SQUASHFS_COMP}" -b 1M -noappend)
[[ "${SQUASHFS_COMP}" == "xz" ]] && squash_opts+=(-Xbcj x86)
mksquashfs "${CHROOT_DIR}" "${ISO_DIR}/live/filesystem.squashfs" "${squash_opts[@]}"

# ==============================================================================
# 5. GRUB E ISO HÍBRIDA
# ==============================================================================
say "7/8 Configurando o GRUB da ISO..."
LIVE_PARAMS="boot=live components locales=${LIVE_LOCALE} keyboard-layouts=${LIVE_KEYBOARD} timezone=${LIVE_TIMEZONE} username=${LIVE_USER} hostname=${DISTRO_ID} noautologin"
cat > "${ISO_DIR}/boot/grub/grub.cfg" <<EOF
set default="0"
set timeout=5
${ISO_GFX}
set color_normal=white/black
set color_highlight=black/white
set menu_color_normal=white/black
set menu_color_highlight=black/white
menuentry "Iniciar ${DISTRO_NAME} (Modo Live)" {
    linux /live/vmlinuz ${LIVE_PARAMS} quiet
    initrd /live/initrd
}

menuentry "Iniciar ${DISTRO_NAME} (Modo Verbose / Debug)" {
    linux /live/vmlinuz ${LIVE_PARAMS}
    initrd /live/initrd
}

menuentry "Iniciar ${DISTRO_NAME} (Gráficos seguros: nomodeset)" {
    linux /live/vmlinuz ${LIVE_PARAMS} nomodeset
    initrd /live/initrd
}
EOF

say "8/8 Gerando a imagem ISO híbrida (BIOS + UEFI)..."
ISO_VOLID="$(printf '%s_%s' "${DISTRO_ID}" "${DISTRO_VERSION}" | tr 'a-z.-' 'A-Z__' | cut -c1-32)"
grub-mkrescue -o "${OUTPUT_ISO}" "${ISO_DIR}" -- -volid "${ISO_VOLID}"
( cd "${BASE_DIR}" && sha256sum "$(basename "${OUTPUT_ISO}")" > "$(basename "${OUTPUT_ISO}").sha256" )

echo "=============================================================================="
echo " SUCESSO! ISO gerada em: ${OUTPUT_ISO}"
echo " Tamanho: $(du -h "${OUTPUT_ISO}" | cut -f1)    SHA-256: ${OUTPUT_ISO}.sha256"
echo " Teste primeiro em VM (BIOS e UEFI) antes de gravar em pendrive."
echo "=============================================================================="
