# Building blocks

Two Lua files with ready-made parts for your format. `bpack new` starts with them in the directory `blocks/` of
your format; for a format without them, copy the directory `blocks/` of this repository into it.

```lua
local layout = plog_include("blocks/layout.lua") -- headings, tables, boxes, charts
local flight = plog_include("blocks/flight.lua") -- navlog, fuel, mass and balance, profile
```

The files belong to your format. Change them if you need something else, or don't use them at all: everything
that `texline()` can print is possible.

## A complete format

```lua
flight.heading()
layout.alerts(flight.warnings())
flight.summary()
flight.navlog()
flight.alternates()
flight.fuel()
```

`examples/compact` and `examples/large-print` are complete formats made with the blocks.

## Values

Give the blocks the values as they are in the data. They escape texts themselves, so don't use `to_latex()` on
them. A value can be:

| Value | Prints |
|---|---|
| `nil` or `false` | nothing |
| text or number | the text exactly as it is |
| `{ a, b }` | two lines, in tables and facts |
| `layout.bold(value)`, `layout.small(value)`, `layout.alert(value)` | bold, small and grey, bold and red |
| `layout.join(a, b, ...)` | the values with a space between them; leaves out what is missing |
| `layout.checkbox()` | an empty box to tick |
| `layout.latex(code)` | your own LaTeX code |

These functions make texts from numbers. They return `nil` for `nil`:

| Function | Result |
|---|---|
| `layout.number(12.345, 1)` | 12.3 |
| `layout.clock(point.time)` | 13:25 (UTC, rounded to the minute like the durations) |
| `layout.date(point.time)` | 2027-03-03 (UTC) |
| `layout.duration(3900)` | 01:05 |
| `layout.direction(5)` | 005 |

## Parts of a flight

Each part prints what the data has and leaves out what is missing.

| Function | Prints |
|---|---|
| `flight.heading()` | route, aircraft and date as a large heading |
| `flight.summary(more, settings)` | the most important facts; `more` adds your own |
| `flight.warnings()` | nothing; returns what is wrong with the flight, for `layout.alerts()` |
| `flight.navlog(settings)` | table of the points of the route |
| `flight.alternates(settings)` | a navlog for each alternate |
| `flight.frequencies(settings)` | tower, ATIS and AFIS of departure, destination and alternates; a cell is empty if the data has none |
| `flight.fuel(settings)` | fuel plan |
| `flight.loading(settings)`, `flight.masses(settings)` | loading, and masses with their limits |
| `flight.envelope(height)` | mass and balance chart |
| `flight.profile(height)` | chart with altitude, terrain and minimum safe altitude |
| `flight.atc_flightplan()` | ATC flight plan message |

autorouter prints its own fuel plan and its own mass and balance after your format. It leaves them out if you print
`flight.fuel()`, or one of `flight.loading()`, `flight.masses()` and `flight.envelope()`.

If you print a section with your own code, or don't want it at all, turn off autorouter's section yourself:

```lua
texline("\\global\\needsfuelplanfalse")       -- no "Fuel Planning"
texline("\\global\\needsmassbalancefalse")    -- no "Mass & Balance"
texline("\\global\\needscoordinatesfalse")    -- no "Coordinates"
texline("\\global\\needsroutenavaidsfalse")   -- no "Navaids along Route"
```

The other sections can't be turned off by a format. A section that you leave on is printed only if the pilot selected
it for the briefing pack.

`bpack render` prints only your format, so you don't see autorouter's sections there in either case.

### Navlog

Choose the columns by name, and add your own:

```lua
flight.navlog({
   columns = {
      "waypoint", "level", "mh", "dist", "ete", "eta", "ata",
      { title = { "Temp", "°C" }, align = "r", value = function(point, leg) return layout.number(point.oat) end },
   },
   size = "footnotesize",
})
```

A row has the values of a point and of the leg to it. With `leg = "from"`, it is the leg from the point.

