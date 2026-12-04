#!/usr/bin/env python3
"""Garde RLS — refuse toute nouvelle policy Supabase ouverte à `anon`/`public`.

Contexte (audit 27/11/2026, finding H2) : la migration 20260731154141 a semé
14 policies `to anon using (true)` sur les tables du pipeline social. La clé
`anon` étant publique, ces policies ouvraient la file de publication à tout le
monde. Ce script empêche la récidive en CI.

Règle : une policy `create policy … to anon|public` est interdite, sauf
échappatoire explicite `-- rls-allow-anon: <raison>` sur la même ligne (ou la
ligne précédente) ou en tête du fichier.

Fichiers historiques : ceux d'avant le verrouillage sont connus et neutralisés
par `20261127_social_autopilot_lockdown.sql`. Ils ne font pas échouer le job,
mais on vérifie que la migration de verrouillage est bien présente.

Deuxième garde (audit 04/12/2026, finding C1) : une policy `for all` (ou
`for insert/update`) sans clause `with check` laisse PostgreSQL réutiliser
`using`. Sur un INSERT, `using` est évalué sur la ligne résultat : la policy
n'interdit alors aucun contenu, et un `update` sans `with check` permet de
réécrire la colonne de propriété (changer de propriétaire). Toute policy
d'écriture créée par une migration postérieure au durcissement doit donc porter
un `with check` explicite, sauf justification `-- rls-allow-no-check: <raison>`.

Sortie : code 1 si violation, 0 sinon. Aucune dépendance externe.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SQL_DIRS = [ROOT / "supabase" / "migrations", ROOT / "backend" / "db"]

# Migrations antérieures au verrouillage : violations tolérées, mais le
# correctif doit exister et rester en place.
LEGACY = {"20260731154141_adminguide_social_autopilot_schema.sql"}
LOCKDOWN = "20261127_social_autopilot_lockdown.sql"
# Durcissement du côté écriture : les migrations antérieures ne sont pas
# réécrites, seules les nouvelles sont contrôlées.
WRITE_CHECK_FROM = "20261204"
NO_CHECK_ALLOW_RE = re.compile(r"rls-allow-no-check\s*:\s*\S+", re.IGNORECASE)

POLICY_RE = re.compile(
    r"create\s+policy\s+(?P<name>\"[^\"]+\"|\S+)\s+on\s+(?P<table>[\w.\"]+)"
    r"(?P<body>.*?);",
    re.IGNORECASE | re.DOTALL,
)
ANON_TARGET_RE = re.compile(r"\bto\s+(anon|public|anon\s*,\s*authenticated)\b", re.IGNORECASE)
ALLOW_RE = re.compile(r"rls-allow-anon\s*:\s*\S+", re.IGNORECASE)
VIEW_RE = re.compile(r"create\s+(?:or\s+replace\s+)?view\s+(?P<name>[\w.\"]+)", re.IGNORECASE)


def strip_comments(text: str) -> str:
    return re.sub(r"--[^\n]*", "", text)


def write_side_violations(path: Path) -> list[str]:
    """Policies d'écriture postérieures au 04/12/2026 sans `with check`."""
    if path.name[:8] < WRITE_CHECK_FROM:
        return []
    raw = path.read_text(encoding="utf-8")
    text = strip_comments(raw)
    found = []
    for m in POLICY_RE.finditer(text):
        body = m.group("body")
        lowered = body.lower()
        if not re.search(r"\bfor\s+(all|insert|update)\b", lowered):
            continue
        if re.search(r"\bwith\s+check\b", lowered):
            continue
        start = raw.find(m.group(0)[:40])
        snippet = raw[max(0, start - 200): start + len(m.group(0))] if start >= 0 else ""
        if NO_CHECK_ALLOW_RE.search(snippet):
            continue
        found.append(
            f'{path.relative_to(ROOT)}: policy « {m.group("name")} » sur '
            f'{m.group("table").strip(chr(34))} écrit sans WITH CHECK'
        )
    # `alter policy … with check (…)` est une correction légitime.
    for m in re.finditer(r"alter\s+policy\s+(\"[^\"]+\"|\S+)\s+on\s+([\w.\"]+)\s+with\s+check", text, re.IGNORECASE):
        del m  # la présence suffit à ne pas traiter le cas comme une violation
    return found


def violations(path: Path) -> tuple[list[str], list[str]]:
    raw = path.read_text(encoding="utf-8")
    text = strip_comments(raw)
    found, view_warnings = [], []
    for m in POLICY_RE.finditer(text):
        body = m.group("body")
        if not ANON_TARGET_RE.search(body):
            continue
        table = m.group("table").strip('"')
        start = raw.find(m.group(0)[:40])
        snippet = raw[max(0, start - 200): start + len(m.group(0))] if start >= 0 else ""
        if ALLOW_RE.search(snippet):
            continue
        found.append(f'{path.relative_to(ROOT)}: policy « {m.group("name")} » sur {table} vise anon/public')
    # Avertissement (non bloquant) : vue sans security_invoker, donc susceptible
    # de contourner la RLS de ses tables sources.
    for vm in VIEW_RE.finditer(text):
        stmt_end = text.find(";", vm.end())
        stmt = text[vm.start(): stmt_end if stmt_end != -1 else len(text)]
        if "security_invoker" not in stmt.lower():
            view_warnings.append(f'{path.relative_to(ROOT)}: vue {vm.group("name")} sans security_invoker')
    return found, view_warnings


def main() -> int:
    files = sorted(p for d in SQL_DIRS if d.is_dir() for p in d.glob("*.sql"))
    if not files:
        print("rls-check: aucun fichier SQL trouvé — configuration inattendue", file=sys.stderr)
        return 1

    lockdown_present = any(p.name == LOCKDOWN for p in files)
    hard, legacy_hits, warnings = [], [], []
    for path in files:
        found, view_warnings = violations(path)
        found.extend(write_side_violations(path))
        warnings.extend(view_warnings)
        if path.name in LEGACY:
            legacy_hits.extend(found)
        else:
            hard.extend(found)

    if legacy_hits:
        print("rls-check: policies anon historiques (neutralisées par le verrouillage) :")
        for hit in legacy_hits:
            print("  ~", hit)

    if warnings:
        print("rls-check: avertissements (non bloquants) :")
        for w in warnings:
            print("  !", w)

    if hard:
        print("rls-check: ÉCHEC — policies ouvertes à anon/public :", file=sys.stderr)
        for hit in hard:
            print("  x", hit, file=sys.stderr)
        print(
            "Ajoutez la policy côté service_role, ou justifiez explicitement "
            "avec « -- rls-allow-anon: <raison> » ; pour une policy d'écriture "
            "sans WITH CHECK : « -- rls-allow-no-check: <raison> ».",
            file=sys.stderr,
        )
        return 1

    if not lockdown_present:
        print(
            f"rls-check: ÉCHEC — {LOCKDOWN} est absent : le verrouillage des tables "
            "social_autopilot a été retiré.",
            file=sys.stderr,
        )
        return 1

    print(f"rls-check: OK — {len(files)} fichiers SQL, aucune policy anon/public nouvelle.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
