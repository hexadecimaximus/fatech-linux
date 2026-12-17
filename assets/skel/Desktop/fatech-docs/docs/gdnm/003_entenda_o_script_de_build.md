# Manual do FaTech: construindo a ISO na mão

Guia passo a passo equivalente ao script `build-fatech-7_7.sh` (versão RC3)  

> [!WARNING]
> Este manual será descontinuado e eventualmente substituído por uma versão que   
> utilizará Docker, visando proporcionar maior isolamento e segurança durante o   
> processo  de  construção. Será mantido no diretório gdnm apenas para fins de   
> compatibilidade.  

## 1. Antes de começar

### 1.1 Para que serve este manual

O script de build faz tudo sozinho. Este manual mostra, comando por comando, o   
que  ele  faz,  para  que  você  possa entender cada etapa, refazê-la à mão ou   
adaptá-la.  No  fim,  você terá a mesma ISO híbrida (BIOS + UEFI) que o script   
gera.  

O  conteúdo  foi  extraído  do  próprio script. Se o script mudar, este manual   
precisa ser atualizado junto.  

### 1.2 Visão geral

Uma ISO live do FaTech nasce em oito etapas:

| #   | Etapa           | O que acontece                                               | Ferramenta    |  
| --- | --------------- | ------------------------------------------------------------ | ------------- |  
| 1   | Dependências    | Instala no seu computador as ferramentas de construção       | apt           |  
| 2   | Pastas          | Cria as pastas de trabalho                                   | mkdir         |  
| 3   | Sistema base    | Baixa um Debian mínimo para dentro de uma pasta              | debootstrap   |  
| 4   | Configuração    | “Entra” nessa pasta (chroot) e instala e configura o sistema | chroot, apt   |  
| 5   | Kernel e initrd | Copia o kernel e o initrd para a estrutura da ISO            | install       |  
| 6   | SquashFS        | Comprime o sistema inteiro em um único arquivo               | mksquashfs    |  
| 7   | GRUB da ISO     | Escreve o menu de boot da ISO                                | grub.cfg      |  
| 8   | ISO             | Empacota tudo em uma imagem que inicia em BIOS e UEFI        | grub-mkrescue |  

Conceitos que aparecem ao longo do manual:

- __debootstrap__: instala  um Debian mínimo dentro de uma pasta qualquer, sem   
instalar em disco.  
- __chroot__: faz o  terminal “achar” que uma pasta é a raiz (`/`) do sistema.   
Tudo o que você instala lá dentro fica dentro da pasta.  
- __mount de /dev, /proc, /sys, /run__: o sistema em construção precisa desses   
diretórios especiais; montamos versões deles dentro da pasta.  
- __SquashFS__: sistema de arquivos comprimido e somente leitura. A ISO carrega   
o sistema inteiro nesse arquivo.  
- __live-boot e live-config__: pacotes  que fazem a ISO iniciar sem instalação   
(live-boot) e configuram idioma, teclado e usuário na hora do boot (live-config).  
- __Calamares__: o instalador gráfico.  
- __GRUB__: o gerenciador de boot, usado tanto no menu da ISO quanto no sistema   
instalado.  
- __dpkg-divert__: reserva  um  arquivo  para  que o apt não o sobrescreva nas   
atualizações.  Usamos  para  os  arquivos de identidade da distro (os-release,   
issue e outros).  

### 1.3 Requisitos e avisos

- Debian 13 (Trixie) ou derivado como sistema anfitrião, arquitetura amd64.  
- Acesso root (`sudo`).  
- Pelo menos 10 GB livres (o script se recusa a rodar com menos).  
- Internet durante todo o processo.  
- __Use uma VM ou um computador dedicado.__ Vários comandos montam e desmontam   
sistemas e apagam pastas inteiras.  
- __Nunca apague a pasta `work/` enquanto houver algo montado dentro dela.__   
Veja a Etapa 2.  

### 1.4 Convenções

Todos  os  comandos  rodam  como  root.  Abra um shell de root com `sudo -i` e   
trabalhe a  partir  da pasta do projeto, por exemplo `~/fatech-build`. Copie e   
cole um bloco de cada vez, lendo o que ele faz.  

As variáveis  em  maiúsculas  (como `$CHROOT_DIR`) só valem no terminal em que   
foram  definidas. Se fechar o terminal, defina-as de novo. A dica é guardá-las   
em um arquivo `variaveis.sh` e carregá-lo com `source variaveis.sh`.  

### 1.5 Variáveis de configuração

| Variável          | Padrão                                   | Para que serve                                                                               |  
| ----------------- | ---------------------------------------- | -------------------------------------------------------------------------------------------- |  
| `DISTRO_NAME`     | FaTech                                   | Nome de exibição (sem aspas, cifrão, crase ou barra invertida)                               |  
| `DISTRO_ID`       | fatech                                   | Minúsculas, números e hífen; vira hostname e nome da ISO                                     |  
| `DISTRO_VERSION`  | 1.0.0                                    | Versão da distro (letras, números e `. _ + ~ -`)                                             |  
| `DEBIAN_VERSION`  | 13                                       | Número da versão-base (Trixie = 13)                                                          |  
| `RELEASE_NAME`    | rc2                                      | Nome da release (minúsculas, números e hífen). O padrão do script é rc2; este manual usa rc3 |  
| `DISTRO_URL`      | (vazio)                                  | Página do projeto; opcional, começa com http:// ou https://                                  |  
| `DEBIAN_RELEASE`  | trixie                                   | Nome em código do Debian                                                                     |  
| `ARCH`            | amd64                                    | Só amd64 é suportado                                                                         |  
| `MIRROR`          | http://deb.debian.org/debian             | Espelho de pacotes                                                                           |  
| `SECURITY_MIRROR` | http://deb.debian.org/debian-security    | Espelho de segurança                                                                         |  
| `COMPONENTS`      | main contrib non-free non-free-firmware  | Seções do repositório                                                                        |  
| `LIVE_LOCALE`     | pt_BR.UTF-8                              | Idioma da sessão live                                                                        |  
| `LIVE_KEYBOARD`   | br                                       | Teclado da sessão live                                                                       |  
| `LIVE_TIMEZONE`   | America/Sao_Paulo                        | Fuso horário                                                                                 |  
| `LIVE_USER`       | fatech                                   | Usuário da sessão live                                                                       |  
| `LIVE_PASSWORD`   | fatech                                   | Senha __pública__ da sessão live, só para uso em VM                                          |  
| `SQUASHFS_COMP`   | xz                                       | `xz` (menor) ou `zstd` (bem mais rápido para testes)                                         |  

