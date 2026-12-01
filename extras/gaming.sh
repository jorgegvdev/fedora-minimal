#!/usr/bin/env bash
# =====================================================================
#  extras/gaming.sh: juegos.
#  Steam, GameMode y MangoHud, todos nativos (mezclar con Flatpak puede
#  romper el overlay y Proton).
#
#  Uso (como usuario normal):  bash extras/gaming.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

step "Steam, GameMode y MangoHud"
$DNF steam gamemode mangohud
# El grupo gamemode permite que GameMode ajuste el rendimiento sin pedir contraseña.
run sudo usermod -aG gamemode "$USER"

finish
echo "Pendiente: reinicia (activa el grupo gamemode) e inicia sesión en Steam."
