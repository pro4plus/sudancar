#!/usr/bin/env python3
"""FIX3: mid-run gameplay screenshot for the camera-zoom before/after.
Loads the web build, clicks Play, holds gas ~5 s, screenshots.
Usage: web_drive_shot.py <out_path> [hold_seconds]"""
import sys
import time

from playwright.sync_api import sync_playwright

URL = "http://127.0.0.1:8901/index.html"
CHROME = "/home/hatch/.cache/ms-playwright/chromium-1140/chrome-linux/chrome"

console_lines = []
page_errors = []


def main() -> int:
    out = sys.argv[1]
    hold = float(sys.argv[2]) if len(sys.argv) > 2 else 5.0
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
        # Play button: x 820..1140, y 300..390 (menu).
        page.mouse.click(980, 345)
        time.sleep(2.0)
        page.keyboard.down("ArrowRight")
        time.sleep(hold)
        page.keyboard.up("ArrowRight")
        time.sleep(0.3)
        page.screenshot(path=out)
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
    return 0


if __name__ == "__main__":
    sys.exit(main())
