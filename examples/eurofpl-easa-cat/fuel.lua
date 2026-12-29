-- fuel.lua: fuel plan, crew, aircraft, and a box for notes and the signature
local layout = plog_include("blocks/layout.lua")
local form = plog_include("form.lua")

local STEP, HEIGHT = 62, 58
local plan = fuelplan or {}
if fuelplan then
   texline("\\global\\needsfuelplanfalse") -- autorouter leaves out its own
end

-- time and fuel of the climbs, descents and the rest
local phases = { climb = { 0, 0 }, cruise = { 0, 0 }, descent = { 0, 0 } }
local function phase_of(leg)
   local function active(state) return state == "begin" or state == "continue" end
   return active(leg.climb) and "climb" or active(leg.descent) and "descent" or "cruise"
end
for i = 1, #fplan - 1 do
   local leg = fplan[i]
   local phase = phases[phase_of(leg)]
   phase[1] = phase[1] + (leg.pathtime or 0)
   phase[2] = phase[2] + (leg.pathfuel or 0)
end

local trip = plan.tripfuel or fplan[#fplan].fuel
local alternate = plan[plan.alternateindex or 0] or {}
-- how long fuel that is not for a certain part of the flight lasts in the hold
local function hold_time(fuel)
   return fuel and fuel >= 0 and (plan.finalreservefuelflow or 0) > 0 and fuel / plan.finalreservefuelflow * 3600 or nil
end
local required_time = plan.requiredfuel and (fplan.enrtime or 0) + (plan.contingencytime or 0) + (alternate.alternatetime or plan.destholdtime or 0)
   + (plan.finalreservetime or 0) + (hold_time(plan.additionalfuel) or 0) + (hold_time(plan.extrafuel) or 0)
local extra = plan.blockfuel and plan.requiredfuel and plan.blockfuel - plan.requiredfuel
local extra_time = hold_time(extra)
local unit = ({ lb = "LBS", kg = "KG", USGal = "USG", Liter = "LTR", Quart = "QT" })[massbalance and massbalance.fuelunit or fplan.fuelunit] or ""

local function left(row, label, time, fuel, bold)
   local y = 42 + (row - 1) * STEP
   form.cell(0, y, time and 216 or 313, HEIGHT, label, { fill = form.LIGHT, bold = bold, size = 7.2 })
   if time then
      form.cell(220, y, 93, HEIGHT, layout.duration(time), { align = "r", bold = bold })
   end
   form.cell(317, y, 106, HEIGHT, form.quantity(fuel), { align = "r", bold = bold })
end
local function reserve(row, label, time, fuel, bold)
   local y = 42 + (row - 1) * STEP
   form.cell(427, y, 293, HEIGHT, label, { fill = form.LIGHT, bold = bold, size = 7.2 })
   form.cell(724, y, 96, HEIGHT, layout.duration(time), { align = "r", bold = bold })
   form.cell(824, y, 105, HEIGHT, type(fuel) == "table" and fuel or form.quantity(fuel), { align = "r", bold = bold })
end

form.panel(function()
   for _, title in ipairs({ { "FUEL CALC", 0, 216 }, { "TIME", 220, 93 }, { "FUEL", 317, 106 }, { "RESERVE", 427, 293 }, { "TIME", 724, 96 }, { "FUEL", 824, 105 },
      { "PERSONNEL", 933, 285 }, { "DUTY", 1222, 97 }, { "AIRCRAFT", 1323, 512 } }) do
      form.title(title[2], 0, title[3], title[1])
   end
   left(1, "CLIMB", phases.climb[1], phases.climb[2])
   left(2, "CRUISE", phases.cruise[1], phases.cruise[2])
   left(3, "DESCENT", phases.descent[1], phases.descent[2])
   left(6, "TRIP TOT", fplan.enrtime, trip, true)
   left(7, "TAXI FUEL", nil, plan.taxifuel)
   left(8, "BURN OFF", nil, trip and plan.taxifuel and trip + plan.taxifuel, true)
   left(9, "ACTUAL BURN")

   reserve(1, "CONT" .. (plan.contingencypercent and " / " .. layout.number(plan.contingencypercent) .. "%" or ""), plan.contingencytime, plan.contingencyfuel)
   if plan.destholdfuel then
      -- commercial flights without an alternate carry fuel for a hold at the destination instead
      reserve(2, "DEST HOLD", plan.destholdtime, plan.destholdfuel)
   else
      -- with the allowance for a missed approach at the destination
      reserve(2, "ALTN FUEL", alternate.alternatetime, plan.alternatefuel)
   end
   reserve(3, "RSRV FUEL", plan.finalreservetime, plan.finalreservefuel)
   -- the data has these two for commercial flights, or if one of them is set
   reserve(4, "ADDT FUEL", hold_time(plan.additionalfuel), plan.additionalfuel)
   reserve(5, "XTRA FUEL", hold_time(plan.extrafuel), plan.extrafuel)
   reserve(6, "MIN REQ'D IN " .. unit, required_time, plan.requiredfuel, true)
   reserve(7, "DISCRETIONARY", extra_time, extra and extra < -0.05 and layout.alert(form.quantity(extra)) or extra)
   reserve(8, "LOAD BLOCK", extra_time and required_time + extra_time, plan.blockfuel, true)
   form.cell(427, 42 + 8 * STEP, 393, HEIGHT, "ACTUAL REM", { fill = form.LIGHT, size = 7.2 })
   form.cell(824, 42 + 8 * STEP, 105, HEIGHT)

   for i, fact in ipairs({ { "TYPE", aircraft.icaotype }, { "REG", form.registration() }, { "FLT NO", aircraftid }, { "OP TYPE" } }) do
      local y = 42 + (i - 1) * STEP
      form.cell(933, y, 285, HEIGHT)
      form.cell(1222, y, 97, HEIGHT)
      form.cell(1323, y, 195, HEIGHT, fact[1], { fill = form.LIGHT, size = 7.2 })
      form.cell(1522, y, 313, HEIGHT, fact[2], { align = "r", size = 7.2 })
   end
   local information = form.other_information()
   -- long texts begin further up, in smaller letters
   local long = information and utf8.len(information) > 180
   local y = 42 + (long and 4 or 6) * STEP
   form.cell(933, y, form.WIDTH - 933, 42 + 9 * STEP - 4 - y)
   form.text(933, y + 6, 500, 30, "OTHER INFO", { bold = true, size = 7.2, top = true })
   form.text(933, y + 42, form.WIDTH - 933, 30, information, { wrap = true, top = true, size = long and (utf8.len(information) > 500 and 4.5 or 5.8) or 6.8 })
end)

-- Wind and temperature at other levels, averages over the cruise by distance --------------------------

local function signed(value)
   local rounded = math.floor(value + 0.5)
   return (rounded > 0 and "+" or "") .. rounded
end

-- the highest planned level
local cruise_level = 0
for _, point in ipairs(fplan) do
   cruise_level = math.max(cruise_level, point.alt or 0)
end

-- Average tailwind and deviation from ISA in cruise at a level; nil if a point has no data for it. The planned level
-- comes from the same list as the others: winddir and isaoffs of the point itself can be for another altitude.
local function cruise_average(alt)
   local wind, deviation, distance = 0, 0, 0
   for i = 1, #fplan - 1 do
      local leg = fplan[i]
      if leg.alt == cruise_level and fplan[i + 1].alt == cruise_level and phase_of(leg) == "cruise" and leg.dist and leg.tt then
         for _, point in ipairs({ leg, fplan[i + 1] }) do
            local values
            for _, level in ipairs(point.levels or {}) do
               if level.alt == alt then values = level end
            end
            if not (values and values.winddir and values.isaoffs) then return nil end
            wind = wind - values.windspeed * math.cos(math.rad(values.winddir - leg.tt)) * leg.dist / 2
            deviation = deviation + values.isaoffs * leg.dist / 2
         end
         distance = distance + leg.dist
      end
   end
   if distance == 0 then return nil end
   return wind / distance, deviation / distance
end

-- "FL290 +11 / FL320 +11 / ..." for the wind and for the temperature
local function comparison()
   local winds, deviations = {}, {}
   for offset = -6000, 6000, 3000 do
      local wind, deviation = cruise_average(cruise_level + offset)
      if wind then
         local name = string.format("FL%03d ", (cruise_level + offset) // 100)
         winds[#winds + 1] = name .. signed(wind)
         deviations[#deviations + 1] = name .. signed(deviation)
      end
   end
   return table.concat(winds, " / "), table.concat(deviations, " / ")
end

form.panel(function()
   local height = form.HEIGHT - 40
   form.box(0, 0, form.WIDTH, height, form.NOTES)
   form.text(8, 80, form.WIDTH - 16, 40, options.attestation, { size = 7.4, wrap = true, top = true })
   if options.dispatch_notes ~= "" then
      form.text(8, 210, 660, 30, "DISPATCH NOTES", { bold = true, size = 7.2, top = true })
      form.text(8, 246, 660, 30, options.dispatch_notes, { wrap = true, top = true, size = #options.dispatch_notes > 600 and 5.6 or 6.8 })
   end
   local net_wind, average_deviation = cruise_average(cruise_level)
   if net_wind then
      local winds, deviations = comparison()
      form.text(8, 210, 660, height - 333, winds, { title = "WIND COMPARISON NET WIND " .. signed(net_wind), bottom = true })
      form.text(8, 210, 660, height - 218, deviations, { title = "ISA COMPARISON AVG DEV " .. signed(average_deviation), bottom = true })
   end
   if atcfpl then
      -- in the lower right corner, with every item that begins with a hyphen on a line of its own
      form.text(690, 210, form.WIDTH - 698, height - 218, (atcfpl:gsub("%s+%-", "\n-")),
         { title = "PLAN AS FILED", wrap = true, bottom = true, mono = true, size = #atcfpl > 1500 and 5 or 6.4 })
   end
   local weather = gfs.minreftime and "Forecast winds by GFS " .. os.date("!%d%b%Y %H%MZ", gfs.minreftime):upper() .. " -- " or ""
   local engine = engineparams_cruise and engineparams_cruise.name or ""
   form.text(0, height + 5, form.WIDTH, 26, weather .. "Log generated " .. os.date("!%d%b%Y at %H%MZ"):upper():gsub("AT", "at")
      .. (engine ~= "" and " using the " .. engine .. " profile" or "") .. " for " .. (aircraft.icaotype or "") .. " " .. form.registration(), { align = "c", size = 5 })
end)