Atenção: `debian.org` é o site do Debian, não um espelho de pacotes. O espelho   
certo é `deb.debian.org`.  

No script de build original, as variáveis abaixo encontram-se no script, mas há  
a possibilidade de inserí-las em um arquivo, se desejarem. Se for o caso, crie   
o arquivo `variaveis.sh` (ajuste `BASE_DIR` para a pasta do seu projeto; dentro   
de `sudo -i` o `$HOME` é `/root`, então prefira o caminho completo):  

```bash
# variaveis.sh — carregue com: source variaveis.sh
export DISTRO_NAME="FaTech"
export DISTRO_ID="fatech"
export DISTRO_VERSION="1.0.0"
export DEBIAN_VERSION="13"
export RELEASE_NAME="rc3"
export DISTRO_URL=""
export DEBIAN_RELEASE="trixie"
export ARCH="amd64"
export MIRROR="http://deb.debian.org/debian"
export SECURITY_MIRROR="http://deb.debian.org/debian-security"
export COMPONENTS="main contrib non-free non-free-firmware"
export LIVE_LOCALE="pt_BR.UTF-8"
export LIVE_KEYBOARD="br"
export LIVE_TIMEZONE="America/Sao_Paulo"
export LIVE_USER="fatech"
export LIVE_PASSWORD="fatech"
export SQUASHFS_COMP="xz"

# Pastas
export BASE_DIR="/caminho/completo/fatech-build"
export ASSETS_DIR="$BASE_DIR/assets"
export DEBFILES_DIR="$BASE_DIR/debfiles"
export WORK_DIR="$BASE_DIR/work"
export CHROOT_DIR="$WORK_DIR/chroot"
export ISO_DIR="$WORK_DIR/iso"
export CACHE_DIR="$BASE_DIR/cache"
export OUTPUT_ISO="$BASE_DIR/${DISTRO_ID}-${DISTRO_VERSION}_deb${DEBIAN_VERSION}_${RELEASE_NAME}.iso"
```

Depois, `cd "$BASE_DIR"` para trabalhar a partir da pasta do projeto.  

## 2. Estrutura de pastas do projeto

```
fatech-build/
├── assets/                     (tudo aqui dentro é opcional)
│   ├── wallpapers/             papéis de parede do XFCE (.png .jpg .jpeg .svg)
│   ├── grub/                   iso.png (menu da ISO) e installed.png (GRUB instalado)
│   ├── lightdm/                fundo da tela de login (o primeiro arquivo)
│   ├── calamares/branding/     branding do instalador (branding.desc, imagens, .qss)
│   ├── branding/               recursos gerais, vão para /usr/share/pixmaps/fatech/
│   └── skel/                   arquivos que todo usuário novo recebe (/etc/skel)
├── debfiles/                   pacotes .deb próprios (opcional)
├── cache/                      cache do debootstrap (criado na Etapa 2)
└── work/                       chroot/ e iso/ (criados na Etapa 2, apagados a cada build)
```

Exemplo de `assets/skel/`, que faz a documentação aparecer na Área de Trabalho   
do aluno:  

```
assets/skel/Desktop/fatech-docs/...
assets/skel/.config/user-dirs.dirs     (contém: XDG_DESKTOP_DIR="$HOME/Desktop")
```

## 3. Etapa 1: dependências no computador anfitrião

Instale as ferramentas de construção. Cada uma tem um papel:  

- `debootstrap`: baixa o Debian mínimo (Etapa 3).  
- `squashfs-tools`: gera o `filesystem.squashfs` (Etapa 6).  
- `xorriso` e `mtools`: usados pelo `grub-mkrescue` para montar a ISO.  
- `grub-common`, `grub-pc-bin`, `grub-efi-amd64-bin`: módulos do GRUB para BIOS   
e UEFI.  
- `debian-archive-keyring`: chaves para verificar os pacotes baixados.  

```bash
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y debootstrap squashfs-tools xorriso mtools \
    grub-common grub-pc-bin grub-efi-amd64-bin debian-archive-keyring
```

Confira também o espaço livre (precisa de 10 GB ou mais):  

```bash
df -h "$BASE_DIR"
```

## 4. Etapa 2: pastas de trabalho

A pasta `work/` é apagada e recriada a cada build.   
__Antes  de  apagar,  confirme que nada está montado dentro dela.__ Apagar uma  
pasta  com o `/dev`  do  computador montado dentro apagaria os dispositivos do   
seu sistema.  

```bash
findmnt -rn -o TARGET | grep "^${WORK_DIR}/" || echo "nada montado: pode apagar"
```

Se algo  aparecer  na  lista, desmonte cada item, do mais profundo para o mais   
raso, com `umount`. Só então apague e recrie:  

```bash
rm -rf --one-file-system "$WORK_DIR"
mkdir -p "$CHROOT_DIR" "$ISO_DIR/live" "$ISO_DIR/boot/grub" "$CACHE_DIR"
```

O  `--one-file-system`  faz o  `rm` não atravessar outros sistemas de arquivos   
montados, uma segurança extra.  

## 5. Etapa 3: sistema base com debootstrap

O `debootstrap` baixa e instala um Debian mínimo dentro de `$CHROOT_DIR`. Leva   
alguns minutos e usa a internet.  

```bash
debootstrap --arch="$ARCH" --cache-dir="$CACHE_DIR" --include=ca-certificates \
    "$DEBIAN_RELEASE" "$CHROOT_DIR" "$MIRROR"
```

