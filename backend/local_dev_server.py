#!/usr/bin/env python3
"""Local dev backend for Timber Orbit Pro (Python 3 stdlib, no npm/Mongo needed).

Implements the same API surface as server.js / routes.js so the iOS app and
/admin/ console work out of the box on macOS without Node.js or MongoDB.
"""

import base64
import hashlib
import hmac
import json
import mimetypes
import os
import time
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

BACKEND_DIR = Path(__file__).resolve().parent
DEMO_DIR = BACKEND_DIR.parent / "backend-demo"
ENV_PATH = BACKEND_DIR / ".env"
STATE_PATH = BACKEND_DIR / ".local-config.json"


def load_env(path: Path) -> None:
    if not path.exists():
        return
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        os.environ.setdefault(key, value)


load_env(ENV_PATH)

PORT = int(os.environ.get("PORT", "3000"))
APP_BUNDLE_ID = os.environ.get("APP_BUNDLE_ID", "App.Timber-Orbit-Pro").strip()
JWT_SECRET = os.environ.get("JWT_SECRET", "")
ADMIN_EMAIL = os.environ.get("ADMIN_EMAIL", "").strip().lower()
ADMIN_PASSWORD = os.environ.get("ADMIN_PASSWORD", "")

if len(JWT_SECRET.encode("utf-8")) < 32:
    raise SystemExit("Set JWT_SECRET (>= 32 bytes) in backend/.env before starting.")
if not ADMIN_EMAIL or len(ADMIN_PASSWORD) < 12:
    raise SystemExit("Set ADMIN_EMAIL and ADMIN_PASSWORD (>= 12 chars) in backend/.env before starting.")


