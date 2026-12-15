#!/usr/bin/env bash
# =====================================================================
#  extras/terminal.sh: prompt y fuente para la terminal.
#  Starship (prompt), fastfetch (info del sistema) y fuente Nerd Font.
#  La terminal es Ptyxis, la de Fedora: no se instala ni se cambia nada.
#  Solo instala: las configs (starship.toml, fastfetch, .bashrc) viven en
#  el repo de dotfiles.
#
#  Uso (como usuario normal):  bash extras/terminal.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

NERD_FONTS_VERSION="v3.5.1"   # https://github.com/ryanoasis/nerd-fonts/releases

step "fastfetch"
$DNF fastfetch

step "Starship"
# No está en los repos de Fedora: se prueba el repo oficial y, si no, el COPR.
install_or_copr starship starship atim/starship

step "Fuente Nerd Font (CaskaydiaCove)"
# Los iconos de Starship necesitan una fuente "Nerd Font". Ptyxis usa la fuente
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