- `--cache-dir` guarda os pacotes baixados, acelerando as próximas builds.  
- `--include=ca-certificates` já traz os  certificados  para o HTTPS funcionar   
dentro do sistema.  

Confira:  `ls "$CHROOT_DIR"`  deve  mostrar  pastas como `bin`, `etc`, `usr` e   
`var`.  

## 6. Preparando os recursos opcionais

Estes  passos  copiam  arquivos  do  seu  projeto  para  dentro  do sistema em   
construção. Todos  são  opcionais:  pule o que você não usa. Eles precisam ser   
feitos  __antes__  de  entrar  no  chroot ( Etapa 4), porque ficam na pasta do   
anfitrião.  

### 6.1 Pacotes .deb próprios

Se  você  tem  pacotes `.deb` próprios em `debfiles/`, copie-os para uma pasta   
temporária dentro do sistema. Eles serão instalados na Etapa 4.  

```bash
install -d -m 0755 "$CHROOT_DIR/tmp/debfiles"
install -m 0644 "$DEBFILES_DIR"/*.deb "$CHROOT_DIR/tmp/debfiles/"
```

### 6.2 Papéis de parede

Todos  os  arquivos  de `assets/wallpapers/` ficam disponíveis no XFCE. Defina   
qual  será  o  padrão:  o  arquivo cujo nome começa com `padrao.` (por exemplo   
`padrao.png`)  ou,  se  não houver, o primeiro da lista. Os nomes só podem ter   
letras, números, ponto, hífen e sublinhado.  

```bash
export BG_DIR="$CHROOT_DIR/usr/share/backgrounds/fatech"
install -d -m 0755 "$BG_DIR"
shopt -s nullglob nocaseglob
install -m 0644 "$ASSETS_DIR"/wallpapers/*.{png,jpg,jpeg,svg} "$BG_DIR/"
shopt -u nullglob nocaseglob

export WALLPAPER_DEFAULT="padrao.png"     # ajuste para o nome do seu arquivo
```

Sem wallpapers, deixe `WALLPAPER_DEFAULT=""`.  

### 6.3 Fundo da tela de login (LightDM)

Escolha  uma  imagem  (PNG  ou  JPG)  de  `assets/lightdm/`  e  copie-a   como   
`login.<extensão>`:  

```bash
export BG_DIR="$CHROOT_DIR/usr/share/backgrounds/fatech"
install -d -m 0755 "$BG_DIR"
install -m 0644 "$ASSETS_DIR/lightdm/meu-fundo.png" "$BG_DIR/login.png"
export LOGIN_BG="login.png"
```

Sem imagem, deixe `LOGIN_BG=""`.  

### 6.4 Fundos do GRUB

São dois fundos diferentes:  

- __GRUB do sistema instalado__  (`installed.png` ou `grub.png`): copiado para   
dentro do sistema.  
- __GRUB do menu da ISO__  (`iso.png`):  copiado  para a estrutura da ISO, e o   
`grub.cfg` (Etapa 7) recebe os comandos para usá-lo.  

```bash
install -d -m 0755 "$BG_DIR"
install -m 0644 "$ASSETS_DIR/grub/installed.png" "$BG_DIR/grub.png"
export GRUB_BG="grub.png"

install -m 0644 "$ASSETS_DIR/grub/iso.png" "$ISO_DIR/boot/grub/fatech.png"
ISO_GFX=$'insmod all_video\ninsmod gfxterm\ninsmod png\nset gfxmode=auto\nterminal_output gfxterm\nbackground_image /boot/grub/fatech.png\n'
```

Sem imagens, deixe `GRUB_BG=""` e `ISO_GFX=""`.  

### 6.5 Branding geral

Arquivos gerais da marca (logos, ícones) ficam em `/usr/share/pixmaps/fatech/`   
dentro do sistema:  

```bash
install -d -m 0755 "$CHROOT_DIR/usr/share/pixmaps/fatech"
cp -a "$ASSETS_DIR"/branding/. "$CHROOT_DIR/usr/share/pixmaps/fatech/"
```

### 6.6 Branding do Calamares

Primeiro  copie o conteúdo para uma pasta temporária dentro do sistema (ele só   
será instalado depois que o Calamares existir, na Etapa 4):  

```bash
install -d -m 0755 "$CHROOT_DIR/tmp/fatech-calamares-branding"
cp -a "$ASSETS_DIR"/calamares/branding/. "$CHROOT_DIR/tmp/fatech-calamares-branding/"
```

Em seguida,  abra a __cópia__ do `branding.desc` (o original em `assets/` fica   
intocado) e atualize os campos de texto com os valores da sua distro. O script   
faz isso automaticamente; à mão, você edita as linhas com um editor (`nano`):  

```bash
nano "$CHROOT_DIR/tmp/fatech-calamares-branding/branding.desc"
```

| Campo                 | Valor (exemplo com as variáveis padrão)                                              |
| --------------------- | ------------------------------------------------------------------------------------ |
| `componentName`       | `fatech` (igual a `DISTRO_ID` e ao nome da pasta do branding)                        |
| `productName`         | `"FaTech"`                                                                           |
| `shortProductName`    | `"FaTech"`                                                                           |
| `version`             | `"1.0.0"`                                                                            | 
| `shortVersion`        | `"1.0.0"`                                                                            |
| `versionedName`       | `"FaTech 1.0.0 (nomePersonagemFolclórico)"` (a release com a inicial maiúscula)      |
| `shortVersionedName`  | `"FaTech 1.0.0"`                                                                     |
| `bootloaderEntryName` | `"FaTech"`                                                                           |
| `productUrl`          | o `DISTRO_URL`, ou `"https://www.debian.org/"` se estiver vazio                      |

Mantenha o  recuo  (os espaços no início da linha) e as aspas duplas. Imagens,   
slideshow e demais campos continuam como estão.  

### 6.7 Arquivos para novos usuários (/etc/skel)

