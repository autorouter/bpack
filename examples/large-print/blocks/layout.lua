-- layout.lua: building blocks for the pages of a format: headings, tables, boxes and charts
--
--   local layout = plog_include("blocks/layout.lua")
--
-- The blocks print themselves with texline(), one below the other. docs/blocks.md shows them all.
-- This file is a part of your package, so you can change it. The LaTeX commands start with \bpk.
--
-- Texts are safe: a block takes values as they are in the data and makes them printable itself, so
-- don't use to_latex() on them. A value can be
--   nil                       prints nothing
--   a string or number        is printed as it is
--   a list { a, b }           several lines, where a block has room for them
--   layout.bold(value), layout.small(value), layout.alert(value), layout.join(a, b, ...)
--   layout.latex(code)        LaTeX code

if bpack_layout then
   return bpack_layout -- loaded already
end
local layout = {}
bpack_layout = layout

-- colours as RRGGBB; many pilots print in black and white, so nothing depends on them alone
texline("\\definecolor{bpkaccent}{HTML}{1F3A5F}%")
texline("\\definecolor{bpkhead}{HTML}{DDE2E8}%")
texline("\\definecolor{bpkzebra}{HTML}{F3F5F7}%")
texline("\\definecolor{bpkline}{HTML}{9AA5B1}%")
texline("\\definecolor{bpkgrey}{HTML}{55606B}%")
texline("\\definecolor{bpkalert}{HTML}{B00020}%")
texline("\\definecolor{bpkterrain}{HTML}{C9B79C}%")

--- Change a colour: accent, head, zebra, line, grey, alert or terrain.
-- @usage layout.colour("accent", "7A1F2B")
function layout.colour(name, rgb)
   texline("\\definecolor{bpk" .. name .. "}{HTML}{" .. rgb .. "}%")
end


-- Values -------------------------------------------------------------------------------------------

function layout.latex(code) return { latex = code } end
function layout.bold(value) return { style = "\\bfseries ", value = value } end
function layout.small(value) return { style = "\\leavevmode\\footnotesize\\color{bpkgrey}", value = value } end
function layout.alert(value) return { style = "\\leavevmode\\bfseries\\color{bpkalert}", value = value } end

