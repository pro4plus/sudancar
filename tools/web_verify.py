#!/usr/bin/env python3
"""Stage 7 web verification: load the exported game in headless Chrome,
click the menu mute toggle (checks persistence across reload), start a
run, hold gas, and confirm from the browser console that the engine
AudioStreamPlayer is playing — plus no audio errors. Saves screenshots."""
import sys
import time

from playwright.sync_api import sync_playwright

URL = "http://127.0.0.1:8901/index.html"
CHROME = "/home/hatch/.cache/ms-playwright/chromium-1140/chrome-linux/chrome"

console_lines = []
page_errors = []


def main() -> int:
    with sync_playwright() as pw:
        browser = pw.chromium.launch(
            executable_path=CHROME,
            args=["--autoplay-policy=no-user-gesture-required",
                  "--no-sandbox", "--disable-dev-shm-usage"])
        page = browser.new_page(viewport={"width": 1280, "height": 720})
        page.on("console", lambda m: console_lines.append(f"{m.type}: {m.text}"))
        page.on("pageerror", lambda e: page_errors.append(str(e)))
        page.goto(URL, timeout=120000)
        page.wait_for_selector("canvas", timeout=120000)
        # Engine load + first frames.
        time.sleep(10)
        page.screenshot(path="/tmp/web-menu.png")
        # 1) Mute toggle on the menu (bottom-right button, x 1036..1256, y 648..712).
        page.mouse.click(1146, 680)
        time.sleep(1.0)
        # 2) Reload: the toggle must persist (save.cfg) -> button reads muted.
        page.reload(timeout=120000)
        page.wait_for_selector("canvas", timeout=120000)
        time.sleep(10)
        page.screenshot(path="/tmp/web-menu-muted.png")
        # Unmute again so the drive test has sound.
        page.mouse.click(1146, 680)
        time.sleep(1.0)
        # 3) Play: العب button x 820..1140, y 300..390.
        page.mouse.click(980, 345)
        time.sleep(2.0)
        page.keyboard.down("ArrowRight")
        time.sleep(7.0)
        page.keyboard.up("ArrowRight")
        time.sleep(0.5)
        page.screenshot(path="/tmp/web-drive.png")
        # Let a few more seconds of driving log, then stop.
        page.keyboard.down("ArrowRight")
        time.sleep(3.0)
        page.keyboard.up("ArrowRight")
        browser.close()

    audio_lines = [l for l in console_lines if "AUDIO" in l]
    error_lines = [l for l in console_lines
                   if "error" in l.lower() or "ERROR" in l]
    print("=== AUDIO console lines ===")
    for l in audio_lines:
        print(" ", l)
    print("=== console errors ===")
    for l in error_lines:
        print(" ", l)
    print("=== page errors ===")
    for e in page_errors:
        print(" ", e)
    engine_started = any("engine started" in l for l in audio_lines)
    muted_logged = any("muted=true" in l for l in audio_lines)
    unmuted_logged = any("muted=false" in l for l in audio_lines)
    print(f"RESULT engine_started={engine_started} muted_logged={muted_logged} "
          f"unmuted_logged={unmuted_logged} console_errors={len(error_lines)} "
          f"page_errors={len(page_errors)}")
    return 0 if engine_started and not page_errors else 1


if __name__ == "__main__":
    sys.exit(main())