Tudo  o  que  está  em  `assets/skel/` é  copiado, com a mesma estrutura, para   
`/etc/skel` do sistema.  Cada usuário novo recebe uma cópia desses arquivos na   
pasta pessoal. Isso precisa acontecer __antes__ de o usuário da sessão live ser   
criado  (Etapa 4),  porque  o  `useradd -m`  copia  o  skel naquele momento. O   
instalador também usa o skel nos usuários que ele cria.  

```bash
install -d -m 0755 "$CHROOT_DIR/etc/skel"
cp -a --no-preserve=ownership "$ASSETS_DIR"/skel/. "$CHROOT_DIR/etc/skel/"
```

## 7. Etapa 4: configurando o sistema por dentro (chroot)

Esta é a etapa mais longa. Você vai montar os diretórios especiais, “entrar” no   
sistema com `chroot` e instalar e configurar tudo lá dentro.  

### 7.1 Montar os sistemas virtuais

O sistema em construção precisa de `/dev`, `/proc`, `/sys` e `/run` funcionando.   
Montamos  versões  deles  dentro de `$CHROOT_DIR` (ainda no anfitrião, fora do   
chroot):  

```bash
mount --bind /dev "$CHROOT_DIR/dev"
mount --make-rslave "$CHROOT_DIR/dev"
mount --bind /dev/pts "$CHROOT_DIR/dev/pts"
mount --make-rslave "$CHROOT_DIR/dev/pts"
mount -t proc proc "$CHROOT_DIR/proc"
mount -t sysfs sysfs "$CHROOT_DIR/sys"
mount -t tmpfs tmpfs "$CHROOT_DIR/run"
```

- `--bind` espelha o `/dev` do anfitrião dentro da pasta.  
- `--make-rslave` impede  que uma desmontagem feita lá dentro se propague para   
o seu sistema.  
- O  `/run`  é  um  `tmpfs`  novo,  e  não um espelho do `/run` real. Assim, o   
`systemctl` dentro do chroot não enxerga (nem tenta controlar) o systemd do seu   
computador.  

### 7.2 Entrar no chroot

```bash
chroot "$CHROOT_DIR" /usr/bin/env -i \
    TERM="${TERM:-xterm}" HOME=/root \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    /bin/bash --login
```

O `env -i`  entra  com  o  ambiente vazio, para nada do seu sistema vazar para   
dentro. __Daqui até o item 7.16, todos os comandos são digitados dentro do chroot.__  
 O prompt muda; para sair, use `exit` (item 7.17).  

### 7.3 Preparar o ambiente dentro do chroot

Como  o  ambiente  começou  vazio,  defina de novo as variáveis. Os valores de   
`WALLPAPER_DEFAULT`, `LOGIN_BG` e `GRUB_BG` são os que você definiu na seção 6   
(vazios se não usou o recurso):  

```bash
export DEBIAN_FRONTEND=noninteractive LC_ALL=C HOME=/root
shopt -s nullglob

export DEBIAN_RELEASE="trixie" ARCH="amd64"
export MIRROR="http://deb.debian.org/debian"
export SECURITY_MIRROR="http://deb.debian.org/debian-security"
export COMPONENTS="main contrib non-free non-free-firmware"
export DISTRO_NAME="FaTech" DISTRO_ID="fatech" DISTRO_VERSION="1.0.0" DISTRO_URL=""
export LIVE_USER="fatech" LIVE_PASSWORD="fatech"
export WALLPAPER_DEFAULT="padrao.png" LOGIN_BG="login.png" GRUB_BG="grub.png"

export LIVE_PACKAGES="live-boot live-config"
export BASE_PACKAGES="calamares grub-common grub-pc-bin grub-efi-amd64-bin efibootmgr squashfs-tools rsync"
export DESKTOP_PACKAGES="xorg xfce4 xfce4-goodies lightdm lightdm-gtk-greeter network-manager network-manager-gnome"
export FATECH_PACKAGES="sudo vim curl wget ca-certificates locales keyboard-configuration console-setup fish"
```

Defina também uma função auxiliar, usada várias vezes adiante. O `dpkg-divert`   
move o arquivo original para `<arquivo>.debian` e avisa o dpkg para que futuras   
atualizações do  pacote  dono  instalem a versão do Debian nesse novo caminho.   
Assim, o nosso arquivo nunca é sobrescrito pelo apt:  

```bash
divert_file() {
    local target="$1"
    mkdir -p "$(dirname "$target")"
    if [[ -z "$(dpkg-divert --listpackage "$target")" ]]; then
        dpkg-divert --local --rename --divert "${target}.debian" --add "$target"
    fi
}
```

Por  fim,  impeça  que  serviços  tentem  iniciar  dentro do chroot durante as   
instalações (o código de saída 101 diz ao dpkg “não inicie”):  

```bash
cat > /usr/sbin/policy-rc.d <<'EOF'
#!/bin/sh
exit 101
EOF
chmod 0755 /usr/sbin/policy-rc.d
```

### 7.4 Repositórios do apt

O  debootstrap  pode  criar  um  `debian.sources`;  removemos  e  escrevemos o   
`sources.list` com os três repositórios (principal, atualizações e segurança):  

```bash
rm -f /etc/apt/sources.list.d/debian.sources
cat > /etc/apt/sources.list <<EOF
deb ${MIRROR} ${DEBIAN_RELEASE} ${COMPONENTS}
deb ${MIRROR} ${DEBIAN_RELEASE}-updates ${COMPONENTS}
deb ${SECURITY_MIRROR} ${DEBIAN_RELEASE}-security ${COMPONENTS}
EOF
apt-get update
```

Se  o  `apt-get update`  falhar  por  falta  de  DNS, copie o `resolv.conf` do   
anfitrião (de fora do chroot): `cp /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf"`.  

### 7.5 Pacotes: ferramentas live, kernel e instalador

Três grupos, nesta ordem:  

