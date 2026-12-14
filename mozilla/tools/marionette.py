#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Runs JavaScript in the chrome of Firefox or Thunderbird through Marionette, for shot-wayland.sh.

    marionette.py PORT SCRIPT.js [VIEWS_DIR]

The application must run with --marionette --remote-allow-system-access and the preference marionette.port.
SCRIPT.js holds steps separated by lines "//---". A step "//sleep N" waits N seconds; every other step is
run as a function body in the chrome context, with w = the most recent window and d = its document.
"@VIEWS@" in the script becomes VIEWS_DIR (for file:// URLs of test pages).
"""
import json
import socket
import sys
import time


def main():
    port, path = int(sys.argv[1]), sys.argv[2]
    views = sys.argv[3] if len(sys.argv) > 3 else ""
    with open(path, encoding="utf-8") as f:
        script = f.read().replace("@VIEWS@", views)
    for _ in range(120):
        try:
            sock = socket.create_connection(("127.0.0.1", port))
            break
        except OSError:
            time.sleep(0.5)
    else:
        sys.exit("marionette.py: no connection on port %d" % port)
    sock.settimeout(60)
    buf = b""

    def read():
        try:
            data = sock.recv(65536)
        except OSError as e:
            sys.exit("marionette.py: %s" % e)
        if not data:
            sys.exit("marionette.py: the application closed the connection")
        return data

    def receive():
        nonlocal buf
        while b":" not in buf:
            buf += read()
        size, rest = buf.split(b":", 1)
        size = int(size)
        while len(rest) < size:
            rest += read()
        buf = rest[size:]
        return json.loads(rest[:size])

    msg_id = 0

    def command(name, params):
        nonlocal msg_id
        msg_id += 1
        data = json.dumps([0, msg_id, name, params]).encode()
        sock.sendall(str(len(data)).encode() + b":" + data)
        while True:
            reply = receive()
            if reply[0] == 1 and reply[1] == msg_id:
                return reply

    receive()
    command("WebDriver:NewSession", {})
    command("Marionette:SetContext", {"value": "chrome"})
    time.sleep(1)
    prefix = "const w = Services.wm.getMostRecentWindow(null), d = w.document;\n"
    for step in script.split("\n//---\n"):
        step = step.strip()
        if step.startswith("//sleep "):
            time.sleep(float(step.split()[1]))
            continue
        reply = command("WebDriver:ExecuteScript", {"script": prefix + step, "args": []})
        if reply[2]:
            print("marionette.py: %s" % reply[2].get("message", reply[2]), file=sys.stderr)


if __name__ == "__main__":
    main()
