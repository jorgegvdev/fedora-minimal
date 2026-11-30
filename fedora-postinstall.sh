#!/usr/bin/env bash
# =====================================================================
#  Post-instalación Fedora Workstation (GNOME), para una instalación limpia.
#  Base (DNF, RPM Fusion, Flathub, códecs, snapshots, firmware), herramientas
#  de uso diario y apariencia (Papirus, cursor Mocu, fuentes, extensiones).
#  Las configs (Ghostty, Starship, fastfetch) viven en dotfiles/.
#  Lo interactivo (git, SSH, GitHub) va al final, para que el resto corra solo.
#
#  Ejecutar como usuario normal (NO con sudo):  bash fedora-postinstall.sh
#  Pedirá tu contraseña de sudo una vez.
# =====================================================================
set -uo pipefail

NVM_VERSION="v0.41.0"   # https://github.com/nvm-sh/nvm/releases
NERD_FONTS_VERSION="v3.5.1"   # https://github.com/ryanoasis/nerd-fonts/releases
GENTLE_AI_REF="v5.1.0"        # https://github.com/Gentleman-Programming/gentle-ai/releases (fija el script instalador)

# Cursor Mocu: fijado a un commit exacto (git verifica el hash al descargar).
MOCU_COMMIT="efdd71279b79bf1e2566c38becc5e7c4ab2d900c"            # sevmeyer/mocu-xcursor

# ---------- Logs: carpeta logs/ junto al script, un par de archivos por ejecución ----------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$SCRIPT_DIR/logs"
mkdir -p "$LOG_DIR" || { echo "No pude crear $LOG_DIR"; exit 1; }
STAMP="$(date +%F_%H-%M-%S)"
LOG="$LOG_DIR/postinstall-$STAMP.log"        # todo lo que ocurre
ERRLOG="$LOG_DIR/errores-$STAMP.log"         # solo comandos que fallan y avisos
: > "$ERRLOG"
# Todo (stdout y stderr) -> pantalla + log completo.
# DNF escribe su salida normal por stderr, así que el log de errores NO se
# alimenta de stderr: lo llenan run() y warn() (solo fallos reales).
exec > >(tee -a "$LOG") 2>&1

CURRENT_STEP="inicio"
step() { CURRENT_STEP="$*"; echo -e "\n\e[1;34m==> $*\e[0m"; }
warn() {
  echo -e "\e[1;33m[!] $*\e[0m"
  echo "[$(date +%T)] [$CURRENT_STEP] AVISO: $*" >> "$ERRLOG"
}
# Ejecuta un comando; si falla, lo anota en el log de errores con su código de salida.
run() {
  "$@"; local rc=$?
  if (( rc != 0 )); then
    echo -e "\e[1;31m[x] falló (código $rc): $*\e[0m"
    echo "[$(date +%T)] [$CURRENT_STEP] código $rc: $*" >> "$ERRLOG"
  fi
  return $rc
}
info() { echo -e "\e[1;36m[i] $*\e[0m"; }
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
DOTFILES_URL="https://raw.githubusercontent.com/jorgegvdev/fedora-minimal/main/dotfiles"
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

if [[ $EUID -eq 0 ]]; then
  echo "No lo ejecutes con sudo; ejecútalo como tu usuario."; exit 1
fi
sudo -v || exit 1
# Mantener sudo vivo mientras dura el script
while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done &
KEEPALIVE_PID=$!
trap 'kill "$KEEPALIVE_PID" 2>/dev/null' EXIT

# ---------------------------------------------------------------------
#  Detección (solo hardware y sistema, nunca el escritorio)
# ---------------------------------------------------------------------
FEDORA_VER="$(rpm -E %fedora)"
ROOT_FS="$(findmnt -no FSTYPE / 2>/dev/null || echo unknown)"

# Vendor IDs PCI (fiables): Intel 8086, AMD 1002, NVIDIA 10de
GPU_IDS=""
command -v lspci &>/dev/null || $DNF pciutils
command -v lspci &>/dev/null && GPU_IDS="$(lspci -nn -d ::0300 2>/dev/null; lspci -nn -d ::0302 2>/dev/null; lspci -nn -d ::0380 2>/dev/null)"
HAS_INTEL=no; HAS_AMD=no; HAS_NVIDIA=no
grep -qi '\[8086:' <<<"$GPU_IDS" && HAS_INTEL=yes
grep -qi '\[1002:' <<<"$GPU_IDS" && HAS_AMD=yes
grep -qi '\[10de:' <<<"$GPU_IDS" && HAS_NVIDIA=yes

