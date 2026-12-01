# Actualizaciones mediante APT

Desde Konsole o desde **Actualizar paquetes con APT en Konsole** en Control Center, ejecuta `majix-update`. APT sincroniza los índices con comprobación de firmas, presenta el plan y solicita confirmación. APT y dpkg muestran sus propios mensajes de descarga, instalación y configuración. La velocidad solo aparece cuando APT dispone de una medición. La herramienta indica si un paquete creó `/run/reboot-required`.

- `majix-update check` simula el plan con los índices locales. `majix-update refresh` sincroniza los índices.
- `majix-update history` lee el historial nativo de APT, incluidas las rotaciones comprimidas.
- `majix-update status` muestra el kernel, los puntos de almacenamiento y el resultado de `dpkg --audit`.
- `majix-update repair` permite confirmar la configuración de paquetes pendientes y la reparación de dependencias en una raíz convencional. Revisa las acciones y, si un fallo vuelve a aparecer, consulta `/var/log/apt/term.log` y `/var/log/dpkg.log`.
- El temporizador de sistema `majix-apt-refresh.timer` sincroniza el índice remoto oficial tras el arranque y cada dos horas. El servicio requiere una fuente MAJIX configurada y solo refresca sus índices. Plasma consulta el plan local cada 15 minutos y notifica cambios en el conjunto de paquetes pendientes. Los temporizadores de Debian siguen gestionando sus propias fuentes.

## Publicación

GitHub Actions compila `majix-desktop` y `majix-keyring` y guarda los DEB en `majix-apt-verified` después de que QEMU termine correctamente. La prueba instala exactamente el DEB de escritorio del artefacto y comprueba su persistencia. El flujo automático que recibía la clave privada queda retirado.

En MX Linux, instala `gh`, `apt-utils`, `git`, `openssh-client`, `curl`, `gnupg`, `dpkg` y `python3`. Autentica GitHub CLI mediante `gh auth login`, comprueba el acceso SSH a GitHub y ejecuta `majix-publish` sin sudo. Puedes indicar un ID de ejecución. La clave primaria de firma debe estar disponible en GnuPG local. El comando usa GitHub CLI para el artefacto, SSH para subir `gh-pages`, y la clave pública de `main` para comprobar los índices. Conserva los DEB anteriores y espera a que Pages sirva el índice firmado. Configura Pages para publicar desde la raíz de `gh-pages`.

Las ISO Alpha configuran `developer` al arrancar si llevan la clave pública. Las instalaciones anteriores necesitan provisionar una vez la clave pública verificada y una fuente Deb822 con `Suites: developer` y `Signed-By: /usr/share/keyrings/majix-archive-keyring.gpg`. La actualización de `majix-desktop` incorpora el temporizador. Para inspeccionarlo, usa `systemctl list-timers majix-apt-refresh.timer` y `journalctl -u majix-apt-refresh.service`.

## USB y recuperación

Un USB Live con persistencia completa admite actualizar `majix-desktop` mediante el canal de MAJIX. Para el entorno Debian completo y el kernel se necesita una instalación convencional con raíz escribible, `/boot` y, en UEFI, una ESP perteneciente al medio autorizado. La actualización APT convencional conserva paquetes instalados al usar `--no-remove`. En una instalación con GRUB, conserva el paquete del kernel anterior y comprueba su entrada en las opciones avanzadas antes de usar la limpieza de APT.

En Live, el kernel e initramfs arrancan desde el medio original. La recuperación de ese arranque sigue disponible con la entrada de fábrica. Conserva una copia externa de `MAJIX_DATA`. Prueba la recuperación sobre una copia y revisa `dpkg --audit` y los registros. La transición a una raíz portátil convencional y la migración de datos y ajustes requieren pruebas con un medio dedicado y autorización antes de escribir en dispositivos.

## Validación pendiente

GitHub Actions ejecuta una prueba de dos arranques QEMU con un repositorio firmado de prueba. Comprueba la actualización de `majix-desktop` con `majix-update`, su persistencia y el rechazo de un índice alterado. La prueba usa un archivo local en el USB virtual. La validación de una instalación Alpha anterior contra el repositorio público requiere que se active el archivo oficial y se compruebe su publicación real.
