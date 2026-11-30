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


# Observe the actual loader DOM, trusted clicks, and longest main-thread frame gap
# during the scene transition into the first playable task.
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
window.__qingshanRafGaps = [];
window.__qingshanLastRaf = performance.now();
function __qingshanTick(now) {
    const gap = now - window.__qingshanLastRaf;
    window.__qingshanRafGaps.push({t: now, gap});
    window.__qingshanLastRaf = now;
    requestAnimationFrame(__qingshanTick);
}
requestAnimationFrame(__qingshanTick);
"""


def mark(page, name):
    return page.wait_for_function(
        "name => performance.getEntriesByName(name, 'mark')[0]?.startTime",
        arg=name, timeout=60_000,
    ).json_value()


def run_once(chromium, profile, url, channel, output, index, warm=False):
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
        cdp.send("Network.setCacheDisabled", {"cacheDisabled": not warm})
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
        # Click the book cover center (safe on both fresh and returning covers, avoiding the returning Restart button).
        cover_click = (590, 460) if warm else (590, 625)
        cover_cost = metrics()
        page.mouse.click(*cover_click)
        click = mark(page, "qa-canvas-click-1")
        label = "Warm" if warm else "Cold"
        print(f"{label} {index}: loader {loader:.0f} ms, playable cover {max(cover, loader):.0f} ms", flush=True)
        village = mark(page, "qingshan-map-ready")
        map_cost = metrics()
        page.mouse.click(655, 748)
        journal_click = mark(page, "qa-canvas-click-2")
        journal = mark(page, "qingshan-journal-open")
        page.screenshot(path=output / f"{label.lower()}-{index}-journal.png")
        # Close the FieldRecords sheet ("← 回到地图"), reopen the first-visit guide ("走访提示"),
        # open Old Chen's task card, and confirm entry into the first playable task (chen_accounts).
        page.mouse.click(855, 702)
        page.wait_for_timeout(180)
        page.mouse.click(108, 155)
        page.wait_for_timeout(180)
        page.keyboard.press("Enter")
        page.wait_for_timeout(200)
        task_confirm = page.evaluate("() => { performance.mark('qa-first-task-confirm'); return performance.getEntriesByName('qa-first-task-confirm','mark')[0].startTime; }")
        page.keyboard.press("Enter")
        first_task = mark(page, "qingshan-first-task-ready")
        first_task_cost = metrics()
        # Confirm the first task accepts live input (selecting note 1 on Chen's desk).
        page.keyboard.press("1")
        page.wait_for_timeout(120)
        page.screenshot(path=output / f"{label.lower()}-{index}-first-task.png")
        max_transition_gap = page.evaluate("""([start, end]) => {
            let worst = 0;
            for (const row of window.__qingshanRafGaps || []) {
                if (row.t >= start && row.t <= end + 200) worst = Math.max(worst, row.gap);
            }
            return Math.round(worst * 10) / 10;
        }""", [task_confirm, first_task])

        if errors or (not warm and cached) or not (max(cover, loader) <= click < village <= journal_click < journal < task_confirm < first_task):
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
            "cache_mode": "warm" if warm else "cold",
            "network_mbps": 100, "latency_ms": 40, "cpu_throttle": 1,
            "renderer": renderer, "run": index, "loader_gone_ms": loader, "cover_frame_ms": cover,
            "playable_cover_ms": max(cover, loader), "click_to_map_ms": village - click,
            "map_from_navigation_ms": village, "cover_to_click_ms": click - max(cover, loader),
            "click_to_journal_ms": journal - journal_click,
            "click_to_first_task_playable_ms": first_task - task_confirm,
            "first_task_from_navigation_ms": first_task,
            "transition_max_frame_gap_ms": max_transition_gap,
            "timing_definitions": {
                "origin": "navigationStart (page.goto commit)",
                "playable_cover_ms": "cover drawn and canvas clickable (first responsive action: click OpenBook)",
                "click_to_first_task_playable_ms": "confirming Chen desk task card -> transition curtain cleared and desk accepting keyboard/pointer input",
                "transition_max_frame_gap_ms": "longest requestAnimationFrame interval while transitioning into the first task",
            },
            "startup_cost": cover_cost, "cumulative_cost_at_map": map_cost,
            "cumulative_cost_at_first_task": first_task_cost, "resources": resources,
            "console_warnings": list(dict.fromkeys(warnings)),
        }
    except Exception:
        if not page.is_closed():
            page.screenshot(path=output / f"{'warm' if warm else 'cold'}-{index}-failure.png", timeout=5_000)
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
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument("--skip-warm", action="store_true")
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
                url = f"http://127.0.0.1:{server.server_port}/index.html"
                for i in range(1, args.runs + 1):
                    with tempfile.TemporaryDirectory(prefix="qingshan-chrome-") as profile:
                        cold = run_once(driver.chromium, profile, url, args.channel, args.output, i, warm=False)
                        runs.append(cold)
                        print(
                            f"Cold {i}: cover {cold['playable_cover_ms']:.0f} ms, "
                            f"click->map {cold['click_to_map_ms']:.0f} ms, "
                            f"click->first_task {cold['click_to_first_task_playable_ms']:.0f} ms "
                            f"(max frame gap {cold['transition_max_frame_gap_ms']:.0f} ms)",
                            flush=True,
                        )
                        if not args.skip_warm:
                            warm = run_once(driver.chromium, profile, url, args.channel, args.output, i, warm=True)
                            runs.append(warm)
                            print(
                                f"Warm {i}: cover {warm['playable_cover_ms']:.0f} ms, "
                                f"click->map {warm['click_to_map_ms']:.0f} ms, "
                                f"click->first_task {warm['click_to_first_task_playable_ms']:.0f} ms "
                                f"(max frame gap {warm['transition_max_frame_gap_ms']:.0f} ms)",
                                flush=True,
                            )
                    (args.output / "timings.json").write_text(json.dumps(runs, indent=2), encoding="utf-8")
        finally:
            server.shutdown()
    cold_runs = [r for r in runs if r["cache_mode"] == "cold"]
    return int(any(r["playable_cover_ms"] > 3000 for r in cold_runs))


if __name__ == "__main__":
    raise SystemExit(main())
