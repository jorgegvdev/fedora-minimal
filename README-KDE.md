# Fedora KDE: post-instalación manual

Guía de comandos para dejar Fedora KDE Plasma listo para usar ("plug and play").
Cada comando lleva arriba una línea que explica para qué sirve.

- Copia y pega **uno por uno**, en una terminal (Konsole), como usuario normal. No uses `sudo` delante de todo el bloque.
- Las secciones marcadas **(opcional)** puedes saltarlas.
- Al terminar la parte 1, reinicia el equipo.

---

## Parte 1: Base del sistema (recomendado para todos)

### 1. Descargas más rápidas

Hace que DNF baje varios paquetes a la vez.
```bash
echo 'max_parallel_downloads=10' | sudo tee -a /etc/dnf/dnf.conf
```

Hace que DNF pruebe los espejos (servidores) y use el más rápido.
```bash
echo 'fastestmirror=True' | sudo tee -a /etc/dnf/dnf.conf
```

### 2. Actualizar el sistema

Instala todas las actualizaciones pendientes.
```bash
sudo dnf -y upgrade --refresh
```

### 3. Repositorios RPM Fusion

Agrega repositorios extra con software que Fedora no incluye (códecs, drivers, Steam).
```bash
sudo dnf install -y \
  https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
  https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
```

Activa el repositorio del códec H.264 de Cisco (para ver video web).
```bash
sudo dnf config-manager setopt fedora-cisco-openh264.enabled=1
```

### 4. Flathub

