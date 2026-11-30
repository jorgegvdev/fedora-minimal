# fedora-minimal

Post-instalación para Fedora Workstation: base estable (DNF, RPM Fusion, Flathub, códecs, snapshots, firmware) más mis herramientas de uso diario. Sin interruptores: lo que no quieras, bórralo del script.

Sirve en cualquier equipo, porque detecta el hardware en vez de asumirlo.

## Uso

En una instalación limpia de Fedora (no necesita `git`). Está pensado para ejecutarse una sola vez ahí; no migra ni limpia instalaciones anteriores:

```bash
curl -fsSL https://raw.githubusercontent.com/jorgegvdev/fedora-minimal/main/fedora-postinstall.sh -o fedora-postinstall.sh
bash fedora-postinstall.sh
```

- Ejecútalo como usuario normal, **no** con `sudo`. Pide tu contraseña una vez.
- Corre solo, salvo un último paso interactivo (cuenta): pregunta nombre/email de git si faltan, crea la clave SSH (pide passphrase) y abre el login de GitHub en el navegador.
- Crea una carpeta `logs/` junto al script con dos archivos por ejecución: `postinstall-<fecha>.log` (todo) y `errores-<fecha>.log` (solo comandos que fallaron y avisos, incluidos los paquetes de dnf que no existen, con el paso y el código de salida; si no hubo ninguno, no se deja).
- Al terminar, reinicia: `sudo reboot`.

> Lee el script antes de ejecutarlo.

## Qué hace

Todo corre siempre, sin interruptores: el script es mío y se moldea editándolo.

1. Acelera DNF (descargas en paralelo) y actualiza el sistema.
2. Agrega **RPM Fusion** (free + nonfree) y habilita el códec H.264 de Cisco.
3. Habilita **Flathub** completo y desactiva el remoto `fedora` de Flatpak (una sola fuente).
4. Instala **códecs multimedia** (`ffmpeg`, GStreamer) y **aceleración de video** según la GPU: Intel → `intel-media-driver`; AMD → drivers `freeworld` de Mesa. Avisa si hay una GPU NVIDIA (ver [docs/nvidia.md](docs/nvidia.md)).
5. Si `/` es **Btrfs**, configura **snapper** con límites conservadores.
6. Actualiza el **firmware** vía fwupd/LVFS.
7. **CLI**: btop, fastfetch, ncdu, ripgrep, fd, fzf, bat, eza, zoxide, jq, curl, unzip, 7zip, rsync; **ghostty** y **starship** (repos oficiales; COPR solo si no están ahí). Ghostty queda como terminal predeterminada y **sin tema** (lo eliges tú). Las configs de Ghostty, Starship y fastfetch salen de [`dotfiles/`](dotfiles/) y, si ya existen, no se sobrescriben.
8. **Desarrollo**: git, gh, gcc/make, nvm + Node LTS, pnpm (con `pnpm setup`), Claude Code (instalador nativo, canal `stable`) y [gentle-ai](https://github.com/Gentleman-Programming/gentle-ai) (tag fijo, solo el binario).
9. **Juegos**: Steam, GameMode y MangoHud nativos.
10. **Navegador**: **Helium** (COPR oficial `imput/helium`) como predeterminado. Firefox se deja.
11. **Apps** (Flatpak): Zed, VLC, Bitwarden, Flatseal y Extension Manager. Cualquier otra se instala a mano con `flatpak install flathub <id>`.
12. **Fuentes e iconos**: CaskaydiaCove Nerd Font y Outfit en `~/.local/share/fonts`; `papirus-icon-theme`.
13. **Cursor y GNOME**: compila el cursor **Mocu** blanco (commit fijado). Con sesión de GNOME aplica por `gsettings` iconos Papirus, cursor Mocu-White-Right, fuente Outfit 12 y monoespaciada CaskaydiaCove Nerd Font 12, botones de ventana con minimizar/maximizar, tap-to-click, batería en % y día de la semana en el reloj. Instala y activa las extensiones Vitals, RunCat, AppIndicator y Dashcraft (aparecen al reiniciar sesión). No toca el dock ni los favoritos.
14. **Limpieza**: quita apps de GNOME duplicadas o poco usadas (Tour, Maps, Weather, Contacts, Connections, Showtime y Ptyxis). No quita GNOME Boxes ni ejecuta `autoremove`.
15. Activa `fstrim.timer`.
16. **Cuenta** (último paso, interactivo): identidad de git, clave SSH y login de GitHub.

## Qué NO hace (a propósito)

- En el escritorio solo toca iconos, cursor, fuentes y las 4 extensiones indicadas. No instala temas GTK ni de shell.
- No instala contenedores (Docker/Podman) ni servidores de base de datos.
- No instala el driver propietario de NVIDIA. Ver [docs/nvidia.md](docs/nvidia.md).
- No ejecuta `dnf autoremove`, que puede borrar drivers marcados como dependencia.

## Después del script

- [docs/despues-del-script.md](docs/despues-del-script.md) — configurar Steam, mantenimiento semanal y extras opcionales (Docker).
- [docs/nvidia.md](docs/nvidia.md) — solo si el equipo tiene GPU NVIDIA.

## Limitaciones

- Solo Fedora con `dnf` (Workstation). **No** sirve en Fedora Atomic (Silverblue, Kinoite, Bazzite), que usa `rpm-ostree`.
- Probado en Fedora 45 con GPU Intel. Las ramas de AMD y NVIDIA no se han ejecutado.
- ghostty y starship dependen de repos COPR de terceros (Helium usa el COPR de su propio proyecto): pueden no tener build para tu versión de Fedora.
- Los nombres de paquetes pueden cambiar entre versiones de Fedora. El script no se detiene por un fallo puntual; revisa el log.