step "Entorno detectado"
echo "  Fedora: $FEDORA_VER | Raíz: $ROOT_FS | GPU: Intel=$HAS_INTEL AMD=$HAS_AMD NVIDIA=$HAS_NVIDIA"
[[ $HAS_NVIDIA == yes ]] \
  && warn "GPU NVIDIA detectada: el script no instala el driver propietario. Ver docs/nvidia.md."

# ---------------------------------------------------------------------
step "1. Acelerar DNF (descargas en paralelo)"
if ! grep -q '^max_parallel_downloads' /etc/dnf/dnf.conf; then
  echo 'max_parallel_downloads=10' | sudo tee -a /etc/dnf/dnf.conf >/dev/null
fi

# ---------------------------------------------------------------------
step "2. Actualizar el sistema"
run sudo dnf -y upgrade --refresh
# Un rpmdb con versiones duplicadas (típico tras una actualización interrumpida)
# hace fallar luego instalaciones multilib como Steam (i686 vs x86_64).
if [[ -n "$(dnf repoquery --duplicates -q 2>/dev/null)" ]]; then
  warn "Hay paquetes RPM duplicados (actualización previa incompleta); limpiando"
  run sudo dnf -y remove --duplicates
fi

# ---------------------------------------------------------------------
step "3. Repositorios RPM Fusion (free + nonfree)"
$DNF \
  "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${FEDORA_VER}.noarch.rpm" \
  "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${FEDORA_VER}.noarch.rpm"
run sudo dnf config-manager setopt fedora-cisco-openh264.enabled=1

# ---------------------------------------------------------------------
step "4. Flathub completo"
run sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
run sudo flatpak remote-modify --no-filter --enable flathub
# Desactivar el remoto "fedora" de flatpak: evita instalar versiones reempaquetadas
# por Fedora; así todo flatpak viene de Flathub (una sola fuente).
if ! flatpak list --system --columns=origin | grep -qx fedora; then
  sudo flatpak remote-modify --disable fedora 2>/dev/null || true
fi

# ---------------------------------------------------------------------
step "5. Códecs multimedia + aceleración de video por hardware"
run sudo dnf -y swap ffmpeg-free ffmpeg --allowerasing
run sudo dnf -y group install multimedia --setopt=install_weak_deps=False --exclude=PackageKit-gstreamer-plugin
$DNF mozilla-openh264 gstreamer1-plugin-openh264 libva-utils
# noopenh264 (stub de Fedora) choca con openh264 (Cisco): dejar solo el real
if rpm -q noopenh264 openh264 &>/dev/null; then
  run sudo dnf -y remove noopenh264
fi

if [[ $HAS_INTEL == yes ]]; then
  $DNF intel-media-driver
fi
if [[ $HAS_AMD == yes ]]; then
  run sudo dnf -y swap mesa-va-drivers mesa-va-drivers-freeworld --allowerasing || true
  run sudo dnf -y swap mesa-vdpau-drivers mesa-vdpau-drivers-freeworld --allowerasing || true
fi

# ---------------------------------------------------------------------
if [[ $ROOT_FS == btrfs ]]; then
  step "6. Snapshots Btrfs"
  $DNF snapper btrfs-assistant
  if ! sudo snapper list-configs 2>/dev/null | grep -q '^root'; then
    run sudo snapper -c root create-config /
    # Límites conservadores para no llenar el disco
    run sudo snapper -c root set-config \
      TIMELINE_CREATE=yes TIMELINE_LIMIT_HOURLY=0 TIMELINE_LIMIT_DAILY=5 \
      TIMELINE_LIMIT_WEEKLY=2 TIMELINE_LIMIT_MONTHLY=1 TIMELINE_LIMIT_YEARLY=0 \
      NUMBER_LIMIT=10 NUMBER_LIMIT_IMPORTANT=5
  fi
  run sudo systemctl enable --now snapper-timeline.timer snapper-cleanup.timer
  run sudo snapper -c root create -d "Post-instalación limpia" -c important || true
else
  step "6. Snapshots"
  warn "/ es '$ROOT_FS', no Btrfs: omito snapper."
fi

