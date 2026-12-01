#!/usr/bin/env bash
# =====================================================================
#  extras/dev.sh: herramientas de desarrollo.
#  Compilador, nvm + Node LTS, pnpm, Claude Code y gentle-ai.
#  (git y gh ya los instala el núcleo.)
#
#  Uso (como usuario normal):  bash extras/dev.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

NVM_VERSION="v0.41.0"   # https://github.com/nvm-sh/nvm/releases
GENTLE_AI_REF="v5.1.0"  # https://github.com/Gentleman-Programming/gentle-ai/releases (fija el script instalador)

step "Compilador"
# Para módulos nativos de Node (en lugar del grupo development-tools, mucho más pesado)
$DNF gcc gcc-c++ make

step "nvm + Node LTS + pnpm"
export NVM_DIR="$HOME/.nvm"
if [[ ! -s $NVM_DIR/nvm.sh ]]; then
  curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" | bash \
    || warn "No se pudo instalar nvm."
fi
if [[ -s $NVM_DIR/nvm.sh ]]; then
  # nvm.sh no es compatible con 'set -u': se desactiva solo mientras se usa.
  set +u +o pipefail
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"
  run nvm install --lts
  run nvm alias default 'lts/*'
  run npm install -g pnpm
  run pnpm setup   # crea PNPM_HOME y lo añade a ~/.bashrc (para `pnpm add -g`)
  set -u -o pipefail
fi

step "Claude Code"
# Instalador nativo (no depende de la versión de Node activa en nvm).
if ! command -v claude &>/dev/null && [[ ! -x $HOME/.local/bin/claude ]]; then
  # Canal "stable"; el instalador del proveedor verifica el SHA-256 del binario contra su manifiesto.
  curl -fsSL https://claude.ai/install.sh | bash -s stable || warn "No se pudo instalar Claude Code."
fi

step "gentle-ai"
# Capa de configuración para agentes de IA: https://github.com/Gentleman-Programming/gentle-ai
# Solo instala el binario en ~/.local/bin (con checksum verificado). Configurar los
# agentes es interactivo: ejecuta `gentle-ai` después.
if ! command -v gentle-ai &>/dev/null && [[ ! -x $HOME/.local/bin/gentle-ai ]]; then
  curl -fsSL "https://raw.githubusercontent.com/Gentleman-Programming/gentle-ai/${GENTLE_AI_REF}/scripts/install.sh" \
    | bash -s -- --method binary --dir "$HOME/.local/bin" \
    || warn "No se pudo instalar gentle-ai."
fi

finish
echo "Pendiente: abre una terminal nueva (para cargar nvm/pnpm) y ejecuta:  gentle-ai"