def b64url_encode(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def b64url_decode(text: str) -> bytes:
    padding = "=" * (-len(text) % 4)
    return base64.urlsafe_b64decode(text + padding)


def sign_jwt(subject: str, ttl_seconds: int = 900) -> str:
    header = b64url_encode(json.dumps({"alg": "HS256", "typ": "JWT"}, separators=(",", ":")).encode())
    now = int(time.time())
    payload = b64url_encode(json.dumps({
        "role": "admin",
        "sub": subject,
        "iss": "timber-orbit-backend",
        "iat": now,
        "exp": now + ttl_seconds,
    }, separators=(",", ":")).encode())
    signing_input = f"{header}.{payload}".encode("ascii")
    sig = hmac.new(JWT_SECRET.encode("utf-8"), signing_input, hashlib.sha256).digest()
    return f"{header}.{payload}.{b64url_encode(sig)}"


def verify_jwt(token: str):
    parts = token.split(".")
    if len(parts) != 3:
        return None
    header_b64, payload_b64, sig_b64 = parts
    signing_input = f"{header_b64}.{payload_b64}".encode("ascii")
    expected_sig = hmac.new(JWT_SECRET.encode("utf-8"), signing_input, hashlib.sha256).digest()
    try:
        actual_sig = b64url_decode(sig_b64)
    except Exception:
        return None
    if not hmac.compare_digest(expected_sig, actual_sig):
        return None
    try:
        claims = json.loads(b64url_decode(payload_b64).decode("utf-8"))
    except Exception:
        return None
    if claims.get("role") != "admin" or int(claims.get("exp", 0)) < int(time.time()):
        return None
    return claims


def is_approved_https_url(value: str) -> bool:
    try:
        if "file:///" in value.lower():
            return False
        parsed = urlparse(value)
        host = (parsed.hostname or "").lower()
        if not host or parsed.username is not None or parsed.password is not None:
            return False
        scheme = parsed.scheme.lower()
        if scheme == "https":
            return "." in host or host == "localhost"
        if scheme == "http":
            return host in ("localhost", "127.0.0.1")
        return False
    except Exception:
        return False


def is_approved_app_store_url(value: str) -> bool:
    if not is_approved_https_url(value):
        return False
    parsed = urlparse(value)
    if parsed.scheme.lower() != "https" or (parsed.hostname or "").lower() != "apps.apple.com":
        return False
    parts = [p for p in parsed.path.split("/") if p]
    if len(parts) >= 2 and parts[0] == "app":
        return True
    if len(parts) >= 3 and len(parts[0]) == 2 and parts[0].isalpha() and parts[1] == "app":
        return True
    return False


def read_state() -> dict:
    default = {
        "config": {
            "bundleId": APP_BUNDLE_ID,
            "orbitMode": "standard",
            "portalURL": "",
            "title": "",
            "appStoreURL": "",
            "updatedAt": None,
        },
        "audit": [],
    }
    if not STATE_PATH.exists():
        return default
    try:
        data = json.loads(STATE_PATH.read_text(encoding="utf-8"))
        cfg = {**default["config"], **data.get("config", {})}
        return {"config": cfg, "audit": data.get("audit", [])[:10]}
    except Exception:
        return default


def write_state(state: dict) -> None:
    tmp = STATE_PATH.with_suffix(".tmp")
    tmp.write_text(json.dumps(state, indent=2), encoding="utf-8")
    tmp.replace(STATE_PATH)


class Handler(BaseHTTPRequestHandler):
    server_version = "TimberOrbitDev/1.0"

    def log_message(self, fmt, *args):
        print(f"[{self.address_string()}] {fmt % args}", flush=True)

    def send_json(self, status: int, payload: dict, no_store: bool = True) -> None:
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        if no_store:
            self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def send_redirect(self, location: str) -> None:
        self.send_response(HTTPStatus.FOUND)
        self.send_header("Location", location)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def read_json_body(self):
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            return None
        if length <= 0 or length > 10240:
            return {}
        raw = self.rfile.read(length)
        try:
            return json.loads(raw.decode("utf-8"))
        except Exception:
            return None

    def require_admin(self):
        auth = self.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            self.send_json(401, {"message": "Admin sign-in required"})
            return None
        claims = verify_jwt(auth[7:].strip())
        if not claims:
            self.send_json(401, {"message": "Session expired. Sign in again."})
            return None
        return claims

    def handle_b(self) -> None:
        cfg = read_state()["config"]
        if cfg.get("orbitMode") == "portal" and is_approved_https_url(cfg.get("portalURL", "")):
            self.send_redirect(cfg["portalURL"])
            return
        self.send_json(404, {
            "orbitMode": cfg.get("orbitMode", "standard"),
            "active": False,
            "message": "No active Orbit Portal configured",
        })

    def serve_admin_static(self, subpath: str) -> None:
        rel = subpath.lstrip("/") or "index.html"
        target = (DEMO_DIR / rel).resolve()
        if not str(target).startswith(str(DEMO_DIR.resolve())) or not target.is_file():
            self.send_json(404, {"message": "Not found"})
            return
        ctype, _ = mimetypes.guess_type(str(target))
        data = target.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", f"{ctype or 'application/octet-stream'}; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        parsed = urlparse(self.path)
        path = parsed.path

        if path == "/":
            self.send_redirect("/admin/")
        elif path == "/portal-demo":
            demo_html = """<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Timber Orbit Pro — iOS Bridge Demo</title>
  <style>
    body{margin:0;padding:20px;background:#0b1220;color:#e2e8f0;font-family:-apple-system,sans-serif}
    h2{margin:0 0 12px;font-size:20px}
    .grid{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:14px}
    button{padding:10px 14px;border:0;border-radius:8px;background:#2563eb;color:#fff;font-weight:600;font-size:14px}
    button.sec{background:#334155}
    pre{padding:12px;border-radius:8px;background:#111827;border:1px solid #1f2937;overflow:auto;font-size:12px;line-height:1.45}
  </style>
</head>
<body>
  <h2>Timber Orbit Pro — iOS Bridge Demo</h2>
  <div class="grid">
    <button onclick="readValues()">1. Read Bridge Values</button>
    <button onclick="sendDeposit()">2. eventTracker (Deposit)</button>
    <button onclick="sendAdjust()">3. adjustEvent (Register)</button>
    <button class="sec" onclick="openSub()">4. openWebView</button>
    <button class="sec" onclick="openExt()">5. openURL (External)</button>
    <button class="sec" onclick="closeMe()">6. closeWebView</button>
  </div>
  <pre id="out">Tap "1. Read Bridge Values" to inspect window.Ios</pre>
  <script>
    function show(obj) {
      document.getElementById("out").textContent = JSON.stringify(obj, null, 2);
    }
    function readValues() {
      var b = window.Ios;
      if (!b) return show({ error: "window.Ios not found" });
      show({
        hasIos: Boolean(window.Ios),
        hasJsBridge: Boolean(window.jsBridge),
        deviceId: b.getMyDeviceId(),
        gaid: b.getGoogleAdsId(),
        adid: b.getAdid(),
        idfa: b.getIdfa(),
        androidOnlyOnIos: typeof b.getAttribution
      });
    }
    function sendDeposit() {
      window.Ios.eventTracker("firstDepositArrival", JSON.stringify({ customerId: 10001, value: 10, af_revenue: 10, currency: "USD" }));
      show({ sent: "eventTracker(firstDepositArrival)", time: new Date().toISOString() });
    }
    function sendAdjust() {
      window.Ios.adjustEvent("register");
      show({ sent: "adjustEvent(register)", time: new Date().toISOString() });
    }
    function openSub() { window.Ios.openWebView("https://example.com"); }
    function openExt() { window.Ios.openURL("https://example.com"); }
    function closeMe() { window.Ios.closeWebView(); }
    readValues();
  </script>
</body>
</html>"""
            raw = demo_html.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)
        elif path in ("/orbit-portal", "/api/orbit-portal"):
            self.handle_b()
        elif path == "/api/health":
            self.send_json(200, {"status": "ok", "mode": "local-python-dev"}, no_store=False)
        elif path == "/api/config":
            qs = parse_qs(parsed.query)
            bundle_id = (qs.get("bundleId", [""])[0] or "").strip()
            if not bundle_id or bundle_id != APP_BUNDLE_ID:
                self.send_json(404, {"message": "App configuration not found"})
                return
            cfg = read_state()["config"]
            orbit_mode = "portal" if cfg.get("orbitMode") == "portal" else "standard"
            portal_url = cfg.get("portalURL") if (orbit_mode == "portal" and is_approved_https_url(cfg.get("portalURL", ""))) else None
            has_game = bool(cfg.get("title") and is_approved_app_store_url(cfg.get("appStoreURL", "")))
            self.send_json(200, {
                "bundleId": bundle_id,
                "orbitMode": orbit_mode,
                "portalPath": "/orbit-portal",
                "portalURL": portal_url,
                "ad_json": cfg.get("adJson") if (orbit_mode == "portal" and isinstance(cfg.get("adJson"), dict)) else None,
                "relatedGame": {"title": cfg["title"], "appStoreURL": cfg["appStoreURL"]} if has_game else None,
            })
        elif path == "/api/admin/config":
            if not self.require_admin():
                return
            state = read_state()
            self.send_json(200, {
                "bundleId": APP_BUNDLE_ID,
                "config": state["config"],
                "audit": state["audit"],
            })
        elif path == "/admin":
            self.send_redirect("/admin/")
        elif path.startswith("/admin/"):
            self.serve_admin_static(path[len("/admin/"):])
        else:
            self.send_json(404, {"message": "Not found"})

    def do_POST(self):
        parsed = urlparse(self.path)
        if parsed.path != "/api/auth/login":
            self.send_json(404, {"message": "Not found"})
            return
        body = self.read_json_body()
        if not isinstance(body, dict):
            self.send_json(400, {"message": "Invalid JSON body"})
            return
        email = str(body.get("email", "")).strip().lower()
        password = str(body.get("password", ""))
        if not email or not password:
            self.send_json(400, {"message": "Email and password are required"})
            return
        if not (hmac.compare_digest(email, ADMIN_EMAIL) and hmac.compare_digest(password, ADMIN_PASSWORD)):
            self.send_json(401, {"message": "Invalid email or password"})
            return
        token = sign_jwt("local-admin")
        self.send_json(200, {"token": token, "expiresIn": 900, "email": ADMIN_EMAIL})

    def do_PUT(self):
        parsed = urlparse(self.path)
        if parsed.path != "/api/admin/config":
            self.send_json(404, {"message": "Not found"})
            return
        if not self.require_admin():
            return
        body = self.read_json_body()
        if not isinstance(body, dict):
            self.send_json(400, {"message": "Invalid JSON body"})
            return

        orbit_mode = str(body.get("orbitMode", "standard")).strip().lower()
        if orbit_mode not in ("standard", "portal"):
            self.send_json(400, {"message": "orbitMode must be 'standard' or 'portal'"})
            return

        portal_url = str(body.get("portalURL", "")).strip()
        if orbit_mode == "portal" and not is_approved_https_url(portal_url):
            self.send_json(400, {"message": "Enter a valid HTTPS destination URL for portal mode"})
            return
        if portal_url and not is_approved_https_url(portal_url):
            self.send_json(400, {"message": "Portal URL must be a valid HTTPS link"})
            return

        title = str(body.get("title", "")).strip()
        app_store_url = str(body.get("appStoreURL", "")).strip()
        if (title or app_store_url) and (not title or len(title) > 60 or not is_approved_app_store_url(app_store_url)):
            self.send_json(400, {"message": "Enter a game title and a valid HTTPS apps.apple.com/app/ link"})
            return

        state = read_state()
        has_ad_json = "ad_json" in body or "adJson" in body
        raw_ad_json = body.get("ad_json", body.get("adJson"))
        ad_json = state["config"].get("adJson")
        if has_ad_json:
            if raw_ad_json is None or raw_ad_json == "":
                ad_json = None
            elif isinstance(raw_ad_json, dict):
                ad_json = {
                    str(k): str(v).strip()
                    for k, v in raw_ad_json.items()
                    if isinstance(k, str) and len(k) <= 64 and isinstance(v, str) and len(v) <= 256
                }
            else:
                self.send_json(400, {"message": "ad_json must be an object of string key/value pairs"})
                return

        now_iso = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        cfg = {
            "bundleId": APP_BUNDLE_ID,
            "orbitMode": orbit_mode,
            "portalURL": portal_url,
            "title": title,
            "appStoreURL": app_store_url,
            "adJson": ad_json,
            "updatedAt": now_iso,
        }
        state["config"] = cfg
        state["audit"].insert(0, {
            "action": "orbit-portal-updated" if (orbit_mode == "portal" or portal_url) else "game-link-updated",
            "orbitMode": orbit_mode,
            "portalURL": portal_url,
            "gameTitle": title,
            "appStoreURL": app_store_url,
            "createdAt": now_iso,
        })
        state["audit"] = state["audit"][:10]
        write_state(state)
        self.send_json(200, {"success": True, "config": cfg})


if __name__ == "__main__":
    httpd = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    print(f"Timber Orbit local dev API listening on http://localhost:{PORT} (admin: /admin/)", flush=True)
    httpd.serve_forever()