```bash
# Ferramentas live: iniciam o sistema sem instalar e configuram idioma, teclado e usuário
apt-get install -y --no-install-recommends $LIVE_PACKAGES

# Kernel do Debian (aqui sem --no-install-recommends)
apt-get install -y "linux-image-${ARCH}"

# Instalador (Calamares) e módulos do GRUB para BIOS e UEFI
apt-get install -y --no-install-recommends $BASE_PACKAGES
```

O  `--no-install-recommends`  evita  pacotes  “recomendados” e mantém a imagem  
enxuta. A contrapartida: coisas que viriam de carona, como `ca-certificates` e   
`locales`, precisam ser pedidas explicitamente (veja `FATECH_PACKAGES`).  

### 7.6 Instalar o branding do Calamares no sistema

Agora  que  o Calamares existe, copie o branding preparado na seção 6.6 para o   
lugar certo e selecione-o no `settings.conf`:  

```bash
if [[ -d /tmp/fatech-calamares-branding ]]; then
    install -d -m 0755 "/etc/calamares/branding/${DISTRO_ID}"
    cp -a /tmp/fatech-calamares-branding/. "/etc/calamares/branding/${DISTRO_ID}/"
    sed -i -E "s|^[[:space:]]*branding:.*|branding: ${DISTRO_ID}|" /etc/calamares/settings.conf
fi
grep -n branding /etc/calamares/settings.conf
```

O nome da pasta, o `componentName` do `branding.desc` e a linha `branding:` do   
`settings.conf`  precisam  ser  __o mesmo nome__  (`fatech`). Se divergirem, o   
instalador reclama de branding ausente. Confira com o `grep`.  

### 7.7 Desktop e pacotes do FaTech

```bash
apt-get install -y --no-install-recommends $DESKTOP_PACKAGES
apt-get install -y --no-install-recommends $FATECH_PACKAGES
```

O  primeiro  grupo  traz  o  XFCE,  o  gerenciador  de  login  (LightDM)  e  o   
NetworkManager. O segundo traz o `sudo`, editores, ferramentas de rede, idioma   
e teclado, e o shell `fish`.  

### 7.8 Pacotes .deb locais

Se você copiou `.deb` próprios na seção 6.1, instale-os com o `apt-get install`   
apontando para os arquivos. Assim o apt resolve as dependências deles junto com   
as do repositório:  

```bash
for deb in /tmp/debfiles/*.deb; do dpkg-deb -f "$deb" Package Version Architecture; done
apt-get install -y --no-install-recommends /tmp/debfiles/*.deb
```

O  primeiro  comando  só  confere se cada arquivo é um `.deb` válido. Se algum   
pacote  for  um  kernel  próprio (nome `linux-kernel*.deb`), regenere também a   
configuração do GRUB:  

```bash
install -d -m 0755 /boot/grub
grub-mkconfig -o /boot/grub/grub.cfg
```

Sem `.deb` locais, pule este item.  

### 7.9 Usuário da sessão live e o shell fish

Crie o usuário da sessão live, com a pasta pessoal (o `-m` copia o `/etc/skel`   
da seção 6.7). Só entram no `-G` os grupos que existem no sistema; o `useradd`   
falha se algum não existir:  

```bash
grupos=()
for g in sudo audio video cdrom floppy dip plugdev netdev bluetooth scanner lpadmin; do
    if getent group "$g" >/dev/null; then grupos+=("$g"); fi
done
useradd -m -s /bin/bash -G "$(IFS=,; echo "${grupos[*]}")" "$LIVE_USER"
echo "${LIVE_USER}:${LIVE_PASSWORD}" | chpasswd
```

O grupo  `sudo`  é o que permite ao usuário usar o `sudo` (na sessão live, sem   
senha,  por  causa do `live-config`). Agora troque o shell dos usuários comuns   
(UID 1000 ou mais) para o `fish`, mantendo o `bash` para o root:  

```bash
if grep -qx /usr/bin/fish /etc/shells; then
    for u in $(awk -F: '$3>=1000 && $3<60000 {print $1}' /etc/passwd); do
        usermod -s /usr/bin/fish "$u"
    done
fi
usermod -s /bin/bash root
```

### 7.10 Serviços de primeiro boot

Dois  pequenos  serviços  do  systemd  resolvem  coisas que só podem acontecer   
__no sistema já instalado__. Ambos têm a condição `ConditionKernelCommandLine=!boot=live`:   
não rodam na sessão live, só depois da instalação.  

__Remover o usuário da sessão live.__  O  módulo `removeuser` do Calamares não   
consegue  apagar  esse usuário durante a instalação, porque ele está em uso na   
sessão live. Então o próprio sistema instalado o remove no primeiro boot e, em   
seguida, desabilita o serviço:  

```bash
cat > /etc/systemd/system/fatech-remove-live-user.service <<EOF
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
EOF
systemctl enable fatech-remove-live-user.service
```

__Fish como shell dos usuários criados no instalador.__ Um script troca o shell   
dos usuários comuns que ainda usam o bash, e um serviço o executa uma única vez   
(o arquivo `default-shell-done` marca que já rodou):  

```bash
cat > /usr/local/sbin/fatech-set-fish-shell <<'EOF'
#!/bin/sh
[ -x /usr/bin/fish ] || exit 0
awk -F: '$3>=1000 && $3<60000 && $7=="/bin/bash" {print $1}' /etc/passwd | while read -r u; do
    usermod -s /usr/bin/fish "$u"
done
EOF
chmod 0755 /usr/local/sbin/fatech-set-fish-shell

cat > /etc/systemd/system/fatech-default-shell.service <<'EOF'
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
EOF
systemctl enable fatech-default-shell.service
```

Para contas criadas depois com o comando `adduser`, o shell padrão também passa   
a ser o fish. Usamos o `divert_file` para o apt não desfazer a mudança:  

```bash
if [[ -f /etc/adduser.conf ]] && grep -qx /usr/bin/fish /etc/shells; then
    divert_file /etc/adduser.conf
    cp /etc/adduser.conf.debian /etc/adduser.conf
    sed -i -E 's|^#?DSHELL=.*|DSHELL=/usr/bin/fish|' /etc/adduser.conf
fi
```

