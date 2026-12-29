# bpack

Make your own navigation log for autorouter's briefing packs, and try it on your computer.

A format is a small directory of files in `formats/`: `package.json` with its name and options, and Lua
code that prints the pages. It can also have a logo and an ICAO flight plan form.

## Start

1. Install [Podman Desktop](https://podman-desktop.io) or
   [Docker Desktop](https://www.docker.com/products/docker-desktop) and start it. On Linux, the package
   `podman` or `docker` of your distribution is enough. Nothing else has to be installed.
2. Get this repository and open a terminal in its directory.
3. Run `./bpack doctor` (on Windows: `.\bpack doctor`). It prints the standard format once and tells you
   what is missing.

The first start prepares a container with LaTeX and everything else bpack needs. It downloads about 500 MB, takes several
minutes and needs about 1 GB of disk space, 3 GB while it runs. After that, bpack starts at once and prints without the
internet. If an update of bpack needs a new container, the next start prepares it.

## Let Claude make it

With [Claude Code](https://claude.com/claude-code), you don't have to write any code. Start it in this directory and
describe what you want:

> Make a log for my tablet in large letters. For each leg I need the heading, the altitude, the time and the fuel left,
> and a box for the clearance on the first page.

You can also give it a PDF or a photo of a log you like. Claude writes the format, prints it with the test flights, looks at the
pages and shows you the result. Then say what you want to change. Check the values before you fly with a new format.

The instructions for Claude are in [CLAUDE.md](CLAUDE.md) and `.claude/skills/`.

## Commands

| Command | What it does |
| --- | --- |
| `bpack list` | lists the formats and the test flights |
| `bpack new my-format` | starts a format in `formats/my-format` from the example `compact`; `--from <name>` takes another one |
| `bpack render my-format` | prints it for all test flights, as PDFs and page images in `build/my-format/` |
| `bpack check my-format` | checks the rules for packages and prints all test flights with all option values |
| `bpack login` | logs in to autorouter, see [Your own flights](#your-own-flights) |
| `bpack routes` | lists your latest routes with their IDs |
| `bpack flights` | lists your latest filed flight plans with their numbers |
| `bpack fetch <id>` | gets the data of one of your flights |

`render` and `check` take `--flight <name>` to print only one flight. They report errors with the file and
line, text that does not fit, characters the font does not have, and pages that are empty or have only a line.

## Examples

| Example | What it shows |
| --- | --- |
| `compact` | the whole flight on one or two pages, with fuel, mass and balance, charts and options |
| `large-print` | large letters in landscape, with room to write |
| `eurofpl-easa-cat` | "EuroFPL EASA CAT", a log for commercial air transport: a form with every cell at a fixed place, two panels on a page, load manifest, own logo |
| `branding` | own name, link and logo, with autorouter's standard navigation log |
| `standard` | autorouter's standard navigation log, written without the building blocks |

`compact` and `large-print` are short, because they are made from building blocks: tables, charts, fuel plan, mass and
balance and more. [docs/blocks.md](docs/blocks.md) describes them.

## Test flights

The flights in `flights/` are made up: a short VFR flight, IFR flights with one and two alternates, a
business jet at FL350 with fuel and masses in lb, an overweight aircraft, a flight with missing values, and one with long names and special characters. Real
data has all of these, so a format has to print all of them well.

## Your own flights

    ./bpack login
    ./bpack routes
    ./bpack fetch EDDH-EDDS-65a1b2c3d4e5f --name my-flight
    ./bpack render my-format --flight my-flight

`routes` lists the routes you calculated last, so you can calculate one on the website and use it right away; you
do not have to file it. For a flight plan you have filed, `flights` lists the numbers, and `fetch` takes them too. autorouter computes the flight with current weather, the same as for a briefing pack.

Your account needs access to the API. Ask for it at [autorouter support](https://www.autorouter.aero/support).
`login` does not store your password, only a token in `.bpack/`, which is valid for a few days. The token gives
full access to your account through the API, so do not share this directory.

The data goes to `flights/private/`, which git ignores, like `.bpack/`. It can have names and phone numbers, but
not the list of persons on board.

[docs/data.md](docs/data.md) explains all values a format can print.

## What a format can change

- the navigation log, and with it the fuel plan and the mass and balance pages
- the logo, name and link of the title page
- the ICAO flight plan form

Weather, NOTAMs, charts and the order of the pages are the same in all briefing packs.

## Use it in autorouter

When your format is finished, send it to autorouter. After a check, it is activated and you can select it for your
briefing packs.

1. Run `./bpack check my-format`. It has to pass; at the end it prints a checksum.
2. Make a zip file of the directory `formats/my-format`.
3. Open a ticket at [autorouter support](https://www.autorouter.aero/support). Say what the format is for, which accounts
   should get it, and the checksum.
4. Send the zip file to [ops@autorouter.aero](mailto:ops@autorouter.aero) and mention the ticket.

Send only the directory of the format, not `flights/private/` or `.bpack/`. For every later change, raise `version` in
`package.json` and send it the same way.

## Work on bpack itself

The container has only LaTeX, Node and the npm packages. bpack runs from this directory, so changes in `src/`, `blocks/`
or `runtime/` work at once. The tests need LaTeX, so they run in the container, too (`docker` works the same):

    podman run --rm -v "$PWD:/work:ro" --security-opt=label=disable --entrypoint sh localhost/bpack:$(cat container/version) -c 'node-24 --test test/*.test.ts'

`npm ci && npm run typecheck` checks the types. GitHub runs all tests with Docker and Podman, on Intel/AMD and ARM, and
the tests of the start scripts on Windows and macOS.

- `node tools/container-version.ts` has to run after a change to the container: `container/`, `package.json`,
  `package-lock.json` or `runtime/preamble.tex`. The next start of bpack then builds a new one, also at the users.
- `node tools/update-runtime.ts <router checkout>/data/bpack` copies the files in `runtime/` (except `plog.tex`),
  `docs/data.md` and `examples/standard/` from the router.
- `node tools/make-flights.ts` writes the test flights.
- After a change in `blocks/`, copy the directory into the examples that have it; a test compares them.
- Fedora releases get updates for about a year. Raise the one in `container/Containerfile` in time.

MIT License, see [LICENSE](LICENSE).
