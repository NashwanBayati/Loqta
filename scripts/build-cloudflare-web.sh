#!/usr/bin/env bash
# Build the original Flutter app at the Cloudflare domain root. No deployment.
set -euo pipefail
cd "$(dirname "$0")/.."
FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
"$FLUTTER_BIN" pub get
# Keep public listing sharing disabled until the production Pages endpoints,
# Firebase rules, user sign-in, and installed-app association are verified.
"$FLUTTER_BIN" build web --release --base-href / --no-wasm-dry-run --no-web-resources-cdn
out=build/cloudflare-pages
# Replace only the generated output within this checkout.
mkdir -p "$out"
python3 - "$out" <<'PY'
import shutil, sys
from pathlib import Path
src = Path("build/web")
out = Path(sys.argv[1])
if out.resolve() != (Path.cwd() / "build/cloudflare-pages").resolve():
    raise SystemExit("Unexpected output directory")
for p in out.iterdir():
    if p.is_symlink() or p.is_file(): p.unlink()
    elif p.is_dir(): shutil.rmtree(p)
    else: raise SystemExit(f"Unexpected generated entry {p}")
shutil.copytree(src, out, dirs_exist_ok=True)
shutil.copyfile("deeplink-web/public/_routes.json", out / "_routes.json")
(out / "_headers").write_text("""/
  Cache-Control: no-cache, must-revalidate
/index.html
  Cache-Control: no-cache, must-revalidate
/flutter_bootstrap.js
  Cache-Control: no-cache, must-revalidate
/main.dart.js
  Cache-Control: no-cache, must-revalidate
/flutter_service_worker.js
  Cache-Control: no-cache, must-revalidate
/manifest.json
  Cache-Control: no-cache, must-revalidate
/canvaskit/*
  Cache-Control: no-cache, must-revalidate
""")
files = [p for p in out.rglob("*") if p.is_file()]
if len(files) > 20000:
    raise SystemExit("Cloudflare Pages Free file-count limit exceeded")
large = [p for p in files if p.stat().st_size > 25 * 1024 * 1024]
if large:
    raise SystemExit("Cloudflare Pages individual asset limit exceeded: " +
                     ", ".join(str(p.relative_to(out)) for p in large))
assert '<base href="/">' in (out / "index.html").read_text()
assert (out / "flutter_bootstrap.js").is_file()
assert (out / "assets/assets/StartLOQTA.jpeg").is_file()
print(f"Verified Cloudflare Pages static bundle: {len(files)} files, {sum(p.stat().st_size for p in files)/1024/1024:.1f} MiB")
print("Output: build/cloudflare-pages. No deploy performed.")
PY
