#!/usr/bin/env python3
"""Scrape active Karachi coffee/cafe bank card discounts into a JSON feed.

The script visits Pakistani card-discount listing sites, keeps only café and
coffee offers in Karachi, drops every offer whose end date cannot be verified
or has already passed, and writes the survivors to
``assets/data/active_discounts.json``.

Usage:
    python scripts/scrape_bank_discounts.py            # write the JSON feed
    python scripts/scrape_bank_discounts.py --dry-run  # print the feed only
    python scripts/scrape_bank_discounts.py --today 2026-12-17

Set ``GOOGLE_PLACES_API_KEY`` in the environment to also resolve each café to
its Google Places ``places.id`` (cached in ``scripts/place_id_cache.json``).
The Flutter app uses that id as the join key; without it the app falls back to
matching on the café name.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import time
from dataclasses import dataclass
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any, Callable
from urllib.parse import urljoin

import requests
from bs4 import BeautifulSoup

SCRIPT_DIR = Path(__file__).resolve().parent
ROOT = SCRIPT_DIR.parent
DEFAULT_OUTPUT = ROOT / "assets" / "data" / "active_discounts.json"
PLACE_ID_CACHE = SCRIPT_DIR / "place_id_cache.json"

USER_AGENT = (
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/124.0 Safari/537.36 "
    "CoffeeCompassFeed/1.0 (+https://github.com/jahanzaibinn/first-sip)"
)
REQUEST_TIMEOUT = 20
DEFAULT_MAX_PLACES = 30
DEFAULT_DELAY = 0.3

CARDWISE_KARACHI_URL = "https://cardwise.pk/deals/karachi"
ORAN_KARACHI_CAFE_URL = "https://www.oraan.com/blog/bank-discounts/karachi/cafe"
PLACES_SEARCH_URL = "https://places.googleapis.com/v1/places:searchText"

# Only pages whose name or slug hints at coffee/café are opened on cardwise.
COFFEE_KEYWORDS = re.compile(
    r"coffee|caf[eé]|caffe|brew|espresso|roaster|barista|\btea\b|\bchai\b",
    re.IGNORECASE,
)

MONTHS = {
    "jan": 1, "january": 1,
    "feb": 2, "february": 2,
    "mar": 3, "march": 3,
    "apr": 4, "april": 4,
    "may": 5,
    "jun": 6, "june": 6,
    "jul": 7, "july": 7,
    "aug": 8, "august": 8,
    "sep": 9, "sept": 9, "september": 9,
    "oct": 10, "october": 10,
    "nov": 11, "november": 11,
    "dec": 12, "december": 12,
}

# Card-name prefix -> bank name used on the offer rows.
BANK_PATTERNS: list[tuple[re.Pattern[str], str]] = [
    (re.compile(r"\bhbl\b|habib bank", re.I), "HBL"),
    (re.compile(r"meezan", re.I), "Meezan Bank"),
    (re.compile(r"alfalah", re.I), "Bank Alfalah"),
    (re.compile(r"faysal", re.I), "Faysal Bank"),
    (re.compile(r"askari", re.I), "Askari Bank"),
    (re.compile(r"\bjs\b|js bank", re.I), "JS Bank"),
    (re.compile(r"\bubl\b|united bank", re.I), "UBL"),
    (re.compile(r"al[\s-]?habib", re.I), "Bank AL Habib"),
    (re.compile(r"\bbop\b|bank of punjab", re.I), "Bank of Punjab"),
    (re.compile(r"\bmcb\b|muslim commercial", re.I), "MCB Bank"),
    (re.compile(r"allied", re.I), "Allied Bank"),
    (re.compile(r"standard chartered", re.I), "Standard Chartered"),
    (re.compile(r"habib metro", re.I), "Habib Metro Bank"),
    (re.compile(r"bank islami", re.I), "Bank Islami"),
    (re.compile(r"dubai islamic", re.I), "Dubai Islamic Bank"),
    (re.compile(r"summit", re.I), "Summit Bank"),
    (re.compile(r"samba", re.I), "Samba Bank"),
    (re.compile(r"silk", re.I), "Silk Bank"),
    (re.compile(r"first women", re.I), "First Women Bank"),
]


@dataclass
class Offer:
    bank: str
    card_tier: str
    discount_text: str
    cafe_name: str
    matched_place_id: str | None
    start_date: date | None
    end_date: date | None
    city: str = "Karachi"
    days: str = ""
    cap: str = ""
    source: str = ""
    source_url: str = ""

    def active_on(self, day: date) -> bool:
        """True only when the offer is verifiably active on ``day``."""
        if self.end_date is None:
            return False
        if self.end_date < day:
            return False
        if self.start_date is not None and self.start_date > day:
            return False
        return True

    def dedupe_key(self) -> tuple[str, str, str, str]:
        return (
            self.bank.strip().lower(),
            self.cafe_name.strip().lower(),
            self.discount_text.strip().lower(),
            self.end_date.isoformat() if self.end_date else "",
        )

    def to_json(self) -> dict[str, Any]:
        end_iso = self.end_date.isoformat() if self.end_date else None
        return {
            "bank": self.bank,
            "card_tier": self.card_tier,
            "discount_text": self.discount_text,
            "cafe_name": self.cafe_name,
            "matched_place_id": self.matched_place_id,
            "start_date": self.start_date.isoformat() if self.start_date else None,
            "end_date": end_iso,
            "valid_until": end_iso,
            "city": self.city,
            "days": self.days,
            "cap": self.cap,
            "source": self.source,
            "source_url": self.source_url,
        }


# --------------------------------------------------------------------------
# Parsing helpers
# --------------------------------------------------------------------------


def parse_date(text: str | None, today: date) -> date | None:
    """Parse the date formats the listing sites use.

    Accepts ISO (2027-05-31), day-month-year (31 May 2027), US style
    (May 31, 2027), numeric (31/05/2027) and year-less "31 Dec". A year-less
    date uses ``today.year``; if that day has already passed the caller's
    active check drops it, because the year cannot be verified.
    """
    if not text:
        return None
    raw = " ".join(str(text).replace(",", " ").split()).strip()
    if not raw or raw.lower() in {"-", "—", "n/a", "na", "none", "tba"}:
        return None

    m = re.search(r"\b(\d{4})-(\d{1,2})-(\d{1,2})\b", raw)
    if m:
        return _safe_date(int(m.group(1)), int(m.group(2)), int(m.group(3)))

    m = re.search(r"\b(\d{1,2})\s+([A-Za-z]{3,9})\.?(?:\s+(\d{4}))?\b", raw)
    if m and m.group(2).lower() in MONTHS:
        year = int(m.group(3)) if m.group(3) else today.year
        return _safe_date(year, MONTHS[m.group(2).lower()], int(m.group(1)))

    m = re.search(r"\b([A-Za-z]{3,9})\.?\s+(\d{1,2})(?:\s+(\d{4}))?\b", raw)
    if m and m.group(1).lower() in MONTHS:
        year = int(m.group(3)) if m.group(3) else today.year
        return _safe_date(year, MONTHS[m.group(1).lower()], int(m.group(2)))

    m = re.search(r"\b(\d{1,2})[/-](\d{1,2})[/-](\d{4})\b", raw)
    if m:
        # Listing sites in Pakistan use day/month/year.
        return _safe_date(int(m.group(3)), int(m.group(2)), int(m.group(1)))

    return None


def _safe_date(year: int, month: int, day: int) -> date | None:
    try:
        return date(year, month, day)
    except ValueError:
        return None


def normalize_discount(text: str) -> str:
    """'50% OFF' -> '50% off', 'Up to 40 % Off' -> 'up to 40% off'."""
    value = " ".join((text or "").split())
    value = re.sub(r"(\d)\s*%", r"\1%", value)
    if not value:
        return ""
    return value[0].upper() + value[1:].lower() if value.isupper() else value


def discount_percent(discount_text: str) -> int:
    m = re.search(r"(\d{1,3})\s*%", discount_text or "")
    return int(m.group(1)) if m else 0


def bank_from_card(card_name: str) -> str:
    for pattern, bank in BANK_PATTERNS:
        if pattern.search(card_name or ""):
            return bank
    words = (card_name or "").split()
    return " ".join(words[:2]) if words else "Unknown bank"


def clean_cards(text: str) -> str:
    value = re.sub(r"\s*,\s*", ", ", " ".join((text or "").split()))
    value = re.sub(r"\s+more$", " more", value)
    return value[:180].strip()


def http_get(session: requests.Session, url: str) -> str:
    response = session.get(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8",
            "Accept-Language": "en-PK,en;q=0.9",
        },
        timeout=REQUEST_TIMEOUT,
    )
    response.raise_for_status()
    return response.text


# --------------------------------------------------------------------------
# Sources
# --------------------------------------------------------------------------


def scrape_cardwise(
    session: requests.Session,
    today: date,
    max_places: int = DEFAULT_MAX_PLACES,
    delay: float = DEFAULT_DELAY,
    log: Callable[..., None] = lambda *a: None,
) -> list[Offer]:
    """cardwise.pk: Karachi places list -> per-place offer table with dates."""
    html = http_get(session, CARDWISE_KARACHI_URL)
    soup = BeautifulSoup(html, "html.parser")

    places: dict[str, str] = {}
    for anchor in soup.select('a[href^="/discounts/"]'):
        href = anchor.get("href", "").strip()
        name = anchor.get_text(" ", strip=True)
        if not href or not name or href in places:
            continue
        slug = href.rsplit("/", 1)[-1]
        if not COFFEE_KEYWORDS.search(name) and not COFFEE_KEYWORDS.search(slug):
            continue
        places[href] = name

    offers: list[Offer] = []
    for index, (href, name) in enumerate(list(places.items())[:max_places]):
        if index and delay > 0:
            time.sleep(delay)
        url = urljoin("https://cardwise.pk", href)
        try:
            place_html = http_get(session, url)
        except Exception as exc:  # one bad page must not stop the run
            log(f"  cardwise: skipped {name}: {exc}")
            continue
        try:
            offers.extend(parse_cardwise_place(place_html, name, url, today))
        except Exception as exc:
            log(f"  cardwise: could not parse {name}: {exc}")
    return offers


def parse_cardwise_place(
    html: str, fallback_name: str, url: str, today: date
) -> list[Offer]:
    soup = BeautifulSoup(html, "html.parser")

    cafe_name = fallback_name
    for script in soup.find_all("script", attrs={"type": "application/ld+json"}):
        try:
            data = json.loads(script.string or "")
        except (TypeError, ValueError):
            continue
        nodes = data if isinstance(data, list) else [data]
        for node in nodes:
            if not isinstance(node, dict):
                continue
            about = node.get("about")
            if isinstance(about, dict):
                name = (about.get("name") or "").strip()
                if name:
                    cafe_name = name
                    break

    table = soup.find("table")
    if table is None:
        return []

    headers = [th.get_text(" ", strip=True).lower() for th in table.find_all("th")]

    def column(*needles: str) -> int | None:
        for needle in needles:
            for i, header in enumerate(headers):
                if needle in header:
                    return i
        return None

    i_bank = column("bank")
    i_discount = column("discount")
    i_cards = column("card")
    i_days = column("day")
    i_cap = column("cap")
    i_where = column("where", "city")
    i_until = column("valid", "until", "end")
    if i_bank is None or i_discount is None or i_until is None:
        return []

    offers: list[Offer] = []
    for row in table.find_all("tr"):
        cells = row.find_all("td")
        if not cells or len(cells) < len(headers):
            continue

        def cell(index: int | None) -> str:
            if index is None or index >= len(cells):
                return ""
            return cells[index].get_text(" ", strip=True)

        where = cell(i_where)
        if where and not re.search(r"karachi|all|nationwide|pakistan", where, re.I):
            continue

        end_date = parse_date(cell(i_until), today)
        if end_date is None:
            continue  # no verifiable end date -> drop the offer

        bank = cell(i_bank)
        discount_text = normalize_discount(cell(i_discount))
        if not bank or not discount_text:
            continue

        offers.append(
            Offer(
                bank=bank,
                card_tier=clean_cards(cell(i_cards)),
                discount_text=discount_text,
                cafe_name=cafe_name,
                matched_place_id=None,
                start_date=None,
                end_date=end_date,
                city="Karachi",
                days=cell(i_days),
                cap=cell(i_cap),
                source="cardwise.pk",
                source_url=url,
            )
        )
    return offers


def scrape_oraan(
    session: requests.Session,
    today: date,
    log: Callable[..., None] = lambda *a: None,
) -> list[Offer]:
    """oraan.com: Karachi café deals list (best offer per café, 'ends' date)."""
    html = http_get(session, ORAN_KARACHI_CAFE_URL)
    soup = BeautifulSoup(html, "html.parser")
    offers: list[Offer] = []

    for row in soup.select("li.bdf-row"):
        name_el = row.select_one(".bdf-row__name")
        if name_el is None:
            continue
        cafe_name = name_el.get_text(" ", strip=True)
        if not cafe_name:
            continue

        pill = row.select_one(".bdf-pill")
        discount_text = normalize_discount(
            pill.get_text(" ", strip=True) if pill else ""
        )
        card_el = row.select_one(".bdf-row__cn")
        card = card_el.get_text(" ", strip=True) if card_el else ""
        via_el = row.select_one(".bdf-row__via")
        via = via_el.get_text(" ", strip=True) if via_el else ""
        card_tier = clean_cards(f"{card} ({via})" if via and via != card else card)

        tail_el = row.select_one(".bdf-row__tail")
        tail = tail_el.get_text(" ", strip=True) if tail_el else row.get_text(" ", strip=True)

        ends = re.search(
            r"ends?\s+(\d{1,2}\s+[A-Za-z]{3,9}(?:\s+\d{4})?|\d{4}-\d{2}-\d{2})",
            tail,
            re.I,
        )
        end_date = parse_date(ends.group(1), today) if ends else None
        if end_date is None or not discount_text:
            continue  # no verifiable date or discount -> drop the offer

        cap_match = re.search(r"up to Rs\.?\s*[\d,.]+\s*[kKmM]?", tail, re.I)
        if cap_match:
            cap = cap_match.group(0).strip()
        elif "no cap" in tail.lower():
            cap = "No cap stated"
        else:
            cap = ""

        offers.append(
            Offer(
                bank=bank_from_card(card),
                card_tier=card_tier,
                discount_text=discount_text,
                cafe_name=cafe_name,
                matched_place_id=None,
                start_date=None,
                end_date=end_date,
                city="Karachi",
                days="",
                cap=cap,
                source="oraan.com",
                source_url=ORAN_KARACHI_CAFE_URL,
            )
        )
    return offers


# --------------------------------------------------------------------------
# Optional Google Places id resolution
# --------------------------------------------------------------------------


def resolve_place_ids(
    offers: list[Offer],
    api_key: str,
    log: Callable[..., None] = lambda *a: None,
) -> None:
    """Attach Google Places ``places.id`` values, cached between runs."""
    cache: dict[str, str | None] = {}
    if PLACE_ID_CACHE.exists():
        try:
            loaded = json.loads(PLACE_ID_CACHE.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                cache = {str(k): (str(v) if v else None) for k, v in loaded.items()}
        except (OSError, ValueError):
            cache = {}

    changed = False
    for name in sorted({offer.cafe_name for offer in offers}):
        if name in cache:
            continue
        try:
            response = requests.post(
                PLACES_SEARCH_URL,
                headers={
                    "Content-Type": "application/json",
                    "X-Goog-Api-Key": api_key,
                    "X-Goog-FieldMask": "places.id,places.displayName",
                },
                json={
                    "textQuery": f"{name} Karachi",
                    "languageCode": "en",
                    "pageSize": 1,
                },
                timeout=REQUEST_TIMEOUT,
            )
            response.raise_for_status()
            places = response.json().get("places") or []
            cache[name] = places[0].get("id") if places else None
        except Exception as exc:
            log(f"  places: could not resolve {name}: {exc}")
            continue
        changed = True
        time.sleep(0.1)

    if changed:
        try:
            PLACE_ID_CACHE.write_text(
                json.dumps(cache, indent=2, sort_keys=True, ensure_ascii=False) + "\n",
                encoding="utf-8",
            )
        except OSError as exc:
            log(f"places: could not write cache: {exc}")

    for offer in offers:
        offer.matched_place_id = cache.get(offer.cafe_name)


# --------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------


def build_feed(
    today: date,
    *,
    max_places: int = DEFAULT_MAX_PLACES,
    delay: float = DEFAULT_DELAY,
    sources: set[str] | None = None,
    log: Callable[..., None] = lambda *a: None,
) -> tuple[dict[str, Any], bool]:
    """Run every source and return (payload, any_source_ok)."""
    wanted = sources or {"cardwise", "oraan"}
    session = requests.Session()
    runners: list[tuple[str, Callable[[], list[Offer]]]] = []
    if "cardwise" in wanted:
        runners.append(
            ("cardwise.pk", lambda: scrape_cardwise(session, today, max_places, delay, log))
        )
    if "oraan" in wanted:
        runners.append(("oraan.com", lambda: scrape_oraan(session, today, log)))

    collected: list[Offer] = []
    stats: dict[str, dict[str, Any]] = {}
    any_ok = False

    for name, runner in runners:
        try:
            fetched = runner()
        except Exception as exc:  # a dead site must not crash the run
            stats[name] = {"status": "error", "error": str(exc), "fetched": 0, "active": 0}
            log(f"[{name}] failed: {exc}")
            continue
        any_ok = True
        active = [offer for offer in fetched if offer.active_on(today)]
        collected.extend(active)
        stats[name] = {
            "status": "ok",
            "fetched": len(fetched),
            "active": len(active),
        }
        log(f"[{name}] fetched {len(fetched)} offers, {len(active)} active on {today}")

    # Deduplicate by (bank, cafe_name, discount_text, valid_until).
    unique: dict[tuple[str, str, str, str], Offer] = {}
    for offer in collected:
        unique.setdefault(offer.dedupe_key(), offer)

    offers = sorted(
        unique.values(),
        key=lambda o: (
            o.cafe_name.lower(),
            -discount_percent(o.discount_text),
            o.bank.lower(),
        ),
    )

    api_key = os.environ.get("GOOGLE_PLACES_API_KEY", "").strip()
    if api_key and offers:
        resolve_place_ids(offers, api_key, log)

    payload = {
        "generated_at": datetime.now(timezone.utc).replace(microsecond=0).isoformat(),
        "checked_on": today.isoformat(),
        "city": "Karachi",
        "count": len(offers),
        "sources": stats,
        "discounts": [offer.to_json() for offer in offers],
    }
    return payload, any_ok


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Scrape active Karachi café bank discounts into a JSON feed."
    )
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT,
                        help=f"where to write the feed (default: {DEFAULT_OUTPUT})")
    parser.add_argument("--dry-run", action="store_true",
                        help="print the feed to stdout without writing a file")
    parser.add_argument("--today", type=str, default=None,
                        help="override the run date (YYYY-MM-DD), useful for testing")
    parser.add_argument("--max-places", type=int, default=DEFAULT_MAX_PLACES,
                        help="maximum cardwise place pages to open")
    parser.add_argument("--delay", type=float, default=DEFAULT_DELAY,
                        help="seconds to wait between cardwise page requests")
    parser.add_argument("--source", action="append", choices=["cardwise", "oraan"],
                        help="limit the run to one source (repeatable)")
    parser.add_argument("--quiet", action="store_true", help="hide progress logs")
    args = parser.parse_args(argv)

    try:
        today = date.fromisoformat(args.today) if args.today else date.today()
    except ValueError:
        parser.error("--today must be a date in YYYY-MM-DD form")

    def log(*parts: object) -> None:
        if not args.quiet:
            print(*parts, file=sys.stderr)

    payload, any_ok = build_feed(
        today,
        max_places=args.max_places,
        delay=args.delay,
        sources=set(args.source) if args.source else None,
        log=log,
    )
    text = json.dumps(payload, indent=2, ensure_ascii=False) + "\n"

    if args.dry_run:
        sys.stdout.write(text)
    else:
        if not any_ok:
            log("All sources failed; keeping the existing feed untouched.")
            return 1
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text, encoding="utf-8")
        log(f"Wrote {payload['count']} active discounts to {args.output}")

    if not any_ok:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
