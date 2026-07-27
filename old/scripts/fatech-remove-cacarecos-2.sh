#!/usr/bin/env bash
#/*
# * FaTech Remove Cacarecos & Otimização
# * Copyright (c) 2026 Rodrigo de Freitas
# *
# * SPDX-License-Identifier: MIT
# */

set -e  # Para o script imediatamente se um comando falhar (segurança)

echo "🧹 [1/6] Removendo bloatware de PIM e Jogos do KDE..."
apt purge --autoremove -y \
    kmail korganizer akregator kontact kaddressbook \
    akonadi-server akonadi-backend-mysql \
    kmines kpat kmahjongg ksudoku elisa dragonplayer

echo "🧹 [2/6] Removendo o ecossistema Snap..."
# Remove pacotes snap individuais primeiro
snap remove --purge firefox || true
snap remove --purge firmware-updater || true
snap remove --purge snapd-desktop-integration || true
snap remove --purge gtk-common-themes || true
snap remove --purge bare || true
snap remove --purge core22 || true

# Remove o daemon e a loja (que depende do snap)
apt purge --autoremove -y snapd plasma-discover

# Limpeza agressiva de diretórios snap
rm -rf /var/cache/snapd/
rm -rf /var/snap/
rm -rf /var/lib/snapd/
rm -rf /root/snap
rm -rf /etc/skel/snap  # Impede que novos usuários criem essa pasta

echo "🔒 [3/6] Bloqueando reinstalação automática do snapd (APT Pinning)..."
cat <<EOF > /etc/apt/preferences.d/nosnap.pref
Package: snapd
Pin: release a=*
Pin-Priority: -10
EOF

echo "🦁 [4/6] Instalando Brave Browser..."
apt install -y curl
curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg

# Nota: O formato .sources é o novo padrão DEB822 (Ubuntu 24.04+). 
# Se estiver usando 22.04, mude para o formato .list tradicional.
echo "deb [signed-by=/usr/share/keyrings/brave-browser-archive-keyring.gpg] https://brave-browser-apt-release.s3.brave.com/ stable main" | tee /etc/apt/sources.list.d/brave-browser-release.list

apt update
apt install -y brave-browser

echo "🛠️ [5/6] Instalando ferramentas acadêmicas essenciais (Substituindo a loja)..."
# Synaptic para gerenciar pacotes via GUI de forma leve e tradicional
# ubuntu-drivers-common para caso precisem instalar drivers de vídeo/wifi
apt install -y synaptic ubuntu-drivers-common

echo "✨ [6/6] Limpeza final do sistema..."
apt autoremove --purge -y
apt clean
rm -rf /var/lib/apt/lists/*  # O Cubic reconstrói isso na geração da ISO, economiza ~100MB

echo "✅ FaTech Cleanup concluído com sucesso!"
