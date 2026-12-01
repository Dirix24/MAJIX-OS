# MAJIX OS — continuidad técnica y recuperación
Fecha: 2026-12-01. Resumen de decisiones y trabajo, no transcripción literal. No contiene secretos.

## 1. Objetivo
Distribución tecnológica portátil Debian 13 AMD64 con KDE Plasma, desarrollo y herramientas modulares. El usuario probó la ISO y confirmó funcionamiento general. Prioridad: actualizar instalaciones anteriores mediante APT, sin descargar ISO por cada cambio de main. Mantener persistencia, notificaciones Plasma y progreso real en Konsole.

## 2. Arquitectura y decisiones
Live-build, USB MAJIX_DATA ext4 con overlay persistente, MAJIX Studio, Control Center, perfiles APT, ZRAM/EarlyOOM. El mecanismo anterior descargaba ISO y usaba slots A/B; reservar ISO para instalación, recuperación o cambios de base. APT actualiza paquetes compatibles; kernel, initramfs y GRUB del Live no se sustituyen necesariamente con APT. Para actualización completa, desarrollar instalación convencional en USB/SSD con raíz escribible.
Flujo: main → GitHub Actions → DEB + SHA256 + commit → QEMU exitoso → autorización local → firma GPG → push SSH a gh-pages → Pages InRelease → detección APT → instalación en Konsole. La compilación es automática; la publicación es manual por decisión del propietario de mantener la clave privada fuera de GitHub. No prometer que cada cambio se distribuye automáticamente.

## 3. Historial verificable
- e55e2a3: temporizador de detección al inicio y cada dos horas, notificación Plasma, Control Center abre sudo majix-update.
- 59c4a0b: publicación condicionada a QEMU del mismo commit, verificación del índice público.
- 0ef8d5c: incorporación de clave pública oficial.
- 198b181: publicación de revocación de subclave de firma comprometida.
- 73a6bb55c4af4edfeef637caad2911d8ec9c6ef4: bin/majix-publish, firma local, publicación automática con secretos desactivada según Codex.
- Ejecución inicial 46743875538: al revisar estaba compilando; QEMU y publicación real no confirmados.
Repositorio: https://github.com/Dirix24/MAJIX-OS
CI: https://github.com/Dirix24/MAJIX-OS/actions/runs/46743875538
Índice: https://dirix24.github.io/MAJIX-OS/apt/dists/developer/InRelease

## 4. Operación desde MX Linux
Instalar dependencias: sudo apt-get install gh apt-utils git openssh-client curl gnupg dpkg python3 (precedido de sudo apt-get update).
Descargar bin/majix-publish desde el commit fijo 73a6bb55c4af4edfeef637caad2911d8ec9c6ef4, verificar SHA256 esperado 148f830a1d90cb3add076d56f0877388ca07d8caa420a788f4a08c2bcf20de2f, instalar con install -Dm755 archivo "$HOME/.local/bin/majix-publish". Revisar código antes de ejecutar. Autenticar gh mediante gh auth login --hostname github.com --web --git-protocol ssh --skip-ssh-key. SSH debe tener acceso de escritura al repositorio.
Primera publicación: gh run watch 46743875538 --repo Dirix24/MAJIX-OS --exit-status; si termina bien, "$HOME/.local/bin/majix-publish" 46743875538.
Futuras publicaciones: "$HOME/.local/bin/majix-publish" (elige última ejecución exitosa de main; puede ser anterior a HEAD). No usar sudo para firmar. El script valida QEMU, commit, SHA256, versiones y keyring, conserva DEB anteriores, firma con primaria y verifica Pages. Actualmente distribuye majix-desktop y majix-keyring; empaquetar otros componentes antes de prometer actualizaciones de todo el sistema. Renovar InRelease antes de su caducidad (14 días según diseño anterior; comprobar código actual).
En MAJIX: sudo majix-update; majix-update history; systemctl list-timers majix-apt-refresh.timer; journalctl -u majix-apt-refresh.service. Verificar comandos disponibles en la versión instalada.

