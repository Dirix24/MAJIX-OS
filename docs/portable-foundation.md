# Base portátil de MAJIX OS Developer

MAJIX OS · Portable Technology OS

**Programa. Diseña. Investiga. Construye.**

## Arquitectura

Debian 13 AMD64, ISO híbrida, Syslinux para BIOS, GRUB para UEFI y KDE Plasma. La raíz de la imagen sigue en SquashFS y Debian Live monta la capa escribible con OverlayFS. El medio existente con `MAJIX_DATA` en ext4 y `/ union` en `persistence.conf` sigue siendo el punto de partida. El menú incluye un arranque de gráficos seguros que conserva los parámetros de persistencia.

| Arquitectura | Ventajas | Trabajo requerido |
| --- | --- | --- |
| Live con OverlayFS (actual) | Arranque desde una imagen de solo lectura, compatibilidad con los USB de la alfa y sesión temporal para diagnóstico. | Mantener juntos el kernel, el initramfs y SquashFS. El contenido acumulado en la capa superior dificulta sustituir limpiamente la imagen base. |
| Instalación completa externa | Actualización del kernel y del initramfs con los mecanismos Debian. LUKS2 y gestión de paquetes sobre una raíz convencional. | Johnny tendría que aislar el disco externo, preparar ambos modos de arranque y validar el traslado entre equipos. Migración y rollback todavía por diseñar. |
| Imagen por ranuras A/B | Selección explícita de la versión anterior cuando falla la nueva. | Exige espacio adicional, bootloader con control de intentos y un modelo de datos que conserve también aplicaciones y configuraciones. |

Se conserva OverlayFS durante esta fase. Antes de cambiar de arquitectura se necesita una migración ensayada sobre copias desechables y dos versiones arrancables. Actualizar el kernel con APT dentro de OverlayFS deja los archivos de arranque de la ISO en su versión anterior.

## Compilar y preparar el medio

1. Compila en Debian 13 AMD64 con `live-build`, `ca-certificates`, `rsync` y privilegios para el chroot y sus montajes. Ejecuta `sudo bash build-live.sh dist` desde la raíz del repositorio.
2. Ejecuta `(cd dist && sha256sum -c SHA256SUMS)`. Para reproducir CI, ejecuta el flujo `MAJIX OS Live AMD64` sobre la rama de desarrollo.
3. Prueba primero la ISO en una VM AMD64 y usa una copia del USB durante la validación. Para un medio que ya arranca con la alfa, consulta [la guía de persistencia](persistencia.md) y conserva una copia externa de `MAJIX_DATA` antes de cambiar sus archivos de arranque.
4. En Plasma, abre MAJIX Control Center o ejecuta `majix-storage --require-full`. El código de salida 0 confirma que se encontró una capa completa escribible. Para validar el medio real, guarda un archivo, apaga normalmente, arranca otra vez y comprueba que reaparece.

La creación de un USB cifrado desde cero y la instalación en microSD con Johnny siguen pendientes. Los lectores internos dependen del firmware del ordenador y de cómo Debian Live clasifique el medio.

## Continuidad de las actualizaciones

MAJIX OS detecta imágenes completas al iniciar sesión y cada dos horas. También puedes buscar una compilación desde Control Center o con `majix-update check`. Para preparar una imagen en una ranura UEFI existente y volver a la imagen anterior, consulta la [guía de actualización por ISO](actualizacion-usb.md). APT sigue instalando paquetes de Debian y las dependencias de los perfiles tecnológicos con su configuración oficial.

El DEB `majix-desktop` se sigue generando como parte de la ISO. El instalador de la imagen lo usa para registrar sus archivos con dpkg. La rama `backup/apt-native` conserva la última implementación histórica del repositorio APT propio.

### Retirar la configuración experimental

Si activaste el canal en una instalación anterior, deshabilita primero `majix-apt-refresh.timer` con `sudo systemctl mask --now majix-apt-refresh.timer`. En imágenes que configuraban la fuente al arrancar, retira o enmascara también `/usr/lib/tmpfiles.d/majix-apt-source.conf` antes de quitar la fuente. En una instalación con systemd, puedes enmascarar esa regla con `sudo ln -s /dev/null /etc/tmpfiles.d/majix-apt-source.conf` si esa ruta no existe.

Revisa el contenido de `/etc/apt/sources.list.d/majix.sources` y retíralo si corresponde al archivo MAJIX retirado. Si instalaste `majix-keyring`, puedes retirarlo con `sudo apt-get remove majix-keyring`. Borra solo las copias manuales de la clave pública MAJIX que ya no uses, por ejemplo `/etc/apt/keyrings/majix-archive.gpg`. Conserva las fuentes y las claves oficiales de Debian. En una sesión Live, comprueba que la persistencia está activa antes de realizar esta limpieza.

En MX Linux, elimina `$HOME/.local/bin/majix-publish` si lo instalaste. En GitHub, retira las variables `MAJIX_APT_PUBLISH` y `MAJIX_APT_SIGNING_FINGERPRINT` y los secretos `MAJIX_APT_SIGNING_KEY` y `MAJIX_APT_PAGES_TOKEN` donde los hayas configurado. Si creaste un token de acceso personal exclusivamente para este flujo, revócalo desde tu cuenta de GitHub. Conserva GitHub Pages para la web de MAJIX, las credenciales de firma de ISO si se usan, tu SSH y tu llavero personal GPG.

## Recuperación

- Si el Centro de control avisa de una sesión temporal, copia los archivos de esa sesión a un destino distinto y escribible antes de apagar. Arranca de nuevo y comprueba los puntos de montaje con `lsblk -f` y `majix-storage`.
- Si el volumen se monta en solo lectura, trabaja con una copia del volumen y examínala desde otro sistema. Evita reparar en línea la partición que respalda la raíz Live. El modo temporal y el de gráficos seguros permiten diagnosticar con el mismo medio.
- Ante una interrupción de APT, comprueba primero la persistencia y ejecuta `sudo dpkg --audit`. Si quedaron paquetes pendientes de configurar, prueba `sudo dpkg --configure -a`. Conserva el paquete firmado anterior y una copia externa de los datos antes de un cambio de versión. Esta fase carece de rollback automático del sistema.

## Verificación

| Comprobación | Alcance |
| --- | --- |
| `sh tests/check-storage.sh` | Casos sintéticos para persistencia completa, parcial, temporal, ausente y en solo lectura. |
| Studio y Control Center | Prueba Qt fuera de pantalla. Creación de proyecto y copia mediante hilo de trabajo con destino simulado. |
| Flujo Live | Genera la ISO, inspecciona entradas BIOS/UEFI, verifica los recursos Plymouth y arranca el kernel en QEMU. Incluye una prueba de dos arranques con un disco USB virtual que comprueba archivo, configuración, paquete, usuario y hash de contraseña. |
| Hardware físico | Pendientes USB y microSD, cifrado, arranque completo UEFI, GPU, autenticación gráfica y mediciones representativas de arranque, memoria y escrituras. |

[Debian Live](https://manpages.debian.org/trixie/live-boot-doc/live-boot.7.en.html) · [APT Secure](https://manpages.debian.org/trixie/apt/apt-secure.8.en.html) · [ZRAM en Debian 13](https://manpages.debian.org/trixie/systemd-zram-generator/zram-generator.conf.5.en.html)
