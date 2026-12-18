"""Sets the secret phrase that opens developer mode in a release build.

Usage (from the project folder):  python3 tools/dev/set_dev_phrase.py

The phrase is typed without echo and never stored: only its salted digest
goes into scripts/dev/dev_phrase.gd. Commit that file and build the game.
In the main menu, click the version label 7 times quickly, type the phrase,
press Enter. Use a long phrase (several words): the digest is public.
"""
import getpass
import hashlib
from pathlib import Path

SALT = "tiny-worlds/dev/7f3c"   # same as DevMode.SALT
ROUNDS = 20000                   # same as DevMode.ROUNDS
OUT = Path(__file__).resolve().parents[2] / "scripts" / "dev" / "dev_phrase.gd"


def digest(phrase: str) -> str:
    h = hashlib.sha256((SALT + phrase.strip()).encode("utf-8")).hexdigest()
    for _ in range(ROUNDS):
        h = hashlib.sha256(h.encode("ascii")).hexdigest()
    return h


def main() -> None:
    phrase = getpass.getpass("Secret phrase: ")
    if len(phrase.strip()) < 8:
        raise SystemExit("Too short: use at least 8 characters (better: a few words).")
    if getpass.getpass("Once more: ") != phrase:
        raise SystemExit("The two phrases differ; nothing changed.")
    text = OUT.read_text(encoding="utf-8")
    start = text.index('const HASH := "')
    end = text.index('"', start + len('const HASH := "'))
    OUT.write_text(text[:start] + f'const HASH := "{digest(phrase)}' + text[end:], encoding="utf-8")
    print(f"Done: {OUT.relative_to(OUT.parents[2])} updated. Commit it and rebuild the game.")


if __name__ == "__main__":
    main()
