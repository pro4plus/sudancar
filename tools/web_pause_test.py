#!/usr/bin/env python3
"""FIXES2 web pause verification: drive, press pause (إيقاف), press resume
(استئناف), screenshot before / paused / after resume. The car must stay
on the ground after resume (no upward launch)."""
import sys
import time

from playwright.sync_api import sync_playwright

URL = "http://127.0.0.1:8901/index.html"
CHROME = "/home/hatch/.cache/ms-playwright/chromium-1140/chrome-linux/chrome"

page_errors = []


def main() -> int:
    with sync_playwright() as pw:
        browser = pw.chromium.launch(
            executable_path=CHROME,
            args=["--autoplay-policy=no-user-gesture-required",
                  "--no-sandbox", "--disable-dev-shm-usage"])
        page = browser.new_page(viewport={"width": 1280, "height": 720})
        page.on("pageerror", lambda e: page_errors.append(str(e)))
        page.goto(URL, timeout=120000)
        page.wait_for_selector("canvas", timeout=120000)
        time.sleep(10)
        page.mouse.click(980, 345)  # Play
        time.sleep(2.0)
        page.keyboard.down("ArrowRight")
        time.sleep(5.0)
        page.keyboard.up("ArrowRight")
        time.sleep(0.5)
        page.screenshot(path="/tmp/web-pause-before.png")
        page.mouse.click(1051, 40)  # Pause (إيقاف)
        time.sleep(1.0)
        page.screenshot(path="/tmp/web-pause-paused.png")
        page.mouse.click(640, 270)  # Resume (استئناف)
        time.sleep(1.0)
        page.screenshot(path="/tmp/web-pause-resumed.png")
        browser.close()
    print(f"RESULT page_errors={len(page_errors)}")
    for e in page_errors:
        print(" ", e)
    return 0 if not page_errors else 1


if __name__ == "__main__":
    sys.exit(main())
