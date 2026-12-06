"""Call Potassium MCP tools (read ~/.cursor/mcp.json)."""
import json
import sys
import urllib.request
from pathlib import Path


def load_server():
    mcp_path = Path.home() / ".cursor" / "mcp.json"
    mcp = json.loads(mcp_path.read_text(encoding="utf-8"))
    srv = mcp["mcpServers"]["potassium"]
    return srv["url"], srv["headers"]["Authorization"]


def rpc(method: str, params: dict | None = None, req_id: int = 1) -> dict:
    url, token = load_server()
    body = json.dumps(
        {"jsonrpc": "2.0", "id": req_id, "method": method, "params": params or {}}
    ).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=body,
        headers={
            "Authorization": token,
            "Accept": "application/json, text/event-stream",
            "Content-Type": "application/json",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        return json.loads(resp.read().decode("utf-8", errors="replace"))


def call_tool(name: str, arguments: dict) -> dict:
    return rpc("tools/call", {"name": name, "arguments": arguments})


def structured(result: dict) -> dict:
    return (result.get("result") or {}).get("structuredContent") or {}


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: potassium_call.py <tool> [args-json-file]")
        return 2
    tool = sys.argv[1]
    args = {}
    if len(sys.argv) > 2:
        args = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
    print(json.dumps(call_tool(tool, args), indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())