--- Several values in one line, with a space between them; nil and "" are left out.
function layout.join(...)
   local parts = {}
   for i = 1, select("#", ...) do
      local value = select(i, ...)
      if value ~= nil and value ~= "" then
         parts[#parts + 1] = value
      end
   end
   return { parts = parts }
end

--- An empty box to tick.
function layout.checkbox()
   return layout.latex("{\\setlength{\\fboxsep}{0pt}\\fbox{\\rule{0pt}{1.6ex}\\rule{1.6ex}{0pt}}}")
end

-- prints its content narrower if it is wider than its place
texline("\\newsavebox{\\bpkbox}%")
texline("\\newcommand{\\bpkfit}[1]{\\sbox\\bpkbox{#1}\\ifdim\\wd\\bpkbox>\\linewidth"
   .. "\\ifdim\\wd\\bpkbox>1.4\\linewidth\\directlua{bpack_layout.squeezed(\\number\\wd\\bpkbox,\\number\\linewidth)}\\fi"
   .. "\\resizebox{\\linewidth}{\\height}{\\usebox\\bpkbox}\\else\\usebox\\bpkbox\\fi}%")

-- a line with something at the left and something at the right
texline("\\newcommand{\\bpksides}[2]{\\sbox\\bpkbox{#1\\hspace{6mm}#2}\\ifdim\\wd\\bpkbox>\\linewidth"
   .. "\\bpkfit{#1\\hspace{6mm}#2}\\else\\hbox to \\linewidth{#1\\hfil#2}\\fi}%")

-- "bpack check" shows these lines
local function warn(text)
   texio.write_nl("log", "bpack warning: " .. text)
   texio.write_nl("log", "")
end

function layout.squeezed(width, place)
   warn(string.format("a value is printed at %d %% of its width to fit into its column", math.floor(100 * place / width)))
end

-- like to_latex(), but LaTeX doesn't join several hyphens to a dash
local function escape(text)
   local latex = to_latex(text)
   return latex:find("--", 1, true) and latex:gsub("%-", "-\\kern0pt{}") or latex
end

-- LaTeX code of a value in one line; with wrap, long words cannot run out of their place
local function code(value, wrap)
   if value == nil then
      return ""
   elseif type(value) ~= "table" then
      local text = tostring(value):gsub("^%s+", ""):gsub("%s+$", "")
      if not wrap then
         return escape(text)
      end
      local words = {}
      for word in text:gmatch("%S+") do
         words[#words + 1] = #word > 10 and "\\bpkfit{" .. escape(word) .. "}" or escape(word)
      end
      return table.concat(words, " ")
   elseif value.latex then
      return value.latex
   elseif value.style then
      return "{" .. value.style .. code(value.value, wrap) .. "}"
   end
   local parts = {}
   for _, part in ipairs(value.parts or value) do
      parts[#parts + 1] = code(part, wrap)
   end
   return table.concat(parts, " ")
end

--- LaTeX code of a value, for your own LaTeX code around it.
function layout.code(value) return code(value, false) end

-- the lines of a value
local function lines(value)
   if type(value) == "table" and #value > 0 then
      return value
   end
   return { value }
end


-- Numbers and times --------------------------------------------------------------------------------
-- All of them return nil for nil.

--- Number with a fixed number of digits after the point.
function layout.number(value, digits)
   if value == nil then return nil end
   local text = string.format("%." .. (digits or 0) .. "f", value)
   return (text:gsub("^%-(0%.?0*)$", "%1")) -- not "-0"
end

-- the nearest full minute, like the durations, so that take-off and flight time add up to the landing time
local function minute(time)
   return math.floor((time + 30) / 60) * 60
end

--- Time of day (UTC) of a Unix time: 13:25
function layout.clock(time)
   return time and os.date("!%H:%M", minute(time))
end

--- Date (UTC) of a Unix time: 2027-03-03
function layout.date(time)
   return time and os.date("!%Y-%m-%d", minute(time))
end

--- Duration in seconds as hours and minutes: 02:05
function layout.duration(seconds)
   if seconds == nil then return nil end
   local minutes = math.floor(seconds / 60 + 0.5)
   return string.format("%02d:%02d", minutes // 60, minutes % 60)
end

--- Direction in three digits, 360 for north.
function layout.direction(degrees)
   if degrees == nil then return nil end
   return string.format("%03d", (math.floor(degrees + 0.5) - 1) % 360 + 1)
end


-- Page ---------------------------------------------------------------------------------------------

local boxed = 0 -- inside of columns() or keep(), where nothing can go to the next page

-- run content with everything it prints in a box
local function in_box(content)
   boxed = boxed + 1
   content()
   boxed = boxed - 1
end

--- Start a new page.
function layout.new_page() texline("\\clearpage") end

--- Go to the next page if less than height (cm) is left on this one.
function layout.need(height)
   if boxed == 0 then
      texline("\\par\\ifdim\\pagetotal>0pt\\ifdim\\dimexpr\\pagegoal-\\pagetotal\\relax<" .. height .. "cm\\newpage\\fi\\fi")
   end
end

--- Empty space (cm).
function layout.space(height) texline("\\par\\vspace{" .. height .. "cm}") end

--- Print content on pages in landscape orientation.
-- @usage layout.landscape(function() flight.navlog() end)
function layout.landscape(content)
   texline("\\begin{landscape}")
   content()
   texline("\\end{landscape}")
end

--- Keep content together on one page; it must not be higher than a page.
function layout.keep(content)
   texline("\\par\\noindent\\begin{minipage}[t]{\\linewidth}")
   in_box(content)
   texline("\\end{minipage}\\par")
end

--- Blocks side by side. Each one is a function, or { function, width = part of the width }.
-- @usage layout.columns(function() flight.fuel() end, { flight.masses, width = 0.6 })
function layout.columns(...)
   local columns = { ... }
   local rest, open = 1, 0
   for i, column in ipairs(columns) do
      if type(column) == "function" then
         columns[i] = { column }
      end
      rest = rest - (columns[i].width or 0)
      open = open + (columns[i].width and 0 or 1)
   end
   texline("\\par\\noindent%")
   for i, column in ipairs(columns) do
      -- 4 mm between two columns
      local gap = 4 * (#columns - 1) / #columns
      texline(string.format("\\begin{minipage}[t]{\\dimexpr %.4f\\linewidth-%.3fmm\\relax}\\vspace{0pt}", column.width or rest / open, gap))
      in_box(column[1])
      texline("\\end{minipage}" .. (i < #columns and "\\hfill%" or "\\par"))
   end
   texline("\\vspace{2mm}")
end


-- Headings and texts -------------------------------------------------------------------------------

--- Large heading with a line below; right is optional.
function layout.heading(left, right)
   texline("\\par\\noindent{\\Large\\bfseries\\color{bpkaccent}\\bpksides{\\strut " .. code(left) .. "}{" .. code(right) .. "}}\\par")
   texline("\\vspace{0.5mm}{\\color{bpkaccent}\\hrule height 1.2pt}\\vspace{2mm}")
end

--- Heading of a part. It goes to the next page if less than height (cm, default 3) is left on this one, so that it is
-- not separated from what follows.
function layout.section(title, height)
   layout.need(height or 3)
   texline("\\par\\noindent{\\bfseries\\color{bpkaccent}\\bpkfit{\\strut " .. code(title) .. "}}\\par\\nobreak")
   texline("\\vspace{0.3mm}{\\color{bpkline}\\hrule height 0.4pt}\\nobreak\\vspace{1.2mm}")
end

--- Paragraph. settings: size (LaTeX size, e.g. "small"), mono (fixed width letters).
function layout.text(text, settings)
   settings = settings or {}
   texline("{\\" .. (settings.size or "small") .. (settings.mono and "\\ttfamily" or "")
      .. "\\noindent\\raggedright " .. code(text, true) .. "\\par}\\vspace{2mm}")
end

--- A box with a red frame around texts that must not be overlooked, one line for each. Nothing if there are none.
function layout.alerts(texts)
   if #texts == 0 then return end
   texline("\\par\\noindent{\\setlength{\\fboxsep}{1.5mm}\\setlength{\\fboxrule}{1pt}\\color{bpkalert}\\fbox{%")
   texline("\\begin{minipage}{\\dimexpr\\linewidth-3mm-2pt\\relax}\\raggedright")
   for _, text in ipairs(texts) do
      texline(code(layout.alert(text), true) .. "\\par")
   end
   texline("\\end{minipage}}}\\par\\vspace{2mm}")
end

--- Names and values in a grid: { { "Pilot", picname }, { "Route", text, span = 2 }, ... }
-- Values that are unknown are printed as "–". settings: columns (4), size ("small").
function layout.facts(facts, settings)
   settings = settings or {}
   local columns = settings.columns or 4
   local used = 0
   texline("{\\" .. (settings.size or "small") .. "\\setlength{\\parskip}{0pt}\\par\\noindent%")
   for _, fact in ipairs(facts) do
      local span = math.min(fact.span or 1, columns)
      if used + span > columns then
         texline("\\par\\vspace{0.3mm}\\noindent%")
         used = 0
      end
      local value = fact[2]
      if value == nil or value == "" then value = "–" end
      local printed = {}
      for i, line in ipairs(lines(value)) do
         printed[i] = code(line, true)
      end
      texline(string.format("\\parbox[t]{\\dimexpr %.4f\\linewidth-3mm\\relax}{\\raggedright\\strut{\\scriptsize\\color{bpkgrey}%s}\\\\%s\\strut}\\hspace{3mm}%%",
         span / columns, code(fact[1], true), table.concat(printed, "\\\\")))
      used = used + span
   end
   texline("\\par}\\vspace{2.5mm}")
end

--- An empty box to write in, with a title. height in cm.
function layout.box(title, height)
   if boxed == 0 then layout.need(height + 0.5) end
   texline("\\par\\noindent{\\setlength{\\fboxsep}{1.5mm}\\color{bpkline}\\fbox{\\color{black}%")
   texline("\\begin{minipage}[t][" .. height .. "cm][t]{\\dimexpr\\linewidth-3mm-2\\fboxrule\\relax}\\scriptsize\\color{bpkgrey}"
      .. code(title) .. "\\end{minipage}}}\\par\\vspace{2mm}")
end

--- Lines to write on.
function layout.note_lines(count)
   for _ = 1, count do
      texline("\\par\\vspace{3.5mm}\\noindent{\\color{bpkline}\\rule{\\linewidth}{0.4pt}}\\par")
   end
   texline("\\vspace{2mm}")
end


-- Tables -------------------------------------------------------------------------------------------

local tables = {} -- the tables of this document by number

-- called by LaTeX with the width of a cell in sp
function layout.measured(number, column, width)
   local natural = tables[number].natural
   natural[column] = math.max(natural[column] or 0, width)
end

-- called by LaTeX after all cells are measured: decides on the widths of the columns and starts the table
function layout.start_table(number)
   local info = tables[number]
   local columns, count = info.columns, #info.columns
   local cm = tex.sp("1cm")
   local place = tex.dimen["linewidth"] - 2 * count * tex.dimen["tabcolsep"]
   if info.grid then
      place = place - (count + 1) * tex.dimen["arrayrulewidth"]
   end
   local widths = {}
   local fixed, natural, least, flex = 0, 0, 0, 0
   for i, column in ipairs(columns) do
      if column.width then
         widths[i] = column.width * cm
         fixed = fixed + widths[i]
      elseif column.flex then
         least = least + (column.min or 2) * cm
         flex = flex + column.flex
      else
         widths[i] = math.max(math.min(info.natural[i] or 0, (column.max or math.huge) * cm), (column.min or 0) * cm)
         natural = natural + widths[i]
      end
   end
   local scale = math.min(1, (place - fixed - least) / math.max(natural, 1))
   if scale < 0.75 then
      if scale < 0.4 then
         error("the table \"" .. info.name .. "\" has more columns than fit on the page", 0)
      end
      warn(string.format("the columns of the table \"%s\" are printed at %d %% of their width to fit on the page; use fewer columns, a smaller size or landscape",
         info.name, math.floor(100 * scale)))
   end
   -- without a column that takes the rest, all of them get the same share of it
   local share = info.full and flex == 0 and math.max(0, place - fixed - natural) / count or 0
   local spec, total = {}, 0
   for i, column in ipairs(columns) do
      if column.flex then
         widths[i] = (column.min or 2) * cm + (place - fixed - least - natural * scale) * column.flex / flex
      elseif not column.width then
         widths[i] = widths[i] * scale
      end
      widths[i] = math.floor(widths[i] + share)
      total = total + widths[i]
      local align = ({ l = "\\raggedright", r = "\\raggedleft", c = "\\centering" })[column.align or "l"]
      spec[i] = ">{" .. align .. "\\arraybackslash}p{" .. widths[i] .. "sp}"
   end
   local line = info.grid and "|" or ""
   total = math.floor(total + 2 * (count - 1) * tex.dimen["tabcolsep"] + (info.grid and (count - 1) * tex.dimen["arrayrulewidth"] or 0))
   tex.print("\\def\\bpkfull{" .. total .. "sp}\\begin{" .. info.environment .. "}" .. (info.environment == "longtable" and "[l]" or "[t]")
      .. "{" .. line .. table.concat(spec, line) .. line .. "}")
end

--- Table over the full width or as wide as its content. It continues on the next page with its header.
-- @param settings a table with
--   columns   list of columns: title (value, a list for several lines), align "l", "r" or "c", and for the width
--             one of: nothing (as wide as the content, between min and max in cm), width (cm), flex (shares what
--             is left, e.g. 1; min in cm).
--             wrap = true breaks long texts into lines; other values are printed narrower if they don't fit
--   rows      list of rows: a list of values, one for each column (use false or "" for an empty cell);
--             bold = true and line = true (line above) for sums; { span = value } goes over all columns
--   name      used in messages
--   size      LaTeX size, "small" if not given
--   grid      true for lines around the cells, for values to write in
--   zebra     whether to shade every other row; default is true without a grid
--   full      true for the full width, also without a flex column
--   height    least height of a row in cm
function layout.table(settings)
   local columns = settings.columns
   local number = #tables + 1
   tables[number] = {
      columns = columns, natural = {}, name = settings.name or "table " .. number, grid = settings.grid, full = settings.full,
      environment = boxed > 0 and "tabular" or "longtable"
   }
   local has_title = false
   for _, column in ipairs(columns) do
      has_title = has_title or column.title ~= nil
   end

   local function cell(value, column, style)
      local printed = {}
      for i, line in ipairs(lines(value or nil)) do
         local text = code(line, column.wrap)
         printed[i] = text == "" and "" or style .. (column.wrap and text or "\\bpkfit{" .. style .. text .. "}")
      end
      -- \newline would push all lines but the last to the left, also in centred and right-aligned columns
      return table.concat(printed, "\\leavevmode\\break ")
   end
   local function measure(value, i, style)
      if columns[i].width or columns[i].flex then return end
      for _, line in ipairs(lines(value or nil)) do
         texline("\\sbox\\bpkbox{" .. style .. code(line) .. "}\\directlua{bpack_layout.measured(" .. number .. "," .. i .. ",\\number\\wd\\bpkbox)}%")
      end
   end

   texline("\\par{\\" .. (settings.size or "small") .. "\\setlength{\\tabcolsep}{" .. (settings.padding or 1) .. "mm}"
      .. "\\renewcommand{\\arraystretch}{1.1}\\setlength{\\extrarowheight}{1pt}\\arrayrulecolor{bpkline}\\setlength{\\LTpre}{0pt}\\setlength{\\LTpost}{0pt}%")
   for i, column in ipairs(columns) do
      measure(column.title, i, "\\bfseries ")
      for _, row in ipairs(settings.rows) do
         if row.span == nil then
            measure(row[i], i, row.bold and "\\bfseries " or "")
         end
      end
   end
   texline("\\noindent\\directlua{bpack_layout.start_table(" .. number .. ")}")
   if settings.grid then texline("\\hline") end
   if has_title then
      local titles = {}
      for i, column in ipairs(columns) do
         titles[i] = cell(column.title, { wrap = false }, "\\bfseries ")
      end
      texline("\\rowcolor{bpkhead}" .. table.concat(titles, " & ") .. " \\\\ \\hline")
   end
   if boxed == 0 then
      texline("\\endhead")
   end
   local strut = settings.height and string.format("\\rule[-%.3fcm]{0pt}{%.3fcm}", settings.height * 0.3, settings.height) or ""
   local zebra = settings.zebra or settings.zebra == nil and not settings.grid
   local shaded = false
   for _, row in ipairs(settings.rows) do
      local colour = shaded and zebra and not row.line and "\\rowcolor{bpkzebra}" or ""
      shaded = not shaded
      if row.line then texline("\\hline") end
      if row.span ~= nil then
         local bar = settings.grid and "|" or ""
         texline(colour .. "\\multicolumn{" .. #columns .. "}{" .. bar .. "l" .. bar .. "}{\\parbox[t]{\\bpkfull}{\\raggedright\\strut "
            .. code(row.span, true) .. "\\strut}} \\\\")
      else
         local cells = {}
         for i, column in ipairs(columns) do
            cells[i] = cell(row[i], column, row.bold and "\\bfseries " or "")
         end
         texline(colour .. strut .. table.concat(cells, " & ") .. " \\\\")
      end
      if settings.grid then texline("\\hline") end
   end
   if not settings.grid then texline("\\hline") end
   texline("\\end{" .. tables[number].environment .. "}\\par}\\vspace{2.5mm}")
end


-- Charts -------------------------------------------------------------------------------------------

-- about count round values between low and high
local function ticks(low, high, count)
   local step = (high - low) / count
   local power = 10 ^ math.floor(math.log(step, 10))
   for _, factor in ipairs({ 1, 2, 5, 10 }) do
      if factor * power >= step * 0.999 then
         step = factor * power
         break
      end
   end
   local result = {}
   for i = math.ceil(low / step - 1e-6), math.floor(high / step + 1e-6) do
      result[#result + 1] = i * step
   end
   return result, math.max(0, -math.floor(math.log(step, 10) + 1e-6))
end

texline("\\newdimen\\bpkunit%")

--- Chart over the full width.
-- @param settings a table with
--   height            height of the drawing in cm
--   x, y              axes: { min =, max =, title =, ticks = about how many }
--   series            list of lines: { points = { { x, y }, ... }, colour = "accent", width = 1 (pt),
--                     dashed = true, closed = true, fill = "terrain" (down to the axis, or inside if closed),
--                     dots = true (a dot at every point) }
--   labels            list of texts at a point: { x, y, value, anchor = "west", rotate = 90 }; anchor is the side
--                     of the text that touches the point
function layout.chart(settings)
   local x, y, height = settings.x, settings.y, settings.height
   local function at(px, py)
      return string.format("(%.3f,%.3f)", 100 * (px - x.min) / (x.max - x.min), height * (py - y.min) / (y.max - y.min))
   end
   if boxed == 0 then layout.need(height + 1.5) end
   texline("\\par\\noindent\\bpkunit=\\dimexpr(\\linewidth-1.6cm)/100\\relax")
   texline("\\begin{tikzpicture}[x=\\bpkunit,y=1cm,font=\\scriptsize]")
   texline(string.format("\\path[use as bounding box] ([xshift=-1.3cm]0,-0.95) rectangle ([xshift=0.25cm]100,%.3f);", height + 0.15))
   for _, name in ipairs({ "x", "y" }) do
      local axis = settings[name]
      local values, digits = ticks(axis.min, axis.max, axis.ticks or (name == "x" and 8 or 5))
      for _, value in ipairs(values) do
         local from = name == "x" and at(value, y.min) or at(x.min, value)
         local to = name == "x" and at(value, y.max) or at(x.max, value)
         texline("\\draw[bpkline!45,line width=0.3pt] " .. from .. " -- " .. to .. ";")
         texline("\\node[anchor=" .. (name == "x" and "north" or "east") .. ",inner sep=2pt] at " .. from .. " {" .. layout.number(value, digits) .. "};")
      end
   end
   texline("\\begin{scope}")
   texline("\\clip " .. at(x.min, y.min) .. " rectangle " .. at(x.max, y.max) .. ";")
   for _, line in ipairs(settings.series) do
      local path = {}
      for i, point in ipairs(line.points) do
         path[i] = at(point[1], point[2])
      end
      if #path > 0 then
         local closed = line.closed and " -- cycle" or ""
         if line.fill then
            local area = line.closed and table.concat(path, " -- ")
               or at(line.points[1][1], y.min) .. " -- " .. table.concat(path, " -- ") .. " -- " .. at(line.points[#path][1], y.min)
            texline("\\fill[bpk" .. line.fill .. ",fill opacity=0.5] " .. area .. " -- cycle;")
         end
         if line.width ~= 0 then
            texline("\\draw[bpk" .. (line.colour or "accent") .. ",line width=" .. (line.width or 1) .. "pt" .. (line.dashed and ",dashed" or "") .. "] "
               .. table.concat(path, " -- ") .. closed .. ";")
         end
         for _, place in ipairs(line.dots and path or {}) do
            texline("\\fill[bpk" .. (line.colour or "accent") .. "] " .. place .. " circle[radius=1.6pt];")
         end
      end
   end
   texline("\\end{scope}")
   texline("\\draw[bpkgrey,line width=0.5pt] " .. at(x.min, y.min) .. " rectangle " .. at(x.max, y.max) .. ";")
   for _, label in ipairs(settings.labels or {}) do
      texline("\\node[anchor=" .. (label.anchor or "west") .. ",inner sep=2.5pt,rotate=" .. (label.rotate or 0) .. "] at "
         .. at(label[1], label[2]) .. " {" .. code(label[3]) .. "};")
   end
   if x.title then
      texline("\\node[anchor=north] at ([yshift=-0.35cm]50,0) {" .. code(x.title) .. "};")
   end
   if y.title then
      texline(string.format("\\node[rotate=90,anchor=south,inner sep=0pt] at ([xshift=-1.0cm]0,%.3f) {%s};", height / 2, code(y.title)))
   end
   texline("\\end{tikzpicture}\\par\\vspace{2mm}")
end

return layout
