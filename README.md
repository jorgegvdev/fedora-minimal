# fedora-minimal

Post-instalación para Fedora Workstation (GNOME), en dos capas:

- **Núcleo** (`fedora-postinstall.sh`): lo mínimo para que el sistema sea plug and play (DNF, RPM Fusion, Flathub, códecs, aceleración de video, snapshots, firmware).
- **Extras** (`extras/*.sh`): módulos independientes que instalas solo cuando los necesitas (terminal, desarrollo, juegos...).

Solo **instala** cosas. La configuración personal (dotfiles) vive en un repo aparte: [`jorgegvdev/dotfiles-fedora-workstation`](https://github.com/jorgegvdev/dotfiles-fedora-workstation) (privado).

Detecta el hardware en vez de asumirlo, así que sirve en cualquier equipo. Está pensado para ejecutarse una vez por instalación; no migra ni limpia instalaciones anteriores.

## Uso

En una instalación limpia de Fedora (no necesita `git`):

```bash
curl -fsSL https://raw.githubusercontent.com/jorgegvdev/fedora-minimal/main/fedora-postinstall.sh -o fedora-postinstall.sh
bash fedora-postinstall.sh
```

- Ejecútalo como usuario normal, **no** con `sudo`. Pide tu contraseña una vez.
- Corre solo, salvo el paso final de cuenta (interactivo): nombre/email de git, clave SSH (pide passphrase) y login de GitHub en el navegador.
- No clona el repo: para tener `extras/`, hazlo a mano al terminar (ver [Orden recomendado](#orden-recomendado)).
- Si bajas solo `fedora-postinstall.sh`, descarga `lib.sh` (las funciones compartidas) de GitHub por su cuenta. Para probar otra rama, descarga el script de esa rama y ejecútalo con `REPO_REF=<rama> bash fedora-postinstall.sh`.
- Crea `logs/` con dos archivos por ejecución: `<script>-<fecha>.log` (todo) y `errores-<script>-<fecha>.log` (solo fallos y avisos, con el paso y el código de salida; si no hubo ninguno, no se deja).
- Al terminar, reinicia: `sudo reboot`.

> Lee el script antes de ejecutarlo.

## Orden recomendado

Cada módulo es independiente, pero si quieres instalarlos todos, este orden evita problemas:

| # | Paso | Por qué en este lugar |
|---|---|---|
| 1 | `fedora-postinstall.sh` y **reiniciar** | Deja RPM Fusion, Flathub, git y gh, que usa todo lo demás |
| 2 | Clonar el repo (si bajaste solo el script con `curl`) | `gh repo clone jorgegvdev/fedora-minimal ~/Proyectos/fedora-minimal`. El paso de cuenta del núcleo ya dejó git y GitHub listos. Es necesario para tener `extras/` |
| 3 | `extras/nvidia.sh` y **reiniciar** | Solo con GPU NVIDIA. Va antes de `gaming.sh` para que Steam encuentre el driver |
| 4 | `extras/terminal.sh` | Instala la fuente CaskaydiaCove que `apariencia.sh` fija como monoespaciada |
| 5 | `extras/apariencia.sh` | Ejecútalo dentro de la sesión de GNOME (usa `gsettings`) |
| 6 | `extras/apps.sh` | Flatpak: Zed, VLC, Bitwarden... |
| 7 | `extras/navegador.sh` | Helium como navegador predeterminado |
| 8 | `extras/dev.sh` | Al terminar abre una terminal nueva para cargar nvm/pnpm y ejecuta `gentle-ai` |
| 9 | `extras/gaming.sh` y **reiniciar** | Steam y GameMode; el reinicio activa el grupo `gamemode` |

Cada uno se ejecuta con `bash extras/<módulo>.sh`, como usuario normal y sin `sudo`.

## Qué hace el núcleo

1. Acelera DNF (descargas en paralelo) y actualiza el sistema.
2. Agrega **RPM Fusion** (free + nonfree) y el códec H.264 de Cisco.
3. Habilita **Flathub** completo y desactiva el remoto `fedora` de Flatpak.
4. Instala **códecs multimedia** y **aceleración de video**: Intel → `intel-media-driver`; AMD → drivers `freeworld` de Mesa.
5. Si `/` es **Btrfs**, configura **snapper** con límites conservadores.
6. Actualiza el **firmware** vía fwupd/LVFS.
7. Herramientas mínimas: `git`, `gh`, `curl`, `btop`.
8. Ajustes básicos de GNOME: botones de ventana, tap-to-click, batería en % y día en el reloj.
9. Quita apps de GNOME poco usadas (Tour, Maps, Weather, Contacts, Connections). No ejecuta `autoremove`.
10. Activa `fstrim.timer`.
11. **Cuenta** (interactivo): identidad de git, clave SSH y GitHub.

## Extras

Cada módulo es independiente: `bash extras/<módulo>.sh`.

| Módulo | Qué instala |
|---|---|
| `terminal.sh` | oh-my-posh (prompt), Atuin (historial), fastfetch, Stow (para enlazar tus dotfiles) y fuente Nerd Font. La terminal es Ptyxis (la de Fedora) |
| `dev.sh` | gcc/make, nvm + Node LTS, pnpm, Claude Code, [gentle-ai](https://github.com/Gentleman-Programming/gentle-ai) |
| `gaming.sh` | Steam, GameMode, MangoHud (nativos) |
| `navegador.sh` | Helium como navegador predeterminado (Firefox se deja) |
| `apps.sh` | Zed, VLC, Bitwarden, Flatseal, Extension Manager (Flatpak). Quita Showtime |
| `apariencia.sh` | Papirus, cursor Mocu y fuentes Outfit y CaskaydiaCove (se aplican con gsettings) |
| `nvidia.sh` | Driver NVIDIA (akmod). Exige Secure Boot desactivado; en laptops añade suspensión |

## Qué NO hace (a propósito)

- No instala temas GTK ni de shell, ni contenedores, ni bases de datos.
- No gestiona configuración (oh-my-posh, Atuin, fastfetch, `.bashrc`...): eso vive en el repo de dotfiles. Sin ella, oh-my-posh y Atuin quedan instalados pero sin activar en bash. Stow queda listo para que enlaces tu repo de dotfiles con `stow <paquete>`.
- No ejecuta `dnf autoremove`, que puede borrar drivers marcados como dependencia.

## Después del script

- [docs/despues-del-script.md](docs/despues-del-script.md) — Steam, mantenimiento semanal y extras opcionales (Docker).
- [docs/nvidia.md](docs/nvidia.md) — detalles de NVIDIA y Secure Boot.

## Limitaciones

- Solo Fedora con `dnf` (Workstation). **No** sirve en Fedora Atomic (Silverblue, Kinoite, Bazzite).
- Probado en una VM limpia de Fedora 45 con GPU Intel: núcleo y extras, salvo `nvidia.sh`. Tras los últimos cambios se volvieron a probar el núcleo, `terminal.sh` y `apariencia.sh`; `dev.sh`, `apps.sh`, `navegador.sh` y `gaming.sh` no cambiaron desde su prueba. Las ramas de AMD y NVIDIA no se han ejecutado en hardware real.
- Helium se instala desde el COPR de su propio proyecto: puede no tener build para tu versión de Fedora.
- Los nombres de paquetes pueden cambiar entre versiones. Los scripts no se detienen por un fallo puntual; revisa el log.
