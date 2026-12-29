---
name: make-format
description: Make a new navigation log (briefing pack format) for autorouter, or change one, from a description, a sketch, or a sample such as a PDF or photo. Use it for any request about what the pages show or how they look, e.g. "I want a log with large letters", "make it look like this", "add a column for the frequency".
---

# Make or change a format

## 1. Understand what the user wants

Look at samples closely, page by page. Ask only what you can't see or sensibly decide yourself, all at once, and
at most four questions. Worth asking: how it is used (tablet, A4, kneeboard), what must be on the first page,
what to write in by hand, and what pilots should be able to choose. For a small change, ask nothing and make it.

For a sample, make a list of everything on it: which value of `docs/data.md` it is, or that it is not in the data. Tell the
user what is missing before you start. Copy logos and texts of other companies only if the user may use them. A real
flight in a sample is only for the layout; nothing of it belongs in the format.

## 2. Start

Read `docs/blocks.md` and `docs/data.md`. For a new format, start from the closest example:

- `compact`: a log made from ready-made parts. The right start for most.
- `large-print`: the same in landscape with large letters.
- `eurofpl-easa-cat`: a form with every cell at a fixed place. For copies of a printed form.
- `branding`: only a name, a link and a logo, with autorouter's own log.

`./bpack new <id> --from <example>`, then set `title` and `description` in `package.json`.

## 3. Write

- Use the blocks first, and your own LaTeX only where they are not enough. The files in `blocks/` of the format belong to it
  and can be changed.
- Any value can be `nil`, except the ones a flight can't be without. Check before you calculate or join texts.
- The blocks escape texts. In your own LaTeX, pass every text from the data or from an option through `layout.code()` or
  `to_latex()`: names with `&`, `%` or `_` stop the printing otherwise.
- `fplan[i]` has the point and the leg from it to `fplan[i + 1]`. The last point has no leg.
- Points of type "SYNTHETIC" are only there because a climb or descent begins or ends. Their `ident` and `name` are
  coordinates. The blocks print TOC, TOD, BOC or BOD instead; in tables of your own, use `flight.point_name(point)`.
- Times are in UTC: use `layout.clock()`, or `os.date("!...")` with the `!`.
- If the format prints its own fuel plan or mass and balance without the blocks, turn off autorouter's, see
  `docs/blocks.md`.
- Make an option for what pilots will want differently, not for everything. Every option needs a sensible default. Labels
  are in English.

## 4. Print and look

1. `./bpack render <id> --flight ifr-one-alternate`
2. Fix errors and warnings. Errors name the file and line.
3. **Open the page images** `build/<id>/ifr-one-alternate-1.png` and so on. "ok" only means that nothing broke. Look for
   texts that touch or are cut, columns that are too narrow, wrong alignment, half-empty pages, and
   headings alone at the end of a page.
4. Compare some values with `flights/ifr-one-alternate.lua`: a leg, the fuel, the arrival time.

Repeat until it is right. To see what the data has, search the flight in `flights/`; `print_r()` shows nothing with bpack.
To see a value while the format runs, stop it there with `error(tostring(value))`.

Then print the flights that break formats, and look at their pages, too:

| Flight | What goes wrong |
|---|---|
| `missing-values` | values that are `nil` |
| `long-names` | long and special characters, midnight |
| `ifr-one-alternate` | persons on board and the V speeds: only this flight has all of them |
| `ifr-two-alternates` | tables over several pages, an alternate without a route |
| `jet-high-level` | large numbers, masses in lb, SYNTHETIC points |
| `overweight` | limits exceeded: this must be easy to see |

## 5. Check and show

Run `./bpack check <id>` and fix all errors and warnings. It has to pass before you call the format finished.

Then tell the user which PDF in `build/<id>/` to open, what is on it, what you left out because the data doesn't have it,
and what you calculated yourself. Ask what to change. If something doesn't pass or you did not look at it, say so.

When the user is happy with it, tell them how to get it into autorouter: "Use it in autorouter" in `README.md`. Offer to
make the zip file of `formats/<id>/`, and give them the checksum that `check` printed.

After a format has been sent to autorouter, raise `version` in `package.json` with every change, and keep `id`.
