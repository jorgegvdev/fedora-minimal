#!/usr/bin/env bash
# =====================================================================
#  extras/terminal.sh: terminal bonita y herramientas de línea de comandos.
#  Ghostty (terminal), Starship (prompt), fastfetch (info del sistema),
#  fuente Nerd Font y utilidades modernas (eza, bat, ripgrep...).
#  Las configs salen de dotfiles/ y, si ya existen, no se tocan.
#
#  Uso (como usuario normal):  bash extras/terminal.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

NERD_FONTS_VERSION="v3.5.1"   # https://github.com/ryanoasis/nerd-fonts/releases

step "Utilidades CLI"
# ncdu: uso de disco. ripgrep (rg) y fd: buscar texto/archivos. fzf: buscador difuso.
# bat: cat con colores. eza: ls moderno. zoxide: cd inteligente.
$DNF fastfetch ncdu ripgrep fd-find fzf bat eza zoxide \
  jq unzip 7zip rsync xdg-terminal-exec

step "Ghostty y Starship"
# No están en los repos de Fedora: se prueba el repo oficial y, si no, el COPR.
install_or_copr ghostty ghostty scottames/ghostty
install_or_copr starship starship atim/starship

step "Fuente Nerd Font (CaskaydiaCove)"
# Los iconos de Starship y Ghostty necesitan una fuente "Nerd Font".
FONT_DIR="$HOME/.local/share/fonts/NerdFonts/CascadiaCode"
if [[ -z "$(ls -A "$FONT_DIR" 2>/dev/null)" ]]; then
  mkdir -p "$FONT_DIR"
  curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/download/${NERD_FONTS_VERSION}/CascadiaCode.tar.xz" \
    | tar -xJ -C "$FONT_DIR" \
    || { warn "No se pudo instalar la fuente CascadiaCode."; rm -rf "$FONT_DIR"; }
fi
run fc-cache -f

step "Configuración (dotfiles/)"
# Ghostty acepta `config` (antiguo) y `config.ghostty`: si ya hay uno, no se crea el otro.
[[ -e $HOME/.config/ghostty/config ]] \
  || fetch_dotfile ghostty.config "$HOME/.config/ghostty/config.ghostty"
fetch_dotfile starship.toml  "$HOME/.config/starship.toml"
fetch_dotfile fastfetch.jsonc "$HOME/.config/fastfetch/config.jsonc"

# Activar Starship en bash (solo una vez). El texto debe quedar literal en .bashrc.
# shellcheck disable=SC2016
command -v starship &>/dev/null && ! grep -q 'starship init bash' ~/.bashrc 2>/dev/null \
  && echo 'eval "$(starship init bash)"' >> ~/.bashrc

step "Ghostty como terminal predeterminada"
# xdg-terminal-exec lee esta lista (Nautilus: "Abrir en terminal", etc.).
# Si ya tienes la tuya, no se toca.
TERMS_LIST="$HOME/.config/xdg-terminals.list"
if command -v ghostty &>/dev/null && [[ ! -f $TERMS_LIST ]]; then
  mkdir -p "${TERMS_LIST%/*}"
  echo "com.mitchellh.ghostty.desktop" > "$TERMS_LIST"
fi

# Ptyxis (la terminal de Fedora) se deja instalada a propósito, como respaldo.

finish
