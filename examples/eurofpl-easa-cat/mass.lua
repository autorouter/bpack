-- mass.lua: load manifest with the loading, the masses, the envelope and boxes for the performance
local layout = plog_include("blocks/layout.lua")
local form = plog_include("form.lua")

if not (massbalance and options.load_manifest) then return end
texline("\\global\\needsmassbalancefalse") -- autorouter leaves out its own

local unit = massbalance.massunit
local states = {}
for _, state in ipairs(massbalance.masses) do
   states[state.name] = state
end
local zero, ramp, takeoff, landing = states["Zero Fuel"], states["Ramp"], states["Take Off"], states["Landing"]

-- the aircraft without load and fuel
local empty = { mass = 0, moment = 0 }
for _, station in ipairs(massbalance.stations) do
   if station.fixed then
      empty.mass = empty.mass + station.mass
      empty.moment = empty.moment + station.moment
   end
end
if empty.mass > 0 then
   empty.arm = empty.moment / empty.mass
else
   empty = nil
end


-- Loading and masses -------------------------------------------------------------------------------

-- position and width of the columns, the last one for last minute changes
local X = options.lmc and { { 0, 235 }, { 239, 143 }, { 386, 144 }, { 534, 150 }, { 688, 154 }, { 846, 151 } }
   or { { 0, 279 }, { 283, 169 }, { 456, 171 }, { 631, 178 }, { 813, 184 } }
local function cells(y, height, values, settings)
   for i, column in ipairs(X) do
      if values[i] ~= nil then
         local blank = values[i] == false or i == 6
         form.cell(column[1], y, column[2], height, not blank and values[i] or nil, { align = "r", fill = settings.fill and i < 6 and form.LIGHT or nil })
      end
   end
end

