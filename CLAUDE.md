# bpack

Pilots and operators use this repository to make their own navigation log ("format") for autorouter's briefing packs.
They describe what they want, you write the format, and both of you look at the printed pages. Most of them don't
program: talk about pages, tables and values, not about Lua or LaTeX, unless they do.

- To make or change a format, use the skill `make-format`.
- To try a format with a real flight of the user, use the skill `own-flight`.

## Where things are

| Path | Content |
|---|---|
| `formats/<id>/` | the user's formats: work here |
| `docs/data.md` | every value a format can print, with its unit. Read it before you use a value |
| `docs/blocks.md` | ready-made parts: navlog, fuel, tables, boxes, charts. Read it before you write your own |
| `examples/` | formats to start from and to learn from; `README.md` says what each one shows |
| `flights/*.lua` | made-up test flights: the data exactly as a format gets it |
| `runtime/ploglib.lua` | the functions every format has: `texline`, `to_latex`, `options`, `plog_include`, `plog_asset` |
| `runtime/package.schema.json` | what `package.json` can have, e.g. the types of options |
| `build/<id>/` | printed pages, as PDF and PNG |

For a format, change files only in `formats/`. autorouter uses its own `runtime/`, so a change there would work only on
this computer. If the user wants to work on bpack itself, see the end of `README.md`.

## Commands

`./bpack` on Mac, Linux and in Git Bash; `.\bpack` in PowerShell and cmd. It runs in Docker or Podman; if it does not
start, `./bpack doctor` says why. Don't install LaTeX, Lua or Node, and don't run `src/cli.ts` directly.

The very first start prepares the container: it downloads about 500 MB and takes several minutes. Tell the user, and run
`./bpack doctor` in the background or with a timeout of 10 minutes or more before anything else.

    ./bpack new <id> --from <example>              start a format
    ./bpack render <id> --flight ifr-one-alternate one flight, with the defaults and every option value
    ./bpack render <id>                            all flights with the defaults, the first one with every option value
    ./bpack check <id>                             all flights with all option values, and autorouter's rules

- One flight takes some seconds for each option value, `check` can take several minutes. Run `check` in the background
  or with a timeout of 10 minutes.
- `render` and `check` empty `build/<id>/` first. Don't run two of them for the same format at the same time.
- Flights in `flights/private/` are printed, too, if there are any.

## Pilots fly with this

- Print only what the data has. Never invent a value, a limit or a default, and never print 0 or a guess for a value that
  is missing. If the user wants something the data does not have, say so, and offer an empty box to fill in by hand.
- A missing value doesn't mean that there is none. For example, tower and ATIS frequencies are unknown for many aerodromes:
  leave space to write them in.
- Take values from the data instead of calculating them. If you have to calculate one, tell the user how, and compare one
  result by hand with the data of a test flight.
- Watch the units. Fuel can be in USGal, Liter, Quart, kg or lb, and masses and arms have units of their own. Print
  the unit from the data, never a fixed one.
- Don't hide problems: keep the warnings of `flight.warnings()`, or show masses above their limit and missing fuel in
  another way.

## Private data

- `.bpack/` has a token that gives full access to the user's autorouter account. Never open, print or copy it.
- Flights in `flights/private/` and their pages in `build/` can have names and phone numbers. Ask before you open them,
  and don't copy anything from them into a format, a test flight or a commit.

## Limits

- A format prints its own pages: navigation log, fuel, mass and balance. It can turn off four of autorouter's sections,
  see `docs/blocks.md`. Weather, NOTAMs, charts and the order of the pages can't be changed.
- Only the LaTeX packages and fonts of `runtime/preamble.tex` are there. No network and no other programs.
- `package.json`, `.lua` files, and `.pdf`, `.png`, `.jpg` and `.jpeg` files in `assets/`; at most 5 MiB and 200 files.
- bpack has no command to send a format to autorouter. The user opens a support ticket and sends the format by email, see
  "Use it in autorouter" in `README.md`. Offer to make the zip file, but don't send anything yourself.
