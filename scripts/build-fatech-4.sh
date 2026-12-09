#!/usr/bin/env bash
#
# build-distro-4.sh — gera uma ISO live (BIOS + UEFI) baseada em Debian,
# usando debootstrap + SquashFS + GRUB.
#
# Origem: rascunho gerado por IA (Gemini), e reescrito com ajuda do
# Claude (Anthropic). Revise tudo antes de confiar: use apenas em VM ou em
# um host de build dedicado.
#
# Versão simples:
#   - usa o kernel do próprio Debian (pacote linux-image-<arch>);
#   - o branding (os-release, issue, issue.net) é aplicado com dpkg-divert,
#     então as atualizações do apt não sobrescrevem os arquivos;
#   - não precisa de nenhum pacote .deb local;
#   - cria o usuário da sessão live (padrão: fatech / fatech) com o shell fish
#     (o root continua com o bash);
#   - usa imagens próprias (wallpapers, GRUB, tela de login) se existirem nas
#     pastas de "imagens/"; pastas vazias são ignoradas e a build continua.
#
# Requisitos: host Debian (ou derivado), executado como root.
#
# Uso:
#   sudo ./build-distro.sh
#   sudo DEBIAN_RELEASE=trixie DISTRO_VERSION=rc2 ./build-distro.sh
#
set -Eeuo pipefail
trap 'echo "ERRO: falha na linha ${LINENO} (comando: ${BASH_COMMAND})" >&2' ERR

# ==============================================================================
# CONFIGURAÇÕES (todas podem ser sobrescritas por variável de ambiente)
# ==============================================================================
DISTRO_NAME="${DISTRO_NAME:-FaTech}"      # nome de exibição (sem aspas, $, \ ou crase)
DISTRO_ID="${DISTRO_ID:-fatech}"           # minúsculas/números/hífen: hostname e nome da ISO
DISTRO_VERSION="${DISTRO_VERSION:-rc1}"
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
DESKTOP_PACKAGES="xorg xfce4 xfce4-goodies lightdm lightdm-gtk-greeter network-manager network-manager-gnome"
# O Calamares roda grub-install no sistema instalado, então os módulos do GRUB
# (BIOS e UEFI) precisam estar dentro da imagem.
INSTALLER_PACKAGES="calamares calamares-settings-debian grub-common grub-pc-bin grub-efi-amd64-bin efibootmgr"
# Com --no-install-recommends, itens como ca-certificates e locales precisam ser
# pedidos de forma explícita. Para firmware: firmware-linux-free firmware-misc-nonfree
EXTRA_PACKAGES="sudo vim curl wget ca-certificates locales keyboard-configuration console-setup fish"

