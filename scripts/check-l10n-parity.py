#!/usr/bin/env python3
"""Vérifie la parité des dictionnaires de traduction et du catalogue éditorial.

Échoue si une langue a une clé de moins (ou de plus) que le français, si une
clé est dupliquée dans un dictionnaire, ou si un article éditorial n'existe
pas dans les six langues avec la même structure.

Usage : python3 scripts/check-l10n-parity.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
L10N = ROOT / "ios/MonAdmin/MonAdmin/L10n/L10n.swift"
EDITORIAL = ROOT / "ios/MonAdmin/MonAdmin/Models/EditorialArticle.swift"
LANGS = ["fr", "en", "es", "de", "it", "pt"]

errors: list[str] = []


def check_l10n() -> None:
    src = L10N.read_text(encoding="utf-8")
    tables: dict[str, list[str]] = {}
    for m in re.finditer(
        r"private static let (\w+): \[String: String\] = \[(.*?)\n    \]", src, re.S
    ):
        tables[m.group(1)] = re.findall(r'"([\w.\-_]+)":', m.group(2))

    for lang in LANGS:
        if lang not in tables:
            errors.append(f"L10n : dictionnaire '{lang}' introuvable")
            return

    for lang, keys in tables.items():
        dupes = sorted({k for k in keys if keys.count(k) > 1})
        if dupes:
            errors.append(f"L10n[{lang}] : clés dupliquées {dupes}")

    reference = set(tables["fr"])
    for lang in LANGS[1:]:
        current = set(tables[lang])
        if missing := sorted(reference - current):
            errors.append(f"L10n[{lang}] : {len(missing)} clé(s) manquante(s) {missing[:5]}")
        if extra := sorted(current - reference):
            errors.append(f"L10n[{lang}] : {len(extra)} clé(s) en trop {extra[:5]}")

    print(f"L10n : {len(reference)} clés × {len(LANGS)} langues")


def check_editorial() -> None:
    if not EDITORIAL.exists():
        return
    src = EDITORIAL.read_text(encoding="utf-8")
    sections = re.split(r"\.(?:fr|en|es|de|it|pt): \[", src)[1:]
    found = re.findall(r"\.(fr|en|es|de|it|pt): \[", src)
    if sorted(found) != sorted(LANGS):
        errors.append(f"Éditorial : langues {found}, attendu {LANGS}")
        return

    ids = {lang: re.findall(r'id: "([\w-]+)"', part) for lang, part in zip(found, sections)}
    blocks = {
        lang: len(re.findall(r"\.init\(heading:", part)) for lang, part in zip(found, sections)
    }
    reference_ids = ids["fr"]
    for lang in LANGS[1:]:
        if ids[lang] != reference_ids:
            errors.append(f"Éditorial[{lang}] : articles {ids[lang]}, attendu {reference_ids}")
        if blocks[lang] != blocks["fr"]:
            errors.append(
                f"Éditorial[{lang}] : {blocks[lang]} sections, attendu {blocks['fr']}"
            )

    print(f"Éditorial : {len(reference_ids)} articles × {len(LANGS)} langues, "
          f"{blocks['fr']} sections chacune")


check_l10n()
check_editorial()

if errors:
    print("\n".join(f"✗ {e}" for e in errors), file=sys.stderr)
    sys.exit(1)
print("✓ Parité des traductions vérifiée")
