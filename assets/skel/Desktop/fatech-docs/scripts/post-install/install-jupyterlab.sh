#!/usr/bin/env bash
# Script: install-jupyterlab.sh
# Version: 0.2.0
# Copyright (c) 2026-2027 FaTech Project
# SPDX-License-Identifier: MIT
# Assisted-by: ChatGPT (OpenAI)
# Purpose: Instalação do JupyterLab no FaTech Linux
# Licença do programa: BSD 3-Clause
# Fonte da licença:
#   https://github.com/jupyterlab/jupyterlab/blob/main/LICENSE


set -Eeuo pipefail

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

apt install jupyterlab -y
