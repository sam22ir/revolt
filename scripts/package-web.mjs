// Makes the Godot web build fit Cloudflare: a static file there may be 25 MiB at most, and the engine alone is about 38 MiB.
// `pnpm godot:web:pack` turns apps/godot/build/web into apps/godot/build/web-deploy: every file over the limit is gzipped and cut into
// parts, and the page gets a few lines that put it together again as the browser loads it. The original build is not changed.
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, statSync, readdirSync, writeFileSync } from "node:fs";
import { gzipSync } from "node:zlib";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const LIMIT = 24 * 1024 * 1024;
const root = join(dirname(fileURLToPath(import.meta.url)), "..", "apps", "godot", "build");
const from = process.argv[2] ?? join(root, "web");
const to = process.argv[3] ?? join(root, "web-deploy");

if (!existsSync(join(from, "index.html"))) {
  console.error(`No web build in ${from}: run \`pnpm godot:web\` first.`);
  process.exit(1);
}
rmSync(to, { recursive: true, force: true });
mkdirSync(to, { recursive: true });

const packed = {};
for (const name of readdirSync(from)) {
  const path = join(from, name);
  if (!statSync(path).isFile() || statSync(path).size <= LIMIT) {
    cpSync(path, join(to, name), { recursive: true });
    continue;
  }
  const data = readFileSync(path);
  const small = gzipSync(data, { level: 9 });
  const parts = Math.ceil(small.length / LIMIT);
  // ".bin", not ".gz": a server that knows .gz might unpack it on the way and the page would unpack it twice.
  for (let i = 0; i < parts; i++) writeFileSync(join(to, `${name}.${i}.bin`), small.subarray(i * LIMIT, (i + 1) * LIMIT));
  packed[name] = { parts, size: data.length };
  console.log(`${name}: ${(data.length / 1048576).toFixed(1)} MB -> ${parts} part(s), ${(small.length / 1048576).toFixed(1)} MB`);
}

/** Runs in the page before Godot starts: a request for a packed file reads its parts one after the other and unpacks them. */
const loader = (files) => {
  const plain = window.fetch.bind(window);
  window.fetch = async (input, init) => {
    const url = new URL(typeof input === "string" ? input : (input.url ?? input), document.baseURI);
    const name = url.pathname.split("/").pop();
    const file = files[name];
    if (file === undefined || url.origin !== location.origin) return plain(input, init);
    let part = 0;
    let reader = null;
    const joined = new ReadableStream({
      async pull(out) {
        for (;;) {
          if (reader === null) {
            if (part === file.parts) return out.close();
            const res = await plain(new URL(`${name}.${part++}.bin`, url), init);
            if (!res.ok) throw new Error(`${name}: part ${part} answered ${res.status}`);
            reader = res.body.getReader();
          }
          const { done, value } = await reader.read();
          if (!done) return out.enqueue(value);
          reader = null;
        }
      },
    });
    const type = name.endsWith(".wasm") ? "application/wasm" : "application/octet-stream";
    return new Response(joined.pipeThrough(new DecompressionStream("gzip")), { headers: { "content-type": type, "content-length": String(file.size) } });
  };
};

if (Object.keys(packed).length > 0) {
  const page = join(to, "index.html");
  const html = readFileSync(page, "utf8");
  const script = `<script>(${loader.toString()})(${JSON.stringify(packed)});</script>`;
  if (!html.includes("<head>")) throw new Error("index.html has no <head> to put the loader in");
  writeFileSync(page, html.replace("<head>", () => `<head>\n${script}`));
}
const biggest = Math.max(...readdirSync(to).map((n) => statSync(join(to, n)).size));
if (biggest > 25 * 1024 * 1024) throw new Error("a file is still over 25 MiB");
console.log(`Ready in ${to}`);
