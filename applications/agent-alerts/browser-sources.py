"""Read weekly monitor sources in a temporary tab of agent-browser.service."""

import json
import sys
from datetime import date

from playwright.sync_api import Error, sync_playwright


def navigate(page, url):
    response = page.goto(url, wait_until="domcontentloaded")
    if response is None or not response.ok:
        raise ValueError(f"{url} returned {response.status if response else 'no response'}")


def film_programme(page):
    navigate(page, "https://www.royalalberthall.com/tickets/series/films-in-concert")
    # The gallery and hidden archive also mention past LOTR performances.
    cards = page.locator(".event-grid a.event-item__link:visible")
    cards.first.wait_for()
    events = []
    for card in cards.all():
        title = card.locator(".event-item__title").inner_text().strip()
        dates = card.locator(".event-item__date").inner_text().strip()
        url = card.evaluate("link => link.href")
        if not title or not dates or not url.startswith("https://www.royalalberthall.com/"):
            raise ValueError("Incomplete Royal Albert Hall listing")
        events.append({"title": title, "dates": dates, "url": url, "details": card.inner_text()})
    if not events:
        raise ValueError("No upcoming film listings visible")
    print(f"Brave read {len(events)} upcoming film listings", file=sys.stderr)
    return {"today": date.today().isoformat(), "programme": events}


def zed_sources(page, job):
    sources = {
        "https://zed.dev/blog": "From the Blog",
        "https://delta.dev": "Delta",
    }
    if job == "zed-web-client":
        sources["https://zed.dev/roadmap"] = "Roadmap"

    pages = {}
    for url, heading in sources.items():
        navigate(page, url)
        page.locator("body").filter(has_text=heading).wait_for()
        pages[url] = page.locator("body").inner_text()
        print(f"Brave read {url}", file=sys.stderr)
    return pages


def read_sources(job):
    with sync_playwright() as playwright:
        browser = playwright.chromium.connect_over_cdp("http://127.0.0.1:9222", timeout=10000)
        page = browser.contexts[0].new_page()
        try:
            if job == "lotr":
                return film_programme(page)
            if job in ("zed-remote-sessions", "zed-web-client"):
                return zed_sources(page, job)
            raise ValueError(f"No browser sources for {job}")
        finally:
            page.close()


if __name__ == "__main__":
    try:
        print(json.dumps(read_sources(sys.argv[1]), ensure_ascii=False))
    except (Error, ValueError) as error:
        sys.exit(f"Browser read failed: {error}")
