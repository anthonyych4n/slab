"""Serve the exported site locally at the same path used by GitHub Pages."""
import os
import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import urlsplit

site = Path("out").resolve()
if not (site / "index.html").is_file():
    sys.exit("Build the site with npm run build first.")
prefix = urlsplit(os.environ.get("NEXT_PUBLIC_SITE_URL", "")).path.strip("/")
port = int(sys.argv[1]) if len(sys.argv) > 1 else 3000
with TemporaryDirectory() as root:
    if prefix:
        mount = Path(root, prefix)
        mount.parent.mkdir(parents=True, exist_ok=True)
        mount.symlink_to(site, target_is_directory=True)
    handler = partial(SimpleHTTPRequestHandler, directory=root if prefix else str(site))
    with ThreadingHTTPServer(("127.0.0.1", port), handler) as server:
        print(f"Serving Slab at http://127.0.0.1:{port}/{prefix}", flush=True)
        server.serve_forever()
