"""Execute Luau via Potassium and print console output."""
import json
import sys
import time
from pathlib import Path

from potassium_call import call_tool, structured


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: potassium_run.py <args-json> [wait_ms]")
        return 2
    args_path = Path(sys.argv[1])
    wait_ms = int(sys.argv[2]) if len(sys.argv) > 2 else 8000
    payload = json.loads(args_path.read_text(encoding="utf-8"))
    if "pid" not in payload:
        clients = structured(call_tool("list_clients", {}))
        pids = [c["pid"] for c in clients.get("clients") or []]
        if not pids:
            print("No Potassium clients connected", file=sys.stderr)
            return 1
        payload["pid"] = pids[0]
    res = call_tool("execute_script", {"source": payload["source"], "pid": payload["pid"]})
    sc = structured(res)
    cursor = sc.get("console_cursor", 0)
    time.sleep(min(wait_ms / 1000.0, 2.0))
    console = structured(
        call_tool(
            "read_console",
            {
                "after_cursor": max(0, int(cursor) - 1),
                "wait_ms": wait_ms,
                "pid": payload["pid"],
                "limit": 1000,
            },
        )
    )
    for entry in console.get("entries") or []:
        print(entry.get("text", ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())