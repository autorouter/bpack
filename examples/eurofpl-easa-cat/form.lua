-- form.lua: panels with cells at fixed places
--
-- A panel has a heading and below it cells. Their positions are in units of 1/1835 of the text width (about
-- 0.1 mm), from the left and from the upper edge downwards.

if eurofpl_form then
   return eurofpl_form -- loaded already
end
local layout = plog_include("blocks/layout.lua")
local form = {}
eurofpl_form = form

form.WIDTH = 1835
form.HEIGHT = 1085      -- room for cells in a panel
form.FULL_HEIGHT = 2390 -- the same in a panel that takes the whole page
form.DARK = "eurodark"
form.LIGHT = "eurolight"

local UNIT = "0.0098cm"

texline("\\definecolor{eurodark}{HTML}{CCCCCC}%")
texline("\\definecolor{eurolight}{HTML}{DDDDDD}%")
texline("\\definecolor{euroblue}{HTML}{03283F}%")


-- Texts of the flight ------------------------------------------------------------------------------

local message = atcfpl and atcfpl:gsub("%s+", " ")

--- Item 18 (other information) of the ATC flight plan, without the date of flight; nil if there is none.
function form.other_information()
   if not message then return nil end
   local first
   for start, indicator in message:gmatch("()%-(%u+)/") do
      if ("STS PBN NAV COM DAT SUR DEP DEST DOF REG EET SEL TYP CODE DLE OPR ORGN PER ALTN RALT TALT RIF RMK "):find(indicator .. " ", 1, true) and #indicator > 2 then
         first = start + 1
         break
      end
   end
   if not first then return nil end
   local text = message:sub(first):gsub("%)%s*$", "")
   text = text:gsub("%s*%-E/%d%d%d%d.*$", "") -- item 19
   return (text:gsub("DOF/%d+%s*", ""))
end