### 7.11 Atalho do instalador na Área de Trabalho

O  pacote  do  Calamares  traz um atalho (`calamares-install-debian.desktop`).   
Copiamos  para  a  Área   de   Trabalho   do   usuário   live   com   o   nome   
`instalar-fatech.desktop`  e  trocamos “Debian” pelo nome da distro nas linhas   
`Name` e `Comment`, incluindo as traduzidas (como `Name[pt_BR]`):  

```bash
installer_desktop=/usr/share/applications/calamares-install-debian.desktop
if [[ ! -f "$installer_desktop" ]]; then
    installer_desktop="$(grep -l -E '^Exec=.*calamares' /usr/share/applications/*.desktop | head -n1)"
fi
install -d -o "$LIVE_USER" -g "$LIVE_USER" -m 0755 "/home/${LIVE_USER}/Desktop"
install -o "$LIVE_USER" -g "$LIVE_USER" -m 0755 "$installer_desktop" \
    "/home/${LIVE_USER}/Desktop/instalar-${DISTRO_ID}.desktop"
sed -i -E "/^(Name|Comment)(\[[^]]+\])?=/ s/Debian/${DISTRO_NAME}/g" \
    "/home/${LIVE_USER}/Desktop/instalar-${DISTRO_ID}.desktop"
```

Na  sessão  live,  o Calamares costuma criar uma segunda cópia do atalho. Para   
removê-la,  um  pequeno  script  roda  no  início  da sessão (por 10 segundos,   
apagando a cópia duplicada) e é chamado por um arquivo de autostart:  

```bash
cat > /usr/local/bin/fatech-clean-desktop <<'EOF'
#!/bin/sh
for i in 1 2 3 4 5; do
    rm -f "$HOME/Desktop/calamares-install-debian.desktop"
    sleep 2
done
EOF
chmod 0755 /usr/local/bin/fatech-clean-desktop

cat > /etc/xdg/autostart/fatech-clean-desktop.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=FaTech: limpa atalho duplicado
Exec=/usr/local/bin/fatech-clean-desktop
NoDisplay=true
EOF
```

### 7.12 Identidade da distro (os-release e issue)

É  aqui  que  o  sistema  deixa  de  se  apresentar como “Debian” e passa a se   
apresentar como FaTech. Todos os arquivos passam por `divert_file`, para o apt   
não os sobrescrever nas atualizações.  

O  `/etc/os-release` costuma ser um link para `/usr/lib/os-release`. Desviamos   
o arquivo real (`readlink -f`), e o link continua apontando para o nosso:  

```bash
os_release="$(readlink -f /etc/os-release)"
divert_file "$os_release"
cat > "$os_release" <<EOF
PRETTY_NAME="${DISTRO_NAME} ${DISTRO_VERSION}"
NAME="${DISTRO_NAME}"
VERSION_ID="${DISTRO_VERSION}"
VERSION="${DISTRO_VERSION} (${DEBIAN_RELEASE})"
VERSION_CODENAME=${DEBIAN_RELEASE}
ID=${DISTRO_ID}
ID_LIKE=debian
EOF
if [[ -n "$DISTRO_URL" ]]; then
    echo "HOME_URL=\"${DISTRO_URL}\"" >> "$os_release"
fi
```

`ID_LIKE=debian` avisa programas de terceiros que o sistema é compatível com o   
Debian. As mensagens de login vêm a seguir. Dentro do heredoc as barras duplas   
viram  uma  só  no arquivo: o `getty` interpreta `\n` (nome da máquina) e `\l`   
(terminal):  

```bash
divert_file /etc/issue
cat > /etc/issue <<EOF
${DISTRO_NAME} ${DISTRO_VERSION} \\n \\l

EOF

divert_file /etc/issue.net
echo "${DISTRO_NAME} ${DISTRO_VERSION}" > /etc/issue.net
```

### 7.13 Papel de parede do XFCE e fundo do login

Só  se você definiu `WALLPAPER_DEFAULT` na seção 6.2. O XFCE guarda o papel de   
parede por monitor, e o nome do monitor varia de máquina para máquina (e de VM   
para VM).  Por  isso  o arquivo lista os nomes mais comuns; se nenhum casar, a   
imagem continua disponível no seletor de papéis de parede:  

```bash
if [[ -n "$WALLPAPER_DEFAULT" ]]; then
    xfce_xml=/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml
    divert_file "$xfce_xml"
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
    } > "$xfce_xml"
fi
```

O fundo da tela de login (LightDM), só se você definiu `LOGIN_BG` na seção 6.3:  

```bash
if [[ -n "$LOGIN_BG" ]]; then
    divert_file /etc/lightdm/lightdm-gtk-greeter.conf
    cat > /etc/lightdm/lightdm-gtk-greeter.conf <<EOF
[greeter]
background=/usr/share/backgrounds/fatech/${LOGIN_BG}
EOF
fi
```

### 7.14 GRUB do sistema instalado

Um arquivo em `/etc/default/grub.d/` (drop-in) evita editar o `/etc/default/grub`,   
que  pertence  ao  pacote do GRUB. Ele define o nome que aparece no menu e, se   
houver, a imagem de fundo:  

```bash
mkdir -p /etc/default/grub.d
cat > /etc/default/grub.d/10-distro.cfg <<EOF
GRUB_DISTRIBUTOR="${DISTRO_NAME}"
GRUB_CMDLINE_LINUX_DEFAULT="quiet"
EOF
if [[ -n "$GRUB_BG" ]]; then
    echo "GRUB_BACKGROUND=\"/usr/share/backgrounds/fatech/${GRUB_BG}\"" >> /etc/default/grub.d/10-distro.cfg
fi
```

O tema  padrão do Debian usa ciano e azul. Este script força texto claro sobre   
fundo preto no menu:  

