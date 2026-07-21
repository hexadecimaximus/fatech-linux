#!/usr/bin/env bash
#/*
# * FaTech Remove Cacarecos
# * Copyright (c) 2026 Rodrigo de Freitas
# *
# * SPDX-License-Identifier: MIT
# */
#usar esse script no chroot do Cubic, antes de criar a nova imagem remixada do Ubuntu

apt purge --autoremove kmail korganizer akregator kontact kaddressbook -y
apt purge --autoremove akonadi-server akonadi-backend-mysql -y
apt purge --autoremove kmines kpat kmahjongg ksudoku elisa dragonplayer -y

snap remove --purge firefox
snap remove --purge firmware-updater
snap remove --purge snapd-desktop-integration
snap remove --purge gtk-common-themes
snap remove --purge bare
snap remove --purge core22
apt purge --autoremove snapd

rm -rf /var/cache/snapd/
rm -rf /var/snap/
rm -rf /var/lib/snapd/
rm -rf /root/snap

# garante que snapd não seja recriado de forma "automágica"
cat <<EOF > /etc/apt/preferences.d/nosnap.pref
Package: snapd
Pin: release a=*
Pin-Priority: -10
EOF

#instala o Brave browser
apt install curl -y
curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg

curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources https://brave-browser-apt-release.s3.brave.com/brave-browser.sources

apt update

apt install brave-browser -y

#remove "pacotes órfãos" do sistema
apt autoremove --purge
apt clean
