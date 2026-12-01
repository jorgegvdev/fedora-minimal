#!/usr/bin/env bash
# =====================================================================
#  extras/nvidia.sh: driver propietario de NVIDIA (RPM Fusion, akmod).
#  Pensado para Secure Boot DESACTIVADO. Si está activado se detiene,
#  porque habría que firmar el módulo antes (ver docs/nvidia.md).
#  En laptops híbridas (Intel/AMD + NVIDIA) añade suspensión correcta
#  y VA-API. Requiere RPM Fusion, que ya agrega el núcleo.
#
#  Uso (como usuario normal):  bash extras/nvidia.sh
# =====================================================================
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib.sh"

step "Comprobaciones previas"
detect_gpus
if [[ $HAS_NVIDIA != yes ]]; then
  warn "No detecto GPU NVIDIA: no instalo nada."
  finish; exit 0
fi
command -v mokutil &>/dev/null || $DNF mokutil
# Con Secure Boot activo el kernel rechaza el módulo sin firmar.
if mokutil --sb-state 2>/dev/null | grep -qi 'enabled'; then
  warn "Secure Boot está ACTIVADO: no instalo el driver. Sigue 'Si usas Secure Boot' en docs/nvidia.md."
  finish; exit 1
fi
# Laptop = hay batería. Solo ahí se instala el soporte de suspensión.
IS_LAPTOP=no
compgen -G "/sys/class/power_supply/BAT*" >/dev/null && IS_LAPTOP=yes

step "Driver NVIDIA"
# akmod-nvidia compila el módulo del kernel en cada actualización de kernel.
# xorg-x11-drv-nvidia-cuda trae nvidia-smi y las librerías CUDA/NVENC.
$DNF akmod-nvidia xorg-x11-drv-nvidia-cuda libva-nvidia-driver
# "mark user" evita que `dnf autoremove` borre el driver.
run sudo dnf mark user akmod-nvidia

if [[ $IS_LAPTOP == yes ]]; then
  step "Laptop: suspensión y ahorro de energía"
  $DNF xorg-x11-drv-nvidia-power
  # Evita pantallas negras al suspender o despertar.
  run sudo systemctl enable nvidia-suspend nvidia-resume nvidia-hibernate
fi

step "Esperar la compilación del módulo"
# akmods compila en segundo plano (hasta ~5 min). Reiniciar antes = pantalla negra.
for _ in $(seq 1 60); do
  [[ -n "$(modinfo -F version nvidia 2>/dev/null)" ]] && break
  sleep 10
done
if [[ -n "$(modinfo -F version nvidia 2>/dev/null)" ]]; then
  info "Módulo listo: versión $(modinfo -F version nvidia)"
else
  warn "El módulo aún no aparece. NO reinicies: espera y repite 'modinfo -F version nvidia'."
fi

finish
echo "Pendiente: sudo reboot, y luego verifica con:  nvidia-smi"
echo "Para usar la NVIDIA a demanda en laptop híbrida: switcherooctl launch <app>"
