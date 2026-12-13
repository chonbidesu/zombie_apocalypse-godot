#!/usr/bin/env python3
"""Find Urban Dead characters whose archived Real Name field contains Jared."""

import argparse
import csv
import os
import re
import shutil
import subprocess
import sys
from html.parser import HTMLParser
from pathlib import Path
from tempfile import NamedTemporaryFile
from typing import NamedTuple


DEFAULT_ARCHIVE = Path.home() / "Downloads" / "urban_dead_profiles_v2" / "bin"
DEFAULT_OUTPUT = Path("jared_matches_offline.csv")
REAL_NAME_CELL = re.compile(
    rb"<tr\b[^>]*>\s*<td\b[^>]*>\s*Real\s+name\s*:\s*</td\s*>"
    rb"\s*<td\b[^>]*>(.*?)</td\s*>",
    re.IGNORECASE | re.DOTALL,
)
JOINED_CELL = re.compile(
    rb"<tr\b[^>]*>\s*<td\b[^>]*>\s*Joined\s*:\s*</td\s*>"
    rb"\s*<td\b[^>]*>(.*?)</td\s*>",
    re.IGNORECASE | re.DOTALL,
)
CHARACTER_HEADING = re.compile(
    rb"<h1\b[^>]*>\s*<span\b[^>]*>(.*?)</span\s*>",
    re.IGNORECASE | re.DOTALL,
)
PROFILE_TITLE = re.compile(
    rb"<title>Urban Dead - Profile - (.*?)\s+\(Level\b[^<]*</title>",
    re.IGNORECASE | re.DOTALL,
)
# Include numeric entities and markup within the Real Name cell so a name
# represented by character references or split across tags can still match.
PREFILTER = (
    r"jared|&#|real\s+name\s*:\s*</td\s*>\s*<td\b[^>]*>[^<]*<[A-Za-z!?]"
)


class Match(NamedTuple):
    character_name: str
    real_name: str
    joined: str


class VisibleText(HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []

    def handle_data(self, data):
        self.parts.append(data)

    def handle_starttag(self, tag, attrs):
        if tag == "br":
            self.parts.append(" ")


def visible_text(fragment: bytes) -> str:
    try:
        markup = fragment.decode("utf-8")
    except UnicodeDecodeError:
        markup = fragment.decode("windows-1252", errors="replace")
    parser = VisibleText()
    parser.feed(markup)
    parser.close()
    return "".join(parser.parts).strip()


def profile_files(directory: Path, id_range):
    """Yield numeric HTML filenames, whose stems are the archived character IDs."""
    directories = [directory]
    while directories:
        with os.scandir(directories.pop()) as entries:
            for entry in entries:
                if entry.is_dir(follow_symlinks=False):
                    shard = re.fullmatch(r"([0-9]+)-([0-9]+)", entry.name)
                    if shard and id_range:
                        first, last = map(int, shard.groups())
                        if first > id_range[1] or last < id_range[0]:
                            continue
                    directories.append(entry.path)
                    continue
                stem, extension = os.path.splitext(entry.name)
                if extension.lower() not in (".html", ".htm") or not (
                    stem.isascii() and stem.isdecimal()
                ):
                    continue
                character_id = int(stem)
                if id_range and not id_range[0] <= character_id <= id_range[1]:
                    continue
                if entry.is_file(follow_symlinks=False):
                    yield character_id, entry.path


def shortlisted_profiles(ripgrep: str, directory: Path):
    command = [
        ripgrep, "--no-config", "--no-ignore", "--hidden", "--text",
        "--files-with-matches", "--ignore-case", "--multiline",
        "--glob", "*.[hH][tT][mM]", "--glob", "*.[hH][tT][mM][lL]",
        "--", PREFILTER, str(directory.resolve()),
    ]
    with subprocess.Popen(command, stdout=subprocess.PIPE, text=True, encoding="utf-8") as process:
        for line in process.stdout:
            path = Path(line.rstrip("\r\n"))
            if path.stem.isascii() and path.stem.isdecimal():
                yield int(path.stem), path
        if process.wait() not in (0, 1):
            raise ValueError(f"ripgrep stopped with exit code {process.returncode}")


def scan(profiles) -> tuple[int, dict[int, Match]]:
    matches = {}
    count = 0
    for character_id, path in profiles:
        with open(path, "rb") as profile:
            page = profile.read()
        count += 1
        if count % 100_000 == 0:
            print(f"Scanned {count:,} files. Found {len(matches):,} matches.", flush=True)
        real_name_cell = REAL_NAME_CELL.search(page)
        real_name = visible_text(real_name_cell[1]) if real_name_cell else ""
        if "jared" not in real_name.casefold():
            continue
        heading = CHARACTER_HEADING.search(page) or PROFILE_TITLE.search(page)
        character_name = visible_text(heading[1]) if heading else ""
        if not character_name:
            raise ValueError(f"Could not read the character name for matching profile {path}")
        joined_cell = JOINED_CELL.search(page)
        joined = visible_text(joined_cell[1]) if joined_cell else ""
        matches[character_id] = Match(character_name, real_name, joined)
    return count, matches


def write_csv(output: Path, matches: dict[int, Match]) -> None:
    # Replace the output only after the full scan and CSV write have succeeded.
    temporary_path = None
    try:
        with NamedTemporaryFile(
            mode="w", encoding="utf-8-sig", newline="", dir=output.parent, delete=False
        ) as temporary:
            temporary_path = Path(temporary.name)
            writer = csv.writer(temporary)
            writer.writerow(("character_name", "character_id", "real_name", "joined"))
            for character_id, match in sorted(matches.items()):
                writer.writerow((match.character_name, character_id, match.real_name, match.joined))
        temporary_path.replace(output)
    finally:
        if temporary_path is not None:
            temporary_path.unlink(missing_ok=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", nargs="?", type=Path, default=DEFAULT_ARCHIVE)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--id-range", nargs=2, type=int, metavar=("START", "STOP"))
    args = parser.parse_args()
    if args.id_range and not 0 <= args.id_range[0] <= args.id_range[1]:
        parser.error("--id-range requires 0 <= START <= STOP")

    try:
        files = profile_files(args.archive, args.id_range)
        first = next(files, None)
        files.close()
        if first is None:
            raise ValueError(f"No numeric profile HTML files found in {args.archive}")
        ripgrep = shutil.which("rg") if args.id_range is None else None
        if ripgrep:
            print(f"Searching {args.archive} for candidate profiles.", flush=True)
            profiles = shortlisted_profiles(ripgrep, args.archive)
        else:
            profiles = profile_files(args.archive, args.id_range)
        count, matches = scan(profiles)
        write_csv(args.output, matches)
    except (OSError, ValueError) as error:
        print(f"Scan failed: {error}", file=sys.stderr)
        return 1

    scope = "candidate files" if ripgrep else "files"
    print(f"Parsed {count:,} {scope}. Wrote {len(matches):,} matches to {args.output}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
