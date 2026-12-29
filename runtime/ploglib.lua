-- ploglib.lua: helper library for the PLOG (navigation log) formats of autorouter briefing packs
--
-- The briefing pack runs these files inside LuaLaTeX, in this order:
--   1. plog.lua, the data of the flight, as global variables (fplan, aircraft, fuelplan, ...)
--   2. the values of the format's options
--   3. this library
--   4. the PLOG format: the entry file of its package, which prints LaTeX code with texline()
--
-- This file belongs to the autorouter bpack SDK. autorouter always uses its own copy, so don't
-- change it: put your own helper functions into a file of your package and load that with
-- plog_include().
--
-- Overview:
--   options              values of the options that package.json declares
--   texline(line)        print LaTeX code
--   to_latex(text)       make any text safe to print: names, remarks, flight plans, ...
--   unnilstring(value)   the value, or "" if it is nil
--   plog_asset(name)     path of a file of the package, e.g. for \includegraphics
--   plog_include(name)   run another Lua file of the package
--   print_r(value)       show a value in the log while developing a format
--
-- Example, a complete format:
--
--   texline("\\section*{Flight log}")
--   texline("\\begin{tabular}{ll}")
--   for _, point in ipairs(fplan) do
--      texline(to_latex(point.icaoname) .. " & " .. to_latex(point.altstr) .. " \\\\")
--   end
--   texline("\\end{tabular}")
--
-- In a Lua string, "\\" is one backslash, so "\\\\" is the LaTeX command \\ (new line).
--
-- Everything that is local to this file is not part of the interface and may change.


-- Options ------------------------------------------------------------------------------------------

--- Values of the options that the format's package.json declares.
-- Read-only, with a value for every declared option: a string (types string and choice), a number
-- (integer) or a boolean. pairs(options) lists them. Reading an option that is not declared and
-- changing an option are errors.
-- @usage if options.distref == "mid" then ... end
do
   local values = plog_option_values or {}
   plog_option_values = nil
   options = setmetatable({}, {
      __index = function(_, name)
         local value = values[name]
         if value == nil then
            error("PLOG option " .. tostring(name) .. " is not declared in package.json", 2)
         end
         return value
      end,
      __newindex = function(_, name)
         error("PLOG option " .. tostring(name) .. " cannot be changed", 2)
      end,
      __pairs = function()
         -- an iterator that does not hand out the table with the values
         return function(_, name) return next(values, name) end, nil, nil
      end,
      __metatable = false
   })
end


-- Files of the package -----------------------------------------------------------------------------

--- Path of a file of the format's package.
-- @param name path of the file inside the package, with "/" between directories
-- @return the path to use in LaTeX code
-- @usage texline("\\includegraphics[width=5cm]{" .. plog_asset("assets/diagram.pdf") .. "}")
function plog_asset(name)
   if type(name) ~= "string" then
      error("PLOG: the name of a package file must be a string, not " .. type(name), 2)
   end
   -- the package has no files elsewhere: such a path would only work on the author's computer
   if name:find("^/") or name:find("\\", 1, true) or ("/" .. name .. "/"):find("/../", 1, true) then
      error("PLOG: " .. name .. " is not a path inside the package", 2)
   end
   local path = (os.getenv("PLOG_PACKAGE") or ".") .. "/" .. name
   if not lfs.isfile(path) then
      error("PLOG: the package has no file " .. name, 2)
   end
   return path
end

--- Run another Lua file of the format's package.
-- @param name path of the file inside the package, see plog_asset()
-- @return what the file returns
-- @usage plog_include("table.lua")
function plog_include(name)
   return dofile(plog_asset(name))
end


-- Output -------------------------------------------------------------------------------------------

--- Print LaTeX code.
-- The code goes to the document and, for diagnosis, to the output of LaTeX. It may have several lines.
-- As in a LaTeX file, an empty line ends the paragraph, and "%" at the end of a line avoids a space.
-- The code is used as it is: pass text that comes from the data through to_latex() first.
-- @param line string or number
function texline(line)
   if type(line) ~= "string" and type(line) ~= "number" then
      error("texline() needs a string, not " .. type(line), 2)
   end
   line = tostring(line)
   if tex ~= nil and tex.print then
      -- TeX ignores the rest of a string after a line break, so print the lines one by one
      for part in (line:gsub("\n$", "") .. "\n"):gmatch("(.-)\n") do
         tex.print(part)
      end
   end
   io.write(line, "\n")
end


-- Text ---------------------------------------------------------------------------------------------

--- The value, or an empty string if it is nil.
-- Fields of the data that are unknown or do not apply are nil, which ".." does not accept.
-- to_latex() accepts nil, too.
-- @usage texline("TAS " .. unnilstring(point.tasstr))
function unnilstring(value)
   if value == nil then
      return ""
   end
   return value
end