# ---------------------------------------------------------------------
step "7. Firmware (BIOS, EC, etc. vía LVFS)"
sudo fwupdmgr refresh --force || true
sudo fwupdmgr get-updates || true
sudo fwupdmgr update -y --no-reboot-check
rc=$?
# 0 = actualizado, 2 = nada que actualizar (ambos normales)
(( rc == 0 || rc == 2 )) || warn "fwupdmgr update terminó con código $rc."

# ---------------------------------------------------------------------
step "8. Utilidades CLI"
# Sin htop (btop lo cubre), tree (eza --tree) ni wget (curl basta).
$DNF btop fastfetch ncdu ripgrep fd-find fzf bat eza zoxide \
  jq curl unzip 7zip rsync xdg-terminal-exec
# ghostty y starship no están en los repos de Fedora: COPR
# (--skip-unavailable oculta un paquete inexistente: se comprueba después)
# (se prefieren los repos oficiales; el COPR solo si el paquete no está ahí)
install_or_copr ghostty ghostty scottames/ghostty
install_or_copr starship starship atim/starship

# Ghostty como terminal predeterminada (Nautilus "Abrir en terminal", etc.).
# xdg-terminal-exec lee esta lista; si ya tienes la tuya, no se toca.
TERMS_LIST="$HOME/.config/xdg-terminals.list"
if command -v ghostty &>/dev/null && [[ ! -f $TERMS_LIST ]]; then
  mkdir -p "${TERMS_LIST%/*}"
  echo "com.mitchellh.ghostty.desktop" > "$TERMS_LIST"
fi

# Configs (dotfiles/): Ghostty, Starship y fastfetch. Si ya existen, no se tocan.
# Ghostty acepta `config` (antiguo) y `config.ghostty`: si ya hay uno, no se crea el otro.
[[ -e $HOME/.config/ghostty/config ]] \
  || fetch_dotfile ghostty.config "$HOME/.config/ghostty/config.ghostty"
fetch_dotfile starship.toml  "$HOME/.config/starship.toml"
fetch_dotfile fastfetch.jsonc "$HOME/.config/fastfetch/config.jsonc"
# shellcheck disable=SC2016  # debe quedar literal en .bashrc
command -v starship &>/dev/null && ! grep -q 'starship init bash' ~/.bashrc 2>/dev/null \
  && echo 'eval "$(starship init bash)"' >> ~/.bashrc


# ---------------------------------------------------------------------
step "9. Desarrollo"
$DNF git gh
# Compilador para módulos nativos de Node (en lugar del grupo development-tools, mucho más pesado)
$DNF gcc gcc-c++ make

git config --global init.defaultBranch main

# nvm + Node LTS (nvm.sh no es compatible con 'set -u')
export NVM_DIR="$HOME/.nvm"
if [[ ! -s $NVM_DIR/nvm.sh ]]; then
  curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" | bash \
    || warn "No se pudo instalar nvm."
fi
if [[ -s $NVM_DIR/nvm.sh ]]; then
  set +u +o pipefail
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"
  run nvm install --lts
  run nvm alias default 'lts/*'
  run npm install -g pnpm
  run pnpm setup   # crea PNPM_HOME y lo añade a ~/.bashrc (para `pnpm add -g`)
  set -u -o pipefail
fi

# Claude Code: instalador nativo (no depende de la versión de Node activa en nvm).
if ! command -v claude &>/dev/null && [[ ! -x $HOME/.local/bin/claude ]]; then
  # Canal "stable"; el instalador del proveedor verifica el SHA-256 del binario contra su manifiesto.
  curl -fsSL https://claude.ai/install.sh | bash -s stable || warn "No se pudo instalar Claude Code."
fi

# gentle-ai: capa de configuración para agentes de IA (Claude Code, OpenCode...).
# https://github.com/Gentleman-Programming/gentle-ai
# Solo instala el binario en ~/.local/bin (con checksum verificado). Configurar los
# agentes es interactivo: ejecuta `gentle-ai` después del script.
if ! command -v gentle-ai &>/dev/null && [[ ! -x $HOME/.local/bin/gentle-ai ]]; then
  curl -fsSL "https://raw.githubusercontent.com/Gentleman-Programming/gentle-ai/${GENTLE_AI_REF}/scripts/install.sh" \
    | bash -s -- --method binary --dir "$HOME/.local/bin" \
    || warn "No se pudo instalar gentle-ai."
fi

# ---------------------------------------------------------------------
step "10. Juegos (Steam, GameMode, MangoHud)"
$DNF steam gamemode mangohud
run sudo usermod -aG gamemode "$USER"

