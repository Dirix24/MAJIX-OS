# Actualización USB por ranuras en UEFI

Esta función experimental usa tres ubicaciones. El medio original conserva su ISO de fábrica, la partición ext4 `MAJIX_DATA` sigue alojando la persistencia y una partición ext4 distinta llamada `MAJIX_UPDATES` aloja las imágenes de prueba. Cada imagen de la generación actual ocupa cerca de 2,5 GiB. Reserva al menos 6 GiB para dos ranuras y espacio adicional para almacenar temporalmente el ZIP. El esquema validado usa un solo USB con particiones separadas. La visibilidad de un segundo USB en GRUB depende del firmware y queda fuera del esquema validado. Para preparar un medio nuevo con dos ranuras, usa al menos 16 GB.

La ISO desde la que arranca el firmware debe incluir el menú actualizado de GRUB. Un USB Alpha 5 preparado con la partición `MAJIX_UPDATES` puede iniciar una imagen nueva desde sus entradas A y B. El menú del firmware sigue siendo el de la ISO de fábrica. Para ver el menú simplificado desde el primer arranque, el medio debe arrancar directamente desde una ISO Alpha 6 o posterior. En el esquema habitual de 8 GB, reservar espacio para actualizaciones en el mismo dispositivo requiere migrar o redimensionar particiones. Conserva una copia externa de `MAJIX_DATA` antes de preparar otro esquema. La implementación actual requiere UEFI.

## Preparar y probar una imagen

1. Monta la partición USB `MAJIX_UPDATES`. Dentro crea `majix-updates` y concede permisos de escritura al usuario Live.
2. Descarga el ZIP de la última compilación verificada desde GitHub Actions. El preparador compara su SHA-256 con el índice publicado desde CI, verifica la ISO contra el manifiesto incluido y publica un archivo completo en una ranura libre. Ambas verificaciones deben pasar.
3. En el Centro de control elige **Preparar actualización en una ranura USB** y selecciona el ZIP, el montaje y la ranura libre A o B. También puedes ejecutar `majix-stage-update ARTEFACTO.zip MONTAJE --slot A`.
4. Reinicia y elige **Probar actualizacion A** o **B**. En Alpha 6, estas opciones aparecen dentro de **Actualizaciones USB (UEFI)** cuando hay una imagen preparada. En el USB de Alpha 5 aparecen directamente en el menú principal. La partición que guarda la ISO debe ser distinta de `MAJIX_DATA`, porque Debian Live excluye el dispositivo que aloja la ISO de su búsqueda de persistencia.
5. Comprueba la persistencia con `majix-storage --require-full` y revisa tus aplicaciones y ajustes.

## Terminal y compatibilidad

Usa `majix-update status` para ver la compilación, el kernel y la persistencia.
`majix-update`, `majix-update check` y `majix-update check --image` consultan la imagen completa. Los paquetes de Debian y los perfiles tecnológicos siguen usando APT con los repositorios y las claves de Debian.

Para preparar un ZIP oficial que ya hayas descargado, ejecuta `majix-update upgrade ARTEFACTO.zip MONTAJE --slot A` como usuario con permiso de escritura en la partición de actualizaciones. El comando requiere una ranura libre y comprueba el SHA-256 antes de preparar la imagen.

Si el commit instalado queda fuera del historial del índice, el comprobador y el preparador consultan la ascendencia de ambos commits en el repositorio oficial. Esto requiere conexión y solo admite una compilación publicada posterior. Si GitHub no puede verificar la relación, conserva la imagen en uso.

## Recuperación

La entrada de fábrica permanece como predeterminada. Selecciona la entrada original o una ranura anterior si la nueva imagen falla. El preparador nunca sobrescribe una ranura ocupada. La selección automática de una versión nueva como predeterminada queda pendiente.

La recuperación cambia la imagen de arranque. Ambas imágenes comparten la capa escribible de `MAJIX_DATA`, de modo que los cambios hechos por aplicaciones en esa capa también quedan presentes al volver a una imagen anterior. Para recuperar esos cambios necesitas una copia aparte.

En QEMU con OVMF, GRUB arrancó una ISO de prueba desde la ranura A y la sesión escribió un archivo que se comprobó después en el ext4 separado de persistencia. La prueba usó discos virtuales.

