#!/usr/bin/env bash
# =====================================================================
#  extras/terminal.sh: prompt, historial y fuente para la terminal.
#  oh-my-posh (prompt), Atuin (historial), fastfetch (info del sistema),
#  Stow (para enlazar tus dotfiles) y fuente Nerd Font. Todo sale de los
#  repos oficiales de Fedora.
#  La terminal es Ptyxis, la de Fedora: no se instala ni se cambia nada.
#  Solo instala: las configs (oh-my-posh, fastfetch, .bashrc) y la
#  activación en bash viven en el repo de dotfiles.
#
#  Uso (como usuario normal):  bash extras/terminal.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

NERD_FONTS_VERSION="v3.5.1"   # https://github.com/ryanoasis/nerd-fonts/releases

step "oh-my-posh, Atuin, fastfetch y Stow"
# oh-my-posh: prompt. Atuin: historial (Ctrl+R y flecha arriba) en SQLite.
# fastfetch: info del sistema. Stow: enlaza las configs de tu repo de dotfiles
# en $HOME (`stow <paquete>`). Todos están en los repos oficiales.
$DNF oh-my-posh atuin fastfetch stow

step "Fuente Nerd Font (CaskaydiaCove)"
# Los iconos de oh-my-posh necesitan una fuente "Nerd Font". Ptyxis usa la fuente
# monoespaciada del sistema: elígela en Retoques o con extras/apariencia.sh.
FONT_DIR="$HOME/.local/share/fonts/NerdFonts/CascadiaCode"
if [[ -z "$(ls -A "$FONT_DIR" 2>/dev/null)" ]]; then
  mkdir -p "$FONT_DIR"
  curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/download/${NERD_FONTS_VERSION}/CascadiaCode.tar.xz" \
    | tar -xJ -C "$FONT_DIR" \
    || { warn "No se pudo instalar la fuente CascadiaCode."; rm -rf "$FONT_DIR"; }
fi
run fc-cache -f

finish
