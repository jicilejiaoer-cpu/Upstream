#!/usr/bin/env python3
"""Measure three independent cold Chrome launches of a static Godot Web release.

Run: uv run --with playwright python tools/qingshan/test_web_startup.py build/web /tmp/qingshan-startup
Install Google Chrome or supply another Chromium channel with --channel.
"""
import argparse
import json
import platform
import tempfile
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread


class StaticFiles(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


# Observe the actual loader DOM and the two trusted player clicks. Game-side marks
# arrive only after Godot has drawn the enabled cover, map or opened journal.
OBSERVER = """
new MutationObserver((_, observer) => {
    if (document.getElementById('status')) window.sawGodotLoader = true;
    else if (window.sawGodotLoader) {
        performance.mark('qa-loader-gone');
        observer.disconnect();
    }
}).observe(document, {subtree: true, childList: true});
let clicks = 0;
addEventListener('pointerdown', event => {
    if (event.isTrusted && event.target.id === 'canvas')
        performance.mark('qa-canvas-click-' + ++clicks);
}, true);
"""


def mark(page, name):
    return page.wait_for_function(
        "name => performance.getEntriesByName(name, 'mark')[0]?.startTime",
        arg=name, timeout=60_000,
    ).json_value()


def run_once(chromium, profile, url, channel, output, index):
    context = chromium.launch_persistent_context(
        profile, channel=channel, headless=True, service_workers="block",
        viewport={"width": 1280, "height": 800}, device_scale_factor=1,
        args=["--disable-background-networking", "--disable-background-timer-throttling"]
             + (["--use-gl=angle", "--use-angle=metal"] if platform.system() == "Darwin" else []),
    )
    page = context.pages[0]
    errors, warnings = [], []
    try:
        cdp = context.new_cdp_session(page)
        cdp.send("Network.enable")
        cdp.send("Network.setCacheDisabled", {"cacheDisabled": True})
        cdp.send("Network.emulateNetworkConditions", {
            "offline": False, "latency": 40,
            "downloadThroughput": 12_500_000, "uploadThroughput": 12_500_000,
        })
        cdp.send("Emulation.setCPUThrottlingRate", {"rate": 1})
        cdp.send("Performance.enable")
        page.add_init_script(OBSERVER)
        cached, received = [], {}
        page.on("pageerror", lambda error: errors.append(str(error)))
        def console(message):
            text = message.text.lstrip()
            # The Web engine writes both warnings and their call frames to stderr.
            if message.type == "warning" or text.startswith("WARNING:"):
                warnings.append(text)
            elif message.type == "error" and not text.startswith("at:"):
                errors.append(text)

        page.on("console", console)
        page.on("response", lambda r: errors.append(f"HTTP {r.status}: {r.url}") if r.status >= 400 else None)
        cdp.on("Network.requestServedFromCache", lambda data: cached.append(data["requestId"]))

        def receive(data):
            key = data["requestId"]
            received[key] = received.get(key, 0) + data["encodedDataLength"]

        cdp.on("Network.dataReceived", receive)
        cdp.on("Network.loadingFinished", lambda d: received.update({d["requestId"]: d["encodedDataLength"]}))

        def metrics():
            counters = {m["name"]: m["value"] for m in cdp.send("Performance.getMetrics")["metrics"]}
            return {
                "wire_bytes": sum(received.values()),
                "main_thread_task_ms": round(counters["TaskDuration"] * 1000),
                "script_ms": round(counters["ScriptDuration"] * 1000),
            }

        page.goto(url, wait_until="commit", timeout=60_000)
        cover = mark(page, "qingshan-cover-ready")
        loader = page.wait_for_function("""() => {
            if (document.elementFromPoint(590, 625)?.id !== 'canvas') return false;
            return performance.getEntriesByName('qa-loader-gone', 'mark')[0]?.startTime ?? performance.now();
        }""", timeout=60_000).json_value()
        # Click immediately so an idle screenshot does not warm a deferred map download.
        cover_cost = metrics()
        page.mouse.click(590, 625)
        click = mark(page, "qa-canvas-click-1")
        print(f"Cold {index}: loader {loader:.0f} ms, playable cover {max(cover, loader):.0f} ms", flush=True)
        village = mark(page, "qingshan-map-ready")
        map_cost = metrics()
        page.mouse.click(655, 748)
        journal_click = mark(page, "qa-canvas-click-2")
        journal = mark(page, "qingshan-journal-open")
        page.screenshot(path=output / f"{index}-journal.png")
        if errors or cached or not (max(cover, loader) <= click < village <= journal_click < journal):
            raise RuntimeError(f"Unexpected action sequence, browser errors or cache hits: {errors}, {cached}")
        resources = page.evaluate("""performance.getEntriesByType('resource').map(r => ({
            name: new URL(r.name).pathname, start_ms: Math.round(r.startTime),
            end_ms: Math.round(r.responseEnd), wire_bytes: r.transferSize,
            encoded_bytes: r.encodedBodySize, decoded_bytes: r.decodedBodySize
        }))""")
        renderer = page.evaluate("""() => {
            const gl = document.querySelector('#canvas').getContext('webgl2');
            const info = gl?.getExtension('WEBGL_debug_renderer_info');
            return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : null;
        }""")
        return {
            "platform": platform.platform(), "browser": page.evaluate("navigator.userAgent"),
            "network_mbps": 100, "latency_ms": 40, "cpu_throttle": 1,
            "renderer": renderer, "run": index, "loader_gone_ms": loader, "cover_frame_ms": cover,
            "playable_cover_ms": max(cover, loader), "click_to_map_ms": village - click,
            "map_from_navigation_ms": village, "cover_to_click_ms": click - max(cover, loader),
            "click_to_journal_ms": journal - journal_click,
            "startup_cost": cover_cost, "cumulative_cost_at_map": map_cost, "resources": resources,
            "console_warnings": list(dict.fromkeys(warnings)),
        }
    except Exception:
        if not page.is_closed():
            page.screenshot(path=output / f"{index}-failure.png", timeout=5_000)
            print("Browser errors:", errors, flush=True)
            print("Recorded marks:", page.evaluate("performance.getEntriesByType('mark').map(m => m.name)"), flush=True)
        raise
    finally:
        context.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--channel", default="chrome")
    args = parser.parse_args()
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        parser.error("Install Playwright or run this script with uv run --with playwright")
    if not (args.export / "index.html").is_file():
        parser.error("The export directory must contain index.html")
    args.output.mkdir(parents=True, exist_ok=True)
    runs = []
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(StaticFiles, directory=args.export.resolve())) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            with sync_playwright() as driver:
                for i in range(1, 4):
                    with tempfile.TemporaryDirectory(prefix="qingshan-chrome-") as profile:
                        row = run_once(driver.chromium, profile, f"http://127.0.0.1:{server.server_port}/index.html",
                                       args.channel, args.output, i)
                    runs.append(row)
                    (args.output / "timings.json").write_text(json.dumps(runs, indent=2), encoding="utf-8")
                    print(f"Cold {i}: cover {row['playable_cover_ms']:.0f} ms, "
                          f"click to map {row['click_to_map_ms']:.0f} ms, "
                          f"map to journal {row['click_to_journal_ms']:.0f} ms", flush=True)
        finally:
            server.shutdown()
    return int(any(r["playable_cover_ms"] > 3000 for r in runs))


if __name__ == "__main__":
    raise SystemExit(main())