| Columns | |
|---|---|
| Point | `waypoint`, `ident`, `position`, `frequency` |
| Leg | `route`, `tt`, `th`, `mt`, `mh`, `dist`, `tas`, `gs`, `power`, `msa`, `terrain`, `ete`, `legfuel` |
| Height and weather | `level`, `wind`, `oat`, `isa`, `qff` |
| Progress | `distflown`, `distleft`, `flown`, `eta`, `fuelused`, `fuelneeded`, `fob` |
| To write in | `ata`, `fobactual` |

`flight.frequency(fplan[1], "atis")` gives the best frequency of a service (`"tower"`, `"atis"` or `"afis"`) at an aerodrome, or
`nil` if the data has none.

`flight.points(route)` gives the points with their legs, for tables of your own.

## Tables

```lua
layout.table({
   name = "persons",
   columns = {
      { title = "Name", flex = 1, wrap = true },
      { title = "Role" },
      { title = "Born", align = "r", width = 2.5 },
      { title = "On board", align = "c" },
   },
   rows = {
      { layout.join(layout.bold("Muster"), "Alex"), "Pilot", "1980", layout.checkbox() },
      { layout.join(layout.bold("Beispiel"), "Kim"), "Passenger", "1992", layout.checkbox() },
      { span = "A row over all columns" },
      { "Persons", 2, bold = true, line = true },
   },
})
```

A column is as wide as its content. `width` sets the width in cm. Columns with `flex` share what is left. `min` and
`max` limit the width, and `wrap = true` breaks long texts into lines. If a table is too wide, its columns get
narrower, and `bpack check` warns you when that goes too far.

Further settings: `size` (`"scriptsize"`, `"footnotesize"`, `"small"`, `"normalsize"`, `"large"`, `"Large"`),
`grid = true` for lines around the cells, `height` for the least height of a row in cm, `zebra`, `full = true` for the
full width and `padding` in mm. A long table continues on the next page with its header.

## Page

```lua
layout.section("Departure")
layout.columns(
   { function() layout.text("Any text, e.g. a remark.") end, width = 0.4 },
   function()
      layout.box("ATIS", 2)
      layout.note_lines(3)
   end
)
layout.facts({ { "Home base", aircraft.homebase }, { "Remarks", aircraft.remarks, span = 3 } })
```

| Function | Effect |
|---|---|
| `layout.heading(left, right)` | large heading |
| `layout.section(title, height)` | heading of a part; goes to the next page if less than `height` cm is left |
| `layout.text(text, settings)` | paragraph; settings `size`, `mono = true` |
| `layout.facts(facts, settings)` | names and values in a grid; settings `columns`, `size` |
| `layout.alerts(texts)` | texts in a red frame |
| `layout.box(title, height)` | box to write in |
| `layout.note_lines(count)` | lines to write on |
| `layout.columns(...)` | parts side by side, 4 mm apart; tables in them cannot continue on the next page |
| `layout.keep(content)` | keeps parts together on a page |
| `layout.landscape(content)` | prints parts in landscape orientation |
| `layout.need(height)` | goes to the next page if less than `height` cm is left |
| `layout.new_page()`, `layout.space(height)` | new page, empty space in cm |
| `layout.colour(name, "RRGGBB")` | changes a colour: `accent`, `head`, `zebra`, `line`, `grey`, `alert`, `terrain` |

The space for printing is 18 cm wide and 25.7 cm high, in landscape 25.7 cm wide and 18 cm high. The page number is outside of
it: at the bottom, in landscape at the left edge.

If a table side by side with something else can be longer than a page, split its rows yourself: print one
`layout.columns()` for each page, with `layout.new_page()` between them. With `height`, each row has at least that height.

## Charts

```lua
local wind = {}
for i, point in ipairs(fplan) do
   wind[i] = { point.cumdist, point.windspeed }
end
layout.chart({
   height = 3,
   x = { min = 0, max = fplan[#fplan].cumdist, title = "NM" },
   y = { min = 0, max = 60, title = "Wind (kt)" },
   series = { { points = wind, dots = true, fill = "head" } },
   labels = { { 0, 50, "Departure", anchor = "west" } },
})
```

## If something is missing

Print your own LaTeX code between the blocks. `layout.code(value)` gives the code of a value:

```lua
texline("\\begin{center}\\Large " .. layout.code(aircraft.callsign) .. "\\end{center}")
```