# Diretórios e saída
BASE_DIR="$(pwd)"
IMAGES_DIR="${IMAGES_DIR:-${BASE_DIR}/imagens}"   # imagens opcionais (veja abaixo)
WORK_DIR="${BASE_DIR}/work"
CHROOT_DIR="${WORK_DIR}/chroot"
ISO_DIR="${WORK_DIR}/iso"
CACHE_DIR="${BASE_DIR}/cache"                    # cache do debootstrap (acelera rebuilds)
OUTPUT_ISO="${BASE_DIR}/${DISTRO_ID}-${DISTRO_VERSION}-${ARCH}.iso"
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
[[ $EUID -eq 0 ]] || die "execute como root (sudo ./build-distro.sh)."
[[ -r /etc/debian_version ]] || die "o host precisa ser Debian ou derivado (o script usa apt-get e debootstrap)."
[[ "${ARCH}" == "amd64" ]] || die "este script só monta GRUB para amd64 (ARCH='${ARCH}')."
[[ "${DISTRO_ID}" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "DISTRO_ID inválido: use minúsculas, números e hífen."
[[ "${DISTRO_NAME}" != *[\"\$\`\\]* ]] || die 'DISTRO_NAME não pode conter aspas, $, crase ou barra invertida.'
[[ "${LIVE_USER}" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "LIVE_USER inválido: use minúsculas, números, _ e -."
[[ -n "${LIVE_PASSWORD}" ]] || die "LIVE_PASSWORD não pode ser vazio."

# Registra tudo em arquivo (útil para diagnosticar falhas)
exec > >(tee -a "${LOG_FILE}") 2>&1
say "Log em ${LOG_FILE}"

avail_kb="$(df --output=avail -k "${BASE_DIR}" | tail -n1 | tr -d ' ')"
if (( avail_kb < MIN_FREE_GB * 1024 * 1024 )); then
    die "pouco espaço livre em ${BASE_DIR}: $((avail_kb / 1024 / 1024)) GB (mínimo ${MIN_FREE_GB} GB)."
fi

# Pastas de imagens (todas opcionais). Coloque os arquivos nelas e rode de novo;
# pastas vazias são ignoradas e a build segue normalmente.
mkdir -p "${IMAGES_DIR}/wallpapers" "${IMAGES_DIR}/grub" "${IMAGES_DIR}/login"
say "Imagens opcionais em ${IMAGES_DIR}/"
echo "    wallpapers/  .png .jpg .jpeg .svg  (todas ficam disponíveis; 'padrao.*' vira o padrão)"
echo "    grub/        iso.png (menu da ISO) e instalado.png (GRUB do sistema instalado)"
echo "    login/       uma imagem .png/.jpg para o fundo da tela de login (LightDM)"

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
# Imagens próprias (opcionais): copia o que existir e ignora o que faltar.
# ------------------------------------------------------------------------------
say "Verificando imagens próprias..."
WALLPAPER_DEFAULT=""
LOGIN_BG=""
GRUB_BG=""
ISO_GFX=""
BG_DIR="${CHROOT_DIR}/usr/share/backgrounds/fatech"

shopt -s nullglob nocaseglob
wallpapers=("${IMAGES_DIR}/wallpapers"/*.{png,jpg,jpeg,svg})
login_imgs=("${IMAGES_DIR}/login"/*.{png,jpg,jpeg})
shopt -u nocaseglob

# Wallpapers: todos vão para /usr/share/backgrounds/fatech
if (( ${#wallpapers[@]} )); then
    install -d -m 0755 "${BG_DIR}"
    install -m 0644 "${wallpapers[@]}" "${BG_DIR}/"
    for w in "${wallpapers[@]}"; do
        base="${w##*/}"
        if [[ "${base,,}" == padrao.* && "${base}" =~ ^[A-Za-z0-9._-]+$ ]]; then
            WALLPAPER_DEFAULT="${base}"
            break
        fi
    done
    if [[ -z "${WALLPAPER_DEFAULT}" ]]; then
        base="${wallpapers[0]##*/}"
        if [[ "${base}" =~ ^[A-Za-z0-9._-]+$ ]]; then
            WALLPAPER_DEFAULT="${base}"
        else
            warn "nome de arquivo com caracteres especiais (${base}); use só letras, números, ponto, _ e -. Nenhum wallpaper será o padrão."
        fi
    fi
    echo "    wallpapers: ${#wallpapers[@]} arquivo(s); padrão: ${WALLPAPER_DEFAULT:-nenhum}"
else
    echo "    wallpapers: nenhum (ignorado)"
fi

# Fundo da tela de login
if (( ${#login_imgs[@]} )); then
    ext="${login_imgs[0]##*.}"; ext="${ext,,}"
    install -d -m 0755 "${BG_DIR}"
    install -m 0644 "${login_imgs[0]}" "${BG_DIR}/login.${ext}"
    LOGIN_BG="login.${ext}"
    echo "    login: ${login_imgs[0]##*/}"
else
    echo "    login: nenhuma (ignorado)"
fi

# GRUB do sistema instalado
if [[ -f "${IMAGES_DIR}/grub/instalado.png" ]]; then
    install -d -m 0755 "${BG_DIR}"
    install -m 0644 "${IMAGES_DIR}/grub/instalado.png" "${BG_DIR}/grub.png"
    GRUB_BG="grub.png"
    echo "    grub (instalado): instalado.png"
else
    echo "    grub (instalado): nenhuma (ignorado)"
fi

# Menu do GRUB da ISO
if [[ -f "${IMAGES_DIR}/grub/iso.png" ]]; then
    install -m 0644 "${IMAGES_DIR}/grub/iso.png" "${ISO_DIR}/boot/grub/fatech.png"
    ISO_GFX=$'insmod all_video\ninsmod gfxterm\ninsmod png\nset gfxmode=auto\nterminal_output gfxterm\nbackground_image /boot/grub/fatech.png\n'
    echo "    grub (ISO): iso.png"
else
    echo "    grub (ISO): nenhuma (ignorado)"
fi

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

echo ">>> [chroot] Desktop, instalador e extras..."
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends ${DESKTOP_PACKAGES} ${INSTALLER_PACKAGES} ${EXTRA_PACKAGES}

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

# Shell padrão dos usuários criados pelo Calamares (só se o módulo aceitar userShell).
users_conf=/etc/calamares/modules/users.conf
if [[ -f "${users_conf}" ]] && grep -Eq '^[#[:space:]]*userShell:' "${users_conf}" \
   && grep -qx /usr/bin/fish /etc/shells; then
    divert_file "${users_conf}"
    cp "${users_conf}.debian" "${users_conf}"
    sed -i -E 's|^[#[:space:]]*userShell:.*|userShell: /usr/bin/fish|' "${users_conf}"
else
    echo "AVISO [chroot]: users.conf sem userShell; usuários criados no instalador ficam com o bash." >&2
fi

echo "${DISTRO_ID}" > /etc/hostname

# Limpeza final
apt-get autoremove -y
apt-get clean
rm -f /usr/sbin/policy-rc.d
: > /etc/machine-id                  # cada instalação/boot gera o seu próprio
rm -f /var/lib/dbus/machine-id
rm -f /etc/resolv.conf               # veio do host; o NetworkManager recria
rm -rf /var/lib/apt/lists/* /var/tmp/* /root/.bash_history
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
    LIVE_PACKAGES="${LIVE_PACKAGES}" DESKTOP_PACKAGES="${DESKTOP_PACKAGES}" \
    INSTALLER_PACKAGES="${INSTALLER_PACKAGES}" EXTRA_PACKAGES="${EXTRA_PACKAGES}" \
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
LIVE_PARAMS="boot=live components locales=${LIVE_LOCALE} keyboard-layouts=${LIVE_KEYBOARD} timezone=${LIVE_TIMEZONE} username=${LIVE_USER} hostname=${DISTRO_ID}"
cat > "${ISO_DIR}/boot/grub/grub.cfg" <<EOF
set default="0"
set timeout=5
${ISO_GFX}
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
