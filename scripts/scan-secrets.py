#!/usr/bin/env python3
"""Scan de secrets — historique Git complet, sans dépendance externe.

Pourquoi : le dépôt est PUBLIC et un audit (27/11/2026) a trouvé des clés dans
l'historique (`mobile/.env`, `mobile/eas.json`) puis dans un MESSAGE de commit
(`d684ccf`, clé OpenAI). Nettoyer l'arbre de travail ne suffit pas : GitHub
sert aussi les commits. Ce script tourne donc sur TOUT l'historique atteignable.

Portée :
  * contenu de chaque blob atteignable (fichiers, y compris supprimés) ;
  * chaque message de commit (le cas `d684ccf`).

Sortie : une ligne par détection, SANS jamais imprimer le secret (règle +
emplacement + longueur). Code retour 1 si une détection n'est pas couverte par
`scripts/secret-baseline.txt`.

Baseline : `scripts/secret-baseline.txt`, une entrée par ligne :
    <commit|path> <emplacement> <règle>
Ces entrées sont des DETTES assumées (clé déjà publique, révocation en cours).
Elles doivent être supprimées après révocation + réécriture d'historique.

Usage :
    python3 scripts/scan-secrets.py            # échoue sur toute nouveauté
    python3 scripts/scan-secrets.py --list     # affiche aussi les entrées baselinées
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "scripts" / "secret-baseline.txt"

# Les motifs sont volontairement stricts (préfixes réels + longueur minimale)
# pour éviter de signaler les simples mentions de préfixes dans la doc.
RULES = {
    "anthropic": re.compile(rb"sk-ant-[A-Za-z0-9_-]{20,}"),
    "openai": re.compile(rb"sk-proj-[A-Za-z0-9_-]{20,}"),
    "openai-legacy": re.compile(rb"sk-[A-Za-z0-9]{40,}"),
    "revenuecat": re.compile(rb"appl_[A-Za-z0-9]{16,}"),
    "google-api": re.compile(rb"AIza[0-9A-Za-z_-]{30,}"),
    "github-pat": re.compile(rb"ghp_[A-Za-z0-9]{30,}"),
    "github-fine-pat": re.compile(rb"github_pat_[A-Za-z0-9_]{30,}"),
    "slack": re.compile(rb"xox[baprs]-[A-Za-z0-9-]{20,}"),
    "aws": re.compile(rb"AKIA[0-9A-Z]{16}"),
    "stripe-live": re.compile(rb"sk_live_[A-Za-z0-9]{20,}"),
    "xai": re.compile(rb"xai-[A-Za-z0-9]{20,}"),
    "private-key": re.compile(rb"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    "supabase-jwt": re.compile(
        rb"eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9\.[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}"
    ),
}

def jwt_role(token: bytes) -> str | None:
    """Rôle déclaré dans un JWT Supabase, sans vérifier la signature.

    La clé `anon` est publique par conception (elle est livrée dans l'app) : la
    signaler produirait du bruit permanent. La clé `service_role`, elle, donne un
    accès total à la base — c'est celle qu'il faut voir.
    """
    import base64
    import json

    try:
        payload = token.split(b".")[1]
        payload += b"=" * (-len(payload) % 4)
        return json.loads(base64.urlsafe_b64decode(payload)).get("role")
    except Exception:
        return None


SKIP_SUFFIXES = (
    ".png", ".jpg", ".jpeg", ".gif", ".pdf", ".zip", ".mp4", ".mov",
    ".pptx", ".xlsx", ".woff", ".woff2", ".ttf", ".otf", ".ico",
)


def git(*args: str) -> bytes:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, check=True).stdout


def load_baseline() -> set[tuple[str, str, str]]:
    if not BASELINE.exists():
        return set()
    entries: set[tuple[str, str, str]] = set()
    for raw in BASELINE.read_text(encoding="utf-8").splitlines():
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        parts = line.split()
        if len(parts) == 3:
            entries.add((parts[0], parts[1], parts[2]))
    return entries


def scan() -> list[tuple[str, str, str, int]]:
    """Retourne (genre, emplacement, règle, longueur) sans le secret."""
    findings: list[tuple[str, str, str, int]] = []

    # 1. Messages de commit (le cas `d684ccf` n'est pas dans un blob).
    log = git("log", "--all", "--format=%H%x00%B%x00")
    fields = log.split(b"\x00")
    # fields alterne : sha, message, sha, message, ...
    for i in range(0, len(fields) - 1, 2):
        sha = fields[i].decode("ascii", "replace").strip()
        message = fields[i + 1]
        if not sha or not re.fullmatch(r"[0-9a-f]{40}", sha):
            continue
        for rule, pattern in RULES.items():
            for match in pattern.finditer(message):
                if rule == "supabase-jwt" and jwt_role(match.group(0)) == "anon":
                    continue
                findings.append(("commit", sha[:12], rule, len(match.group(0))))

    # 2. Blobs atteignables (fichiers présents ET supprimés).
    listing = git("rev-list", "--all", "--objects")
    objects: list[tuple[str, str]] = []
    for line in listing.decode("utf-8", "replace").splitlines():
        parts = line.split(" ", 1)
        if len(parts) != 2 or not parts[1]:
            continue
        path = parts[1]
        if path.endswith(SKIP_SUFFIXES):
            continue
        objects.append((parts[0], path))

    seen: set[str] = set()
    proc = subprocess.Popen(
        ["git", "cat-file", "--batch"],
        cwd=ROOT,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
    )
    assert proc.stdin and proc.stdout

    def read_exactly(n: int) -> bytes:
        buf = b""
        while len(buf) < n:
            chunk = proc.stdout.read(n - len(buf))
            if not chunk:
                break
            buf += chunk
        return buf

    try:
        for oid, path in objects:
            if oid in seen:
                continue
            seen.add(oid)
            proc.stdin.write((oid + "\n").encode())
            proc.stdin.flush()
            header = proc.stdout.readline().decode("ascii", "replace").split()
            if len(header) < 3 or header[1] != "blob":
                continue
            size = int(header[2])
            if size > 1_000_000:
                continue
            data = read_exactly(size)
            read_exactly(1)  # LF de fin d'objet
            for rule, pattern in RULES.items():
                for match in pattern.finditer(data):
                    if rule == "supabase-jwt" and jwt_role(match.group(0)) == "anon":
                        continue
                    findings.append(("path", path, rule, len(match.group(0))))
    finally:
        proc.stdin.close()
        proc.kill()
        proc.wait()

    return findings


def main() -> int:
    show_all = "--list" in sys.argv[1:]
    baseline = load_baseline()
    findings = scan()

    # Déduplication : un blob partagé par N chemins ne doit pas N fois alerter.
    unique: dict[tuple[str, str, str], int] = {}
    for kind, where, rule, length in findings:
        key = (kind, where, rule)
        unique[key] = max(unique.get(key, 0), length)

    new_findings, known = [], []
    for (kind, where, rule), length in sorted(unique.items()):
        if (kind, where, rule) in baseline:
            known.append((kind, where, rule, length))
        else:
            new_findings.append((kind, where, rule, length))

    for kind, where, rule, length in known:
        if show_all:
            print(f"~ baseline  {kind} {where}  rule={rule} len={length}")

    if not new_findings:
        print(
            f"secrets-scan: OK — {len(known)} entrée(s) baselinée(s) connue(s), "
            f"aucune nouvelle détection."
        )
        return 0

    print("secrets-scan: ÉCHEC — détection(s) hors baseline :", file=sys.stderr)
    for kind, where, rule, length in new_findings:
        print(f"  ! {kind} {where}  rule={rule} len={length}", file=sys.stderr)
    print(
        "\nRévoquer la clé, la retirer de l'historique, puis mettre à jour "
        "scripts/secret-baseline.txt (ou corriger le code).",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
