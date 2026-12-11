"""Serve the built Flutter web app locally with SQLite's required WASM MIME type."""
import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


class FlutterHandler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, '.wasm': 'application/wasm', '.js': 'application/javascript'}

    def end_headers(self):
        self.send_header('Cache-Control', 'no-cache')
        super().end_headers()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--port', type=int, default=8788)
    args = parser.parse_args()
    root = Path(__file__).resolve().parent.parent / 'build' / 'web'
    if not (root / 'index.html').exists():
        parser.error('Build the web app first: flutter build web --dart-define=MONOVA_OFFLINE=true')
    print('MONOVA preview: http://127.0.0.1:%d' % args.port, flush=True)
    ThreadingHTTPServer(('127.0.0.1', args.port), partial(FlutterHandler, directory=str(root))).serve_forever()
