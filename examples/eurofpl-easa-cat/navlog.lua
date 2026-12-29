-- navlog.lua: the route and the routes to the alternates
local layout = plog_include("blocks/layout.lua")
local flight = plog_include("blocks/flight.lua")
local form = plog_include("form.lua")

local ROW, HALF, GAP = 120, 60, 4 -- a point with its two lines
local X = { name = 0, level = 235, msa = 334, course = 532, speed = 631, wind = 730, dist = 831, ete = 927, eto = 1026, rto = 1125, fuel = 1224, min = 1323, remarks = 1422, stop = 1839 }
local ORDER = { "name", "level", "msa", "course", "speed", "wind", "dist", "ete", "eto", "rto", "fuel", "min", "remarks", "stop" }
local WIDTH = {}
for i = 1, #ORDER - 1 do
   WIDTH[ORDER[i]] = X[ORDER[i + 1]] - X[ORDER[i]] - GAP
end

local MORSE = {
   A = ".-", B = "-...", C = "-.-.", D = "-..", E = ".", F = "..-.", G = "--.", H = "....", I = "..", J = ".---", K = "-.-", L = ".-..", M = "--",
   N = "-.", O = "---", P = ".--.", Q = "--.-", R = ".-.", S = "...", T = "-", U = "..-", V = "...-", W = ".--", X = "-..-", Y = "-.--", Z = "--.."
}

local function rounded(value) return value and math.floor(value + 0.5) end


-- What the cells show ------------------------------------------------------------------------------

-- where a climb or descent begins or ends; the route has points of its own for them if there is no other
local function profile_name(point)
   if point.type == "ARPT" then return nil end
   return point.climb == "end" and "TOC" or point.descent == "begin" and "TOD" or point.climb == "begin" and "BOC" or point.descent == "end" and "BOD" or nil
end

-- level at the point, and whether the aircraft climbs or descends there
local function level(point)
   if point.type == "ARPT" then
      return { form.quantity(rounded(point.alt)) }
   elseif not point.alt then
      return {}
   end
   local height, sign = point.alt, ""
   if point.climb == "continue" or point.descent == "continue" then
      sign = point.climb == "continue" and "+" or "-"
      -- alt is the filed level, ta the true altitude that the aircraft reaches
      if point.ta then
         height = point.altstd and (point.truealt or 0) > 0 and point.ta * point.alt / point.truealt or point.ta
      end
   end
   local letter = point.altstd and "F" or "A"
   return { sign == "" and (point.altstd and "FL" or "ALT") or letter .. sign, string.format("%03d", rounded(height / 100)) }
end

local function wind(point)
   return point.winddir and point.windspeed and layout.direction(point.winddir) .. "@" .. layout.number(point.windspeed)
end

-- in level flight with the deviation from the standard atmosphere
local function temperature(point)
   if not point.oat then return nil end
   local cruise = point.type ~= "ARPT" and point.climb ~= "continue" and point.descent ~= "continue" and point.descent ~= "begin"
   return cruise and point.isaoffs and string.format("%s°/%+d", layout.number(point.oat), rounded(point.isaoffs)) or layout.number(point.oat) .. "°C"
end

-- fuel that has to be left at the point to arrive with all reserves: the fuel to the end of the route and everything
-- in the required fuel besides taxi and trip fuel; on the way to an alternate without the alternate fuel
local function minimum_fuel(point, to_alternate)
   if not (fuelplan and point.remfuel and fuelplan.requiredfuel and fuelplan.tripfuel) or massbalance and massbalance.fuelunit ~= fplan.fuelunit then return nil end
   return point.remfuel + fuelplan.requiredfuel - (fuelplan.taxifuel or 0) - fuelplan.tripfuel - (to_alternate and fuelplan.alternatefuel or 0)
end


-- Rows ---------------------------------------------------------------------------------------------

local function put(column, y, height, value, settings)
   form.cell(X[column], y, WIDTH[column], height, value, settings)
end

