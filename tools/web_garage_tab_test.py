#!/usr/bin/env python3
"""FIX3: reproduce the garage Upgrades-tab bug in the real web build.
Menu -> garage -> click the 'الترقيات' tab -> screenshot; then click back
to 'المركبات' -> screenshot. Also logs console/page errors."""
import sys
import time

from playwright.sync_api import sync_playwright

URL = "http://127.0.0.1:8901/index.html"
CHROME = "/home/hatch/.cache/ms-playwright/chromium-1140/chrome-linux/chrome"
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp"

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
        # Garage button: x 820..1140, y 400..470 (menu).
        page.mouse.click(980, 435)
        time.sleep(3.0)
        page.screenshot(path=f"{OUT}/fix3-garage-before-click.png")
        # Upgrades tab: x 660..860, y 130..186.
        page.mouse.click(760, 158)
        time.sleep(1.5)
        page.screenshot(path=f"{OUT}/fix3-garage-after-upgrades-click.png")
        # Back to vehicles tab: x 420..620, y 130..186.
        page.mouse.click(520, 158)
        time.sleep(1.5)
        page.screenshot(path=f"{OUT}/fix3-garage-after-vehicles-click.png")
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
