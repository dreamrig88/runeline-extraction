#!/usr/bin/env python3
"""
Local HTTP server for Godot 4.7.2 Web H5 export with proper WASM MIME & COOP/COEP headers.
Prevents file:// CORS 'Failed to fetch' errors.
"""

from __future__ import annotations

import functools
import http.server
import sys
import webbrowser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB_DIR = ROOT / "build" / "web"
HOST = "127.0.0.1"
PORT = 8765


class GodotWebHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
        ".js": "application/javascript",
    }

    def end_headers(self) -> None:
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


def main() -> int:
    open_browser = "--open" in sys.argv
    handler = functools.partial(GodotWebHandler, directory=str(WEB_DIR))
    http.server.ThreadingHTTPServer.allow_reuse_address = True
    with http.server.ThreadingHTTPServer((HOST, PORT), handler) as httpd:
        url = f"http://{HOST}:{PORT}/index.html"
        print(f"Serving {WEB_DIR} at {url}", flush=True)
        if open_browser:
            webbrowser.open(url)
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
