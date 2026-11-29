// Expose only the built playground and its content-addressed assets on loopback.
import { resolve, join } from "node:path";
const web = resolve(import.meta.dir, "../../out/build/review/Parcel Court/Camera playground/web");
const types = { js: "application/javascript", bin: "application/octet-stream", jpg: "image/jpeg", png: "image/png", wav: "audio/wav" };
Bun.serve({
    hostname: "127.0.0.1",
    port: Number(process.env.CAMERA_PORT || 5192),
    idleTimeout: 255,
    async fetch(request) {
        if (!["HEAD", "GET"].includes(request.method)) return new Response(null, { status: 405 });
        const pathname = new URL(request.url).pathname.replace(/^\/parcel-court-camera\.html\/?/, "/");
        const headers = new Headers();
        let path = join(web, "index.html");
        if (pathname === "/") {
            headers.set("Content-Type", "text/html; charset=utf-8");
            headers.set("Cache-Control", "no-cache");
        } else {
            const m = pathname.match(/^\/files\/([0-9a-f]{16})\.(js|bin|jpg|png|wav)$/);
            if (!m) return new Response("Not found", { status: 404 });
            const ext = m[2] as keyof typeof types;
            path = join(web, "files", m[1] + "." + ext);
            headers.set("Content-Type", types[ext]);
            headers.set("Cache-Control", "private, max-age=31536000, immutable");
            if (ext === "js") {
                headers.set("Vary", "Accept-Encoding");
                if (request.headers.get("accept-encoding")?.includes("gzip")) {
                    path += ".gz";
                    headers.set("Content-Encoding", "gzip");
                }
            }
        }
        const file = Bun.file(path);
        if (!(await file.exists())) return new Response("Missing build output", { status: 404 });
        headers.set("Content-Length", String(file.size));
        return new Response(request.method === "HEAD" ? null : file, { headers });
    },
});
