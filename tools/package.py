"""Build the Workshop and Nexus packages in dist/ from Scripts/main.lua."""
import json
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD_NAME = "RemoteFastTravel"


def main():
    script = (ROOT / "Scripts" / "main.lua").read_bytes()
    match = re.search(rb'^local VERSION = "(\d+\.\d+\.\d+)"', script, re.MULTILINE)
    if not match:
        sys.exit("VERSION not found in Scripts/main.lua")
    version = match.group(1).decode()

    info = json.loads((ROOT / "Info.json.example").read_text(encoding="utf-8"))
    if info["Version"] != version:
        sys.exit(f"Version mismatch: main.lua {version}, Info.json.example {info['Version']}")

    dist = ROOT / "dist"
    workshop = dist / f"workshop-{version}" / "Scripts"
    workshop.mkdir(parents=True, exist_ok=True)
    extra = sorted(p.name for p in workshop.iterdir() if p.name != "main.lua")
    if extra:
        sys.exit(f"Unexpected files in {workshop}, remove them first: {', '.join(extra)}")
    (workshop / "main.lua").write_bytes(script)

    nexus = dist / f"{MOD_NAME}-{version}-nexus.zip"
    with zipfile.ZipFile(nexus, "w", zipfile.ZIP_DEFLATED) as package:
        package.writestr(f"{MOD_NAME}/enabled.txt", "\n")
        package.writestr(f"{MOD_NAME}/Scripts/main.lua", script)

    print(f"Workshop: {workshop}")
    print(f"Nexus:    {nexus}")


if __name__ == "__main__":
    main()
