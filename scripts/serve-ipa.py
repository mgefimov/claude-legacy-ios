#!/usr/bin/env python3
"""Serve the latest IPA and a TrollStore installation page on the local network."""

import argparse
import html
import shutil
import subprocess
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import quote, urlsplit


ROOT = Path(__file__).resolve().parent.parent
IPA = ROOT / "build/output/ClaudeLegacy.ipa"


def wifi_address():
    ports = subprocess.check_output(
        ["networksetup", "-listallhardwareports"], text=True
    )
    for block in ports.split("\n\n"):
        if "Hardware Port: Wi-Fi" in block:
            device = next(line.split(": ", 1)[1] for line in block.splitlines() if line.startswith("Device: "))
            result = subprocess.run(["ipconfig", "getifaddr", device], capture_output=True, text=True)
            if result.returncode == 0:
                return result.stdout.strip()
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", help="Mac's local IPv4 address (defaults to Wi-Fi)")
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()
    host = args.host or wifi_address()
    if not host:
        parser.error("No Wi-Fi address found. Pass --host with your Mac's LAN address.")
    if not IPA.is_file():
        parser.error(f"IPA not found: {IPA}. Run ./scripts/build.sh first.")

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            self.respond(send_body=True)

        def do_HEAD(self):
            self.respond(send_body=False)

        def respond(self, send_body):
            path = urlsplit(self.path).path
            if path == "/":
                body = f'''<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Claude Legacy</title><style>
body{{font:18px -apple-system,system-ui,sans-serif;max-width:28rem;margin:5rem auto;padding:0 1.5rem;color:#242424;background:#faf9f5}}
a.button{{display:block;background:#242424;color:white;padding:1rem;text-align:center;border-radius:12px;text-decoration:none}}
small{{display:block;margin-top:1.5rem;line-height:1.5}}
</style><h1>Claude Legacy</h1><a class="button" href="{html.escape(install_url, quote=True)}">Install in TrollStore</a>
<small>Enable URL Scheme in TrollStore settings. <a href="/ClaudeLegacy.ipa">Download IPA</a></small></html>'''.encode()
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Cache-Control", "no-store")
                self.end_headers()
                if send_body:
                    self.wfile.write(body)
            elif path == "/ClaudeLegacy.ipa":
                try:
                    source = IPA.open("rb")
                except FileNotFoundError:
                    self.send_error(404, "IPA is not available")
                    return
                with source:
                    self.send_response(200)
                    self.send_header("Content-Type", "application/octet-stream")
                    self.send_header("Content-Length", str(source.seek(0, 2)))
                    source.seek(0)
                    self.send_header("Cache-Control", "no-store")
                    self.end_headers()
                    if send_body:
                        shutil.copyfileobj(source, self.wfile)
            else:
                self.send_error(404)

    with ThreadingHTTPServer((host, args.port), Handler) as server:
        url = f"http://{host}:{server.server_port}"
        install_url = f"apple-magnifier://install?url={quote(url + '/ClaudeLegacy.ipa', safe='')}"
        qr_file = ROOT / "build/install-qr.png"
        print(f"\nOpen on iPhone: {url}\nScan the QR code, then tap Install in TrollStore.\n", flush=True)
        try:
            subprocess.run(["swift", str(ROOT / "scripts/qr.swift"), url, str(qr_file)], check=True)
            print(f"QR image: {qr_file}", flush=True)
        except (OSError, subprocess.CalledProcessError) as error:
            print(f"QR generation failed: {error}. Open the URL above manually.", flush=True)
        print("Serving the latest IPA. Press Ctrl-C to stop.", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