--- Route of the ATC flight plan; without one, the airways and points of the route.
function form.routing()
   local filed = message and message:match("%-[NKM]%d+%u+%d* (.-) ?%-%u%u%u%u%d%d%d%d")
   if filed then return filed end
   local parts = {}
   for i = 1, #fplan - 1 do
      local point = fplan[i]
      -- calculated points, where a climb ends or a descent begins, are not a part of the route
      if point.type ~= "SYNTHETIC" then
         if i > 1 then
            parts[#parts + 1] = point.ident ~= "" and point.ident or table.concat({ form.position(point) }, " ")
         end
         parts[#parts + 1] = point.pathname ~= "" and point.pathname or "DCT"
      end
   end
   return table.concat(parts, " ")
end

--- Registration: item 18 can have it, as the callsign can be a flight number.
function form.registration()
   return (form.other_information() or ""):match("REG/(%w+)") or aircraft.callsign
end

--- Position in degrees, minutes and seconds; two values.
function form.position(point)
   local function text(value, letters)
      local seconds = math.floor(math.abs(value) * 3600 + 0.5)
      return string.format("%d°%02d'%02d\"%s", seconds // 3600, seconds // 60 % 60, seconds % 60, letters:sub(value < 0 and 2 or 1, value < 0 and 2 or 1))
   end
   if not (point.lat and point.lon) then return "", "" end
   return text(point.lat, "NS"), text(point.lon, "EW")
end

--- Number with one digit after the point, or without it if it is whole.
function form.quantity(value)
   if value == nil then return nil end
   return layout.number(value, math.abs(value - math.floor(value + 0.5)) < 0.05 and 0 or 1)
end


-- Cells --------------------------------------------------------------------------------------------

-- LaTeX code of a text in several lines, where long words get narrower; line breaks in the text stay
local function paragraph(text)
   local lines = {}
   for line in tostring(text):gmatch("[^\n]+") do
      local words = {}
      for word in line:gmatch("%S+") do
         words[#words + 1] = #word > 12 and "\\bpkfit{" .. layout.code(word) .. "}" or layout.code(word)
      end
      lines[#lines + 1] = table.concat(words, " ")
   end
   return table.concat(lines, "\\\\ ")
end

--- Text without a frame. settings: align "l" (default), "c" or "r"; bold; mono; size (pt); wrap; top (from the upper edge
-- instead of the middle); bottom (from the lower edge); title (bold line above the text).
function form.text(x, y, width, height, value, settings)
   settings = settings or {}
   if value == nil or value == "" then return end
   local size = settings.size or 6.8
   local align = ({ l = "left", c = "center", r = "right" })[settings.align or "l"]
   local code = settings.wrap and paragraph(value) or "\\bpkfit{" .. (settings.bold and "\\bfseries " or "") .. layout.code(value) .. "}"
   if settings.title then
      code = "{\\normalfont\\bfseries " .. layout.code(settings.title) .. "}\\\\ " .. code
   end
   local anchor, edge = "west", y + height / 2
   if settings.top then
      anchor, edge = "north west", y + 4
   elseif settings.bottom then
      anchor, edge = "south west", y + height - 4
   end
   -- 0.6 mm from the edges
   texline(string.format("\\node[inner sep=0pt,anchor=%s,text width=%.1f*%s,align=%s,font=\\fontsize{%.1f}{%.1f}\\selectfont%s] at (%.1f,%.1f) {\\strut %s\\strut};",
      anchor, width - 12, UNIT, align, size, size * 1.18, (settings.bold and "\\bfseries" or "") .. (settings.mono and "\\ttfamily" or ""),
      x + 6, -edge, code))
end

--- Cell with a frame; settings as for form.text(), and fill (form.DARK or form.LIGHT).
function form.cell(x, y, width, height, value, settings)
   settings = settings or {}
   texline(string.format("\\path[draw=black,line width=0.55pt%s] (%.1f,%.1f) rectangle (%.1f,%.1f);",
      settings.fill and ",fill=" .. settings.fill or "", x, -y, x + width, -y - height))
   form.text(x, y, width, height, value, settings)
end

--- Dark cell with a title in the middle.
function form.title(x, y, width, value, height)
   form.cell(x, y, width, height or 38, value, { fill = form.DARK, align = "c" })
end

--- Box with a bold title and a text below.
function form.box(x, y, width, height, title, text)
   form.cell(x, y, width, height)
   form.text(x, y + 6, width, 30, title, { bold = true, size = 7.2, top = true })
   form.text(x, y + 42, width, height, text, { wrap = true, top = true })
end

--- Title of the boxes for notes.
form.NOTES = options.signature and "NOTES AND CPT. SIGNATURE" or "NOTES"


-- Panels -------------------------------------------------------------------------------------------

local on_page = 0 -- panels on the current page

--- Print a panel: two of them fit on a page, or one with full = true. draw() prints the cells.
-- With times = true, the heading has the boxes for the block and flight times.
function form.panel(draw, settings)
   settings = settings or {}
   if on_page == 0 or on_page == 2 or settings.full then
      texline("\\clearpage")
      on_page = 0
   end
   on_page = settings.full and 2 or on_page + 1
   local first, last = fplan[1], fplan[#fplan]
   texline("\\par\\nointerlineskip\\noindent\\vbox to " .. (settings.full and "0.995" or "0.4975") .. "\\textheight{\\hsize=\\textwidth\\parskip=0pt")
   texline("\\noindent\\begin{tikzpicture}[x=" .. UNIT .. ",y=" .. UNIT .. "]")
   texline("\\useasboundingbox (0,0) rectangle (" .. form.WIDTH .. ",-" .. (settings.full and form.FULL_HEIGHT or form.HEIGHT) + 205 .. ");")
   form.text(0, 5, 650, 38, aircraftid or aircraft.callsign, { bold = true, size = 9.5 })
   form.text(0, 45, 650, 38, first.ident .. "-" .. last.ident, { bold = true, size = 9.5 })
   if first.time then
      form.text(0, 85, 650, 38, os.date("!%H%M %y%m%d", first.time - (fplan.taxitime or 0)), { bold = true, size = 9.5 })
   end
   texline("\\node[inner sep=0pt] at (" .. form.WIDTH / 2 .. ",-85) {\\includegraphics[height=1.6cm]{" .. plog_asset("assets/logo.pdf") .. "}};")
   for i, name in ipairs(settings.times and { "H.OUT", "F.OUT", "F.IN", "H.IN" } or {}) do
      form.cell(1510, (i - 1) * 45, 325, 41, name, { bold = true })
   end
   texline("\\begin{scope}[yshift=-200*" .. UNIT .. "]")
   draw()
   texline("\\end{scope}\\end{tikzpicture}\\vfil}\\par")
end

return form
