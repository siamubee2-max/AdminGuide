#!/usr/bin/env python3
"""Vérifie que le projet Xcode committé référence TOUTES les sources Swift.

Pourquoi : `main` ne compilait pas depuis un clone frais. `DocumentAction.swift`
(définit `DocumentAction` et `ScamRiskLevel`) a été ajouté par le commit 9bd239a
sans régénérer `ADminGuide.xcodeproj`, d'où quatre erreurs
« cannot find type … in scope » dans `AdminDocument.swift` et `AIService.swift`.
Le CI ne le voyait pas : il lance `xcodegen generate` avant de compiler, ce qui
régénère le projet à la volée et masque la dérive.

Ce garde compare l'arbre de sources (`project.yml`) au `project.pbxproj` committé
et échoue si un fichier `.swift` n'est pas compilé.

Sortie : code 1 si une source manque, 0 sinon. Aucune dépendance externe.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IOS = ROOT / "ios" / "MonAdmin"
PROJECT_YML = IOS / "project.yml"
PBXPROJ = IOS / "ADminGuide.xcodeproj" / "project.pbxproj"

PATH_RE = re.compile(r"^\s*-\s*path:\s*(\S+)\s*$", re.MULTILINE)


def source_roots() -> list[Path]:
    """Répertoires déclarés comme `sources:` dans project.yml (chemins relatifs)."""
    if not PROJECT_YML.exists():
        return []
    text = PROJECT_YML.read_text(encoding="utf-8")
    # On ne garde que les entrées sous une clé `sources:` (les `resources:` sont
    # aussi des `- path:`, sans .swift dedans : inoffensif de les inclure).
    roots: list[Path] = []
    for match in PATH_RE.finditer(text):
        rel = match.group(1).strip().strip('"')
        candidate = (IOS / rel).resolve()
        if candidate.is_dir():
            roots.append(candidate)
    return roots


def swift_files(roots: list[Path]) -> dict[str, Path]:
    """Basename -> chemin, pour tous les .swift sous les racines de sources."""
    found: dict[str, Path] = {}
    for root in roots:
        for path in root.rglob("*.swift"):
            if ".build" in path.parts or "build-dd" in path.parts:
                continue
            found[path.name] = path
    return found


def main() -> int:
    if not PBXPROJ.exists():
        print(f"xcode-sources: projet introuvable : {PBXPROJ}", file=sys.stderr)
        return 1

    roots = source_roots()
    if not roots:
        print(
            f"xcode-sources: aucune racine de sources lue dans {PROJECT_YML} "
            "(le format du projet a-t-il changé ?)",
            file=sys.stderr,
        )
        return 1

    sources = swift_files(roots)
    pbx = PBXPROJ.read_text(encoding="utf-8")

    missing = sorted(name for name in sources if name not in pbx)

    if missing:
        print(
            "xcode-sources: ÉCHEC — fichier(s) Swift absent(s) du project.pbxproj :",
            file=sys.stderr,
        )
        for name in missing:
            print(f"  - {sources[name].relative_to(ROOT)}", file=sys.stderr)
        print(
            "\nRégénérer le projet :\n"
            "  cd ios/MonAdmin && xcodegen generate\n"
            "puis committer ios/MonAdmin/ADminGuide.xcodeproj/project.pbxproj.",
            file=sys.stderr,
        )
        return 1

    print(f"xcode-sources: OK — {len(sources)} sources Swift référencées dans le projet.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
