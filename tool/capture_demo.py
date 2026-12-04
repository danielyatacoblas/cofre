"""Captures README screenshots and demo videos from the demo build on an
Android emulator, driving the UI through its accessibility tree.

Build the demo APK first:
    flutter build apk --release --dart-define=COFRE_DEMO=true --target-platform android-x64

Usage (from app/):
    python tool/capture_demo.py --apk build/app/outputs/flutter-apk/app-release.apk \
        [--serial emulator-5554] [--out docs/screens] [--video docs/media/themes.mp4]

What it does:
1. Reinstalls the APK (fresh demo vault, theme = system).
2. For the system light and dark modes: opens the app, creates the demo vault,
   unlocks it and saves home and analytics screenshots as
   <out>/home_<mode>.png and <out>/analytics_<mode>.png.
3. With --video: records switching Ajustes > Apariencia between Claro and
   Oscuro with `adb shell screenrecord`.

Only demo data is shown. Needs adb on PATH. Leaves the emulator in its
original night mode.
"""

import argparse
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PKG = "io.github.danielyatacoblas.cofre"
os.environ["MSYS_NO_PATHCONV"] = "1"


class Device:
    def __init__(self, serial):
        self.serial = serial

    def adb(self, *args, check=True, capture=True):
        r = subprocess.run(["adb", "-s", self.serial, *args], capture_output=capture)
        if check and r.returncode != 0:
            sys.exit(f"adb {' '.join(args)} failed: {r.stderr.decode(errors='replace')}")
        return r.stdout

    def shell(self, *args, check=True):
        return self.adb("shell", *args, check=check).decode(errors="replace")

    def nodes(self):
        self.shell("uiautomator", "dump", "/sdcard/cofre_ui.xml", check=False)
        xml = self.shell("cat", "/sdcard/cofre_ui.xml", check=False)
        try:
            root = ET.fromstring(xml[xml.index("<?xml"):] if "<?xml" in xml else xml)
        except (ET.ParseError, ValueError):
            return []
        return list(root.iter("node"))

    def find(self, label):
        for n in self.nodes():
            for attr in ("content-desc", "text"):
                value = n.get(attr) or ""
                if value == label or value.startswith(label + "\n"):
                    return n
        return None

    def wait(self, label, timeout=30, scroll=False):
        end = time.time() + timeout
        tries = 0
        while time.time() < end:
            n = self.find(label)
            if n is not None:
                return n
            tries += 1
            if scroll and tries % 2 == 0:
                self.shell("input", "swipe", "540", "1500", "540", "700", "300")
            time.sleep(0.7)
        sys.exit(f"timeout waiting for '{label}'")

    def tap(self, label, timeout=30, scroll=False):
        n = self.wait(label, timeout, scroll)
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds")))
        self.shell("input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        time.sleep(0.8)

    def screenshot(self, path):
        with open(path, "wb") as f:
            f.write(self.adb("exec-out", "screencap", "-p"))
        print(path)


def open_vault(d):
    d.shell("am", "force-stop", PKG)
    d.shell("am", "start", "-W", "-n", f"{PKG}/.MainActivity")
    d.tap("Crear mi bóveda", timeout=60)
    d.tap("Desbloquear", timeout=60)
    d.wait("Inicio", timeout=60)
    time.sleep(2.5)  # balance counter and rings animations


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--apk", required=True)
    ap.add_argument("--serial", default="emulator-5554")
    ap.add_argument("--out", default="docs/screens")
    ap.add_argument("--video")
    a = ap.parse_args()

    d = Device(a.serial)
    original = d.shell("cmd", "uimode", "night").strip()
    d.adb("uninstall", PKG, check=False)  # demo data only; avoids version downgrade errors
    d.adb("install", a.apk)
    try:
        for mode in ("light", "dark"):
            d.shell("pm", "clear", PKG)
            d.shell("cmd", "uimode", "night", "no" if mode == "light" else "yes")
            time.sleep(1.5)
            open_vault(d)
            d.screenshot(os.path.join(a.out, f"home_{mode}.png"))
            d.tap("Analítica")
            time.sleep(2.5)
            d.screenshot(os.path.join(a.out, f"analytics_{mode}.png"))
        if a.video:
            d.shell("pm", "clear", PKG)
            open_vault(d)
            d.tap("Ajustes")
            remote = "/sdcard/cofre_themes.mp4"
            rec = subprocess.Popen(["adb", "-s", a.serial, "shell", "screenrecord",
                                    "--bit-rate", "6000000", "--time-limit", "20", remote])
            time.sleep(1.5)
            d.wait("Claro", scroll=True)
            for label in ("Claro", "Oscuro", "Claro", "Sistema"):
                d.tap(label)
                time.sleep(1.6)
            d.tap("Inicio")
            time.sleep(2)
            d.shell("pkill", "-INT", "screenrecord", check=False)
            rec.wait(timeout=30)
            time.sleep(1)
            d.adb("pull", remote, a.video)
            print(a.video)
    finally:
        d.shell("cmd", "uimode", "night", original.split(":")[-1].strip() or "auto", check=False)


if __name__ == "__main__":
    main()
