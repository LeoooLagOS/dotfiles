#!/usr/bin/env bash
# ==================================================
#  lagOS (2026)
#  Project URL: https://github.com/LeoooLagOS/dotfiles
#  License: GNU GPLv3
#  SPDX-License-Identifier: GPL-3.0-or-later
# ==================================================
# Rofi connections menu - list SSH and services from ~/.ssh/config and connect.

SERVICES=(libvirtd postgresql nagios)

service_state() {
  local service_name="$SERVICES"
}

for service in "${SERVICES[@]}"; do
  echo "$service": "$(systemctl is-active $service)"
done
