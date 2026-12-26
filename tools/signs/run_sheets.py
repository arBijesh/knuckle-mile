#!/usr/bin/env python3
"""Paints the sign sheets with headless Chrome and saves them. Only talks to this computer.
run_sheets.py [sheet=ads,shops,...] [only=id,id] [clean=1] [page=proof]   Results: assets/textures/signs (all) or build/ (only=, clean=)"""
import http.server, json, os, shutil, subprocess, sys, threading, time
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")); B = os.path.join(ROOT, "build"); T = os.path.join(ROOT, "assets", "textures", "signs")
ARGS = [a for a in sys.argv[1:] if "=" in a]; TEST = any(a.startswith(("only=", "clean=")) for a in ARGS); done = threading.Event(); seen = threading.Event(); bad = []
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(s, *a, **k): super().__init__(*a, directory=ROOT, **k)
    def log_message(s, *a): print("   ", *a, flush=True) if os.environ.get("LOG") else None
    def do_GET(s): seen.set(); super().do_GET()
    def end_headers(s): s.send_header("Cache-Control", "no-store"); super().end_headers()
    def do_POST(s):
        d = s.rfile.read(int(s.headers["Content-Length"])); n = s.path.split("/save/")[1]
        try: s.keep(n, d)
        except Exception as e: bad.append(str(e)); print("  FAILED", n, e, flush=True)
        s.send_response(200); s.send_header("Content-Length", "0"); s.end_headers()
        if n == "done": done.set()
    def keep(s, n, d):
        if n == "say": t = d.decode(); print(" ", t, flush=True); bad.append(t) if t.startswith(("ERROR", "TOO")) else None
        elif n == "done": pass
        elif n == "rects":
            p = os.path.join(B if TEST else T, "signs.json"); old = json.load(open(p))["signs"] if os.path.exists(p) and any(a.startswith("sheet=") for a in ARGS) and not TEST else {}
            new = json.loads(d); names = {r["sheet"] for r in new.values()}; old = {k: v for k, v in old.items() if v["sheet"] not in names}; old.update(new)
            json.dump({"about": "px = left, top, width, height on the colour sheet; the _surf sheet is half that size. size = metres.", "sheets": {"ads": [4096, 4096], "shops": [4096, 4096], "road": [4096, 4096], "walls": [2048, 1280], "vehicles": [2048, 1440], "fuel": [2048, 1536]}, "signs": old}, open(p, "w"), ensure_ascii=False, indent=1)
        elif n.startswith("proof"): open(os.path.join(B, n + (".json" if "widths" in n else ".bin")), "wb").write(d)
        else:
            from PIL import Image
            name, size, kind = n.split("_"); w, h = map(int, size.split("x")); im = Image.frombytes("RGBA", (w, h), d); out = os.path.join(B if TEST else T, f"signs_{name}_{kind}")
            if kind == "color":
                if im.getextrema()[3][0] == 255: im = im.convert("RGB")
                im.save(out + ".webp", quality=94, method=4, exact=True)
            else: im.save(out + ".png", compress_level=9)
            print("  saved", os.path.basename(out), im.mode, w, h, flush=True)
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); threading.Thread(target=srv.serve_forever, daemon=True).start()
prof = os.path.join(B, "chrome"); t0 = time.time(); ok = False
for go in range(4): # Chrome sometimes starts without loading the page on a busy Mac: then try again
    seen.clear(); p = subprocess.Popen(["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "--headless", "--disable-gpu", "--no-first-run", "--no-default-browser-check", "--disable-background-networking", "--disable-component-update", "--disable-sync", "--mute-audio", "--use-mock-keychain",
        f"--user-data-dir={prof}{go}", "--remote-debugging-port=0", "http://127.0.0.1:%d/tools/signs/sheet.html?%s" % (srv.server_port, "&".join(ARGS))], stdout=subprocess.DEVNULL, stderr=None if os.environ.get("LOG") else subprocess.DEVNULL)
    if seen.wait(35): ok = done.wait(420)
    p.terminate()
    try: p.wait(10)
    except subprocess.TimeoutExpired: p.kill(); p.wait() # only the one started here
    shutil.rmtree(prof + str(go), ignore_errors=True)
    if ok: break
    print("  no answer from Chrome, trying again", flush=True)
print("%s in %.0f s" % ("finished" if ok else "TIMED OUT", time.time() - t0)); sys.exit(0 if ok and not bad else 1)