# ---------------------------------------------------------------------
step "11. Navegador (Helium, predeterminado)"

# Helium (Chromium sin Google, de imput.net). COPR mantenido por el propio proyecto.
if ! rpm -q helium-bin &>/dev/null; then
  run sudo dnf copr enable -y imput/helium && $DNF helium-bin
fi

# Helium como navegador predeterminado (xdg-mime vale para cualquier escritorio;
# xdg-settings además avisa a GNOME/KDE si hay sesión gráfica)
if [[ -f /usr/share/applications/helium.desktop ]]; then
  command -v xdg-mime &>/dev/null || $DNF xdg-utils
  run xdg-mime default helium.desktop \
    x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml
  xdg-settings set default-web-browser helium.desktop 2>/dev/null || true
  info "Helium es el navegador predeterminado"
else
  warn "Helium no está instalado: no se cambia el navegador predeterminado."
fi

# ---------------------------------------------------------------------
step "12. Apps de usuario"
# Solo lo esencial; el resto se instala a mano (flatpak install flathub <id>).
run sudo flatpak install -y --noninteractive flathub \
  dev.zed.Zed org.videolan.VLC com.bitwarden.desktop \
  com.github.tchx84.Flatseal com.mattjakeman.ExtensionManager

# ---------------------------------------------------------------------
step "13. Fuentes e iconos"
FONT_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONT_DIR/NerdFonts" "$FONT_DIR/Outfit"
for font in CascadiaCode; do
  if [[ -z "$(ls -A "$FONT_DIR/NerdFonts/$font" 2>/dev/null)" ]]; then
    mkdir -p "$FONT_DIR/NerdFonts/$font"
    curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/download/${NERD_FONTS_VERSION}/${font}.tar.xz" \
      | tar -xJ -C "$FONT_DIR/NerdFonts/$font" \
      || { warn "No se pudo instalar la fuente $font."; rm -rf "$FONT_DIR/NerdFonts/$font"; }
  fi
done
if [[ ! -f "$FONT_DIR/Outfit/Outfit[wght].ttf" ]]; then
  curl -fsSL -o "$FONT_DIR/Outfit/Outfit[wght].ttf" \
    "https://github.com/google/fonts/raw/main/ofl/outfit/Outfit%5Bwght%5D.ttf" \
    || warn "No se pudo instalar la fuente Outfit."
fi
run fc-cache -f
$DNF papirus-icon-theme

# ---------------------------------------------------------------------
step "14. Cursor Mocu, ajustes y extensiones de GNOME"
# xcursorgen, rsvg-convert y xmlstarlet compilan Mocu.
$DNF git xcursorgen librsvg2-tools xmlstarlet gnome-tweaks

ICON_DIR="$HOME/.local/share/icons"
mkdir -p "$ICON_DIR"

# Cursor Mocu blanco, mano derecha (se compila con make.sh en un commit exacto)
if [[ ! -d $ICON_DIR/Mocu-White-Right ]]; then
  WORK="$(mktemp -d)"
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

# Ajustes de GNOME (solo con sesión gráfica; cambian solo estas claves)
# Sin bus de sesión (p. ej. por SSH) gsettings "funciona" pero no aplica nada: se exige DBUS.
if command -v gsettings &>/dev/null && [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] \
   && gsettings list-schemas 2>/dev/null | grep -qx org.gnome.desktop.interface; then
  run gsettings set org.gnome.desktop.interface icon-theme 'Papirus'
  [[ -d $ICON_DIR/Mocu-White-Right ]] \
    && run gsettings set org.gnome.desktop.interface cursor-theme 'Mocu-White-Right'
  run gsettings set org.gnome.desktop.interface font-name 'Outfit 12'
  run gsettings set org.gnome.desktop.interface monospace-font-name 'CaskaydiaCove Nerd Font 12'
  # Comodidad básica (no toca el dock ni los favoritos)
  run gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,maximize,close'
  run gsettings set org.gnome.desktop.peripherals.touchpad tap-to-click true
  run gsettings set org.gnome.desktop.interface show-battery-percentage true
  run gsettings set org.gnome.desktop.interface clock-show-weekday true

  # Extensiones de GNOME desde extensions.gnome.org (versión para tu GNOME Shell).
  # Se activan en gsettings; aparecen al cerrar sesión y volver a entrar.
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
    info "Extensiones de GNOME listas: cierra sesión y vuelve a entrar para verlas."
  fi