Agrega la tienda de apps Flatpak más completa (se usa desde Discover).
```bash
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

Quita los filtros de Flathub para ver todas las apps.
```bash
sudo flatpak remote-modify --no-filter --enable flathub
```

### 5. Códecs multimedia

Cambia el ffmpeg limitado de Fedora por el completo.
```bash
sudo dnf -y swap ffmpeg-free ffmpeg --allowerasing
```

Instala los códecs de audio y video del sistema.
```bash
sudo dnf -y group install multimedia --setopt=install_weak_deps=False --exclude=PackageKit-gstreamer-plugin
```

Instala el códec H.264 y herramientas para comprobar la aceleración de video.
```bash
sudo dnf install -y mozilla-openh264 gstreamer1-plugin-openh264 libva-utils
```

Quita un paquete de relleno que choca con el códec real (si dice que no está instalado, ignóralo).
```bash
sudo dnf -y remove noopenh264
```

### 6. Aceleración de video por hardware

Revisa qué tarjeta gráfica tienes y ejecuta **solo** el bloque que corresponda.
```bash
lspci | grep -iE 'vga|3d|display'
```

**Intel**: driver de video acelerado.
```bash
sudo dnf install -y intel-media-driver
```

**AMD**: cambia los drivers de video por los completos.
```bash
sudo dnf -y swap mesa-va-drivers mesa-va-drivers-freeworld --allowerasing
sudo dnf -y swap mesa-vdpau-drivers mesa-vdpau-drivers-freeworld --allowerasing
```

**NVIDIA**: mira la parte 3.

### 7. Snapshots (copias de seguridad del sistema)

Comprueba el sistema de archivos. Si responde `btrfs`, sigue; si no, salta este paso.
```bash
findmnt -no FSTYPE /
```

Instala snapper (crea snapshots) y Btrfs Assistant (programa gráfico para restaurarlos).
```bash
sudo dnf install -y snapper btrfs-assistant
```

Crea la configuración de snapshots para el sistema.
```bash
sudo snapper -c root create-config /
```

Limita cuántos snapshots se guardan para no llenar el disco.
```bash
sudo snapper -c root set-config TIMELINE_CREATE=yes TIMELINE_LIMIT_HOURLY=0 TIMELINE_LIMIT_DAILY=5 TIMELINE_LIMIT_WEEKLY=2 TIMELINE_LIMIT_MONTHLY=1 TIMELINE_LIMIT_YEARLY=0 NUMBER_LIMIT=10 NUMBER_LIMIT_IMPORTANT=5
```

Activa los snapshots automáticos y su limpieza automática.
```bash
sudo systemctl enable --now snapper-timeline.timer snapper-cleanup.timer
```

Crea el primer snapshot, el del sistema recién instalado.
```bash
sudo snapper -c root create -d "Post-instalación limpia" -c important
```

### 8. Firmware

Actualiza el firmware del equipo (BIOS y otros) desde LVFS.
```bash
sudo fwupdmgr refresh --force
sudo fwupdmgr get-updates
sudo fwupdmgr update -y --no-reboot-check
```

### 9. Herramientas básicas

Instala git, GitHub CLI, curl y un monitor de recursos (`btop`).
```bash
sudo dnf install -y git gh curl btop
```

Hace que `main` sea el nombre de rama por defecto en git.
```bash
git config --global init.defaultBranch main
```

### 10. Mantenimiento del disco SSD

Activa la limpieza periódica del SSD (TRIM), que lo mantiene rápido.
```bash
sudo systemctl enable --now fstrim.timer
```

### 11. Cuenta de git y GitHub

Guarda tu nombre y email en git (cámbialos por los tuyos).
```bash
git config --global user.name "Tu Nombre"
git config --global user.email "tu@email.com"
```

Crea una clave SSH para conectarte a GitHub sin contraseña (te pedirá una passphrase).
```bash
ssh-keygen -t ed25519 -C "tu@email.com" -f ~/.ssh/id_ed25519
```

Inicia sesión en GitHub (se abre el navegador) y sube tu clave SSH.
```bash
gh auth login --hostname github.com --git-protocol ssh --web -s admin:public_key
gh ssh-key add ~/.ssh/id_ed25519.pub --title "$(hostname)-$(date +%F)"
```

### 12. Reiniciar

Reinicia para que todo quede aplicado.
```bash
sudo reboot
```

Después de reiniciar, comprueba que el video acelerado funciona (solo Intel/AMD).
```bash
vainfo
```

---

## Parte 2: Extras (opcional, elige lo que quieras)

### Apps de uso diario (Flatpak)

Instala Zed (editor), VLC (video), Bitwarden (contraseñas) y Flatseal (permisos de apps Flatpak).
```bash
sudo flatpak install -y --noninteractive flathub dev.zed.Zed org.videolan.VLC com.bitwarden.desktop com.github.tchx84.Flatseal
```

### Terminal bonita

Instala oh-my-posh (prompt), Atuin (historial), fastfetch (info del sistema) y Stow (enlaza tus dotfiles).
```bash
sudo dnf install -y oh-my-posh atuin fastfetch stow
```

Descarga la fuente CaskaydiaCove Nerd Font (necesaria para los iconos del prompt).
```bash
mkdir -p ~/.local/share/fonts/NerdFonts/CascadiaCode
curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/CascadiaCode.tar.xz | tar -xJ -C ~/.local/share/fonts/NerdFonts/CascadiaCode
```

Actualiza la lista de fuentes del sistema.
```bash
fc-cache -f
```

Después elige la fuente en Konsole: *Configuración → Editar perfil actual → Apariencia → Fuente* → "CaskaydiaCove Nerd Font".

### Herramientas de desarrollo

Instala el compilador, necesario para algunos paquetes de Node.
```bash
sudo dnf install -y gcc gcc-c++ make
```

Instala nvm (gestor de versiones de Node).
```bash
curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.41.0/install.sh | bash
```

Cierra y abre la terminal. Luego instala Node (versión LTS) y márcala como predeterminada.
```bash
nvm install --lts
nvm alias default 'lts/*'
```

Instala pnpm (gestor de paquetes de Node) y lo configura.
```bash
npm install -g pnpm
pnpm setup
```

Instala Claude Code.
```bash
curl -fsSL https://claude.ai/install.sh | bash -s stable
```

Instala gentle-ai. Después abre una terminal nueva y ejecuta `gentle-ai` para configurarlo.
```bash
curl -fsSL https://raw.githubusercontent.com/Gentleman-Programming/gentle-ai/v5.1.0/scripts/install.sh | bash -s -- --method binary --dir "$HOME/.local/bin"
```

### Juegos

Instala Steam, GameMode (más rendimiento al jugar) y MangoHud (muestra FPS).
```bash
sudo dnf install -y steam gamemode mangohud
```

Permite que GameMode ajuste el rendimiento sin pedir contraseña. Reinicia después.
```bash
sudo usermod -aG gamemode "$USER"
```

### Apariencia (versión KDE)

Instala el tema de iconos Papirus.
```bash
sudo dnf install -y papirus-icon-theme
```

Para activarlo: *Configuración del sistema → Apariencia → Iconos* → Papirus.

---

## Parte 3: Solo si tienes GPU NVIDIA

Comprueba que Secure Boot esté **desactivado**. Debe decir `SecureBoot disabled`. Si dice `enabled`, **no sigas**: lee `docs/nvidia.md`.
```bash
mokutil --sb-state
```

Instala el driver de NVIDIA, las librerías CUDA y la aceleración de video.
```bash
sudo dnf install -y akmod-nvidia xorg-x11-drv-nvidia-cuda libva-nvidia-driver
```

Evita que el driver se borre en una limpieza automática de paquetes.
```bash
sudo dnf mark user akmod-nvidia
```

**Solo laptops:** soporte de suspensión, para evitar pantallas negras al despertar.
```bash
sudo dnf install -y xorg-x11-drv-nvidia-power
sudo systemctl enable nvidia-suspend nvidia-resume nvidia-hibernate
```

Espera a que el driver termine de compilarse (hasta ~5 min). **No reinicies** hasta que muestre un número de versión. Si dice "not found", espera y repite.
```bash
modinfo -F version nvidia
```

Cuando muestre la versión, reinicia.
```bash
sudo reboot
```

Comprueba que el driver funciona.
```bash
nvidia-smi
```

---

## Mantenimiento semanal

Actualiza el sistema, las apps Flatpak y el firmware.
```bash
sudo dnf upgrade --refresh
flatpak update
sudo fwupdmgr get-updates
```

Evita `sudo dnf autoremove` sin revisar: puede borrar drivers.