```bash
cat > /etc/grub.d/06_fatech_colors <<'EOF'
#!/bin/sh
cat <<'EOT'
set menu_color_normal=white/black
set menu_color_highlight=black/white
set color_normal=white/black
set color_highlight=black/white
EOT
EOF
chmod 0755 /etc/grub.d/06_fatech_colors
```

### 7.15 Módulos do Calamares

O Calamares é configurado por arquivos em `/etc/calamares/modules/`. Mexemos em   
quatro deles.  Os  dois  primeiros dizem de onde o sistema é copiado e o que é   
removido depois da instalação (`try_remove` ignora pacotes que não existam):  

```bash
mkdir -p /etc/calamares/modules
divert_file /etc/calamares/modules/unpackfs.conf
divert_file /etc/calamares/modules/packages.conf

cat > /etc/calamares/modules/unpackfs.conf <<'EOF'
---
unpack:
    - source: "/run/live/medium/live/filesystem.squashfs"
      sourcefs: "squashfs"
      destination: ""
EOF

cat > /etc/calamares/modules/packages.conf <<'EOF'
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
EOF
```

O terceiro  indica  o usuário da sessão live como candidato a remoção (a senha   
dele  é  pública  e  não  deve ir para o sistema instalado). Ele complementa o   
serviço do item 7.10:  

```bash
divert_file /etc/calamares/modules/removeuser.conf
cat > /etc/calamares/modules/removeuser.conf <<EOF
---
username: ${LIVE_USER}
EOF
```

O quarto, o  `users.conf`,  controla a criação de usuários no instalador. Duas   
mudanças: aceitar senhas simples  (ambiente de laboratório) e usar o fish como   
shell. Primeiro o `awk` remove do arquivo do Debian as regras de senha existentes   
(o pacote já traz essas chaves, então apenas “acrescentar” não valeria); depois   
acrescentamos as nossas:  

```bash
users_conf=/etc/calamares/modules/users.conf
if [[ -f "$users_conf" ]]; then
    divert_file "$users_conf"
    awk '
      /^passwordRequirements:/ { skip=1; next }
      skip && /^[[:space:]]+/ { next }
      { skip=0 }
      /^allowWeakPasswords(Default)?:/ { next }
      { print }
    ' "${users_conf}.debian" > "$users_conf"
    cat >> "$users_conf" <<'EOF'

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
EOF
    if grep -qx /usr/bin/fish /etc/shells; then
        sed -i -E '/^[#[:space:]]*userShell:/d' "$users_conf"
        echo 'userShell: /usr/bin/fish' >> "$users_conf"
    fi
fi
```

### 7.16 Nome da máquina e limpeza final

Defina o nome da máquina e limpe o que não deve ir para a imagem:  

```bash
echo "$DISTRO_ID" > /etc/hostname

apt-get autoremove -y
apt-get clean
rm -f /usr/sbin/policy-rc.d
: > /etc/machine-id
rm -f /var/lib/dbus/machine-id
rm -f /etc/resolv.conf
rm -rf /var/tmp/* /root/.bash_history /tmp/debfiles /tmp/fatech-calamares-branding
```

- __`policy-rc.d`__ precisa sair:  se ficasse, os serviços nunca iniciariam no   
sistema final.  
- __`machine-id` vazio__ faz cada instalação (ou boot live) gerar o seu próprio   
identificador.  Imagens  com  o  mesmo  `machine-id` em várias máquinas causam   
problemas.  
- __`resolv.conf`__  veio  do  anfitrião;  o  NetworkManager o recria no boot.  
- O resto são caches e arquivos temporários desta etapa.  

### 7.17 Sair do chroot

```bash
exit
```

Você volta ao terminal do anfitrião. Daqui em diante, os comandos rodam __fora__   
do chroot.  

## 8. Etapa 5: desmontar tudo e copiar o kernel e o initrd

### 8.1 Desmontar os sistemas virtuais

Antes de comprimir o sistema, __desmonte tudo__ o que foi montado na seção 7.1,   
do mais interno para o mais externo. Se algo ficasse montado, o SquashFS levaria   
o conteúdo do `/dev` e do `/proc` do seu computador junto:  

```bash
umount "$CHROOT_DIR/run" "$CHROOT_DIR/sys" "$CHROOT_DIR/proc" "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/dev"
findmnt -rn -o TARGET | grep "^${CHROOT_DIR}/" || echo "OK: nada montado"
```

Se aparecer `target is busy`, ainda há algum processo usando o chroot (confira   
se  você  realmente  saiu  com  `exit`).  Como último recurso, use `umount -l`   
(desmontagem “preguiçosa”).  

### 8.2 Copiar o kernel e o initrd

O  GRUB  da  ISO precisa do kernel (`vmlinuz`) e do initrd fora do SquashFS. O   
comando escolhe o kernel de versão mais alta, caso haja mais de um, e os copia   
com nomes fixos, que o `grub.cfg` (Etapa 7) usa:  

```bash
KERNEL_IMG="$(ls "$CHROOT_DIR"/boot/vmlinuz-* | sort -V | tail -n1)"
KVER="${KERNEL_IMG##*/vmlinuz-}"
install -m 0644 "$KERNEL_IMG" "$ISO_DIR/live/vmlinuz"
install -m 0644 "$CHROOT_DIR/boot/initrd.img-${KVER}" "$ISO_DIR/live/initrd"
echo "kernel: $KVER"
```

## 9. Etapa 6: gerar o SquashFS

O sistema inteiro vira um único arquivo  comprimido,  `filesystem.squashfs`. É   
esse arquivo que a sessão live monta, e é dele que o Calamares copia o sistema   
na  instalação  (o  caminho está no `unpackfs.conf` do item 7.15). Leva alguns   
minutos:  

```bash
mksquashfs "$CHROOT_DIR" "$ISO_DIR/live/filesystem.squashfs" \
    -comp xz -b 1M -noappend -Xbcj x86
```