do
   -- LaTeX code of characters below LAST_DIRECT that cannot be printed as they are
   local ESCAPES = {
      ["\\"] = "\\textbackslash{}",
      ["~"] = "\\textasciitilde{}",
      ["^"] = "\\textasciicircum{}",
      ["<"] = "\\textless{}",
      [">"] = "\\textgreater{}",
      ["&"] = "\\&",
      ["%"] = "\\%",
      ["$"] = "\\$",
      ["#"] = "\\#",
      ["_"] = "\\_",
      ["{"] = "\\{",
      ["}"] = "\\}",
      -- after \\, "[" would start an optional argument and "*" would vanish
      ["["] = "{[}",
      ["*"] = "{*}",
      -- line breaks and tabs
      ["\t"] = " ",
      ["\n"] = " ",
      ["\r"] = " ",
      -- no-break space and soft hyphen
      [utf8.char(0xA0)] = "~",
      [utf8.char(0xAD)] = "\\-",
   }
   -- the characters up to here (Latin letters) are in every font of the briefing pack
   local LAST_DIRECT = 0x24F
   -- first and last combining accent; they stay together with their letter
   local ACCENTS = { 0x300, 0x36F }
   -- replacements for characters that fonts often lack: hyphens, and invisible characters
   local REPLACEMENTS = {
      [0x2010] = "-", [0x2011] = "-",
      [0x200B] = "", [0x200C] = "", [0x200D] = "", [0x200E] = "", [0x200F] = "",
      [0x202A] = "", [0x202B] = "", [0x202C] = "", [0x202D] = "", [0x202E] = "",
      [0x2060] = "", [0xFE0E] = "", [0xFE0F] = "", [0xFEFF] = "",
   }

   -- LaTeX code of the character with the code c
   local function latex_char(c)
      if c < 0x20 or (c >= 0x7F and c < 0xA0) then
         return "" -- control characters
      elseif c <= LAST_DIRECT or (c >= ACCENTS[1] and c <= ACCENTS[2]) then
         return utf8.char(c)
      end
      -- \bpackchar, defined in the preamble of the briefing pack, looks for a font that has the character
      return REPLACEMENTS[c] or ("\\bpackchar{" .. c .. "}")
   end

   --- LaTeX code that prints a text exactly as it is.
   -- Use it for every text from the data that is not known to be harmless: names of persons,
   -- aerodromes and points, remarks, descriptions, the flight plan. A single "&" or "%" in such a text
   -- would otherwise break the PLOG. Don't use it on LaTeX code, or twice on the same text.
   -- Two or three hyphens become a dash, as usual in LaTeX. Line breaks become spaces. A character that
   -- no font of the briefing pack has is printed as "?".
   -- @param text string or number; nil gives an empty string. More arguments are ignored, so
   --    to_latex(string.gsub(...)) works
   -- @return LaTeX code
   -- @usage texline("PIC: " .. to_latex(picname))
   function to_latex(text)
      if text == nil then
         return ""
      elseif type(text) ~= "string" and type(text) ~= "number" then
         error("to_latex() needs a string, not " .. type(text), 2)
      end
      text = tostring(text)
      local result = {}
      local pos = 1
      while pos <= #text do
         -- the valid UTF-8 text from pos on ends before the byte "invalid", if there is one
         local _, invalid = utf8.len(text, pos)
         for _, c in utf8.codes(text:sub(pos, (invalid or 0) - 1)) do
            local char = utf8.char(c)
            result[#result + 1] = ESCAPES[char] or latex_char(c)
         end
         if not invalid then
            break
         end
         -- the text is not UTF-8 there; most likely it is Latin-1
         local byte = text:byte(invalid)
         result[#result + 1] = ESCAPES[utf8.char(byte)] or latex_char(byte)
         pos = invalid + 1
      end
      return table.concat(result)
   end
end


-- Development --------------------------------------------------------------------------------------

do
   -- sort numbers before other keys, so that the output is always in the same order
   local function key_before(a, b)
      if type(a) == "number" and type(b) == "number" then
         return a < b
      elseif type(a) == "number" or type(b) == "number" then
         return type(a) == "number"
      end
      return tostring(a) < tostring(b)
   end

   -- show value as "label = value"; parents holds the tables around it
   local function show(label, value, indent, parents)
      if type(value) == "string" then
         print(indent .. label .. string.format("%q", value))
      elseif type(value) ~= "table" then
         print(indent .. label .. tostring(value))
      elseif parents[value] then
         print(indent .. label .. "(contains itself)")
      else
         parents[value] = true
         local keys = {}
         for key in pairs(value) do
            keys[#keys + 1] = key
         end
         table.sort(keys, key_before)
         print(indent .. label .. "{")
         for _, key in ipairs(keys) do
            show("[" .. tostring(key) .. "] = ", value[key], indent .. "  ", parents)
         end
         print(indent .. "}")
         parents[value] = nil
      end
   end

   --- Show a value, with everything in it if it is a table, in the output of LaTeX.
   -- For finding out what the data has, while developing a format; it prints nothing to the document.
   -- @usage print_r(fplan[1])
   function print_r(value)
      show("", value, "", {})
   end
end
