-- flight.lua: ready-made parts of a navigation log, made with layout.lua
--
--   local flight = plog_include("blocks/flight.lua")
--
-- Each part prints what the data has and leaves out what is missing. docs/blocks.md shows them all, and
-- docs/data.md explains the data. This file is a part of your package, so you can change it.

local layout = plog_include("blocks/layout.lua")
local flight = {}

local function present(value) return value ~= nil and value ~= "" end

-- quantities of fuel: whole kg and lb, one digit for volumes
local function fuel_text(value, unit)
   return layout.number(value, (unit == "kg" or unit == "lb") and 0 or 1)
end


-- Route --------------------------------------------------------------------------------------------

--- The points of a route with their legs: a list of { point =, before =, after = }; before is the leg to the
-- point, after the leg from it, nil at the ends. Takes fplan or one of fplan.alt.
function flight.points(route)
   local points = route
   if #route == 0 then
      -- an alternate without a route: a direct leg from the destination
      points = { fplan[#fplan], route }
   end
   local result = {}
   for i, point in ipairs(points) do
      result[i] = { point = point, before = i > 1 and points[i - 1] or nil, after = i < #points and point or nil }
   end
   if #route == 0 then
      result[1].after = route
      result[2].before = route
   end
   return result
end

-- The points that the route only has because a climb or descent begins or ends there: top of climb (TOC) and of descent
-- (TOD), bottom of climb (BOC) and of descent (BOD). Their names in the data are only positions.
local function profile_name(point)
   if point.type ~= "SYNTHETIC" then return nil end
   return point.climb == "end" and "TOC" or point.descent == "begin" and "TOD" or point.climb == "begin" and "BOC" or point.descent == "end" and "BOD" or nil
end

--- Name of a point: identifier and name of an aerodrome or navaid, name of a waypoint, TOC or TOD, or the position.
function flight.point_name(point)
   if profile_name(point) then
      return layout.bold(profile_name(point))
   elseif present(point.icao) then
      return layout.join(layout.bold(point.icao), point.name ~= point.icao and point.name or nil)
   elseif present(point.name) then
      return layout.bold(point.name)
   end
   return layout.join(point.latstr, point.lonstr)
end

local function short_name(point)
   return profile_name(point) or present(point.icao) and point.icao or present(point.ident) and point.ident or present(point.name) and point.name or nil
end

--- Airway or procedure of a leg, or "DCT".
function flight.leg_name(leg)
   return layout.join(present(leg.pathname) and leg.pathname or "DCT", leg.staystr and "STAY " .. leg.staystr or nil)
end

--- The columns that navlog() knows. value(point, leg) gives the value; leg is nil where there is none.
flight.columns = {
   waypoint = { title = "Waypoint", flex = 1, min = 2.6, wrap = true, value = function(point)
      return layout.join(flight.point_name(point), present(point.freqstr) and layout.small(point.freqstr) or nil)
   end },
   ident = { title = "Point", value = function(point) return short_name(point) and layout.bold(short_name(point)) or { point.latstr, point.lonstr } end },
   route = { title = "Route", wrap = true, max = 2.4, value = function(_, leg) return leg and flight.leg_name(leg) end },
   position = { title = "Position", value = function(point) return { point.latstr, point.lonstr } end },
   frequency = { title = "Freq", align = "r", value = function(point) return point.freqstr end },
   level = { title = "Level", align = "r", value = function(point) return point.altstr end },
   msa = { title = "MSA", align = "r", value = function(_, leg) return leg and layout.number(leg.msa) end },
   terrain = { title = "Terrain", align = "r", value = function(_, leg) return leg and layout.number(leg.terrain) end },
   tt = { title = "TT", align = "r", value = function(_, leg) return leg and leg.ttstr end },
   th = { title = "TH", align = "r", value = function(_, leg) return leg and leg.thstr end },
   mt = { title = "MT", align = "r", value = function(_, leg) return leg and leg.mtstr end },
   mh = { title = "MH", align = "r", value = function(_, leg) return leg and leg.mhstr end },
   dist = { title = "Dist", align = "r", value = function(_, leg) return leg and leg.diststr end },
   distflown = { title = "Flown", align = "r", value = function(point) return point.cumdiststr end },
   distleft = { title = "To go", align = "r", value = function(point) return point.remdiststr end },
   wind = { title = "Wind", align = "r", value = function(point)
      return point.winddir and point.windspeed and layout.direction(point.winddir) .. "/" .. layout.number(point.windspeed)
   end },
   oat = { title = "OAT", align = "r", value = function(point) return layout.number(point.oat) end },
   isa = { title = "ISA", align = "r", value = function(point) return point.isaoffs and string.format("%+d", math.floor(point.isaoffs + 0.5)) end },
   qff = { title = "QFF", align = "r", value = function(point) return point.qffstr end },
   tas = { title = "TAS", align = "r", value = function(_, leg) return leg and leg.tasstr end },
   gs = { title = "GS", align = "r", value = function(_, leg) return leg and leg.gsstr end },
   power = { title = "Power", align = "r", value = function(_, leg)
      if not leg then return nil end
      return present(leg.rpmstr) and leg.rpmstr .. (present(leg.mpstr) and "/" .. leg.mpstr or "") or present(leg.bhpstr) and layout.number(leg.bhp) .. " hp"
   end },
   ete = { title = "ETE", align = "r", value = function(_, leg) return leg and leg.pathtimestr end },
   flown = { title = "Time", align = "r", value = function(point) return point.flighttimestr end },
   eta = { title = "ETA", align = "r", value = function(point) return layout.clock(point.time) end },
   ata = { title = "ATA", min = 1.1, value = function() end },
   legfuel = { title = "Fuel", align = "r", value = function(_, leg) return leg and leg.pathfuelstr end },
   fuelused = { title = "Used", align = "r", value = function(point) return point.fuelstr end },
   fuelneeded = { title = "Req", align = "r", value = function(point) return point.remfuelstr end },
   fob = { title = "FOB", align = "r", value = function(point)
      return point.totremfuel and point.totremfuel < 0 and layout.alert(point.totremfuelstr) or point.totremfuelstr
   end },
   fobactual = { title = "Actual", min = 1.1, value = function() end },
}

--- Table of the points of a route. All settings are optional:
--   route     fplan (default) or one of fplan.alt
--   columns   list of names from flight.columns, and of your own columns as in layout.table() with a function
--             value(point, leg)
--   leg       "to" (default): a row has the leg to its point; "from": the leg from its point
--   and the settings of layout.table(): size, grid, zebra, height, padding
function flight.navlog(settings)
   settings = settings or {}
   local columns, rows = {}, {}
   for i, column in ipairs(settings.columns or { "waypoint", "route", "level", "mt", "mh", "dist", "wind", "tas", "gs", "ete", "eta", "ata", "legfuel", "fob", "fobactual" }) do
      columns[i] = type(column) == "table" and column or flight.columns[column] or error("navlog() has no column " .. tostring(column), 2)
   end
   for i, item in ipairs(flight.points(settings.route or fplan)) do
      rows[i] = {}
      for k, column in ipairs(columns) do
         rows[i][k] = column.value(item.point, settings.leg == "from" and item.after or settings.leg ~= "from" and item.before or nil) or false
      end
   end
   layout.table({
      name = "navlog", columns = columns, rows = rows, size = settings.size, grid = settings.grid, zebra = settings.zebra,
      height = settings.height, padding = settings.padding, full = true
   })
end

--- A section with a navlog for each alternate; settings as for navlog().
function flight.alternates(settings)
   for _, alternate in ipairs(fplan.alt) do
      layout.section(layout.join("Alternate", flight.point_name(alternate), layout.small(layout.join(alternate.cruisealtstr,
         layout.duration(alternate.enrtime or alternate.pathtime), layout.number(alternate.totdist or alternate.dist), "NM"))))
      local own = { route = alternate }
      for name, value in pairs(settings or {}) do
         own[name] = value
      end
      flight.navlog(own)
   end
end


-- Overview -----------------------------------------------------------------------------------------

--- What is wrong with the flight: a list of texts for layout.alerts(). It is empty if the plan has no such problem.
function flight.warnings()
   local result = {}
   if fuelplan and fuelplan.blockfuel and fuelplan.requiredfuel and fuelplan.blockfuel < fuelplan.requiredfuel - 0.05 then
      local unit = massbalance and massbalance.fuelunit or fplan.fuelunit
      result[#result + 1] = "Fuel on board is " .. fuel_text(fuelplan.requiredfuel - fuelplan.blockfuel, unit) .. " " .. unit .. " less than required"
   end
   for _, check in ipairs({ { "overmass", "Above the maximum mass: " }, { "outsideenv", "Outside the envelope: " } }) do
      local states = {}
      for _, state in ipairs(massbalance and massbalance.masses or {}) do
         if state[check[1]] then states[#states + 1] = state.name end
      end
      if #states > 0 then
         result[#result + 1] = check[2] .. table.concat(states, ", ")
      end
   end
   return result
end

--- Heading with the route, aircraft and date.
function flight.heading()
   layout.heading(layout.latex(layout.code(short_name(fplan[1])) .. " $\\rightarrow$ " .. layout.code(short_name(fplan[#fplan]))),
      layout.join(aircraftid or aircraft.callsign, layout.date(fplan[1].time)))
end

--- The most important facts of the flight in a grid. more: further facts; settings: both as for layout.facts().
function flight.summary(more, settings)
   local first, last = fplan[1], fplan[#fplan]
   local level, alternates = first, {}
   for _, point in ipairs(fplan) do
      if point.alt and level.alt and point.alt > level.alt then level = point end
   end
   for i, alternate in ipairs(fplan.alt) do
      alternates[i] = short_name(alternate)
   end
   local weather = present(gfs.minreftimestr) and "GFS " .. gfs.minreftimestr:sub(1, 10) .. " " .. gfs.minreftimestr:sub(12, 13) .. "Z" or nil
   local facts = {
      { "From", flight.point_name(first), span = 2 }, { "To", flight.point_name(last), span = 2 },
      { "Off block", first.time and layout.clock(first.time - (fplan.taxitime or 0)) .. "Z" }, { "Take-off", first.time and layout.clock(first.time) .. "Z" },
      { "Landing", last.time and layout.clock(last.time) .. "Z" }, { "Flight time", layout.duration(fplan.enrtime) },
      { "Distance", fplan.totdist and layout.number(fplan.totdist) .. " NM" }, { "Highest level", level.altstr },
      { "Alternates", #alternates > 0 and table.concat(alternates, ", ") or "none" },
      { "Fuel at take-off", fplan.tofuel and fuel_text(fplan.tofuel, fplan.fuelunit) .. " " .. fplan.fuelunit },
      { "Aircraft", layout.join(aircraft.callsign, aircraft.icaotype) }, { "Pilot", picname }, { "Weather", weather, span = 2 },
   }
   for _, fact in ipairs(more or {}) do
      facts[#facts + 1] = fact
   end
   layout.facts(facts, settings)
end

--- The best frequency of a service, or nil if it is not known: flight.frequency(fplan[1], "atis") gives "123.125".
-- service: "tower", "atis" or "afis"
function flight.frequency(aerodrome, service)
   for _, entry in ipairs(frequencies[aerodrome.icao] or {}) do
      if entry.service == service then return entry.freqstr end
   end
end

--- Table with the tower, ATIS and AFIS frequencies of departure, destination and alternates; settings as for
-- layout.table(). A cell is empty if the frequency is not known. Prints nothing if none is known.
function flight.frequencies(settings)
   local services, rows, seen = {}, {}, {}
   local aerodromes = { fplan[1], fplan[#fplan], table.unpack(fplan.alt) }
   for _, service in ipairs({ { "tower", "Tower" }, { "atis", "ATIS" }, { "afis", "AFIS" } }) do
      for _, aerodrome in ipairs(aerodromes) do
         if flight.frequency(aerodrome, service[1]) then
            services[#services + 1] = service
            break
         end
      end
   end
   if #services == 0 then return end
   local columns = { { title = "Aerodrome", flex = 1, wrap = true } }
   for i, service in ipairs(services) do
      columns[i + 1] = { title = service[2], flex = 1, wrap = true }
   end
   for _, aerodrome in ipairs(aerodromes) do
      if not seen[aerodrome.icao] then
         seen[aerodrome.icao] = true
         local row = { flight.point_name(aerodrome) }
         for i, service in ipairs(services) do
            local found = {}
            for _, entry in ipairs(frequencies[aerodrome.icao] or {}) do
               if entry.service == service[1] then found[#found + 1] = entry.freqstr end
            end
            row[i + 1] = table.concat(found, ", ")
         end
         rows[#rows + 1] = row
      end
   end
   layout.section("Frequencies")
   local own = { name = "frequencies", columns = columns, rows = rows }
   for name, value in pairs(settings or {}) do
      own[name] = value
   end
   layout.table(own)
end

--- The ATC flight plan message.
function flight.atc_flightplan()
   if present(atcfpl) then
      layout.section("ATC flight plan")
      layout.text(atcfpl, { size = "footnotesize", mono = true })
   end
end


-- Fuel ---------------------------------------------------------------------------------------------

--- Table with the fuel plan. autorouter then leaves out its own fuel plan. Without a fuel plan in the data, it has
-- the fuel at take-off, for the flight and at landing.
function flight.fuel(settings)
   settings = settings or {}
   local unit = fuelplan and massbalance and massbalance.fuelunit or fplan.fuelunit
   local rows = {}
   local function row(label, fuel, seconds, sum)
      if fuel ~= nil then
         rows[#rows + 1] = { label, fuel_text(fuel, unit), seconds and seconds > 0 and layout.duration(seconds) or false, bold = sum, line = sum }
      end
   end
   if fuelplan then
      texline("\\global\\needsfuelplanfalse")
      local alternate = fuelplan[fuelplan.alternateindex or 0]
      row("Taxi", fuelplan.taxifuel, fuelplan.taxitime)
      row("Trip", fuelplan.tripfuel, fplan.enrtime)
      row("Contingency" .. (fuelplan.contingencypercent and " " .. layout.number(fuelplan.contingencypercent) .. " %" or ""), fuelplan.contingencyfuel, fuelplan.contingencytime)
      row("Alternate " .. (fuelplan.alternateident or ""), fuelplan.alternatefuel, alternate and alternate.alternatetime)
      row("Final reserve", fuelplan.finalreservefuel, fuelplan.finalreservetime)
      row("Required", fuelplan.requiredfuel, nil, true)
      if fuelplan.blockfuel and fuelplan.requiredfuel then
         local extra = fuelplan.blockfuel - fuelplan.requiredfuel
         row("Extra", extra)
         if extra < -0.05 then
            rows[#rows] = { layout.alert("Missing"), layout.alert(fuel_text(-extra, unit)), false }
         end
      end
      row("Block fuel", fuelplan.blockfuel, nil, true)
   else
      local last = fplan[#fplan]
      row("At take-off", fplan.tofuel)
      row("Trip", last.fuel, fplan.enrtime)
      row("At landing", last.totremfuel, nil, true)
   end
   layout.section("Fuel")
   layout.table({
      name = "fuel", size = settings.size, rows = rows, zebra = false,
      columns = { { title = fplan.fuelname, flex = 1, wrap = true }, { title = unit, align = "r", min = 1.2 }, { title = "Time", align = "r", min = 1.2 } }
   })
end


-- Mass and balance ---------------------------------------------------------------------------------
-- autorouter leaves out its own mass and balance if one of these is printed. They print nothing if the data has none.

local function has_massbalance()
   if massbalance == nil then return false end
   texline("\\global\\needsmassbalancefalse")
   return true
end

--- Table with what is loaded where.
function flight.loading(settings)
   if not has_massbalance() then return end
   local rows, mass, moment = {}, 0, 0
   for i, station in ipairs(massbalance.stations) do
      mass, moment = mass + (station.mass or 0), moment + (station.moment or 0)
      -- half a unit more can come from the conversion of the fuel
      local over = station.mass and station.massmax and station.mass > station.massmax + 0.5
      rows[i] = {
         layout.join(station.name, station.massraw and station.unit ~= massbalance.massunit and layout.small(layout.number(station.massraw, 1) .. " " .. station.unit) or nil),
         over and layout.alert(layout.number(station.mass)) or layout.number(station.mass), layout.number(station.arm, 2), layout.number(station.moment)
      }
   end
   rows[#rows + 1] = { "Total", layout.number(mass), mass > 0 and layout.number(moment / mass, 2) or false, layout.number(moment), bold = true, line = true }
   layout.section("Loading")
   layout.table({
      name = "loading", size = settings and settings.size, rows = rows, zebra = false,
      columns = { { title = "Station", flex = 1, wrap = true }, { title = massbalance.massunit, align = "r" }, { title = "Arm", align = "r" }, { title = "Moment", align = "r" } }
   })
end

--- Table with the masses of the flight and their limits.
function flight.masses(settings)
   if not has_massbalance() then return end
   local rows = {}
   for i, state in ipairs(massbalance.masses) do
      local result = state.overmass and layout.alert("OVER") or state.outsideenv and layout.alert("OUTSIDE") or "ok"
      rows[#massbalance.masses + 1 - i] = { state.name, layout.number(state.mass), layout.number(state.masslim), layout.number(state.arm, 2), result }
   end
   layout.section("Mass and balance")
   layout.table({
      name = "masses", size = settings and settings.size, rows = rows, zebra = false,
      columns = { { title = massbalance.massunit, flex = 1, wrap = true }, { title = "Mass", align = "r" }, { title = "Max", align = "r" }, { title = "Arm", align = "r" }, { title = "Check", align = "r" } }
   })
end

--- Chart with the envelopes and how the mass changes during the flight. height in cm.
function flight.envelope(height)
   if not has_massbalance() then return end
   local envelopes = massbalance.envelopes
   local arms, masses = { envelopes.arms[1], envelopes.arms[2] }, { envelopes.masses[1], envelopes.masses[2] }
   local series, labels, states = {}, {}, {}
   for i, envelope in ipairs(envelopes) do
      local points = {}
      for k, corner in ipairs(envelope) do
         points[k] = { corner[2], corner[1] }
      end
      series[i] = { points = points, closed = true, fill = "head", colour = "grey", width = 0.8 }
   end
   for i, state in ipairs(massbalance.masses) do
      arms = { math.min(arms[1], state.arm), math.max(arms[2], state.arm) }
      masses = { math.min(masses[1], state.mass), math.max(masses[2], state.mass) }
      states[i] = { state.arm, state.mass }
      -- on different sides, as the points can be close together
      local label = ({ ["Zero Fuel"] = { "ZFM", "west" }, Landing = { "LM", "east" }, ["Take Off"] = { "TOM", "south" } })[state.name]
      if label then
         labels[#labels + 1] = { state.arm, state.mass, (state.overmass or state.outsideenv) and layout.alert(label[1]) or layout.bold(label[1]), anchor = label[2] }
      end
   end
   for _, line in ipairs(massbalance.graphs) do
      local points = {}
      for i, point in ipairs(line) do
         points[i] = { point[2], point[1] }
      end
      series[#series + 1] = { points = points, width = 1.2 }
   end
   series[#series + 1] = { points = states, width = 0, dots = true }
   local space = { (arms[2] - arms[1]) * 0.12, (masses[2] - masses[1]) * 0.08 }
   layout.chart({
      height = height or 5, series = series, labels = labels,
      x = { min = arms[1] - space[1], max = arms[2] + space[1], title = "Arm", ticks = 5 },
      y = { min = masses[1] - space[2], max = masses[2] + space[2], title = "Mass (" .. massbalance.massunit .. ")" }
   })
end


-- Profile ------------------------------------------------------------------------------------------

--- Chart with altitude, terrain and minimum safe altitude along the route. height in cm.
function flight.profile(height)
   local altitude, terrain, msa, labels = {}, {}, {}, {}
   local total, top = fplan[#fplan].cumdist, 0
   if not total or total <= 0 then return end
   for i, point in ipairs(fplan) do
      altitude[i] = { point.cumdist, point.alt }
      top = math.max(top, point.alt, i < #fplan and point.msa or 0)
      if i < #fplan then
         local finish = fplan[i + 1].cumdist
         if point.terrain then
            terrain[#terrain + 1] = { point.cumdist, point.terrain }
            terrain[#terrain + 1] = { finish, point.terrain }
         end
         if point.msa then
            msa[#msa + 1] = { point.cumdist, point.msa }
            msa[#msa + 1] = { finish, point.msa }
         end
      end
   end
   top = top * 1.45
   -- as many names as there is room for, always the first and the last
   local last = -math.huge
   for i, point in ipairs(fplan) do
      local place = point.cumdist / total
      if short_name(point) and (i == #fplan or i == 1 or (place - last > 0.028 and 1 - place > 0.028)) then
         labels[#labels + 1] = { point.cumdist, point.alt, layout.latex("\\tiny\\strut " .. layout.code(short_name(point):sub(1, 10))), rotate = 90,
            anchor = i == 1 and "north west" or i == #fplan and "south west" or "west" }
         last = place
      end
   end
   layout.section("Altitude profile", (height or 4) + 2.5)
   layout.chart({
      height = height or 4, labels = labels,
      series = { { points = terrain, fill = "terrain", width = 0 }, { points = msa, dashed = true, colour = "grey", width = 0.6 }, { points = altitude, dots = true } },
      x = { min = 0, max = total, title = #msa > 0 and "NM   (dashed: minimum safe altitude, shaded: terrain)" or "NM" },
      y = { min = 0, max = top, title = "ft" }
   })
end

return flight
