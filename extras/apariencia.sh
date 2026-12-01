#!/usr/bin/env bash
# =====================================================================
#  extras/apariencia.sh: aspecto de GNOME.
#  Iconos Papirus, cursor Mocu, fuente Outfit y 4 extensiones
#  (Vitals, RunCat, AppIndicator, Dashcraft). No toca el dock ni los favoritos.
#
#  Uso (como usuario normal, dentro de la sesión de GNOME):
#    bash extras/apariencia.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

# Cursor Mocu: fijado a un commit exacto (git verifica el hash al descargar).
MOCU_COMMIT="efdd71279b79bf1e2566c38becc5e7c4ab2d900c"   # sevmeyer/mocu-xcursor

step "Iconos Papirus y fuente Outfit"
$DNF papirus-icon-theme
FONT_DIR="$HOME/.local/share/fonts/Outfit"
mkdir -p "$FONT_DIR"
if [[ ! -f "$FONT_DIR/Outfit[wght].ttf" ]]; then
  curl -fsSL -o "$FONT_DIR/Outfit[wght].ttf" \
    "https://github.com/google/fonts/raw/main/ofl/outfit/Outfit%5Bwght%5D.ttf" \
    || warn "No se pudo instalar la fuente Outfit."
fi
run fc-cache -f

step "Cursor Mocu"
# xcursorgen, rsvg-convert y xmlstarlet compilan Mocu; gnome-tweaks ("Retoques")
# sirve para cambiar tema, cursor y fuentes a mano.
$DNF git xcursorgen librsvg2-tools xmlstarlet gnome-tweaks
ICON_DIR="$HOME/.local/share/icons"
mkdir -p "$ICON_DIR"
if [[ ! -d $ICON_DIR/Mocu-White-Right ]]; then
  WORK="$(mktemp -d)"
  # Se baja ese commit exacto y se compila con make.sh.
  if git -C "$WORK" init -q \
     && git -C "$WORK" remote add origin https://github.com/sevmeyer/mocu-xcursor.git \
     && git -C "$WORK" fetch -q --depth 1 origin "$MOCU_COMMIT" \
     && git -C "$WORK" checkout -q FETCH_HEAD \
     && (cd "$WORK" && ./make.sh >/dev/null); then
    run cp -a "$WORK/dist/Mocu-White-Right" "$ICON_DIR/"
  else
    warn "No se pudo instalar el cursor Mocu."
  fi
  rm -rf "$WORK"
fi

step "Aplicar iconos, cursor y fuentes"
# Solo con sesión gráfica (se exige DBUS, igual que en el núcleo).
if command -v gsettings &>/dev/null && [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] \
   && gsettings list-schemas 2>/dev/null | grep -qx org.gnome.desktop.interface; then
  run gsettings set org.gnome.desktop.interface icon-theme 'Papirus'
  [[ -d $ICON_DIR/Mocu-White-Right ]] \
    && run gsettings set org.gnome.desktop.interface cursor-theme 'Mocu-White-Right'
  run gsettings set org.gnome.desktop.interface font-name 'Outfit 12'
  # Esta fuente la instala extras/terminal.sh; sin ella GNOME usa otra.
  run gsettings set org.gnome.desktop.interface monospace-font-name 'CaskaydiaCove Nerd Font 12'

  step "Extensiones de GNOME"
  # Se descargan de extensions.gnome.org (versión para tu GNOME Shell) y se activan
  # en gsettings; aparecen al cerrar sesión y volver a entrar.
  GS_VER="$(gnome-shell --version 2>/dev/null | grep -oE '[0-9]+' | head -1)"
  if [[ -n $GS_VER ]] && command -v gnome-extensions &>/dev/null; then
    for uuid in Vitals@CoreCoding.com runcat@kolesnikov.se \
                appindicatorsupport@rgcjonas.gmail.com dashcraft@izsakirobi.github.io; do
      if [[ ! -d $HOME/.local/share/gnome-shell/extensions/$uuid && ! -d /usr/share/gnome-shell/extensions/$uuid ]]; then
        zip="$(mktemp --suffix=.zip)"
        if curl -fsSL -o "$zip" "https://extensions.gnome.org/download-extension/$uuid.shell-extension.zip?shell_version=$GS_VER"; then
          run gnome-extensions install --force "$zip"
        else
          warn "No se pudo descargar la extensión $uuid para GNOME Shell $GS_VER."
        fi
        rm -f "$zip"
      fi
      enabled="$(gsettings get org.gnome.shell enabled-extensions 2>/dev/null)"
      if [[ $enabled != *"'$uuid'"* ]]; then
        if [[ $enabled == "@as []" || $enabled == "[]" ]]; then new="['$uuid']"; else new="${enabled%]}, '$uuid']"; fi
        run gsettings set org.gnome.shell enabled-extensions "$new"
      fi
    done
    info "Extensiones listas: cierra sesión y vuelve a entrar para verlas."
  fi
else
  warn "Sin sesión de GNOME: omito iconos, cursor, fuentes y extensiones."
fi

finish
