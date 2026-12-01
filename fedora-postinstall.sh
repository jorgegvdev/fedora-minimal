#!/usr/bin/env bash
# =====================================================================
#  Post-instalación Fedora Workstation (GNOME): el NÚCLEO.
#  Deja el sistema plug and play: DNF rápido, RPM Fusion, Flathub, códecs,
#  aceleración de video, snapshots, firmware y una limpieza mínima.
#  Todo lo demás (terminal, desarrollo, juegos...) vive en extras/ y se
#  instala cuando lo necesites.
#
#  Ejecutar como usuario normal (NO con sudo):  bash fedora-postinstall.sh
#  Pedirá tu contraseña de sudo una vez.
# =====================================================================
set -uo pipefail

# Carpeta donde está este script (la raíz del repo si lo clonaste).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_SLUG="jorgegvdev/fedora-minimal"
REPO_DIR="$HOME/Proyectos/fedora-minimal"
# Rama de la que se descargan lib.sh y los dotfiles, y que se clona al final.
# Para probar otra rama:  REPO_REF=mi-rama bash fedora-postinstall.sh
REPO_REF="${REPO_REF:-main}"

# Cargar las funciones compartidas. Si bajaste solo este archivo con curl,
# lib.sh no está al lado: se descarga de GitHub a un archivo temporal.
if [[ -f $SCRIPT_DIR/lib.sh ]]; then
  # shellcheck disable=SC1091
  source "$SCRIPT_DIR/lib.sh"
else
  LIB_TMP="$(mktemp)"
  curl -fsSL "https://raw.githubusercontent.com/$REPO_SLUG/$REPO_REF/lib.sh" -o "$LIB_TMP" \
    || { echo "No pude descargar lib.sh"; exit 1; }
  # shellcheck disable=SC1090
  source "$LIB_TMP"
fi

ROOT_FS="$(findmnt -no FSTYPE / 2>/dev/null || echo unknown)"
detect_gpus

step "Entorno detectado"
echo "  Fedora: $FEDORA_VER | Raíz: $ROOT_FS | GPU: Intel=$HAS_INTEL AMD=$HAS_AMD NVIDIA=$HAS_NVIDIA"
[[ $HAS_NVIDIA == yes ]] \
  && warn "GPU NVIDIA detectada: instálala después con extras/nvidia.sh."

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
step "8. Herramientas mínimas"
# git y gh: para tu cuenta de GitHub y clonar el repo (paso 12).
# curl: para descargar cosas. btop: monitor de recursos en la terminal.
$DNF git gh curl btop
git config --global init.defaultBranch main

# ---------------------------------------------------------------------
step "9. Ajustes básicos de GNOME"
# Solo con sesión gráfica. Sin bus de sesión (p. ej. por SSH) gsettings
# "funciona" pero no aplica nada, por eso se exige DBUS_SESSION_BUS_ADDRESS.
if command -v gsettings &>/dev/null && [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] \
   && gsettings list-schemas 2>/dev/null | grep -qx org.gnome.desktop.interface; then
  run gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,maximize,close'
  run gsettings set org.gnome.desktop.peripherals.touchpad tap-to-click true
  run gsettings set org.gnome.desktop.interface show-battery-percentage true
  run gsettings set org.gnome.desktop.interface clock-show-weekday true
else
  warn "Sin sesión de GNOME: omito los ajustes básicos."
fi

# ---------------------------------------------------------------------
step "10. Limpieza de apps de GNOME que casi nadie abre"
# Nunca autoremove. GNOME Boxes queda fuera a propósito: arrastra ~150
# paquetes de qemu/libvirt y quizá lo uses.
REMOVE=(gnome-tour gnome-maps gnome-weather gnome-contacts gnome-connections)
TO_REMOVE=()
# Solo se intenta quitar lo que realmente está instalado.
for pkg in "${REMOVE[@]}"; do rpm -q "$pkg" &>/dev/null && TO_REMOVE+=("$pkg"); done
if (( ${#TO_REMOVE[@]} )); then
  run sudo dnf -y remove "${TO_REMOVE[@]}"
else
  info "Nada que limpiar."
fi

# ---------------------------------------------------------------------
step "11. Mantenimiento"
run sudo systemctl enable --now fstrim.timer

# ---------------------------------------------------------------------
#  Cuenta (interactivo): va al final para que el resto corra sin atención
step "12. Cuenta: identidad de git, clave SSH y GitHub"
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

# ---------------------------------------------------------------------
step "13. Clonar el repo (para tener extras/)"
# Si bajaste solo este script con curl, aquí consigues el repo completo.
# Si ya lo ejecutas desde un clon (existe extras/), no hace falta.
if [[ -d $SCRIPT_DIR/extras ]]; then
  info "Ya estás en el repo: $SCRIPT_DIR"
elif [[ -d $REPO_DIR ]]; then
  info "Ya existe $REPO_DIR; no lo toco."
elif gh auth status &>/dev/null; then
  mkdir -p "${REPO_DIR%/*}"
  run gh repo clone "$REPO_SLUG" "$REPO_DIR" -- --branch "$REPO_REF"
else
  warn "Sin login de GitHub: no pude clonar el repo. Clónalo a mano: gh repo clone $REPO_SLUG"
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
echo "Siguientes pasos:"
echo "  1. Reinicia el equipo:  sudo reboot"
echo "  2. Instala lo que necesites desde el repo (cada módulo es independiente):"
echo "       cd $REPO_DIR && ls extras/   →   bash extras/<módulo>.sh"
if [[ $HAS_INTEL == yes || $HAS_AMD == yes ]]; then
  echo "  3. Tras reiniciar, verifica aceleración de video:  vainfo"
fi
if [[ $HAS_NVIDIA == yes ]]; then
  echo "  4. Driver NVIDIA: bash extras/nvidia.sh"
fi