local function loading()
   -- less high rows if there are many stations
   local step = math.min(62, (form.FULL_HEIGHT - 150) / (#massbalance.stations + 8))
   local height = step - 4
   local y = 84
   form.title(0, 0, 997, "STATIONS")
   local arm = massbalance.armunit
   local titles = { "NAME", "ARM (" .. arm .. ")", "LOAD (" .. unit .. ")", "LIMIT (" .. unit .. ")",
      "MOM (" .. arm .. "-" .. unit .. ")", "LMC" }
   for i, column in ipairs(X) do
      form.title(column[1], 42, column[2], titles[i])
   end
   for _, station in ipairs(massbalance.stations) do
      local load = form.quantity(station.mass)
      local limit = not station.fixed and station.massmax or nil
      -- half a unit more can come from the conversion of the fuel
      if limit and station.mass and station.mass > limit + 0.5 then
         load = layout.alert(load)
      end
      cells(y, height, { station.name, layout.number(station.arm, 2) or false, load or false, form.quantity(limit) or false, form.quantity(station.moment) or false, false }, { fill = station.fixed })
      y = y + step
   end
   form.title(0, y, 997, "TOTALS")
   y = y + 42
   local function state(name, values, limit)
      if values then
         local mass = form.quantity(values.mass)
         cells(y, height, { name, (values.outsideenv and layout.alert or tostring)(layout.number(values.arm, 2)), values.overmass and layout.alert(mass) or mass,
            limit and form.quantity(limit), form.quantity(values.moment), false }, { fill = true })
         y = y + step
      end
   end
   local function difference(name, from, to)
      if from and to then
         cells(y, height, { name, nil, form.quantity(from.mass - to.mass), nil, nil, false }, {})
         y = y + step
      end
   end
   state("DRY OP (DOW)", empty)
   state("ZERO FUEL (ZFW)", zero, zero and zero.masslim)
   state("RAMP (RW)", ramp, ramp and ramp.masslim)
   difference("TAXI", ramp, takeoff)
   state("T/O (TOW)", takeoff, takeoff and takeoff.masslim)
   difference("T/O FUEL", takeoff, zero)
   difference("TRIP", takeoff, landing)
   state("LAND (LW)", landing, landing and landing.masslim)
end


-- Envelope -----------------------------------------------------------------------------------------

-- the round step that gives about count lines
local function grid(low, high, count)
   local step = (high - low) / count
   local power = 10 ^ math.floor(math.log(step, 10))
   for _, factor in ipairs({ 1, 2, 5, 10 }) do
      if factor * power >= step then return factor * power end
   end
end

local LEFT, RIGHT = 1020, form.WIDTH
local function envelope(top, height)
   local envelopes = massbalance.envelopes
   local points = { { "DOW", empty }, { "ZFW", zero }, { "TOW", takeoff }, { "LW", landing } }
   local arms, masses = { envelopes.arms[1], envelopes.arms[2] }, { envelopes.masses[1], envelopes.masses[2] }
   for _, point in ipairs(points) do
      if point[2] then
         arms = { math.min(arms[1], point[2].arm), math.max(arms[2], point[2].arm) }
         masses = { math.min(masses[1], point[2].mass), math.max(masses[2], point[2].mass) }
      end
   end
   local across, up = arms[2] - arms[1], masses[2] - masses[1]
   arms = { arms[1] - 0.22 * across, arms[2] + 0.22 * across }
   masses = { masses[1] - 0.16 * up, masses[2] + 0.14 * up }
   local function at(mass, arm)
      return LEFT + (arm - arms[1]) / (arms[2] - arms[1]) * (RIGHT - LEFT), -top - height + (mass - masses[1]) / (masses[2] - masses[1]) * height
   end

   form.cell(LEFT, top, RIGHT - LEFT, height)
   texline(string.format("\\begin{scope}\\clip (%d,%d) rectangle (%d,%d);", LEFT, -top, RIGHT, -top - height))
   local step = grid(arms[1], arms[2], 8)
   local digits = math.max(0, -math.floor(math.log(step, 10) + 1e-6))
   for i = math.ceil(arms[1] / step), math.floor(arms[2] / step) do
      local x = at(masses[1], i * step)
      texline(string.format("\\draw[black!25,line width=0.6pt] (%.1f,%d) -- (%.1f,%d);", x, -top, x, -top - height))
      if x > LEFT + 90 and x < RIGHT - 35 then
         texline(string.format("\\node[font=\\fontsize{5}{6}\\selectfont\\bfseries,text=euroblue,fill=white,inner sep=1pt] at (%.1f,%d) {%s};", x, -top - height + 22, layout.number(i * step, digits)))
      end
   end
   step = grid(masses[1], masses[2], 9)
   for i = math.ceil(masses[1] / step), math.floor(masses[2] / step) do
      local _, y = at(i * step, arms[1])
      texline(string.format("\\draw[black!25,line width=0.6pt] (%d,%.1f) -- (%d,%.1f);", LEFT, y, RIGHT, y))
      if y > -top - height + 45 and y < -top - 15 then
         texline(string.format("\\node[anchor=west,font=\\fontsize{5}{6}\\selectfont\\bfseries,text=euroblue,fill=white,inner sep=1pt] at (%d,%.1f) {%s};", LEFT + 8, y, layout.number(i * step)))
      end
   end
   for _, outline in ipairs(envelopes) do
      local corners = {}
      for i, corner in ipairs(outline) do
         corners[i] = string.format("(%.1f,%.1f)", at(corner[1], corner[2]))
      end
      texline("\\draw[euroblue,line width=1.6pt] " .. table.concat(corners, " -- ") .. " -- cycle;")
      if #envelopes > 1 and outline.label and outline.name then
         texline(string.format("\\node[anchor=%s,rotate=%s,font=\\fontsize{5}{6}\\selectfont,text=euroblue] at (%.1f,%.1f) {%s};", outline.label.anchor or "north",
            layout.number(outline.label.angle or 0), select(1, at(outline.label[1], outline.label[2])), select(2, at(outline.label[1], outline.label[2])), layout.code(outline.name)))
      end
   end
   if takeoff and landing then
      local x1, y1 = at(takeoff.mass, takeoff.arm)
      local x2, y2 = at(landing.mass, landing.arm)
      texline(string.format("\\draw[euroblue,line width=0.5pt] (%.1f,%.1f) -- (%.1f,%.1f);", x1, y1, x2, y2))
   end
   local labels = {}
   for _, point in ipairs(points) do
      if point[2] then
         local x, y = at(point[2].mass, point[2].arm)
         local colour = (point[2].overmass or point[2].outsideenv) and "bpkalert" or "euroblue"
         texline(string.format("\\draw[%s,line width=0.6pt] (%.1f,%.1f) circle[radius=13] (%.1f,%.1f) -- (%.1f,%.1f) (%.1f,%.1f) -- (%.1f,%.1f);", colour, x, y, x - 13, y, x + 13, y, x, y - 13, x, y + 13))
         -- at the left if there is another label at the right
         local side = 1
         for _, label in ipairs(labels) do
            if math.abs(label[1] - x) < 110 and math.abs(label[2] - y) < 30 then side = -1 end
         end
         labels[#labels + 1] = { x, y }
         texline(string.format("\\node[anchor=%s,inner sep=2pt,font=\\fontsize{6}{7}\\selectfont\\bfseries,text=%s] at (%.1f,%.1f) {\\contour{white}{%s}};",
            side == 1 and "west" or "east", colour, x + 13 * side, y, point[1]))
      end
   end
   texline("\\end{scope}")
end


-- Right side ---------------------------------------------------------------------------------------

local function aircraft_and_envelope()
   local width = RIGHT - LEFT
   local y = 0
   local function title(text)
      form.title(LEFT, y, width, text)
      y = y + 42
   end
   local function fact(name, value)
      form.cell(LEFT, y, 338, 58, name, { fill = form.LIGHT, size = 7.2 })
      form.cell(LEFT + 342, y, width - 342, 58, value, { align = "r", size = 7.2 })
      y = y + 62
   end
   local function range(limits, digits)
      return "min: " .. layout.number(limits[1], digits) .. "  max: " .. layout.number(limits[2], digits)
   end
   title("AIRCRAFT")
   fact("TYPE", aircraft.icaotype)
   fact("REG", form.registration())
   title("LONGITUDINAL CG")
   form.title(LEFT, y, 338, "weight")
   form.cell(LEFT + 342, y, width - 342, 38, unit .. " " .. range(massbalance.envelopes.masses, 0), { align = "c" })
   y = y + 42
   envelope(y, 716)
   y = y + 720
   form.cell(LEFT, y, 430, 38, range(massbalance.envelopes.arms, massbalance.envelopes.arms[2] < 20 and 2 or 1), { align = "c" })
   form.title(LEFT + 434, y, width - 434, "arm")
   y = y + 42
   title("PERFORMANCE NOTES")
   fact("PRESS ALT")
   fact("OAT", fplan[1].oat and layout.number(fplan[1].oat) .. "°C")
   fact("T/O DIST")
   fact("LAND DIST")
   fact("ROTATE SPD")
   title("COMPLIANCE")
   fact("PIC")
   fact("PREPARED BY")
   form.box(LEFT, y, width, 260, form.NOTES, options.attestation)
   form.text(LEFT, y + 264, width, 26, "Manifest generated " .. os.date("!%d%b%Y at %H%MZ"):upper():gsub("AT", "at") .. " for " .. (aircraft.icaotype or "") .. " " .. form.registration(), { align = "r", size = 5 })
end

form.panel(function()
   loading()
   aircraft_and_envelope()
end, { full = true })
