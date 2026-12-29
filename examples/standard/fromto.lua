-- offset of the point a leg starts from: a leg's values are printed with its start (0) or its end (1)
local plogmode = options.distref == "to" and 1 or 0

texline("\\newlength{\\plogcolwaypointwidth}")
texline("\\newlength{\\plogcolaltwidth}")
texline("\\newlength{\\plogcollatlonwidth}")
texline("\\newlength{\\plogcolmagwidth}")
texline("\\newlength{\\plogcoltruewidth}")
texline("\\newlength{\\plogcoldistwidth}")
texline("\\newlength{\\plogcolfuelwidth}")
texline("\\newlength{\\plogcolgswidth}")
texline("\\newlength{\\plogcoletewidth}")
texline("\\newlength{\\plogcoletawidth}")
texline("\\newlength{\\plogcoltaswidth}")
texline("\\newlength{\\plogcolatmowidth}")
texline("")
texline("\\setlength{\\plogcolwaypointwidth}{\\linewidth}")
texline("\\settowidth{\\plogcolaltwidth}{Altitude}")
texline("\\settowidth{\\plogcollatlonwidth}{\\narrowfont{}W888 88.88}")
texline("\\settowidth{\\plogcolmagwidth}{888}")
texline("\\settowidth{\\plogcoltruewidth}{888}")
texline("\\settowidth{\\plogcoldistwidth}{Dist R}")
texline("\\settowidth{\\plogcolfuelwidth}{Fuel R}")
texline("\\settowidth{\\plogcolgswidth}{(888)}")
texline("\\settowidth{\\plogcoletewidth}{88:88}")
texline("\\settowidth{\\plogcoletawidth}{88:88}")
texline("\\settowidth{\\plogcoltaswidth}{\\narrowfont{}8888/88.8}")
texline("\\settowidth{\\plogcolatmowidth}{8888/-88}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolaltwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcollatlonwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolmagwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoltruewidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoldistwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolfuelwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolgswidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoletewidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoletawidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoltaswidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolatmowidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-24.0\\tabcolsep}")
texline("")
texline("\\addtolength{\\plogcolwaypointwidth}{-11.0\\arrayrulewidth}")
texline("")
texline("\\newlength{\\plogtablefullwidth}")
texline("\\setlength{\\plogtablefullwidth}{\\plogcolwaypointwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolaltwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcollatlonwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolmagwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoltruewidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoldistwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolfuelwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolgswidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoletewidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoletawidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoltaswidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolatmowidth}")
texline("\\addtolength{\\plogtablefullwidth}{22.0\\tabcolsep}")
texline("\\addtolength{\\plogtablefullwidth}{11.0\\arrayrulewidth}")
texline("")
local tblstart = "\\noindent\\begin{tabular}{|p{\\plogcolwaypointwidth}|p{\\plogcolaltwidth}|p{\\plogcollatlonwidth}|p{\\plogcolmagwidth}|p{\\plogcoltruewidth}|" ..
   "p{\\plogcoldistwidth}|p{\\plogcolfuelwidth}|p{\\plogcolgswidth}|p{\\plogcoletewidth}|p{\\plogcoletawidth}|p{\\plogcoltaswidth}|p{\\plogcolatmowidth}|}"
