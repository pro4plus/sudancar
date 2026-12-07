#!/usr/bin/env python3
"""FIX3 web verification: menu (opaque buttons) -> garage tab switching
BOTH ways by real clicks (upgrades shows 3 rows; vehicles restores the
big preview; 'التالي' proves section children still take input) ->
mid-run drive shot for the 1.4x camera zoom. Saves to /tmp, prints errors."""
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
        page.screenshot(path="/tmp/fix3-menu-after.png")
        # Garage button: x 820..1140, y 400..470 (menu).
        page.mouse.click(980, 435)
        time.sleep(3.0)
        # Upgrades tab: x 660..860, y 130..186.
        page.mouse.click(760, 158)
        time.sleep(1.5)
        page.screenshot(path="/tmp/fix3-garage-upgrades-after.png")
        # Vehicles tab: x 420..620, y 130..186.
        page.mouse.click(520, 158)
        time.sleep(1.5)
        # Prove the vehicles section's own children still take input:
        # 'التالي' (x 500..680, y 560..624) steps the preview 1 -> 2.
        page.mouse.click(590, 592)
        time.sleep(1.0)
        page.screenshot(path="/tmp/fix3-garage-vehicles-after.png")
        # Back to menu, then drive for the zoom shot.
        page.mouse.click(112, 668)  # 'رجوع' x 24..204, y 636..700
        time.sleep(2.0)
        page.mouse.click(980, 345)  # 'العب'
        time.sleep(2.0)
        page.keyboard.down("ArrowRight")
        time.sleep(5.0)
        page.keyboard.up("ArrowRight")
        time.sleep(0.3)
        page.screenshot(path="/tmp/fix3-zoom-after.png")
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
