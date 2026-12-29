-- autorouter's standard PLOG; the option distref selects where the values of a leg are printed

-- number of rows on a page; a row is a point of the route, or the title of an alternate route
MAXROWS = 28

-- rows on the first page that its header takes, with up to HEADER_LINES lines for the ATC flight plan
local HEADER_ROWS = 10
local HEADER_LINES = 5

-- text of the ATC flight plan in the header
function atcfpl_text()
   if not atcfpl then
      return ""
   end
   return "\\nohyphens{" .. to_latex((string.gsub(atcfpl, "-", "--"))) .. "}"
end

-- Rows that the header of the first page takes. The longer the ATC flight plan is, the fewer points fit below
-- it. If the table were too tall, LaTeX would move it to the next page and leave the first one empty.
-- LaTeX measures the lines of the flight plan. This has to run before the format prints anything.
local function header_rows()
   tex.runtoks(function()
      texline("\\newcount\\plogatcfpllines")
      texline("\\setbox0=\\hbox{\\parbox{\\dimexpr\\linewidth-2\\tabcolsep}{" .. atcfpl_text() ..
              "\\par\\global\\plogatcfpllines=\\prevgraf}}")
   end)
   -- a row has two lines
   return HEADER_ROWS + math.ceil(math.max(0, tex.count["plogatcfpllines"] - HEADER_LINES) / 2)
end

FIRSTROW = header_rows()

if options.distref == "mid" then
   plog_include("midwpt.lua")
else
   plog_include("fromto.lua")
end
