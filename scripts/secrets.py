#!/usr/bin/env python3
"""Looks for keys and passwords in everything about to be pushed: commits not on origin/main, plus what's staged.

Prints file names and the kind of match, never the secret. Exits 1 if it finds one.
"""
import re, subprocess, sys

KINDS = {
    "private key": r"-----BEGIN [A-Z ]*PRIVATE KEY",
    "Google key": r"AIza[0-9A-Za-z_-]{30}",
    "Stripe, OpenAI or Anthropic key": r"\b[sr]k[-_](live|test|ant|proj)[-_][0-9A-Za-z_-]{10}",
    "GitHub token": r"\b(gh[pousr]_[0-9A-Za-z]{30}|github_pat_[0-9A-Za-z_]{30})",
    "AWS key": r"\bAKIA[0-9A-Z]{16}\b",
    "assigned secret": r"(?i)(secret|password|passwd|api_?key|access_?token|client_?id)[\"']?\s*[:=]\s*[\"']?[0-9A-Za-z_/+.-]{16,}",
}
FILES = re.compile(r"(\.p8|\.p12|\.pem|\.mobileprovision|Secrets\.xcconfig|(^|/)\.env)$")


def scan(diff):
    name, found = "?", set()
    for line in diff.splitlines():
        if line.startswith("+++ "):
            name = line[6:] if line.startswith("+++ b/") else name
            if line.startswith("+++ b/") and FILES.search(name):
                found.add((name, "file that holds secrets"))
        elif line.startswith("+"):
            found |= {(name, kind) for kind, pattern in KINDS.items() if re.search(pattern, line)}
    return found


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True, errors="replace").stdout


if __name__ == "__main__":
    found = scan(git("log", "-p", "--no-color", "origin/main..HEAD")) | scan(git("diff", "--cached", "--no-color"))
    for name, kind in sorted(found):
        print(f"{name}: {kind}")
    print("STOP: don't push." if found else "No secrets found.")
    sys.exit(1 if found else 0)
