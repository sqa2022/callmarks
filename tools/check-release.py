"""Build a release archive and run the example with only its packaged files."""

from pathlib import Path
import re
import subprocess
import tempfile
import zipfile


root = Path(__file__).resolve().parents[1]
manifest = (root / "moon.mod").read_text(encoding="utf-8")
version = re.search(r'^version\s*=\s*"([^"]+)"', manifest, re.MULTILINE)[1]
archive = root / "_build" / "publish" / f"sqa2022-callmarks-{version}.zip"
subprocess.run(["moon", "package"], cwd=root, check=True)
with zipfile.ZipFile(archive) as bundle, tempfile.TemporaryDirectory() as out:
    names = set(bundle.namelist())
    missing = {
        "LICENSE", "README.md", "moon.mod", "moon.pkg", "cmd/main/main.mbt",
        "examples/pond.tsv", "tools/callmarks.mjs", "web/index.template.html",
        "web/wav.js", "web/player.js",
    } - names
    permitted = re.compile(
        r"(?:(?:[a-z0-9_-]+/)*[a-z0-9_.-]+\.(?:mbt|mbti)|"
        r"(?:[a-z0-9_-]+/)*moon\.pkg|moon\.mod|LICENSE|README\.md|"
        r"examples/pond\.tsv|tools/[a-z0-9-]+\.(?:mjs|py)|web/[a-z0-9.-]+\.(?:js|html))"
    )
    unexpected = sorted(n for n in names if not permitted.fullmatch(n))
    if missing or unexpected or len(names) != len(bundle.namelist()):
        raise SystemExit(f"Check archive contents: missing={missing}, unexpected={unexpected}")
    bundle.extractall(out)
    result = subprocess.run(
        ["moon", "run", "cmd/main"], cwd=out, text=True,
        encoding="utf-8", stdout=subprocess.PIPE, check=True,
    )
    if result.stdout.strip() != "2.000000\t7.000000\tParus major":
        raise SystemExit("Packaged example did not reproduce the expected label")
    print(f"{archive.name}: {len(names)} files, isolated example OK")
