#!/usr/bin/env python3
"""Extrait les chaînes ASCII et calcule l'entropie de chaque chaîne."""

import argparse
import math
from collections import Counter
from pathlib import Path
from typing import Iterable


def shannon_entropy(text: str) -> float:
    if not text:
        return 0.0
    length = len(text)
    return -sum(
        (count / length) * math.log2(count / length)
        for count in Counter(text).values()
    )


def iter_ascii_strings(data: bytes, minimum: int) -> Iterable[str]:
    current: list[str] = []
    for byte in data:
        if 32 <= byte < 127:
            current.append(chr(byte))
            continue
        if len(current) >= minimum:
            yield "".join(current)
        current.clear()
    if len(current) >= minimum:
        yield "".join(current)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Extrait les chaînes ASCII avec leur entropie"
    )
    parser.add_argument("--file", required=True, type=Path)
    parser.add_argument("--min-length", type=int, default=6)
    args = parser.parse_args()

    if args.min_length < 1:
        parser.error("--min-length doit être positif")
    if not args.file.is_file():
        parser.error(f"fichier introuvable : {args.file}")

    for value in iter_ascii_strings(args.file.read_bytes(), args.min_length):
        print(f"{shannon_entropy(value):.2f}\t{value}")


if __name__ == "__main__":
    main()
