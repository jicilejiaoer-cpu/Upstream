"""Add gzip transport for a finished Godot Web export without changing its raw WASM or PCK."""

import filecmp
import gzip
import hashlib
import json
import os
import tempfile
from pathlib import Path


HTML_START = "<!-- qingshan-boot-transport -->"
HTML_END = "<!-- /qingshan-boot-transport -->"
FETCH = "return fetch(file).then(function (response) {"
BOOT_FETCH = "return (window.qingshanBootFetch || fetch)(file).then(function (response) {"


def _atomic_text(path, content):
    if content == path.read_text(encoding="utf-8"):
        return
    with tempfile.NamedTemporaryFile("w", dir=path.parent, delete=False, encoding="utf-8") as stream:
        staged = Path(stream.name)
        stream.write(content)
    try:
        staged.chmod(path.stat().st_mode & 0o777)
        os.replace(staged, path)
    finally:
        staged.unlink(missing_ok=True)


def _compress(path, folder, mime):
    digest = hashlib.sha256()
    size = 0
    with tempfile.NamedTemporaryFile(dir=folder, delete=False) as stream:
        staged = Path(stream.name)
    try:
        with path.open("rb") as source, staged.open("wb") as output:
            with gzip.GzipFile(filename="", mode="wb", fileobj=output, mtime=0) as compressed:
                while block := source.read(1024 * 1024):
                    compressed.write(block)
                    digest.update(block)
                    size += len(block)
        sha = digest.hexdigest()
        if not size:
            raise ValueError(f"Empty Web boot file: {path}")
        target = folder / f"{sha}{path.suffix}.gz"
        if not target.is_file() or not filecmp.cmp(staged, target, shallow=False):
            staged.chmod(0o644)
            os.replace(staged, target)
        return {"url": f"boot/{target.name}", "mime": mime, "sha256": sha, "size": size}
    finally:
        staged.unlink(missing_ok=True)


def prepare_boot_transport(html_path, executable):
    """Publish hashed transports, then connect them to the export's own preloader."""
    html_path = Path(html_path)
    if not executable or executable in (".", "..") or Path(executable).name != executable or "\\" in executable:
        raise ValueError(f"Invalid Web executable basename: {executable!r}")
    folder = html_path.parent
    loader = folder / f"{executable}.js"
    js = loader.read_text(encoding="utf-8")
    if js.count(FETCH) == 1 and BOOT_FETCH not in js:
        js = js.replace(FETCH, BOOT_FETCH)
    elif js.count(BOOT_FETCH) != 1:
        raise ValueError(f"Unsupported Godot Web preloader in {loader}")
    html = html_path.read_text(encoding="utf-8")
    if HTML_START in html or HTML_END in html:
        if html.count(HTML_START) != 1 or html.count(HTML_END) != 1 or html.index(HTML_START) > html.index(HTML_END):
            raise ValueError(f"Invalid boot transport block in {html_path}")
        start, end = html.index(HTML_START), html.index(HTML_END) + len(HTML_END)
    else:
        if "</head>" not in html:
            raise ValueError(f"Missing document head in {html_path}")
        start = end = html.index("</head>")
    boot = folder / "boot"
    boot.mkdir(exist_ok=True)
    assets = {}
    for extension, mime in [("wasm", "application/wasm"), ("pck", "application/octet-stream")]:
        name = f"{executable}.{extension}"
        assets[name] = _compress(folder / name, boot, mime)
    config = json.dumps(assets, ensure_ascii=True, separators=(",", ":")).replace("<", r"\u003c")
    helper = Path(__file__).with_suffix(".js").read_text(encoding="utf-8")
    block = f"{HTML_START}\n<script>\n{helper.replace('__QINGSHAN_BOOT_FILES__', config)}</script>\n{HTML_END}"
    _atomic_text(loader, js)
    _atomic_text(html_path, html[:start] + block + html[end:])
    return assets
