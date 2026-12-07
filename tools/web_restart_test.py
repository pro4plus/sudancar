#!/usr/bin/env python3
"""FIXES2 web restart verification: load the exported game in headless
Chrome, start a run, drive ~40 m, click the HUD restart button (top
right, x 1197 y 40), and screenshot before / right after / after 3 s of
driving again. The distance is read off the screenshots (HUD text)."""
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
        time.sleep(10)
        # Play: العب button x 820..1140, y 300..390.
        page.mouse.click(980, 345)
        time.sleep(2.0)
        # Drive ~7 s with gas (ArrowRight).
        page.keyboard.down("ArrowRight")
        time.sleep(7.0)
        page.keyboard.up("ArrowRight")
        time.sleep(0.5)
        page.screenshot(path="/tmp/web-before-restart.png")
        # Restart: HUD button top-right (إعادة) at x 1197, y 40.
        page.mouse.click(1197, 40)
        time.sleep(1.0)
        page.screenshot(path="/tmp/web-after-restart.png")
        # Drive 3 s more from the reset state.
        page.keyboard.down("ArrowRight")
        time.sleep(3.0)
        page.keyboard.up("ArrowRight")
        time.sleep(0.5)
        page.screenshot(path="/tmp/web-after-restart-drive.png")
        browser.close()

    error_lines = [l for l in console_lines
                   if "error" in l.lower() or "ERROR" in l]
    print("=== console errors ===")
    for l in error_lines:
        print(" ", l)
    print("=== page errors ===")
    for e in page_errors:
        print(" ", e)
    print(f"RESULT console_errors={len(error_lines)} page_errors={len(page_errors)}")
    return 0 if not page_errors else 1


if __name__ == "__main__":
    sys.exit(main())
