#!/usr/bin/env python3
"""Vérifie les pages statiques de web/ : balises équilibrées, liens locaux
existants, JSON-LD valide.

Usage : python3 scripts/check-web.py
"""
import html.parser
import json
import re
import sys
from pathlib import Path

WEB = Path(__file__).resolve().parent.parent / "web"
VOID = {
    "meta", "link", "br", "img", "hr", "input", "source", "area", "base",
    "col", "embed", "param", "track", "wbr",
    # SVG leaf elements used inline in the pages
    "path", "rect", "circle", "line", "polyline", "polygon", "ellipse", "use", "stop",
}

errors: list[str] = []


class TagBalance(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.stack: list[str] = []
        self.problems: list[str] = []

    def handle_starttag(self, tag: str, attrs: object) -> None:
        if tag not in VOID:
            self.stack.append(tag)

    def handle_startendtag(self, tag: str, attrs: object) -> None:
        pass

    def handle_endtag(self, tag: str) -> None:
        if tag in VOID:
            return
        if not self.stack or self.stack[-1] != tag:
            self.problems.append(f"</{tag}> inattendu (pile : {self.stack[-3:]})")
        else:
            self.stack.pop()


for page in sorted(WEB.glob("*.html")):
    source = page.read_text(encoding="utf-8")

    parser = TagBalance()
    parser.feed(source)
    for problem in parser.problems:
        errors.append(f"{page.name} : {problem}")
    if parser.stack:
        errors.append(f"{page.name} : balises non fermées {parser.stack}")

    for href in re.findall(r'href="([^"#][^":]*?)"', source):
        if href.startswith(("http", "mailto")):
            continue
        if not (WEB / href).exists():
            errors.append(f"{page.name} : lien local cassé → {href}")

    for block in re.findall(
        r'<script type="application/ld\+json">(.*?)</script>', source, re.S
    ):
        try:
            json.loads(block)
        except json.JSONDecodeError as exc:
            errors.append(f"{page.name} : JSON-LD invalide ({exc})")

    print(f"{page.name} : OK")

if errors:
    print("\n".join(f"✗ {e}" for e in errors), file=sys.stderr)
    sys.exit(1)
print("✓ Pages web vérifiées")