local tblend = "\\end{tabular}"
texline(tblstart)
texline("  \\hline")
local t = "  \\rowcolor[gray]{0.8}\\multicolumn{12}{|p{\\plogtablefullwidth}|}{{\\bf Navigation Log} "
if #fplan >= 1 then
   t = t .. to_latex(fplan[1].icaoname) .. " $\\rightarrow$ " .. to_latex(fplan[#fplan].icaoname)
end
t = t .. "\\hfill\\href{" .. service.link .. "}{" .. to_latex(service.name) .. "}} \\\\"
texline(t)
texline("  \\hline")
t = "  \\rowcolor[gray]{1.0}\\multicolumn{12}{|l|}{"
if #fplan >= 1 then
   t = t .. "Dep " .. string.sub(fplan[1].timestr, 1, 10) .. " " .. string.sub(fplan[1].timestr, 12, 16)
   t = t .. "Z DA " .. math.floor(fplan[1].densityalt + 0.5) .. "ft Arr "
   t = t .. string.sub(fplan[#fplan].timestr, 1, 10) .. " " .. string.sub(fplan[#fplan].timestr, 12, 16)
   t = t .. "Z DA " .. math.floor(fplan[#fplan].densityalt + 0.5) .. "ft "
end
t = t .. "Enroute " .. fplan.enrtimestr .. "} \\\\"
texline(t)
texline("  \\hline")
t = "  \\rowcolor[gray]{0.9}\\multicolumn{12}{|p{\\plogtablefullwidth}|}{"
if (gfs.minreftimestr and gfs.maxreftimestr) or (gfs.minefftimestr and gfs.maxefftimestr) then
   t = t .. "WX: GFS"
   if gfs.minreftimestr and gfs.maxreftimestr then
      t = t .. " RefTime " .. string.sub(gfs.minreftimestr, 1, 10) .. " " .. string.sub(gfs.minreftimestr, 12, 13) .. "Z"
      if gfs.minreftimestr ~= gfs.maxreftimestr then
         t = t .. "--"
         if string.sub(gfs.minreftimestr, 1, 10) ~= string.sub(gfs.maxreftimestr, 1, 10) then
            t = t .. string.sub(gfs.maxreftimestr, 1, 10) .. " "
         end
         t = t .. string.sub(gfs.maxreftimestr, 12, 13) .. "Z"
      end
   end
   if gfs.minefftimestr and gfs.maxefftimestr then
      t = t .. " EffTime " .. string.sub(gfs.minefftimestr, 1, 10) .. " " .. string.sub(gfs.minefftimestr, 12, 13) .. "Z"
      if gfs.minefftimestr ~= gfs.maxefftimestr then
         t = t .. "--"
         if string.sub(gfs.minefftimestr, 1, 10) ~= string.sub(gfs.maxefftimestr, 1, 10) then
            t = t .. string.sub(gfs.maxefftimestr, 1, 10) .. " "
         end
         t = t .. string.sub(gfs.maxefftimestr, 12, 13) .. "Z"
      end
   end
end
t = t .. "} \\\\"
texline(t)
texline("  \\hline")
texline("  \\rowcolor[gray]{1.0}\\multicolumn{12}{|l|}{{\\bf ATIS}} \\\\[12ex]")
texline("  \\hline")
texline("  \\rowcolor[gray]{0.9}\\multicolumn{12}{|l|}{{\\bf ATC Flightplan}} \\\\*")
t = "  \\rowcolor[gray]{0.9}\\multicolumn{12}{|p{\\plogtablefullwidth}|}{"
t = t .. atcfpl_text() .. "} \\\\"
texline(t)
texline("  \\hline")
texline("  \\rowcolor[gray]{1.0}\\multicolumn{12}{|l|}{{\\bf Clearance}} \\\\[12ex]")
texline("  \\hline")
local tblhdr1 = "  \\rowcolor[gray]{0.8}Waypoint & Altitude & Latitude & MT & TT & Dist L & Fuel L & GS & ETE & ETA & TAS & Wind \\\\*%"
texline(tblhdr1)
local tblhdr2 = "  \\rowcolor[gray]{0.8}Route & Freq & Longitude & MH & TH & Dist R & Fuel R & Terr & ATE & ATA & "
if has_eng_rpmmp then
   tblhdr2 = tblhdr2 .. "{\\narrowfont{}RPM/MP}"
elseif has_eng_bhp then
   tblhdr2 = tblhdr2 .. "BHP"
else
   tblhdr2 = tblhdr2 .. "Engine"
end
tblhdr2 = tblhdr2 .. " & QFF/T \\\\\\hline%"
texline(tblhdr2)

local rowcol = false
local maxrows = MAXROWS
local rowcnt = FIRSTROW

for idx = 1, #fplan do
   if rowcnt >= maxrows then
      texline(tblend)
      texline(tblstart)
      texline("  \\hline")
      texline(tblhdr1)
      texline(tblhdr2)
      rowcnt = 0
      rowcol = false
   end
   local rcol = ""
   if rowcol then
      rcol = "\\rowcolor[gray]{0.9}"
   end
   rowcol = not rowcol
   rowcnt = rowcnt + 1
   local pidx = idx - plogmode
   if pidx >= #fplan then
      pidx = 0
   end
   t = "\\truncate[]{\\plogcolwaypointwidth}{" .. to_latex(fplan[idx].icaoname)
   t = t .. "} & \\multicolumn{1}{r|}{"
   if fplan[idx].climb == "begin" then
      t = t .. "$\\underline{\\uparrow}$"
   elseif fplan[idx].climb == "end" then
      t = t .. "$\\overline{\\uparrow}$"
   elseif fplan[idx].climb == "continue" then
      t = t .. "$\\uparrow$"
   end
   if fplan[idx].descent == "begin" then
      t = t .. "$\\overline{\\downarrow}$"
   elseif fplan[idx].descent == "end" then
      t = t .. "$\\underline{\\downarrow}$"
   elseif fplan[idx].descent == "continue" then
      t = t .. "$\\downarrow$"
   end
   if fplan[idx].climb == "continue" or fplan[idx].descent == "continue" then
      t = t .. fplan[idx].ta
   elseif fplan[idx].altstd then
      t = t .. fplan[idx].altstr
   else
      t = t .. fplan[idx].alt
   end
   t = t .. "} & {\\narrowfont{}" .. fplan[idx].latstr
   t = t .. "} & "
   if pidx < 1 then
      t = t .. " & & \\multicolumn{2}{r|}{" .. to_latex(fplan.fuelname) .. " " .. to_latex(fplan.fuelunit)
      t = t .. "} & & \\multicolumn{1}{r|}{" .. fplan.enrtimestr .. "} & & & "
   else
      t = t .. "\\multicolumn{1}{r|}{" .. fplan[pidx].mtstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[pidx].ttstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[pidx].diststr
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[pidx].pathfuelstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. unnilstring(fplan[pidx].gsstr)
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[pidx].pathtimestr
      t = t .. "} & & \\multicolumn{1}{r|}{" .. unnilstring(fplan[pidx].tasstr)
      t = t .. "} & "
   end
   t = t .. fplan[idx].winddirstr .. "/" .. fplan[idx].windspeedstr
   texline(rcol .. t .. " \\\\*")
   t = ""
   if pidx >= 1 then
      if not fplan[pidx].ifr then
         t = "VFR"
      elseif fplan[pidx].pathname == "" then
         t = "DCT"
      else
         t = to_latex(fplan[pidx].pathname)
      end
   end
   t = t .. " & " .. fplan[idx].freqstr
   t = t .. " & {\\narrowfont{}" .. fplan[idx].lonstr
   t = t .. "} & "
   if pidx < 1 then
      t = t .. " & & \\multicolumn{1}{r|}{" .. fplan[1].remdiststr
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[1].remfuelstr
   else
      t = t .. "\\multicolumn{1}{r|}{" .. fplan[pidx].mhstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[pidx].thstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[idx].remdiststr
      t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[idx].remfuelstr
   end
   t = t .. "} & "
   if pidx < 1 then
      t = t .. " & & & & "
   else
      if fplan[pidx].terrain then
         t = t .. "\\multicolumn{1}{r|}{\\narrowfont{}" .. fplan[pidx].terrain .. "}"
      end
      t = t .. " & & & \\multicolumn{1}{r|}{"
      if has_eng_rpmmp then
         if fplan[pidx].rpmstr then
            t = t .. "\\narrowfont{}" .. fplan[pidx].rpmstr
            if fplan[pidx].mpstr then
               t = t .. "/" .. fplan[pidx].mpstr
            end
         end
      elseif has_eng_bhp then
         if fplan[pidx].bhpstr then
            t = t .. fplan[pidx].bhpstr
         end
      else
         if fplan[pidx].engineprofile then
            t = t .. "\\truncate[]{\\plogcoltaswidth}{\\narrowfont{}" .. to_latex(fplan[pidx].engineprofile) .. "}"
         end
      end
      t = t .. "} & "
   end
   t = t .. fplan[idx].qffstr .. "/" .. fplan[idx].oatstr
   texline(rcol .. t .. " \\\\\\hline")
end

for aidx = 1, #fplan.alt do
   local alt = fplan.alt[aidx]
   if #alt >= 1 then
      if rowcnt + 1 >= maxrows then
         texline(tblend)
         texline(tblstart)
         texline("  \\hline")
         texline(tblhdr1)
         texline(tblhdr2)
         rowcnt = 0
      end
      rowcnt = rowcnt + 1
      rowcol = false
      local t = "\\rowcolor[gray]{0.8}\\multicolumn{12}{|l|}{{\\bf Alternate} "
      if #fplan >= 1 then
         t = t .. to_latex(fplan[#fplan].icaoname) .. " $\\rightarrow$ " .. to_latex(alt[#alt].icaoname)
      end
      t = t .. "} \\\\\\hline"
      texline(t)
      for idx = 1, #alt do
         if rowcnt >= maxrows then
            texline(tblend)
            texline(tblstart)
            texline("  \\hline")
            texline(tblhdr1)
            texline(tblhdr2)
            rowcnt = 0
            rowcol = false
         end
         local rcol = ""
         if rowcol then
            rcol = "\\rowcolor[gray]{0.9}"
         end
         rowcol = not rowcol
         rowcnt = rowcnt + 1
         local pidx = idx - plogmode
         if pidx >= #alt then
            pidx = 0
         end
         t = "\\truncate[]{\\plogcolwaypointwidth}{" .. to_latex(alt[idx].icaoname)
         t = t .. "} & \\multicolumn{1}{r|}{"
         if alt[idx].climb == "begin" then
            t = t .. "$\\underline{\\uparrow}$"
         elseif alt[idx].climb == "end" then
            t = t .. "$\\overline{\\uparrow}$"
         elseif alt[idx].climb == "continue" then
            t = t .. "$\\uparrow$"
         end
         if alt[idx].descent == "begin" then
            t = t .. "$\\overline{\\downarrow}$"
         elseif alt[idx].descent == "end" then
            t = t .. "$\\underline{\\downarrow}$"
         elseif alt[idx].descent == "continue" then
            t = t .. "$\\downarrow$"
         end
         if alt[idx].climb == "continue" or alt[idx].descent == "continue" then
            t = t .. alt[idx].ta
         elseif alt[idx].altstd then
            t = t .. alt[idx].altstr
         else
            t = t .. alt[idx].alt
         end
         t = t .. "} & {\\narrowfont{}" .. alt[idx].latstr
         t = t .. "} & "
         if pidx < 1 then
            t = t .. " & & \\multicolumn{2}{r|}{" .. to_latex(alt.fuelname) .. " " .. to_latex(alt.fuelunit)
            t = t .. "} & & \\multicolumn{1}{r|}{" .. alt.enrtimestr .. "} & & & "
         else
            t = t .. "\\multicolumn{1}{r|}{" .. alt[pidx].mtstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[pidx].ttstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[pidx].diststr
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[pidx].pathfuelstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. unnilstring(alt[pidx].gsstr)
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[pidx].pathfuelstr
            t = t .. "} & & \\multicolumn{1}{r|}{" .. unnilstring(alt[pidx].tasstr)
            t = t .. "} & "
         end
         t = t .. alt[idx].winddirstr .. "/" .. alt[idx].windspeedstr
         texline(rcol .. t .. " \\\\*")
         t = ""
         if pidx >= 1 then
            if not alt[pidx].ifr then
               t = "VFR"
            elseif alt[pidx].pathname == "" then
               t = "DCT"
            else
               t = to_latex(alt[pidx].pathname)
            end
         end
         t = t .. " & " .. alt[idx].freqstr
         t = t .. " & {\\narrowfont{}" .. alt[idx].lonstr
         t = t .. "} & "
         if pidx < 1 then
            t = t .. " & & \\multicolumn{1}{r|}{" .. alt[1].remdiststr
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[1].remfuelstr
         else
            t = t .. "\\multicolumn{1}{r|}{" .. alt[pidx].mhstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[pidx].thstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[idx].remdiststr
            t = t .. "} & \\multicolumn{1}{r|}{" .. alt[idx].remfuelstr
         end
         t = t .. "} & "
         if pidx < 1 then
            t = t .. " & & & & "
         else
            if alt[pidx].terrain then
               t = t .. "\\multicolumn{1}{r|}{\\narrowfont{}" .. alt[pidx].terrain .. "}"
            end
            t = t .. " & & & \\multicolumn{1}{r|}{"
            if has_eng_rpmmp then
               t = t .. "\\narrowfont{}" .. alt[pidx].rpmstr .. "/" .. alt[pidx].mpstr
            elseif has_eng_bhp then
               if alt[pidx].bhpstr then
                  t = t .. alt[pidx].bhpstr
               end
            else
               t = t .. "\\truncate[]{\\plogcoltaswidth}{\\narrowfont{}" .. to_latex(alt[pidx].engineprofile) .. "}"
            end
            t = t .. "} & "
         end
         t = t .. alt[idx].qffstr .. "/" .. alt[idx].oatstr
         texline(rcol .. t .. " \\\\\\hline")
      end
   end
end
texline(tblend)
