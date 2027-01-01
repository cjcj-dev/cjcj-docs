#!/usr/bin/env python3
"""Verify internal links and #fragment anchors across the rendered mdBook site."""

from __future__ import annotations

import argparse
from html.parser import HTMLParser
from pathlib import Path
import sys
from urllib.parse import unquote, urlsplit


SKIP_SCHEMES = ("http", "https", "mailto", "javascript", "data", "chrome")


class PageExtractor(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.ids: set[str] = set()
        self.links: list[tuple[int, str, str]] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attr_map = dict(attrs)
        elem_id = attr_map.get("id")
        if elem_id:
            self.ids.add(elem_id)
        name_attr = attr_map.get("name")
        if tag == "a" and name_attr:
            self.ids.add(name_attr)
        href = attr_map.get("href" if tag in ("a", "link") else "src")
        if href:
            line, _ = self.getpos()
            self.links.append((line, tag, href))


def resolve_target(site_root: Path, current_html: Path, path_part: str) -> Path | None:
    if not path_part:
        return current_html
    if path_part.startswith("/"):
        cand = (site_root / path_part.lstrip("/")).resolve()
    else:
        cand = (current_html.parent / path_part).resolve()
    if cand.is_dir():
        cand = cand / "index.html"
    try:
        cand.relative_to(site_root)
    except ValueError:
        return None
    return cand


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify internal HTML links and #fragment anchors in rendered site.")
    default_site = Path(str(Path(__file__).resolve().parents[1]) + "-site")
    ap.add_argument("site_dir", nargs="?", default=default_site, type=Path, help="Rendered site directory")
    ap.add_argument("--scope", action="append", default=[], help="Optional path prefix filter under site_dir")
    args = ap.parse_args()

    site_root = args.site_dir.resolve()
    if not site_root.is_dir():
        print(f"ERROR: site_dir does not exist: {site_root}", file=sys.stderr)
        return 2

    html_files = sorted(site_root.rglob("*.html"))
    pages: dict[Path, PageExtractor] = {}
    for html_file in html_files:
        parser = PageExtractor()
        parser.feed(html_file.read_text(encoding="utf-8", errors="replace"))
        pages[html_file.resolve()] = parser

    broken_files: list[str] = []
    broken_anchors: list[str] = []
    checked_links = 0
    checked_anchors = 0

    scopes = [s.strip("/") for s in args.scope if s.strip("/")]

    for html_file, parser in list(pages.items()):
        rel_src = html_file.relative_to(site_root).as_posix()
        if scopes and not any(rel_src == s or rel_src.startswith(s + "/") for s in scopes):
            continue
        for line, _tag, raw_href in parser.links:
            href = raw_href.strip()
            if not href:
                continue
            parsed = urlsplit(href)
            if parsed.scheme in SKIP_SCHEMES or href.startswith("//"):
                continue
            path_part = unquote(parsed.path)
            frag = unquote(parsed.fragment)
            target = resolve_target(site_root, html_file, path_part)
            checked_links += 1
            if target is None or not target.is_file():
                broken_files.append(f"{rel_src}:{line}: missing target {raw_href!r} -> {target}")
                continue
            if frag:
                checked_anchors += 1
                target_page = pages.get(target)
                if target_page is None:
                    tp = PageExtractor()
                    tp.feed(target.read_text(encoding="utf-8", errors="replace"))
                    pages[target] = tp
                    target_page = tp
                if frag not in target_page.ids and parsed.fragment not in target_page.ids:
                    broken_anchors.append(
                        f"{rel_src}:{line}: missing anchor #{frag} in {target.relative_to(site_root).as_posix()} (href={raw_href!r})"
                    )

    print(
        f"Scanned {len(pages)} HTML pages | checked_links={checked_links} | checked_anchors={checked_anchors} "
        f"| broken_files={len(broken_files)} | broken_anchors={len(broken_anchors)}"
    )
    for msg in broken_files[:40]:
        print("  FILE:", msg)
    for msg in broken_anchors[:40]:
        print("  ANCHOR:", msg)
    if not checked_links:
        print("ERROR: no internal links found in the requested scope", file=sys.stderr)
        return 2
    return 1 if (broken_files or broken_anchors) else 0


if __name__ == "__main__":
    raise SystemExit(main())
