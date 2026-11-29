// Compressed boot files work on ordinary static servers, including subdirectory deployments.
(function (assets) {
    if (!window.isSecureContext || typeof DecompressionStream !== "function" || !window.crypto.subtle) {
        return;
    }
    const pending = new Map();
    async function unpack(asset) {
        const response = await fetch(asset.url, { mode: "same-origin" });
        if (!response.ok || !response.body) throw new Error("Boot file unavailable");
        // Some hosts already decode .gz via Content-Encoding. Both routes must restore the same file.
        const body = response.headers.get("Content-Encoding") === "gzip"
            ? response.body : response.body.pipeThrough(new DecompressionStream("gzip"));
        const bytes = await new Response(body).arrayBuffer();
        if (bytes.byteLength !== asset.size) throw new Error("Boot file size mismatch");
        const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
        const hex = Array.from(digest, (b) => b.toString(16).padStart(2, "0")).join("");
        if (hex !== asset.sha256) throw new Error("Boot file checksum mismatch");
        return new Response(bytes, { headers: {"Content-Type": asset.mime, "Content-Length": String(bytes.byteLength)} });
    }
    for (const [file, asset] of Object.entries(assets)) {
        // Begin both transfers while the engine JS is still downloading and parsing.
        pending.set(file, unpack(asset).catch(() => null));
    }
    window.qingshanBootFetch = async function (file) {
        const transfer = pending.get(file);
        if (!transfer) return fetch(file);
        pending.delete(file);
        return await transfer || fetch(file);
    };
})(__QINGSHAN_BOOT_FILES__);
