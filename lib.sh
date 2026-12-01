#!/usr/bin/env bash
# =====================================================================
#  lib.sh: funciones compartidas por el núcleo y por los módulos de extras/.
#  No se ejecuta solo: los demás scripts lo cargan con `source`.
#
#  Antes de cargarlo, el script que lo usa debe definir SCRIPT_DIR
#  (la carpeta raíz del repo). De ahí salen logs/ y dotfiles/.
# =====================================================================

# ---------- Logs: carpeta logs/ en la raíz del repo, un par de archivos por ejecución ----------
LOG_DIR="$SCRIPT_DIR/logs"
mkdir -p "$LOG_DIR" || { echo "No pude crear $LOG_DIR"; exit 1; }
STAMP="$(date +%F_%H-%M-%S)"
SCRIPT_NAME="$(basename "${0:-script}" .sh)"
LOG="$LOG_DIR/$SCRIPT_NAME-$STAMP.log"          # todo lo que ocurre
ERRLOG="$LOG_DIR/errores-$SCRIPT_NAME-$STAMP.log" # solo comandos que fallan y avisos
: > "$ERRLOG"
# Todo (stdout y stderr) -> pantalla + log completo.
# DNF escribe su salida normal por stderr, así que el log de errores NO se
# alimenta de stderr: lo llenan run() y warn() (solo fallos reales).
exec > >(tee -a "$LOG") 2>&1

CURRENT_STEP="inicio"
# Anuncia un paso nuevo (y lo recuerda para ponerlo en el log de errores).
step() { CURRENT_STEP="$*"; echo -e "\n\e[1;34m==> $*\e[0m"; }
# Aviso en amarillo; también queda en el log de errores.
warn() {
  echo -e "\e[1;33m[!] $*\e[0m"
  echo "[$(date +%T)] [$CURRENT_STEP] AVISO: $*" >> "$ERRLOG"
}
# Mensaje informativo en cian.
info() { echo -e "\e[1;36m[i] $*\e[0m"; }
# Ejecuta un comando; si falla, lo anota en el log de errores con su código de salida.
run() {
  "$@"; local rc=$?
  if (( rc != 0 )); then
    echo -e "\e[1;31m[x] falló (código $rc): $*\e[0m"
    echo "[$(date +%T)] [$CURRENT_STEP] código $rc: $*" >> "$ERRLOG"
  fi
  return $rc
}
# dnf install que no se detiene por un paquete inexistente (--skip-unavailable), pero
# lo deja anotado: sin esto, un paquete renombrado entre versiones pasaría en silencio.
dnf_install() {
  local tmp rc; tmp="$(mktemp)"
  LC_ALL=C sudo dnf install -y --skip-unavailable "$@" 2>&1 | tee "$tmp"; rc=${PIPESTATUS[0]}
  if (( rc != 0 )); then
    echo -e "\e[1;31m[x] falló (código $rc): dnf install $*\e[0m"
    echo "[$(date +%T)] [$CURRENT_STEP] código $rc: dnf install $*" >> "$ERRLOG"
  fi
  while read -r line; do warn "dnf: $line"; done < <(grep -h 'No match for argument' "$tmp")
  rm -f "$tmp"; return $rc
}
DNF=dnf_install

# Copia una config de dotfiles/ a su destino (junto al script, o desde GitHub).
# Si el destino ya existe no se toca. Uso: fetch_dotfile <archivo> <destino>
DOTFILES_URL="https://raw.githubusercontent.com/jorgegvdev/fedora-minimal/${REPO_REF:-main}/dotfiles"
fetch_dotfile() {
  if [[ -e $2 ]]; then info "Ya existe $2; no lo cambio."; return 0; fi
  mkdir -p "${2%/*}"
  if [[ -f $SCRIPT_DIR/dotfiles/$1 ]]; then
    run cp "$SCRIPT_DIR/dotfiles/$1" "$2"
  else
    curl -fsSL "$DOTFILES_URL/$1" -o "$2" || { warn "No se pudo descargar $1."; rm -f "$2"; }
  fi
}

# Instala <paquete> de los repos oficiales; solo si no existe ahí habilita el COPR.
# Uso: install_or_copr <comando> <paquete> <usuario/proyecto-copr>
install_or_copr() {
  command -v "$1" &>/dev/null && return 0
  if [[ -z "$(dnf repoquery -q "$2" 2>/dev/null)" ]]; then
    run sudo dnf copr enable -y "$3" || return 1
  fi
  $DNF "$2"
  command -v "$1" &>/dev/null \
    || warn "$2 no se instaló: puede que no haya build para Fedora $FEDORA_VER."
}

# ---------- Preparación común ----------
if [[ $EUID -eq 0 ]]; then
  echo "No lo ejecutes con sudo; ejecútalo como tu usuario."; exit 1
fi
sudo -v || exit 1
# Mantener sudo vivo mientras dura el script (proceso en segundo plano)
while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done &
KEEPALIVE_PID=$!
trap 'kill "$KEEPALIVE_PID" 2>/dev/null' EXIT

FEDORA_VER="$(rpm -E %fedora)"

# Detecta qué GPUs hay (solo hardware, nunca el escritorio).
# Vendor IDs PCI: Intel 8086, AMD 1002, NVIDIA 10de.
# Deja HAS_INTEL, HAS_AMD y HAS_NVIDIA en yes/no.
detect_gpus() {
  local ids=""
  command -v lspci &>/dev/null || $DNF pciutils
  command -v lspci &>/dev/null && ids="$(lspci -nn -d ::0300 2>/dev/null; lspci -nn -d ::0302 2>/dev/null; lspci -nn -d ::0380 2>/dev/null)"
  HAS_INTEL=no; HAS_AMD=no; HAS_NVIDIA=no
  grep -qi '\[8086:' <<<"$ids" && HAS_INTEL=yes
  grep -qi '\[1002:' <<<"$ids" && HAS_AMD=yes
  grep -qi '\[10de:' <<<"$ids" && HAS_NVIDIA=yes
  return 0
}

# Cierre común de los módulos de extras/: muestra dónde quedaron los logs.
finish() {
  sleep 1   # dar tiempo a que tee vacíe los buffers
  echo -e "\n\e[1;32m✔ Módulo terminado.\e[0m"
  echo "  Log completo: $LOG"
  if [[ -s $ERRLOG ]]; then
    echo -e "  \e[1;33mFallos/avisos: $ERRLOG ($(wc -l < "$ERRLOG") líneas) — revísalo\e[0m"
  else
    echo "  Sin fallos registrados."
    rm -f "$ERRLOG"
  fi
}
