const repository = "https://github.com/Dirix24/MAJIX-OS";
const manifests = "https://raw.githubusercontent.com/Dirix24/MAJIX-OS/majix-updates/";
const releasesApi = "https://api.github.com/repos/Dirix24/MAJIX-OS/releases";
const hash = /^[a-f0-9]{64}$/;
const commit = /^[a-f0-9]{40}$/;

async function readJson(url) {
  const response = await fetch(url, {
    credentials: "omit", referrerPolicy: "no-referrer", redirect: "error",
    signal: AbortSignal.timeout(8000),
  });
  if (response.status === 404) return null;
  if (!response.ok) throw new Error("GitHub no respondió correctamente");
  return response.json();
}

export function releaseAsset(value) {
  if (typeof value !== "string") return null;
  try {
    const url = new URL(value);
    if (url.origin === "https://github.com" && !url.username && !url.password &&
        /^\/Dirix24\/MAJIX-OS\/releases\/download\/[^/]+\/[^/]+\.iso$/i.test(url.pathname) &&
        !url.search && !url.hash) return url.href;
  } catch {
    return null;
  }
  return null;
}

export function stableRelease(data) {
  if (data?.schema !== 1 || data.channel !== "stable" || data.architecture !== "amd64" ||
      !/^\d+\.\d+\.\d+$/.test(data.version) ||
      typeof data.sha256 !== "string" || !hash.test(data.sha256) ||
      !Number.isFinite(Date.parse(data.published_at)) ||
      !Number.isSafeInteger(data.download_size) || data.download_size <= 0) return null;
  const url = releaseAsset(data.download_url);
  return url ? { ...data, url } : null;
}

export function alphaRelease(data, now = Date.now()) {
  if (data?.schema !== 1 || (data.channel ?? "alpha") !== "alpha" ||
      (data.architecture ?? "amd64") !== "amd64" || !commit.test(data.commit) ||
      !/^sha256:[a-f0-9]{64}$/.test(data.digest) ||
      !Number.isSafeInteger(data.run_id) || data.run_id <= 0 ||
      !Number.isSafeInteger(data.artifact_id) || data.artifact_id <= 0 ||
      !Array.isArray(data.history) || data.history[0]?.[0] !== data.commit) return null;
  return { ...data, expired: !(Date.parse(data.expires_at) > now) };
}

function formatMeta(data) {
  const date = Date.parse(data.published_at);
  const size = data.download_size;
  return [
    "AMD64",
    Number.isFinite(date) ? new Intl.DateTimeFormat("es", { dateStyle: "medium", timeZone: "UTC" }).format(date) : null,
    Number.isSafeInteger(size) && size > 0 ? `${(size / 1024 ** 3).toFixed(2)} GiB` : null,
  ].filter(Boolean).join(" · ");
}

const element = (id) => document.getElementById(id);
function reveal(id, content) {
  element(id).textContent = content;
  element(id).hidden = false;
}
function addLink(list, label, url) {
  const item = document.createElement("li");
  const link = document.createElement("a");
  link.textContent = label;
  link.href = url;
  item.append(link);
  list.append(item);
  list.hidden = false;
}

async function showStable() {
  try {
    const data = await readJson(manifests + "stable/latest.json");
    if (data === null) {
      reveal("stable-status", "Todavía no hay una ISO Stable en el manifiesto oficial.");
      return;
    }
    const release = stableRelease(data);
    if (!release) throw new Error("Manifiesto Stable inválido");
    reveal("stable-status", `MAJIX OS ${release.version}`);
    reveal("stable-meta", formatMeta(release));
    reveal("stable-digest", `SHA-256 de la ISO · ${release.sha256}`);
    element("stable-link").href = release.url;
    element("stable-link").hidden = false;
  } catch {
    reveal("stable-status", "La consulta de Stable falló. Vuelve a intentarlo más tarde.");
  }
}

async function showAlpha() {
  try {
    const data = alphaRelease(await readJson(manifests + "latest.json"));
    if (!data) throw new Error("Manifiesto Alpha inválido");
    const title = /^0\.1\.0~alpha\.[1-9][0-9]*$/.test(data.version)
      ? data.version : `Compilación ${data.commit.slice(0, 7)}`;
    reveal("alpha-title", title);
    reveal("alpha-status", data.expired
      ? "El artefacto de esta compilación ha caducado."
      : "Descarga el artefacto verificado desde su ejecución en GitHub Actions.");
    reveal("alpha-meta", formatMeta(data));
    reveal("alpha-digest", `SHA-256 del ZIP · ${data.digest.slice(7)}`);
    const link = element("alpha-link");
    link.href = `${repository}/actions/runs/${data.run_id}`;
    link.textContent = data.expired ? "Ver ejecución ↗" : "Abrir descarga en GitHub ↗";
    for (const record of data.history.slice(0, 6)) {
      if (!Array.isArray(record) || !commit.test(record[0]) || typeof record[1] !== "string") continue;
      addLink(element("changes-list"), record[1].slice(0, 180), `${repository}/commit/${record[0]}`);
    }
  } catch {
    reveal("alpha-status", "La consulta de Alpha falló. Puedes abrir el manifiesto directamente.");
  }
}

async function showHistory() {
  try {
    const releases = await readJson(releasesApi + "?per_page=10");
    if (!Array.isArray(releases)) throw new Error("Historial inválido");
    let count = 0;
    for (const release of releases) {
      if (!release || release.draft !== false || typeof release.tag_name !== "string" ||
          !release.tag_name || release.tag_name === "." || release.tag_name === "..") continue;
      const title = (typeof release.name === "string" && release.name ? release.name : release.tag_name).slice(0, 100);
      addLink(element("releases-list"), release.prerelease ? `${title} · Prelanzamiento` : title,
        `${repository}/releases/tag/${encodeURIComponent(release.tag_name)}`);
      count++;
    }
    if (count) element("history-status").hidden = true;
    else reveal("history-status", "GitHub Releases todavía no contiene publicaciones.");
  } catch {
    reveal("history-status", "El historial no está disponible en este momento.");
  }
}

if (typeof document !== "undefined") {
  void Promise.all([showStable(), showAlpha(), showHistory()]);
}