## 5. Seguridad y GitHub
Huella pública primaria: 422E60E39221F34E96CCE7562BD2D3A933CA8BD9. Archivo público packaging/majix-archive-keyring.gpg. Primaria RSA4096 SC, caduca 2028-11-30; subclave E conservada. Subclave S EA7FC09930474039 revocada tras exposición. Nunca reutilizarla. Cambiar contraseña GPG previamente expuesta si no se hizo. Los clientes con keyring antiguo deben recibir la revocación por canal independiente confiable antes de usar APT; no confiar únicamente en una actualización firmada por la clave comprometida.
Settings → Environments → majix-developer: MAJIX_APT_PUBLISH=false; MAJIX_APT_SIGNING_FINGERPRINT = huella primaria. No guardar MAJIX_APT_SIGNING_KEY ni contraseña en GitHub. PAT MAJIX_APT_PAGES_TOKEN se configuró anteriormente según usuario; eliminar/revocar si ya no se usa. Pages debe servir gh-pages raíz; comprobar configuración. Proteger main, limitar permisos y exigir revisión de código/CI. No publicar secretos en chats, repositorio ni PDF.

## 6. Plan de recuperación ante pérdida del equipo
Preparar ahora dos copias cifradas independientes fuera del ordenador, una fuera de casa. En un volumen cifrado montado y verificado, con umask 077, exportar la clave privada primaria y subclaves necesarias con gpg --armor --export-secret-keys HUELLA > majix-secret.asc; exportar clave pública con gpg --export HUELLA > majix-public.gpg; conservar certificado de revocación de ~/.gnupg/openpgp-revocs.d/ y verificar huellas. No subir estos archivos a GitHub. Guardar contraseña fuerte por separado en gestor seguro; conservar códigos de recuperación 2FA GitHub fuera del equipo. Hacer copias de proyectos, configuración y datos USB; clonar main, gh-pages y rama de documentación (git clone --mirror). Probar restauración en entorno aislado sin publicar.
Si se pierde el equipo: recuperar acceso GitHub con 2FA, revocar sesiones/PAT/SSH del equipo perdido, evaluar exposición de GPG; si pudo ser robada la primaria, revocarla y rotar confianza mediante canal independiente. Si copia segura y sin compromiso, importar con gpg --import majix-secret.asc, verificar huella y clave pública oficial, generar nuevo SSH del nuevo equipo, registrar pública en GitHub, gh auth login, clonar repo, reinstalar majix-publish desde versión revisada y probar firma local antes de publicar. Si no hay copia de la primaria, no se puede recuperar desde GitHub: crear nueva clave y distribuir nueva confianza verificable. No desactivar verificación APT. Documentar recuperación y probar trimestralmente.

## 7. Validación pendiente y hoja de ruta
P0: confirmar QEMU, publicar primer InRelease, comprobar firma y actualizar una Alpha anterior con keyring renovado; reiniciar y verificar archivos, paquetes y configuración; probar segundo cambio de main, fallo de red, firmas inválidas, recuperación y hardware real. No afirmar éxito hasta tener evidencia.
P1: LUKS2, protección discos internos, copias, recuperación; Johnny Installer (Calamares o propio), instalación USB/SSD, Silvestre almacenamiento; Michi módulos, empaquetado DEB completo, canales developer/testing/stable, versiones reproducibles, firmas y releases permanentes.
P2: Rex seguridad, Studio y perfiles tecnológicos, UX, pruebas KDE/UEFI/Secure Boot, ARM64. P3: Lab, AI opcional, SDK, estabilidad 1.0.
Para Codex: leer esta guía y contrastar con main actual antes de modificar. No reintroducir descargas ISO como actualización ordinaria ni claves privadas en CI. Mantener QEMU, verificar firmas, no formatear discos sin autorización. Priorizar pruebas y documentación; cambios por PR revisable. Actualizar esta guía con commit, pruebas y resultados reales.
