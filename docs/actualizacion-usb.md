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
`majix-update check --image` consulta imágenes completas. Los comandos `check`, `refresh` y `apply` conservan su función para el canal de paquetes MAJIX firmado.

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
