---
name: pocket-guide
description: Turn a dense review, explanation or plan into a friendly illustrated pocket guide. Use when the reader asks for something more digestible, easier to skim, like the Lily Leap guide, or a visual walkthrough with diagrams, highlights and short notes. Keep a simple answer or table simple.
---

# Pocket guide

Help someone who loses the thread halfway down a page. They should get the point from the headline, picture and highlighted note alone.

## Find the story

- Start with a moment the reader recognises. Give the answer immediately. Skip the title page, background and contents.
- Give each page one question. Pair a concrete example with what it means. If the reader skips a page they should still understand the next one.
- Keep the strongest evidence and the caveat that could change the decision together. Label measured results, sketches, proposals and unknowns honestly. Link the longer source for detail.
- End with one thing the reader can do. If it's a prompt, give them selectable text they can copy.

## Make the point visible

- Choose a picture that does some of the explaining. Match the crop on two screenshots, draw the turning point in two poses, or put a sequence on a timeline. Say where to look. Give diagrams a text description.
- Use the cream page, dark ink and rounded headings in the example. Highlight a few words. Pair mint and coral with direct labels and use the dark page for a change of pace.
- Pull one useful aside into a labelled note. Let the reader skip it. Don't decorate every paragraph.
- If the destination is Markdown or chat, keep it there. Use short headings, **one decisive phrase**, space and a quoted note like this one.

> **What the tests missed** — The opponent lost health while the kicking foot was still on the floor.

## Make a portable guide

For a document, copy [the worked example](assets/example.html) to the project. Edit the title and replace the example articles. Use as few as necessary. Keep the style marker. Use inline diagrams or embedded images. [The stylesheet](assets/guide.css) handles narrow screens and print.

Run [the renderer](scripts/render.cjs) with Node from the working project. The example below assumes the shared skills path. Use a fresh output stem.

```sh
node ~/.agents/skills/pocket-guide/scripts/render.cjs draft.html output/guide --pdf
```

- The default output is standalone HTML with bundled fonts. Add `--pdf` for a PDF and page previews when the working project has Playwright and Chromium. Set `CHROMIUM_PATH` for a system browser. Otherwise use the browser's print dialog with backgrounds enabled.
- Inspect the result at phone width and check every printed page. Read only the headings and notes once. If the story breaks, rewrite. If text crowds a diagram or footer, cut or split the page before shrinking anything.
- Deliver through the requested channel. For authorised hosting, test the actual reader-facing link and file. Keep private material private. A local path may be useless to someone reading remotely.
- In chat, point to the best page to start with. Leave the full walkthrough in the guide.