else
  warn "Sin sesión de GNOME: omito los ajustes de iconos, cursor, fuentes y extensiones."
fi

# ---------------------------------------------------------------------
step "15. Limpieza de apps duplicadas o poco usadas"
# Solo se quita lo que está duplicado por algo que instala este script, o que casi
# nadie abre. Nunca autoremove. GNOME Boxes queda fuera a propósito: arrastra ~150
# paquetes de qemu/libvirt y quizá lo uses.
REMOVE=(gnome-tour gnome-maps gnome-weather gnome-contacts gnome-connections)
# Showtime (reproductor de GNOME) queda duplicado si VLC está instalado
REMOVE+=(showtime)
# Ptyxis (terminal de Fedora) queda duplicado si Ghostty está instalado
command -v ghostty &>/dev/null && REMOVE+=(ptyxis)
TO_REMOVE=()
for pkg in "${REMOVE[@]}"; do rpm -q "$pkg" &>/dev/null && TO_REMOVE+=("$pkg"); done
if (( ${#TO_REMOVE[@]} )); then
  run sudo dnf -y remove "${TO_REMOVE[@]}"
else
  info "Nada que limpiar."
fi

# ---------------------------------------------------------------------
step "16. Mantenimiento"
run sudo systemctl enable --now fstrim.timer

# ---------------------------------------------------------------------
#  Cuenta (interactivo): va al final para que el resto corra sin atención
step "17. Cuenta: identidad de git, clave SSH y GitHub"
# Identidad de git: solo se pregunta si falta
if [[ -t 0 ]]; then
  if [[ -z "$(git config --global user.name)" ]]; then
    read -rp "Nombre para git: " GIT_NAME </dev/tty
    [[ -n $GIT_NAME ]] && git config --global user.name "$GIT_NAME"
  fi
  if [[ -z "$(git config --global user.email)" ]]; then
    read -rp "Email para git: " GIT_EMAIL </dev/tty
    [[ -n $GIT_EMAIL ]] && git config --global user.email "$GIT_EMAIL"
  fi
else
  warn "Sin terminal interactiva: omito la identidad de git."
fi

# Clave SSH y alta en GitHub
SSH_KEY="$HOME/.ssh/id_ed25519"
if [[ ! -f $SSH_KEY ]]; then
  if [[ -t 0 ]]; then
    mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
    SSH_COMMENT="$(git config --global user.email)"
    [[ -n $SSH_COMMENT ]] || SSH_COMMENT="$USER@$HOSTNAME"
    run ssh-keygen -t ed25519 -C "$SSH_COMMENT" -f "$SSH_KEY" </dev/tty
  else
    warn "Sin terminal interactiva: omito la clave SSH."
  fi
fi
if [[ -f $SSH_KEY.pub && -t 0 ]]; then
  gh auth status &>/dev/null \
    || run gh auth login --hostname github.com --git-protocol ssh --web -s admin:public_key </dev/tty
  if gh auth status &>/dev/null; then
    if ! gh api user/keys --jq '.[].key' | grep -qF "$(awk '{print $2}' "$SSH_KEY.pub")"; then
      run gh ssh-key add "$SSH_KEY.pub" --title "${HOSTNAME}-$(date +%F)"
    fi
  fi
fi

sleep 1   # dar tiempo a que tee vacíe los buffers
echo -e "\n\e[1;32m✔ Listo.\e[0m"
echo "  Log completo: $LOG"
if [[ -s $ERRLOG ]]; then
  echo -e "  \e[1;33mFallos/avisos: $ERRLOG ($(wc -l < "$ERRLOG") líneas) — revísalo\e[0m"
else
  echo "  Sin fallos registrados."
  rm -f "$ERRLOG"
fi
echo "Pendientes manuales:"
echo "  1. Reinicia el equipo:  sudo reboot  (activa el grupo gamemode y las extensiones de GNOME)"
echo "  2. Inicia sesión en Steam y Bitwarden"
if [[ -x $HOME/.local/bin/gentle-ai ]] || command -v gentle-ai &>/dev/null; then
  echo "  3. Configura tus agentes de IA (interactivo):  gentle-ai"
fi
if [[ $HAS_INTEL == yes || $HAS_AMD == yes ]]; then
  echo "  4. Tras reiniciar, verifica aceleración de video:  vainfo"
fi
if [[ $HAS_NVIDIA == yes ]]; then
  echo "  5. Driver NVIDIA (no instalado por el script): docs/nvidia.md"
fi
