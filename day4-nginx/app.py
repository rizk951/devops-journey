from http.server import BaseHTTPRequestHandler, HTTPServer
import json, socket

class H(BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps({
            "host": socket.gethostname(),
            "path": self.path,
            "client_seen_by_app": self.client_address[0],
            "x_forwarded_for": self.headers.get("X-Forwarded-For"),
        }).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

HTTPServer(("127.0.0.1", 8080), H).serve_forever()
