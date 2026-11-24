"""Install or run the Upstream board's cross-platform stdio MCP bridge (Python 3.9+)."""
import argparse
import getpass
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

ROOT = Path(os.environ.get("LOCALAPPDATA") or Path.home() / ".config") / "upstream-board"
CLOUD = "https://zhaozhaoyue.top/qingshan/board"


def post(url, body, token=None):
    headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
    if token:
        headers["Authorization"] = "Bearer " + token
    request = Request(url, data=json.dumps(body).encode(), headers=headers, method="POST")
    with urlopen(request, timeout=30) as response:
        payload = response.read()
        return json.loads(payload) if payload.strip() else None


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False) as output:
        json.dump(value, output, ensure_ascii=False, indent=2)
        output.write("\n")
        tmp = Path(output.name)
    try:
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


def install(args):
    username = input("协作台账号: ").strip()
    data = post(CLOUD + "/api/login", {"username": username, "password": getpass.getpass("密码: ")})
    account = data["account"]
    if args.role and account.get("role") and account["role"] != args.role:
        raise ValueError("账号登记角色为 " + account["role"] + "，请核对本人身份后重试")
    config = args.config.resolve()
    existing = json.loads(config.read_text(encoding="utf-8-sig")) if config.exists() else {}
    servers = existing.setdefault("mcpServers", {})
    if not isinstance(servers, dict):
        raise ValueError("mcpServers 必须是对象")
    ROOT.mkdir(mode=0o700, parents=True, exist_ok=True)
    installed = ROOT / "mcp.py"
    if Path(__file__).resolve() != installed:
        shutil.copyfile(__file__, installed)
    profile = ROOT / (account["username"] + ".json")
    write_json(profile, {"token": data["token"]})
    servers["qingshan-board"] = {"command": sys.executable, "args": [str(installed), "serve", str(profile)]}
    write_json(config, existing)
    print("已配置", config, "·", account["username"])


def serve(profile):
    token = json.loads(profile.read_text(encoding="utf-8"))["token"]
    for line in sys.stdin.buffer:
        request = None
        try:
            request = json.loads(line)
            result = post(CLOUD + "/mcp", request, token)
            if result is None or "id" not in request:
                continue
        except (ValueError, OSError, HTTPError, URLError) as error:
            if isinstance(request, dict) and "id" not in request:
                continue
            message = "协作台连接失败，请检查网络"
            if isinstance(error, HTTPError):
                message = "协作台 HTTP " + str(error.code) + ("，请重新安装并登录" if error.code == 401 else "")
            result = {"jsonrpc": "2.0", "id": request.get("id") if isinstance(request, dict) else None,
                      "error": {"code": -32000, "message": message}}
        print(json.dumps(result, ensure_ascii=True), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    setup = commands.add_parser("install")
    setup.add_argument("--role", required=False, choices=["A", "B", "C"])
    setup.add_argument("--config", type=Path, default=Path(__file__).resolve().parents[2] / ".mcp.json")
    relay = commands.add_parser("serve")
    relay.add_argument("profile", type=Path)
    args = parser.parse_args()
    if args.command == "install":
        install(args)
    else:
        serve(args.profile)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError) as exc:
        sys.exit("配置失败: " + str(exc))
