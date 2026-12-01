#!/usr/bin/env bash
# =====================================================================
#  extras/navegador.sh: Helium como navegador predeterminado.
#  Helium es Chromium sin Google (imput.net). Firefox se deja instalado.
#
#  Uso (como usuario normal):  bash extras/navegador.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

step "Instalar Helium"
# COPR mantenido por el propio proyecto.
if ! rpm -q helium-bin &>/dev/null; then
  run sudo dnf copr enable -y imput/helium && $DNF helium-bin
fi

step "Helium como navegador predeterminado"
# xdg-mime vale para cualquier escritorio; xdg-settings además avisa a GNOME/KDE.
if [[ -f /usr/share/applications/helium.desktop ]]; then
  command -v xdg-mime &>/dev/null || $DNF xdg-utils
  run xdg-mime default helium.desktop \
    x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml
  xdg-settings set default-web-browser helium.desktop 2>/dev/null || true
  info "Helium es el navegador predeterminado"
else
  warn "Helium no está instalado: no se cambia el navegador predeterminado."
fi

finish
