# Web oficial de MAJIX OS

Esta rama contiene el sitio estático en español. Para verlo en local, ejecuta `python3 -m http.server 8000 --bind 127.0.0.1` en la raíz y abre `http://127.0.0.1:8000/`. Las consultas a GitHub requieren conexión. El contenido esencial está disponible con JavaScript desactivado.

## Descargas

- Alpha usa `latest.json` de la rama `majix-updates`. El valor SHA-256 publicado corresponde al ZIP de GitHub Actions. El artefacto incluye `SHA256SUMS` para comprobar la ISO extraída.
- Stable queda disponible cuando el proyecto publique `stable/latest.json` en esa rama. Esa ruta y los campos siguientes son el contrato propuesto para la web. El sitio pide un objeto JSON con `schema: 1`, `channel: "stable"`, `architecture: "amd64"`, `version` en formato mayor.menor.parche, `published_at` con fecha ISO 8601, `download_size` en bytes, `sha256` en minúsculas y `download_url` con la URL HTTPS de una ISO en GitHub Releases del repositorio oficial.
- El historial muestra las publicaciones de GitHub Releases y los cambios que el manifiesto Alpha enumera. Las cuatro capturas locales muestran una sesión Alpha real en un ASUS X550LC y se han exportado a WebP sin metadatos.

## Publicación

Cuando haya autorización, sube `gh-pages` y selecciona **Settings → Pages → Deploy from a branch → gh-pages → / (root)**. El archivo `.nojekyll` indica que los archivos están listos para servir. La dirección prevista es `https://dirix24.github.io/MAJIX-OS/`. Todas las rutas internas son relativas para que el sitio funcione con el prefijo del repositorio.
