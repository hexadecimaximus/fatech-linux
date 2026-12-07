#!/usr/bin/env bash
set -Eeuo pipefail

# ==============================================================================
# FaTech Build System
# Debian 13 (Trixie) Live - debootstrap + chroot + SquashFS + GRUB
# Esta versão NÃO utiliza live-build.
# Execute como root; os arquivos do projeto são localizados pela pasta do script.
# ==============================================================================

# Desenvolvido com apoio de IA (ChatGPT GPT-6).
# Revisado e validado pelo mantenedor.

# Identidade e versão
DISTRO_NAME="FaTech Linux"
DISTRO_ID="fatech"
DEBIAN_RELEASE="trixie"
ARCH="amd64"
VERSION="1.0.0"
RELEASE_CODENAME="RC1"

MIRROR="http://deb.debian.org/debian"
SECURITY_MIRROR="http://security.debian.org/debian-security"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
WORK_DIR="${SCRIPT_DIR}/work"
CHROOT_DIR="${WORK_DIR}/chroot"
ISO_DIR="${WORK_DIR}/iso"
CONFIG_DIR="${SCRIPT_DIR}/config/package-lists"
OUTPUT_ISO="${SCRIPT_DIR}/fatech-${VERSION}_deb13_${RELEASE_CODENAME}.iso"

MOUNTS=()
RESOLV_BACKUP="${WORK_DIR}/resolv.conf.original"
RESOLV_EXISTED=0

log() { printf '\n>>> %s\n' "$*"; }
die() { printf 'ERRO: %s\n' "$*" >&2; exit 1; }

