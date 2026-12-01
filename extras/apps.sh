#!/usr/bin/env bash
# =====================================================================
#  extras/apps.sh: apps de usuario (Flatpak, desde Flathub).
#  Zed, VLC, Bitwarden, Flatseal y Extension Manager.
#  Cualquier otra:  flatpak install flathub <id>
#
#  Uso (como usuario normal):  bash extras/apps.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

step "Apps Flatpak"
run sudo flatpak install -y --noninteractive flathub \
  dev.zed.Zed org.videolan.VLC com.bitwarden.desktop \
  com.github.tchx84.Flatseal com.mattjakeman.ExtensionManager

step "Quitar Showtime (reproductor de GNOME)"
# Queda duplicado si VLC está instalado.
if flatpak list --app --columns=application | grep -qx org.videolan.VLC; then
  rpm -q showtime &>/dev/null && run sudo dnf -y remove showtime
fi

finish
echo "Pendiente: inicia sesión en Bitwarden."
