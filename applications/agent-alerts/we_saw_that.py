"""Check London We Saw That dates in temporary tabs of agent-browser.service."""

import json
import os
import re
import sys
import time
from datetime import datetime
from pathlib import Path
from urllib.parse import urlparse

from playwright.sync_api import Error, sync_playwright

KINGSWAY = "https://fixr.co/venue/the-top-secret-comedy-club-23-kingsway-london-23843"
TOUR = "https://www.ticketmaster.co.uk/we-saw-that-tickets/artist/5776799"
READ_ERRORS = (Error, ValueError, KeyError, TypeError, AttributeError)


def navigate(page, url):
    response = page.goto(url, wait_until="domcontentloaded")
    if not response or not response.ok:
        raise ValueError(f"{url} returned {response.status if response else 'no response'}")


def page_data(page):
    return json.loads(page.locator("#__NEXT_DATA__").text_content())["props"]["pageProps"]


def kingsway_shows(page):
    navigate(page, KINGSWAY)
    venue = page_data(page)["venue"]
    if venue["id"] != 23843 or len(venue["events"]) != venue["futureEvents"]:
        raise ValueError("Incomplete Kingsway listings")
    return [show for show in venue["events"] if "we saw that" in show["name"].lower()]


def fixr_offer(page, show):
    if show["soldOut"] is True:
        return None

    # Read the ticket details FIXR loads when opening its ticket picker.
    with page.expect_response(f"https://api.fixr.co/api/v2/app/event/{show['id']}") as details:
        navigate(page, show["shareUrl"] + "/tickets")
    response = details.value
    if not response.ok:
        raise ValueError(f"FIXR ticket picker returned {response.status}")
    tickets = response.json()["tickets"]
    if not tickets:
        raise ValueError("FIXR returned no ticket types")

    # FIXR exposes order limits but doesn't guarantee two seats remain.
    for ticket in tickets:
        if ticket["sold_out"] or ticket["expired"]:
            continue
        if ticket["not_yet_valid"] or ticket["promo_code_required"]:
            continue
        if ticket["max_per_user"] is not None and ticket["max_per_user"] < 2:
            continue
        if (ticket["min_per_transaction"] or 1) > 2:
            continue
        return f"{ticket['name']} £{ticket['charges']['total']['amount']} on sale (pair unconfirmed)"
    return None


def london_shows(page):
    shows = []
    loaded = 0
    page_number = 0
    while True:
        navigate(page, f"{TOUR}?page={page_number}")
        progress = page.get_by_text(re.compile(r"^Loaded \d+ out of \d+ events$")).inner_text()
        current, total = map(int, re.findall(r"\d+", progress))
        if current <= loaded or current > total:
            raise ValueError("Ticketmaster pagination stopped advancing")
        for group in page_data(page)["eventsJsonLD"]:
            for show in group:
                if show["location"]["address"]["addressLocality"] != "London":
                    continue
                if "we saw that" in show["name"].lower():
                    shows.append(show)
        if current == total:
            return shows
        loaded = current
        page_number += 1


def ticketmaster_offer(page, show):
    if datetime.fromisoformat(show["offers"]["validFrom"]).timestamp() > time.time():
        return None
    navigate(page, show["url"])
    # The artist page can advertise availability when there are no pairs.
    # Only trust selectable offers for the displayed two-ticket search.
    main = page.get_by_role("main")
    main.get_by_role("button", name="2 Tickets", exact=True).wait_for()
    empty = main.get_by_role("heading", name="0 No results", exact=True)
    results = main.get_by_role("region", name="Ticket results")
    offer = results.get_by_role("button", name=re.compile(r"^Select .*£")).first
    empty.or_(offer).first.wait_for()
    if empty.is_visible():
        return None
    return "2 tickets listed: " + " ".join(offer.inner_text().split())


def report(marker, label, url, offer):
    if not offer:
        print(f"{label}: no pair listed")
        marker.unlink(missing_ok=True)
    elif marker.exists():
        print(f"{label}: already alerted")
    else:
        marker.touch()
        print(f"NEW_FINDING: We Saw That, {label}: {offer}\n  {url}")


def check_kingsway(page, state, show):
    date = datetime.fromtimestamp(show["openTime"])
    marker = state / str(show["id"])  # Keep existing FIXR alert history.
    offer = fixr_offer(page, show)
    report(marker, f"Kingsway {date:%a %d %b %Y}", show["shareUrl"], offer)


def check_tour(page, state, show):
    date = datetime.fromisoformat(show["startDate"])
    venue = show["location"]["name"]
    url = urlparse(show["url"])
    if url.hostname != "www.ticketmaster.co.uk" or "/event/" not in url.path:
        raise ValueError("Unexpected Ticketmaster event link")
    event_id = url.path.rstrip("/").split("/")[-1]
    offer = ticketmaster_offer(page, show)
    report(state / f"tm-{event_id}", f"{venue} {date:%a %d %b %Y}", show["url"], offer)


def check_source(context, state, source, listings, check):
    # Leave prior alerts intact on a failed read and still check the other dates.
    page = context.new_page()
    errors = []
    try:
        shows = listings(page)
        if not shows:
            raise ValueError("No London We Saw That dates found")
        for show in shows:
            try:
                check(page, state, show)
            except READ_ERRORS as error:
                url = show.get("url") or show.get("shareUrl")
                errors.append(f"{source} {url}: {error}")
    except READ_ERRORS as error:
        errors.append(f"{source}: {error}")
    finally:
        page.close()
    return errors


def main():
    state = Path(os.environ.get("AGENT_ALERTS_STATE_DIR", "notified/we-saw-that"))
    state.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as playwright:
        browser = playwright.chromium.connect_over_cdp("http://127.0.0.1:9222", timeout=10000)
        context = browser.contexts[0]
        errors = check_source(context, state, "FIXR", kingsway_shows, check_kingsway)
        errors.extend(check_source(context, state, "Ticketmaster", london_shows, check_tour))
    for error in errors:
        print(f"AGENT_REPORTED_ERROR: {error}", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
