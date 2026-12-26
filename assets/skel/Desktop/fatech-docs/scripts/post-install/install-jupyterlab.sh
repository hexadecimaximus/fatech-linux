#!/usr/bin/env bash
# Script: install-jupyterlab.sh
# Version: 0.1.0
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
# Purpose: Instalação do JupyterLab no FaTech Linux
# Assisted-by: ChatGPT (OpenAI)

set -Eeuo pipefail

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

apt install jupyterlab -y
