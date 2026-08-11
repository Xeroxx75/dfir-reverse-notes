#!/usr/bin/env python3
"""Affiche les enregistrements EVTX correspondant à un Event ID.

Exercice pédagogique uniquement. Pour un triage réel, utiliser Hayabusa ou
EvtxECmd, qui gèrent bien plus de champs, de formats et de sorties.
"""

import argparse
import xml.etree.ElementTree as ET
from pathlib import Path

try:
    from evtx import PyEvtxParser  # type: ignore
except ImportError:  # pragma: no cover
    PyEvtxParser = None

NAMESPACE = {"event": "http://schemas.microsoft.com/win/2004/08/events/event"}


def event_id_from_xml(xml: str) -> str | None:
    """Return the System/EventID value, or None for malformed records."""
    try:
        root = ET.fromstring(xml)
    except ET.ParseError:
        return None
    element = root.find("event:System/event:EventID", NAMESPACE)
    return element.text if element is not None else None


def parse_events(evtx_path: Path, requested_id: str) -> None:
    if PyEvtxParser is None:
        raise SystemExit("Module python-evtx requis.")
    if not evtx_path.is_file():
        raise SystemExit(f"Fichier introuvable : {evtx_path}")

    parser = PyEvtxParser(str(evtx_path))
    for record in parser.records():
        xml = record["data"]
        if event_id_from_xml(xml) == requested_id:
            print(xml)


def main() -> None:
    parser = argparse.ArgumentParser(description="Filtre un EVTX par Event ID")
    parser.add_argument("--file", required=True, type=Path)
    parser.add_argument("--event", required=True)
    args = parser.parse_args()
    parse_events(args.file, args.event)


if __name__ == "__main__":
    main()
