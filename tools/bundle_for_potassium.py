"""Deploy AuditScript to Potassium workspace + load init.lua (private dev handoff)."""

from __future__ import annotations

import json
from pathlib import Path

AUDIT_VERSION = "audit-0.33.1"
ROOT_NAME = "AuditScript"
AUDIT = Path(__file__).resolve().parents[1]
REL_FILES = [
    "init.lua",
    "Config/Default.lua",
    "Config/PlaceRouter.lua",
    "Config/Places/Ugc.lua",
    "Config/Places/UgcBeta.lua",
    "Config/Places/Generic.lua",
    "Config/Profiles/Ugc.lua",
    "Config/Profiles/Generic.lua",
    "Config/NetMap.lua",
    "Core/HookUtil.lua",
    "Core/ViewmodelUtil.lua",
    "Core/AimUtil.lua",
    "Core/TargetSelect.lua",
    "Core/AimTargetCache.lua",
    "Core/AimPredict.lua",
    "Core/FireRateHook.lua",
    "Core/FirePacing.lua",
    "Core/WeaponEquip.lua",
    "Core/CombatRemotes.lua",
    "Core/FirePayloadUtil.lua",
    "Core/FireAimPatch.lua",
    "Core/ShotSegment.lua",
    "Core/VirtualInput.lua",
    "Core/MaterialPresets.lua",
    "Core/Services.lua",
    "Core/TeamUtil.lua",
    "Core/Visibility.lua",
    "Core/PlayerRig.lua",
    "Core/ReportLog.lua",
    "Features/ThirdPerson.lua",
    "Features/AuditEsp.lua",
    "Features/AimCombat.lua",
    "Features/OffScreen.lua",
    "Features/RecoilPull.lua",
    "Features/RapidFire.lua",
    "Features/Movement.lua",
    "Features/FovChanger.lua",
    "Features/Watermark.lua",
    "Features/AntiAfk.lua",
    "Features/Chams.lua",
    "Features/Crosshair.lua",
    "Features/BulletTracers.lua",
    "Features/Fullbright.lua",
    "Features/WorldEsp.lua",
    "Features/SpeedHud.lua",
    "Features/WeaponStyle.lua",
    "UI/Linoria.lua",
    "UI/UITheme.lua",
    "dev/bootstrap.lua",
]


def main() -> None:
    entries: list[tuple[str, str]] = []
    for rel in REL_FILES:
        path = AUDIT / rel
        entries.append((rel.replace("\\", "/"), path.read_text(encoding="utf-8")))

    lines = [
        "-- AuditScript deploy + load (generated, private)",
        f'getgenv().AUDIT_VERSION = "{AUDIT_VERSION}"',
        f'print("[Audit] deploying {AUDIT_VERSION} to {ROOT_NAME}/")',
        f'local ROOT = "{ROOT_NAME}"',
        "local files = {",
    ]
    for rel, content in entries:
        lines.append(f"\t[{json.dumps(rel)}] = [=[\n{content}]=],")
    lines.append("}")
    lines.extend(
        [
            "local function ensure(p)",
            "\tif not isfolder(p) then makefolder(p) end",
            "end",
            "ensure(ROOT)",
            'ensure(ROOT .. "/Config")',
            'ensure(ROOT .. "/Config/Places")',
            'ensure(ROOT .. "/Config/Profiles")',
            'ensure(ROOT .. "/Core")',
            'ensure(ROOT .. "/Features")',
            'ensure(ROOT .. "/UI")',
            'ensure(ROOT .. "/dev")',
            "for rel, src in pairs(files) do",
            "\twritefile(ROOT .. '/' .. rel, src)",
            "end",
            f'writefile(ROOT .. "/VERSION.txt", "{AUDIT_VERSION}")',
            "getgenv().AUDIT_ROOT = ROOT",
            "getgenv().AUDIT_LOAD = loadstring or load",
            "getgenv().AUDIT_REQUIRE = require or (getrenv and getrenv().require)",
            'local initPath = ROOT .. "/init.lua"',
            "local chunk = loadstring(readfile(initPath), initPath)",
            'if not chunk then error("[Audit] compile failed") end',
            "chunk()",
            f'print("[Audit] {AUDIT_VERSION} deployed from", ROOT)',
        ]
    )
    source = "\n".join(lines)

    tools = Path(__file__).parent
    out = tools / "args_deploy_audit.json"
    out.write_text(
        json.dumps({"source": source, "pid": "22196"}, ensure_ascii=False),
        encoding="utf-8",
    )
    manifest = {
        "version": AUDIT_VERSION,
        "repo": "aguy55409-commits/AuditScript-UGC",
        "branch": "main",
        "files": [rel for rel, _ in entries],
    }
    manifest_path = AUDIT / "deploy_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print("wrote", out, "bytes", len(source))
    print("wrote", manifest_path)


if __name__ == "__main__":
    main()