cleanup() {
    local i
    set +e
    for ((i=${#MOUNTS[@]}-1; i>=0; i--)); do
        if mountpoint -q "${MOUNTS[$i]}"; then
            umount "${MOUNTS[$i]}" || {
                echo "AVISO: não foi possível desmontar ${MOUNTS[$i]}" >&2
                return 1
            }
        fi
    done
    if [[ -d "$CHROOT_DIR" ]]; then
        rm -f "${CHROOT_DIR}/etc/resolv.conf"
        if [[ "$RESOLV_EXISTED" -eq 1 && -f "$RESOLV_BACKUP" ]]; then
            cp -a "$RESOLV_BACKUP" "${CHROOT_DIR}/etc/resolv.conf"
        fi
    fi
}

has_packages() {
    local file="$1"
    [[ -s "$file" ]] && awk '
        { sub(/[[:space:]]*#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if (length($0)) found=1 }
        END { exit !found }
    ' "$file"
}

write_default_list() {
    local file="$1" kind="$2"
    case "$kind" in
        base)
            cat > "$file" <<'EOF'
# Componentes básicos e suporte ao sistema Live.
ca-certificates
console-setup
keyboard-configuration
locales
tzdata
network-manager
sudo
user-setup
live-boot
live-boot-initramfs-tools
live-config
live-config-systemd
live-tools
EOF
            ;;
        desktop)
            cat > "$file" <<'EOF'
# Ambiente gráfico XFCE.
task-xfce-desktop
xorg
lightdm
lightdm-gtk-greeter
network-manager-gnome
EOF
            ;;
        fatech)
            cat > "$file" <<'EOF'
# Ferramentas acadêmicas iniciais; a lista pode ser ajustada pelo mantenedor.
build-essential
git
gdb
python3
python3-venv
python3-pip
python3-numpy
python3-pandas
python3-matplotlib
python3-scipy
sqlite3
default-jdk
octave
calamares
EOF
            ;;
        *) die "Tipo de lista desconhecido: $kind" ;;
    esac
    chmod 0644 "$file"
}

prepare_package_lists() {
    log "Preparando listas de pacotes"
    mkdir -p "$CONFIG_DIR"
    local name file
    for name in base desktop fatech; do
        file="${CONFIG_DIR}/${name}.list.chroot"
        if ! has_packages "$file"; then
            [[ ! -e "$file" ]] || echo "AVISO: ${file} está vazia; será preenchida com padrões."
            [[ -e "$file" ]] || echo "Criando ${file}."
            write_default_list "$file" "$name"
        fi
    done
}

install_host_dependencies() {
    local -a missing=()
    local pkg cmd
    local -A command_package=(
        [debootstrap]=debootstrap
        [chroot]=coreutils
        [mount]=mount
        [umount]=mount
        [mountpoint]=mount
        [mksquashfs]=squashfs-tools
        [grub-mkrescue]=grub-common
        [xorriso]=xorriso
        [mcopy]=mtools
    )

    for cmd in "${!command_package[@]}"; do
        command -v "$cmd" >/dev/null 2>&1 || missing+=("${command_package[$cmd]}")
    done
    for pkg in grub-pc-bin grub-efi-amd64-bin dosfstools debian-archive-keyring; do
        dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed' || missing+=("$pkg")
    done

    if ((${#missing[@]})); then
        command -v apt-get >/dev/null 2>&1 ||
            die "Dependências ausentes (${missing[*]}). Instale-as no host; a instalação automática exige apt-get (Debian/derivado)."
        log "Instalando dependências do host: ${missing[*]}"
        apt-get update
        apt-get install -y --no-install-recommends "${missing[@]}"
    fi

    for cmd in debootstrap chroot mount umount mountpoint mksquashfs grub-mkrescue xorriso mcopy; do
        command -v "$cmd" >/dev/null 2>&1 || die "Dependência não encontrada após instalação: $cmd"
    done
}

# ------------------------------------------------------------------------------
# Pré-verificações
# ------------------------------------------------------------------------------
[[ $EUID -eq 0 ]] || die "Execute como root."
[[ "$WORK_DIR" != "/" ]] || die "Diretório de trabalho inválido."
[[ "$ARCH" == "amd64" ]] || die "Este script está preparado para amd64."
[[ "$DISTRO_ID" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || die "DISTRO_ID inválido."
[[ "$RELEASE_CODENAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || die "RELEASE_CODENAME inválido."
install_host_dependencies

prepare_package_lists

# Não apaga diretório que ainda tenha pseudo-filesystems montados.
if [[ -d "$WORK_DIR" ]]; then
    for p in "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/dev" "$CHROOT_DIR/proc" "$CHROOT_DIR/sys" "$CHROOT_DIR/run"; do
        mountpoint -q "$p" && die "Ainda existe um ponto montado em $p; desmonte-o antes de reconstruir."
    done
    log "Removendo diretório de trabalho anterior"
    rm -rf -- "$WORK_DIR"
fi

mkdir -p "$CHROOT_DIR" "$ISO_DIR/live" "$ISO_DIR/boot/grub"
trap cleanup EXIT

# ------------------------------------------------------------------------------
# Etapa 1: debootstrap — release explicitamente fixada em Trixie
# ------------------------------------------------------------------------------
log "Criando rootfs Debian ${DEBIAN_RELEASE} (${ARCH})"
debootstrap \
    --arch="$ARCH" \
    --components=main,contrib,non-free,non-free-firmware \
    "$DEBIAN_RELEASE" \
    "$CHROOT_DIR" \
    "$MIRROR"

# Os pacotes locais são copiados APÓS o debootstrap, para não correr o risco
# de o debootstrap removê-los durante a criação do rootfs.
mkdir -p "$CHROOT_DIR/tmp/package-lists"
cp \
    "$CONFIG_DIR/base.list.chroot" \
    "$CONFIG_DIR/desktop.list.chroot" \
    "$CONFIG_DIR/fatech.list.chroot" \
    "$CHROOT_DIR/tmp/package-lists/"

# ------------------------------------------------------------------------------
# Etapa 2: montagens e DNS no chroot
# ------------------------------------------------------------------------------
log "Preparando ambiente chroot"
for d in dev dev/pts proc sys run; do mkdir -p "${CHROOT_DIR}/${d}"; done
mount --bind /dev "$CHROOT_DIR/dev"; MOUNTS+=("$CHROOT_DIR/dev")
mount --bind /dev/pts "$CHROOT_DIR/dev/pts"; MOUNTS+=("$CHROOT_DIR/dev/pts")
mount -t proc proc "$CHROOT_DIR/proc"; MOUNTS+=("$CHROOT_DIR/proc")
mount -t sysfs sysfs "$CHROOT_DIR/sys"; MOUNTS+=("$CHROOT_DIR/sys")
mount --bind /run "$CHROOT_DIR/run"; MOUNTS+=("$CHROOT_DIR/run")

if [[ -e "$CHROOT_DIR/etc/resolv.conf" || -L "$CHROOT_DIR/etc/resolv.conf" ]]; then
    cp -a "$CHROOT_DIR/etc/resolv.conf" "$RESOLV_BACKUP"
    RESOLV_EXISTED=1
fi
rm -f "$CHROOT_DIR/etc/resolv.conf"
cp -L /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf"

# ------------------------------------------------------------------------------
# Etapa 3: configuração do chroot
# ------------------------------------------------------------------------------
log "Configurando Debian ${DEBIAN_RELEASE} dentro do chroot"
cat > "$CHROOT_DIR/tmp/configure_chroot.sh" <<'CHROOT_SCRIPT'
#!/usr/bin/env bash
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive HOME=/root LC_ALL=C
: "${DEBIAN_RELEASE:?}" "${MIRROR:?}" "${SECURITY_MIRROR:?}"

# Fontes APT explicitamente limitadas ao Debian 13 Trixie.
rm -f /etc/apt/sources.list.d/debian.sources
cat > /etc/apt/sources.list <<EOF
deb ${MIRROR} ${DEBIAN_RELEASE} main contrib non-free non-free-firmware
deb ${SECURITY_MIRROR} ${DEBIAN_RELEASE}-security main contrib non-free non-free-firmware
deb ${MIRROR} ${DEBIAN_RELEASE}-updates main contrib non-free non-free-firmware
EOF
if grep -Eiq '(^|[ /])(sid|unstable)([ /]|$)' /etc/apt/sources.list; then
    echo "Fonte APT inesperada: sid/unstable" >&2
    exit 1
fi
apt-get update

read_package_list() {
    awk '{ sub(/[[:space:]]*#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if (length($0)) print }' "$1"
}
mapfile -t BASE_PACKAGES < <(read_package_list /tmp/package-lists/base.list.chroot)
mapfile -t DESKTOP_PACKAGES < <(read_package_list /tmp/package-lists/desktop.list.chroot)
mapfile -t FATECH_PACKAGES < <(read_package_list /tmp/package-lists/fatech.list.chroot)
((${#BASE_PACKAGES[@]})) || { echo "Lista base vazia." >&2; exit 1; }
((${#DESKTOP_PACKAGES[@]})) || { echo "Lista desktop vazia." >&2; exit 1; }

apt-get install -y --no-install-recommends "${BASE_PACKAGES[@]}"
apt-get install -y --no-install-recommends "${DESKTOP_PACKAGES[@]}"
if ((${#FATECH_PACKAGES[@]})); then
    apt-get install -y --no-install-recommends "${FATECH_PACKAGES[@]}"
fi

# Componentes obrigatórios da imagem Live, kernel oficial e configuração regional.
# O kernel vem dos repositórios Debian Trixie, não de um pacote local.
apt-get install -y --no-install-recommends \
    linux-image-amd64 \
    live-boot live-boot-initramfs-tools live-config live-config-systemd \
    live-tools systemd-sysv locales tzdata calamares

# Identidade FaTech: preservar os arquivos originais do Debian com dpkg-divert.
# /etc/os-release continua apontando para /usr/lib/os-release.
dpkg-divert --local --add --rename \
    --divert /usr/lib/os-release.debian /usr/lib/os-release
dpkg-divert --local --add --rename \
    --divert /etc/issue.debian /etc/issue
dpkg-divert --local --add --rename \
    --divert /etc/issue.net.debian /etc/issue.net

cat > /usr/lib/os-release <<EOF
NAME="FaTech Linux"
PRETTY_NAME="FaTech Linux ${VERSION}"
ID=fatech
ID_LIKE=debian
VERSION_ID="${VERSION}"
VERSION="${VERSION}"
VERSION_CODENAME="${RELEASE_CODENAME}"
DEBIAN_CODENAME="${DEBIAN_RELEASE}"
EOF

cat > /etc/issue <<'EOF'
FaTech Linux \n \l
EOF
cat > /etc/issue.net <<'EOF'
FaTech Linux
EOF

if [[ ! -L /etc/os-release ]]; then
    ln -s /usr/lib/os-release /etc/os-release
fi

# Verifica kernel e cria/atualiza initramfs.
mapfile -t KERNEL_IMAGES < <(find /boot -maxdepth 1 \( -type f -o -type l \) -name 'vmlinuz-*' -print)
((${#KERNEL_IMAGES[@]} == 1)) || {
    echo "Esperado exatamente um kernel em /boot; encontrados: ${#KERNEL_IMAGES[@]}" >&2
    printf '%s\n' "${KERNEL_IMAGES[@]}" >&2
    exit 1
}
KERNEL_VERSION="${KERNEL_IMAGES[0]##*/vmlinuz-}"
depmod -a "$KERNEL_VERSION"
if [[ -s "/boot/initrd.img-${KERNEL_VERSION}" ]]; then
    update-initramfs -u -k "$KERNEL_VERSION"
else
    update-initramfs -c -k "$KERNEL_VERSION"
fi
[[ -s "/boot/initrd.img-${KERNEL_VERSION}" ]] || { echo "Falha na geração do initramfs." >&2; exit 1; }

# Configuração regional inicial em português brasileiro.
if [[ -f /etc/locale.gen ]]; then
    sed -i 's/^# *pt_BR.UTF-8 UTF-8/pt_BR.UTF-8 UTF-8/' /etc/locale.gen
    grep -q '^pt_BR.UTF-8 UTF-8$' /etc/locale.gen || echo 'pt_BR.UTF-8 UTF-8' >> /etc/locale.gen
    locale-gen
fi
update-locale LANG=pt_BR.UTF-8
ln -sf /usr/share/zoneinfo/America/Sao_Paulo /etc/localtime
printf '%s\n' America/Sao_Paulo > /etc/timezone

# GRUB do sistema instalado; o GRUB da mídia Live é configurado mais adiante.
if [[ -f /etc/default/grub ]]; then
    if grep -q '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub; then
        sed -i 's|^GRUB_CMDLINE_LINUX_DEFAULT=.*|GRUB_CMDLINE_LINUX_DEFAULT="quiet"|' /etc/default/grub
    else
        echo 'GRUB_CMDLINE_LINUX_DEFAULT="quiet"' >> /etc/default/grub
    fi
fi

printf '%s\n' fatech > /etc/hostname
cat > /etc/hosts <<'HOSTS'
127.0.0.1 localhost
127.0.1.1 fatech
::1 localhost ip6-localhost ip6-loopback
HOSTS

# Remove Plymouth caso tenha sido puxado por alguma lista de pacotes.
for package in plymouth plymouth-label plymouth-themes; do
    if dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null | grep -qx installed; then
        apt-get purge -y "$package"
    fi
done

apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/package-lists /var/tmp/*
rm -f /tmp/configure_chroot.sh
: > /etc/machine-id
find /var/log -type f -exec truncate -s 0 {} + 2>/dev/null || true

echo "Configuração do chroot concluída."
CHROOT_SCRIPT
chmod 0755 "$CHROOT_DIR/tmp/configure_chroot.sh"

chroot "$CHROOT_DIR" /usr/bin/env \
    DEBIAN_RELEASE="$DEBIAN_RELEASE" \
    MIRROR="$MIRROR" \
    SECURITY_MIRROR="$SECURITY_MIRROR" \
    VERSION="$VERSION" \
    RELEASE_CODENAME="$RELEASE_CODENAME" \
    /bin/bash /tmp/configure_chroot.sh

# ------------------------------------------------------------------------------
# Etapa 4: desmontar
# ------------------------------------------------------------------------------
log "Desmontando pseudo-filesystems"
cleanup
trap - EXIT

# ------------------------------------------------------------------------------
# Etapa 5: kernel/initramfs e SquashFS
# ------------------------------------------------------------------------------
log "Copiando kernel e initramfs"
mapfile -t KERNEL_IMAGES < <(find "$CHROOT_DIR/boot" -maxdepth 1 \( -type f -o -type l \) -name 'vmlinuz-*' -print)
((${#KERNEL_IMAGES[@]} == 1)) || die "Esperado exatamente um kernel no chroot."
KERNEL_FILE="${KERNEL_IMAGES[0]}"
KERNEL_VERSION="${KERNEL_FILE##*/vmlinuz-}"
INITRD_FILE="${CHROOT_DIR}/boot/initrd.img-${KERNEL_VERSION}"
[[ -s "$KERNEL_FILE" ]] || die "Kernel não encontrado: $KERNEL_FILE"
[[ -s "$INITRD_FILE" ]] || die "Initramfs não encontrado: $INITRD_FILE"
cp -L "$KERNEL_FILE" "$ISO_DIR/live/vmlinuz"
cp -L "$INITRD_FILE" "$ISO_DIR/live/initrd"

log "Gerando filesystem.squashfs (pode demorar)"
mksquashfs "$CHROOT_DIR" "$ISO_DIR/live/filesystem.squashfs" -comp xz -b 1M -noappend

# ------------------------------------------------------------------------------
# Etapa 6: GRUB e ISO BIOS/UEFI
# ------------------------------------------------------------------------------
log "Configurando GRUB da mídia Live"
cat > "$ISO_DIR/boot/grub/grub.cfg" <<EOF
set default=0
set timeout=5

menuentry "Iniciar ${DISTRO_NAME} (Live)" {
    linux /live/vmlinuz boot=live components quiet
    initrd /live/initrd
}

menuentry "Iniciar ${DISTRO_NAME} (Verbose)" {
    linux /live/vmlinuz boot=live components debug=1
    initrd /live/initrd
}
EOF

log "Gerando ISO BIOS + UEFI"
rm -f "$OUTPUT_ISO" "${OUTPUT_ISO}.sha256"
grub-mkrescue -o "$OUTPUT_ISO" "$ISO_DIR"
[[ -s "$OUTPUT_ISO" ]] || die "A ISO não foi gerada."

log "Gerando SHA-256"
sha256sum "$OUTPUT_ISO" > "${OUTPUT_ISO}.sha256"

printf '\n============================================================\n'
printf ' FaTech: construção concluída\n'
printf ' ISO: %s\n' "$OUTPUT_ISO"
printf ' SHA-256: %s\n' "${OUTPUT_ISO}.sha256"
printf '============================================================\n'
