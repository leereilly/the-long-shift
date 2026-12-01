#!/usr/bin/env python3
"""Render default-amber link buttons for the itch.io description (2x PNG, transparent edges)."""

import json
from pathlib import Path
import urllib.request

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "marketing/itch/buttons"
REPO = "https://github.com/leereilly/the-long-shift"
OCTICONS = "https://raw.githubusercontent.com/primer/octicons/main/icons/{}-24.svg"
BUTTONS = [
    ("view-source", "VIEW SOURCE", "mark-github", REPO),
    ("file-a-bug", "FILE A BUG", "bug", f"{REPO}/issues/new?template=bug_report.yml"),
    ("request-a-feature", "REQUEST A FEATURE", "light-bulb", f"{REPO}/issues/new?template=feature_request.yml"),
]
WIDTH, HEIGHT, GLOW = 330, 56, 8  # CSS pixels; rendered at 2x.
CSS = f"""
@import url('https://fonts.googleapis.com/css2?family=Space+Mono:wght@700&display=block');
body {{ margin: 0; background: transparent; }}
.wrap {{ display: inline-block; padding: {GLOW}px; }}
.button {{
  position: relative; box-sizing: border-box; width: {WIDTH}px; height: {HEIGHT}px;
  display: flex; align-items: center; gap: 14px; padding: 0 20px;
  background: #1b100a; border: 2px solid #ffb32e; border-radius: 3px;
  color: #ffe1a3; font: 700 17px/1 'Space Mono', monospace; letter-spacing: .06em; white-space: nowrap;
  box-shadow: 0 0 7px #ffb32e66, inset 0 0 14px #ff8c2422; overflow: hidden;
  text-shadow: 0 0 5px #ffb32e88;
}}
.button::after {{
  content: ""; position: absolute; inset: 0; pointer-events: none;
  background: repeating-linear-gradient(0deg, transparent 0 2px, #00000026 2px 3px);
}}
.button svg {{ width: 24px; height: 24px; flex: none; fill: #ffb32e; filter: drop-shadow(0 0 3px #ffb32e99); }}
.arrow {{ margin-left: auto; color: #ffb32e; }}
"""


def icon(name):
    with urllib.request.urlopen(OCTICONS.format(name), timeout=20) as response:
        return response.read().decode()


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    markup = "".join(
        f'<div class="wrap" id="{slug}"><div class="button">{icon(octicon)}<span>{label}</span>'
        f'<span class="arrow">&gt;</span></div></div><br>'
        for slug, label, octicon, _ in BUTTONS
    )
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(channel="chrome", headless=True)
        page = browser.new_page(device_scale_factor=2)
        page.set_content(f"<style>{CSS}</style>{markup}")
        page.evaluate("document.fonts.ready")
        assert page.evaluate("document.fonts.check(\"700 17px 'Space Mono'\")"), "Space Mono did not load"
        for slug, *_ in BUTTONS:
            path = OUTPUT / f"{slug}.png"
            page.locator(f"#{slug}").screenshot(path=str(path), omit_background=True)
            print(path.relative_to(ROOT))
        browser.close()
    width = WIDTH + GLOW * 2
    snippet = "\n".join(
        f'<a href="{url}" target="_blank"><img src="{slug}.png" width="{width}" alt="{label.title()}"></a>'
        for slug, label, _, url in BUTTONS
    )
    (OUTPUT / "itch-description.html").write_text(snippet + "\n")
    (OUTPUT / "buttons.json").write_text(json.dumps(
        [{"file": f"{slug}.png", "label": label, "url": url} for slug, label, _, url in BUTTONS], indent=2) + "\n")


if __name__ == "__main__":
    main()