- `-comp xz`: compressão  forte  (arquivo  menor,  mais demorado). Para testes   
rápidos, troque por `-comp zstd` e __remova__ o `-Xbcj x86`, que é exclusivo do   
xz.  
- `-b 1M`: blocos de 1 MiB.  
- `-noappend`: sempre cria um arquivo novo, em vez de anexar a um já existente.  
- `-Xbcj x86`: filtro que melhora a compressão de executáveis x86.  

## 10. Etapa 7: menu do GRUB da ISO

O  `grub.cfg`  é  o  menu  que  aparece  quando a ISO inicia. Os parâmetros em   
`LIVE_PARAMS` são lidos pelo `live-boot` e pelo `live-config`:  

- `boot=live` e `components`: ativam o modo live.  
- `locales`, `keyboard-layouts` e `timezone`: idioma, teclado e fuso.  
- `username` e `hostname`: usuário e nome da máquina da sessão live.  
- `noautologin`: o login automático fica desligado.  

```bash
LIVE_PARAMS="boot=live components locales=${LIVE_LOCALE} keyboard-layouts=${LIVE_KEYBOARD} timezone=${LIVE_TIMEZONE} username=${LIVE_USER} hostname=${DISTRO_ID} noautologin"

cat > "$ISO_DIR/boot/grub/grub.cfg" <<EOF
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
```

São três entradas:  o  modo normal (com `quiet`, mensagens de boot ocultas), o   
modo verboso para diagnóstico e o de gráficos seguros (`nomodeset`), para placas   
de vídeo problemáticas.  Se  você  não definiu `ISO_GFX` na seção 6.4, a linha   
`${ISO_GFX}` simplesmente fica vazia.  

## 11. Etapa 8: gerar a ISO

O  `grub-mkrescue`  empacota a pasta `$ISO_DIR` em uma imagem __híbrida__, que   
inicia tanto em BIOS quanto em UEFI. O `-volid` é o nome do volume (maiúsculas,   
no máximo 32 caracteres). Depois, geramos o arquivo de verificação SHA-256:  

```bash
ISO_VOLID="$(printf '%s_%s' "$DISTRO_ID" "$DISTRO_VERSION" | tr 'a-z.-' 'A-Z__' | cut -c1-32)"
grub-mkrescue -o "$OUTPUT_ISO" "$ISO_DIR" -- -volid "$ISO_VOLID"
( cd "$BASE_DIR" && sha256sum "$(basename "$OUTPUT_ISO")" > "$(basename "$OUTPUT_ISO").sha256" )
```

Confira  o  resultado:  `ls -lh "$OUTPUT_ISO"`  e,  para  validar  o  arquivo,   
`cd "$BASE_DIR" && sha256sum -c *.sha256`. Com os valores padrão deste manual,   
a ISO se chama `fatech-1.0.0_deb13_rc3.iso`.  

## 12. Testando a ISO

Teste sempre em máquina virtual, __nos dois modos de boot__  (BIOS e UEFI). No   
Proxmox, são os firmwares SeaBIOS e OVMF.  

__Na sessão live:__  

- O menu do GRUB aparece com o fundo escolhido (se houver `iso.png`).  
- A tela de login mostra o fundo do LightDM (se houver).  
- O idioma é pt_BR, o teclado é o brasileiro, e o usuário `fatech` entra com a   
senha `fatech`.  
- O papel de parede padrão aparece, e há um atalho “Instalar FaTech” na Área de   
Trabalho (sem duplicata).  

__Durante a instalação:__  

- O instalador mostra o nome e a versão da distro (`branding.desc`).  
- Aceita senhas simples para o usuário que você criar.  

__No sistema instalado, depois do primeiro boot:__  

```bash
cat /etc/os-release       # deve mostrar FaTech e a versão
getent passwd fatech      # não deve imprimir nada: o usuário live foi removido
echo $SHELL               # fish
ls ~/Desktop              # a documentação, se estiver em assets/skel/Desktop
hostname
```

__Se a construção parar no meio__,  desmonte tudo o que ficou montado antes de   
apagar `work/`:  

```bash
findmnt -rn -o TARGET | grep "^${CHROOT_DIR}/" | sort -r | while read -r m; do
    umount "$m" || umount -l "$m"
done
```

## Apêndice A: mapa entre o script e este manual

| Mensagem do script                                                     | Seção do manual |  
| ---------------------------------------------------------------------- | --------------- |  
| 1/8 Instalando dependências no host                                    |               3 |  
| 2/8 Preparando diretórios de trabalho                                  |               4 |  
| 3/8 Executando debootstrap                                             |               5 |  
| Verificando pacotes .deb locais, Instalando recursos visuais opcionais |               6 |  
| 4/8 Montando sistemas virtuais e configurando o chroot                 |               7 |  
| 5/8 Copiando kernel e initrd                                           |               8 |  
| 6/8 Gerando filesystem.squashfs                                        |               9 |  
| 7/8 Configurando o GRUB da ISO                                         |              10 |  
| 8/8 Gerando a imagem ISO híbrida                                       |              11 |  

O que o script faz a mais, e que à mão fica por sua conta:  

- __Valida as variáveis__  antes  de  começar    (formato    de   `DISTRO_ID`,   
`DISTRO_VERSION`, `DISTRO_URL` e outras) e confere o espaço livre.  
- __Grava um log__ de toda a execução (`build-<id>.log`).  
- __Desmonta o chroot sozinho__ em  caso  de  erro ou cancelamento, e só apaga   
`work/` quando nada está montado.  
- __Atualiza o `branding.desc` automaticamente__ a partir das variáveis (seção   
6.6).  
- __Roda tudo dentro do chroot de uma só vez__, em vez de comando a comando.  

## Apêndice B: referências

- Código-fonte  e  comentários do `build-fatech-7_7.sh` (fonte principal deste   
manual).  
- Páginas  de  manual:  debootstrap(8),  chroot(8),  mount(8),  mksquashfs(1),   
grub-mkrescue(1), dpkg-divert(1), systemd.unit(5), live-config(7) e live-boot(7),   
disponíveis em manpages.debian.org.  
- Debian Live Manual, do projeto Debian Live.  
- Documentação do Calamares (módulos e branding).  