## Compilación y publicación

En un entorno Debian 13 AMD64 con live-build, ejecuta `sudo bash build-live.sh /ruta/de/salida`.
Los envíos a `main` compilan y prueban la ISO en GitHub Actions. La publicación conserva el índice de la compilación verificada más reciente en `majix-updates`. Cada imagen de CI tiene un commit y una versión `0.1.0~alpha.N`, donde N es el número de ejecución. Las versiones anteriores del actualizador siguen reconociendo el mismo índice.

El kernel y sus cabeceras se seleccionan mediante los metapaquetes AMD64 de Debian 13. Las actualizaciones de kernel para el USB se prueban arrancando una ISO nueva con el kernel, módulos e initramfs correspondientes. El índice actual vincula las sumas SHA-256 publicadas por GitHub y las descargas aún provienen de GitHub Actions.

### Publicación numerada con firma

El flujo incluye una opción de publicación de versiones `alpha.N` como GitHub Releases. Para habilitarla en el repositorio, configura `MAJIX_IMAGE_RELEASES=true`, la variable `MAJIX_IMAGE_SIGNING_FINGERPRINT` con los 40 dígitos hexadecimales en mayúsculas de la clave OpenPGP, y el secreto `MAJIX_IMAGE_SIGNING_KEY` con su clave privada de firma para CI. Usa una clave dedicada a imágenes y guarda su copia y su certificado de revocación fuera de CI. La clave pública debe distribuirse por una vía de confianza independiente. La rama `majix-updates` sigue exponiendo el índice compatible con las versiones instaladas.

La publicación parte de la ISO que superó el trabajo de compilación y pruebas. Si mide más de 1900 MiB, el flujo la divide en partes numeradas para alojarla en GitHub. `image.json` contiene la versión, el commit, el historial y los tamaños y hashes SHA-256 de las partes y de la ISO completa. `image.json.sig` firma los bytes del manifiesto. El índice enlaza el manifiesto y su firma después de publicar la versión. Los enlaces versionados se mantienen mientras se conserven la versión y sus archivos en GitHub.

Para comprobar una descarga con una clave ya verificada por una vía independiente, ejecuta:

```bash
gpgv --keyring /ruta/clave-publica-verificada.gpg image.json.sig image.json
```

Comprueba el tamaño y SHA-256 de cada archivo frente al manifiesto firmado. Si hay partes, concaténalas en el orden de `parts` y verifica el tamaño y SHA-256 de la ISO resultante frente a `image`. Si falla alguna comprobación, descarta la descarga. Si se interrumpe una publicación antes de hacerla pública, una reejecución del mismo flujo puede reanudar el borrador. Una versión pública con archivos diferentes requiere una compilación nueva.

La generación de partes, su recomposición y la detección de alteraciones en el manifiesto firmado tienen prueba local. Antes de activar la opción en producción, queda validar una publicación de extremo a extremo en GitHub Actions. El Centro de control sigue usando el preparador de ZIP y la selección UEFI descritos arriba.

### Requisitos pendientes para el arranque automático

La transición a A/B automático requiere un cargador capaz de registrar de forma fiable un intento pendiente antes de iniciar la ISO, una confirmación tras verificar el arranque y un retorno a la última imagen válida cuando la confirmación no llega. En los USB cuyo cargador original vive en una ISO de solo lectura, se requiere una vía de migración del arranque compatible con el medio existente. La capa de sistema compartida de `MAJIX_DATA` también requiere un plan de copia y migración reversible para paquetes, ajustes y aplicaciones antes de activarla con una imagen nueva.

La prueba de aceptación debe usar QEMU con OVMF y discos desechables. Debe instalar desde una versión anterior, validar el arranque y un segundo reinicio con la nueva versión, comparar proyectos, paquetes y ajustes persistentes, y verificar la recuperación ante una descarga alterada, espacio insuficiente, instalación interrumpida y arranque sin confirmación. Un disco interno virtual con contenido conocido permite verificar que el proceso lo deja intacto. Hasta superar esa matriz, usa la entrada de fábrica y una copia externa de `MAJIX_DATA` para la recuperación.