local function name_cells(point, y, height)
   local mark = profile_name(point)
   local synthetic = point.type == "SYNTHETIC"
   local lat, lon = form.position(point)
   local name = synthetic and mark or point.ident ~= "" and point.ident or point.name
   local navaid = point.freq and point.freq > 0 and not synthetic
   put("name", y, height, nil, { fill = synthetic and form.DARK }) -- points of the climb and descent that are no waypoints
   if name and utf8.len(name) > 16 then
      -- two small lines; the position below is what counts
      if utf8.len(name) > 36 then
         name = name:sub(1, utf8.offset(name, 34) - 1) .. "..."
      end
      form.text(0, y - 2, WIDTH.name + 4, 50, name, { size = 4.6, wrap = true, top = true })
   else
      form.text(0, y + 8, navaid and 125 or WIDTH.name + 4, 36, name, { bold = true, size = 7.6 })
   end
   form.text(0, y + height - 64, 170, 30, lat, { size = 5.9 })
   form.text(0, y + height - 37, 170, 30, lon, { size = 5.9 })
   if navaid then
      local morse = {}
      for letter in point.ident:gmatch("%a") do
         morse[#morse + 1] = MORSE[letter:upper()]
      end
      form.text(108, y + 14, WIDTH.name - 104, 28, #morse > 0 and "(" .. table.concat(morse, " ") .. ")", { align = "r", size = 5 })
      form.text(130, y + height - 72, WIDTH.name - 126, 30, point.type, { align = "r", size = 5.9 })
      form.text(130, y + height - 41, WIDTH.name - 126, 30, layout.number(point.freq / (point.freq < 2e6 and 1e3 or 1e6), point.freq < 2e6 and 0 or 2), { align = "r", size = 5.9 })
   elseif point.type ~= "ARPT" and not synthetic and point.type then
      local short = ({ VFRREPPT = "VRP", FPLWPT = "WPT" })[point.type] or point.type
      form.text(150, y + height - 64, WIDTH.name - 146, 30, short, { align = "r", size = 5.9 })
   end
end

local function level_cell(point, y, height, fill)
   local lines = level(point)
   put("level", y, height, nil, { fill = fill })
   if #lines == 1 then
      form.text(X.level, y, WIDTH.level, height, lines[1], { align = "c" })
   else
      form.text(X.level, y + height / 2 - 32, WIDTH.level, 30, lines[1], { align = "c" })
      form.text(X.level, y + height / 2 - 2, WIDTH.level, 30, lines[2], { align = "c" })
   end
end

-- the first point of a route has the titles of the columns
local function first_row(point, y, distance)
   name_cells(point, y, 105)
   level_cell(point, y, 105, form.LIGHT)
   for _, column in ipairs({ { "msa", "MIN SAFE ALT", "MEA/MORA" }, { "course", "M.CRS", "M.HDG" }, { "speed", "TAS", "GS" }, { "dist", "DIST" }, { "ete", "ETE", "CUMM" },
      { "eto", "FTO", "ETO" }, { "rto", "RTO", "ATO" }, { "fuel", "FUEL" }, { "min", "MIN", "ACT" } }) do
      form.title(X[column[1]], y, WIDTH[column[1]], column[2])
      if column[3] then
         form.title(X[column[1]], y + 42, WIDTH[column[1]], column[3], 63)
      end
   end
   put("wind", y, 38, wind(point), { fill = form.LIGHT, align = "r" })
   put("wind", y + 42, 63, temperature(point), { bold = true, align = "r" })
   put("dist", y + 42, 63, layout.number(distance, 1), { bold = true, align = "r" })
   put("fuel", y + 42, 63, layout.number(point.totremfuel, 1), { bold = true, align = "r" })
   form.title(X.remarks, y, 95, "FREQ")
   form.title(X.remarks + 99, y, 95, "FL")
   form.title(X.remarks + 198, y, WIDTH.remarks - 198, "REMARKS")
   put("remarks", y + 42, 63)
end

local function row(point, leg, y, to_alternate)
   local height = ROW - GAP
   name_cells(point, y, height)
   level_cell(point, y, height, form.DARK)
   local minimum = minimum_fuel(point, to_alternate)
   local left = layout.number(point.totremfuel, 1)
   if point.totremfuel and point.totremfuel < (minimum or 0) - 0.05 then
      left = layout.alert(left)
   end
   for _, column in ipairs({
      { "msa", layout.number(leg.msa) }, { "course", layout.direction(leg.mt), layout.direction(leg.mh) }, { "speed", layout.number(leg.tas), layout.number(leg.gs) },
      { "wind", wind(point), temperature(point) }, { "dist", layout.number(leg.dist, 1), layout.number(point.remdist and math.max(0, point.remdist), 1) },
      { "ete", leg.pathtimestr, point.flighttimestr }, { "eto", point.time and layout.clock(point.time) .. "Z" }, { "rto" },
      { "fuel", layout.number(leg.pathfuel, 1), left }, { "min", layout.number(minimum, 1) }
   }) do
      put(column[1], y, HALF - GAP, column[2], { fill = form.LIGHT, align = "r" })
      put(column[1], y + HALF, HALF - GAP, column[3], { bold = true, align = "r" })
   end
   put("remarks", y, height)
   if point.type ~= "SYNTHETIC" then
      form.text(X.remarks, y + 18, 190, 38, profile_name(point))
   end
   if options.tropopause and point.tropopause then
      form.text(X.remarks + 200, y + 18, WIDTH.remarks - 204, 38, "TROP " .. string.format("%03d", rounded(point.tropopause / 100)), { align = "r" })
   end
   -- the average fuel flow; the times are in whole seconds, which is not enough for very short legs
   if options.fuel_flow and leg.pathfuel and leg.pathtime and leg.pathtime >= 30 then
      form.text(X.remarks + 200, y + 64, WIDTH.remarks - 204, 38, "FF " .. layout.number(leg.pathfuel / leg.pathtime * 3600, 1), { align = "r" })
   end
end


-- Boxes to write in --------------------------------------------------------------------------------

-- name and frequencies of a service, e.g. "TWR 118.805 120.030": the primary ones, or the first if none is marked as
-- primary; nil if the data has none, which doesn't mean that there is no such service
local function radio(aerodrome, service, name)
   local first, primary = nil, {}
   for _, entry in ipairs(frequencies[aerodrome.icao] or {}) do
      if entry.service == service then
         first = first or entry.freqstr
         if entry.rank == "primary" then primary[#primary + 1] = entry.freqstr end
      end
   end
   return first and name .. " " .. (#primary > 0 and table.concat(primary, " ") or first)
end

local RUNWAY_HEIGHT = 162
local function runway_data(y, aerodrome, titles)
   for _, title in ipairs(titles) do
      form.title(title[2], y, title[3], title[1])
      form.cell(title[2], y + 42, title[3], 56)
      form.cell(title[2], y + 102, title[3], 56)
   end
   form.box(1125, y, form.WIDTH - 1125, 158, radio(aerodrome, "atis", "ATIS") or "ATIS")
   local others = {}
   others[1] = radio(aerodrome, "afis", "AFIS")
   others[#others + 1] = radio(aerodrome, "tower", "TWR")
   form.text(1405, y + 6, form.WIDTH - 1405, 30, table.concat(others, "  "), { bold = true, size = 7.2, top = true, align = "r" })
   texline(string.format("\\draw[densely dotted,line width=0.8pt] (1138,%d) rectangle (1202,%d);", -y - 80, -y - 144))
end
local function takeoff_data(y)
   runway_data(y, fplan[1], { { "T/O DATA", 0, 231 }, { "V1", 235, 95 }, { "VR", 334, 95 }, { "V2", 433, 94 }, { "RWY", 532, 95 }, { "VREF WT", 631, 197 }, { "FAN", 831, 92 }, { "QNH", 927, 95 }, { "TEMP", 1026, 95 } })
end
local function landing_data(y, aerodrome)
   runway_data(y, aerodrome, { { "LAND DATA", 0, 231 }, { "MIN", 235, 95 }, { "VIS", 334, 95 }, { "CEIL", 433, 94 }, { "RWY", 532, 95 }, { "VREF WT", 631, 197 }, { "QNH", 831, 191 }, { "TEMP", 1026, 95 } })
end

-- altimeter readings
local function rvsm_line(y, title)
   form.cell(0, y, 231, 56, title, { bold = true, size = 7.4 })
   form.cell(235, y, 392, 56, "TM")
   form.cell(631, y, 392, 56, "A1")
   form.cell(1027, y, 391, 56, "A2")
   form.cell(1422, y, 413, 56, "SB")
end


-- Panels -------------------------------------------------------------------------------------------

-- print the parts { height, draw(y) } on as many panels as they need
local function print_parts(parts)
   local page, height, first = {}, 0, true
   local function flush()
      local content = page
      form.panel(function()
         local y = 0
         for _, part in ipairs(content) do
            part[2](y)
            y = y + part[1]
         end
      end, { times = first and parts.times })
      page, height, first = {}, 0, false
   end
   for _, part in ipairs(parts) do
      if #page > 0 and height + part[1] > form.HEIGHT then flush() end
      page[#page + 1] = part
      height = height + part[1]
   end
   flush()
end

-- several legs as one; what is not known of all of them is left out
local function join_legs(legs, from, to)
   if #legs == 1 then return legs[1] end
   local function combine(field, with)
      local result
      for i, leg in ipairs(legs) do
         if leg[field] == nil then return nil end
         result = i == 1 and leg[field] or with(result, leg[field])
      end
      return result
   end
   local function sum(a, b) return a + b end
   local joined = { mt = legs[1].mt, mh = legs[1].mh, msa = combine("msa", math.max) }
   for _, field in ipairs({ "dist", "pathtime", "pathfuel" }) do
      joined[field] = combine(field, sum)
   end
   if (joined.pathtime or 0) > 0 then
      joined.gs = joined.dist and joined.dist / joined.pathtime * 3600
      local way = 0
      for _, leg in ipairs(legs) do
         way = way and leg.tas and way + leg.tas * leg.pathtime
      end
      joined.tas = way and way / joined.pathtime
   end
   if from.flighttime and to.flighttime then
      -- the difference of the printed times
      joined.pathtimestr = layout.duration(((to.flighttime + 30) // 60 - (from.flighttime + 30) // 60) * 60)
   end
   return joined
end

-- the points to print, each with the leg before it
local function shown_points(route)
   local points = flight.points(route)
   if options.points ~= "turns" then return points end
   local shown, legs = {}, {}
   for i, item in ipairs(points) do
      local point = item.point
      legs[#legs + 1] = item.before
      if i == 1 or i == #points or point.turnpt ~= false or point.type == "SYNTHETIC" or point.stay or profile_name(point) then
         shown[#shown + 1] = { point = point, before = i > 1 and join_legs(legs, shown[#shown].point, point) or nil }
         legs = {}
      end
   end
   return shown
end

local function add_points(parts, route, to_alternate, rvsm)
   local points = shown_points(route)
   for i, item in ipairs(points) do
      local point, last = item.point, i == #points
      -- the altimeters are checked when the aircraft reaches the first level with reduced separation
      local check = rvsm and i > 1 and point.type ~= "ARPT" and point.altstd and point.alt >= 29000 and point.climb ~= "continue"
      if check then rvsm = false end
      parts[#parts + 1] = { (i == 1 and 109 or ROW) + (check and HALF or 0) + (last and RUNWAY_HEIGHT or 0), function(y)
         if check then
            rvsm_line(y, "RVSM CHK")
            y = y + HALF
         end
         if i == 1 then
            first_row(point, y, route.totdist or route.dist)
         else
            row(point, item.before, y, to_alternate)
         end
         if last then landing_data(y + ROW, to_alternate and route or point) end
      end }
   end
end

local rvsm = false
for _, point in ipairs(fplan) do
   rvsm = rvsm or point.altstd and point.alt and point.alt >= 29000 and point.alt <= 41000
end

local routing = form.routing()
-- at least 52 letters fit into a line
local routing_height = math.max(127, 55 + 29 * math.ceil(utf8.len(routing) / 52))
local parts = { times = true }
parts[1] = { routing_height + 4, function(y)
   form.box(0, y, 923, routing_height, "ROUTING", routing)
   form.box(927, y, form.WIDTH - 927, routing_height, "CLEARANCE")
end }
parts[2] = { RUNWAY_HEIGHT, takeoff_data }
if rvsm then
   parts[3] = { HALF, function(y) rvsm_line(y, "RVSM GND") end }
end
add_points(parts, fplan, false, rvsm)
print_parts(parts)

for _, alternate in ipairs(fplan.alt) do
   parts = { { 42, function(y) form.title(0, y, form.WIDTH, "ALTERNATE " .. alternate.ident) end } }
   add_points(parts, alternate, true, false)
   print_parts(parts)
end
