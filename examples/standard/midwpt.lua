fueldist = 100
legfueldist = 100
for idx = 1,#fplan do
   fueldist = math.max(fueldist, math.max(fplan[idx].remdist, fplan[idx].remfuel))
end
for idx = 1,#fplan-1 do
   legfueldist = math.max(legfueldist, math.max(fplan[idx].dist, fplan[idx].pathfuel))
end
for aidx = 1, #fplan.alt do
   local alt = fplan.alt[aidx]
   for idx = 1,#alt do
      fueldist = math.max(fueldist, math.max(alt[idx].remdist, alt[idx].remfuel))
   end
   for idx = 1,#alt-1 do
      legfueldist = math.max(legfueldist, math.max(alt[idx].dist, alt[idx].pathfuel))
   end
end
if fueldist >= 2000 then
   fueldist = "8888.8"
elseif fueldist >= 1000 then
   fueldist = "1888.8"
elseif fueldist >= 200 then
   fueldist = "888.8"
elseif fueldist >= 100 then
   fueldist = "188.8"
else
   fueldist = "88.8"
end
if legfueldist >= 2000 then
   legfueldist = "8888.8"
elseif legfueldist >= 1000 then
   legfueldist = "1888.8"
elseif legfueldist >= 200 then
   legfueldist = "888.8"
elseif legfueldist >= 100 then
   legfueldist = "188.8"
else
   legfueldist = "88.8"
end
texline("\\newlength{\\plogcolwaypointwidth}")
texline("\\newlength{\\plogcolaltwidth}")
texline("\\newlength{\\plogcollatlonwidth}")
texline("\\newlength{\\plogcoldistfuelwidth}")
texline("\\newlength{\\plogcolmagwidth}")
texline("\\newlength{\\plogcoltruewidth}")
texline("\\newlength{\\plogcollegdistfuelwidth}")
texline("\\newlength{\\plogcolgswidth}")
texline("\\newlength{\\plogcoletewidth}")
texline("\\newlength{\\plogcoletawidth}")
texline("\\newlength{\\plogcoltaswidth}")
texline("\\newlength{\\plogcolatmowidth}")
texline("")
texline("\\setlength{\\plogcolwaypointwidth}{\\linewidth}")
texline("\\settowidth{\\plogcolaltwidth}{\\narrowfont{}888.888}")
texline("\\settowidth{\\plogcollatlonwidth}{\\narrowfont{}W888 88.88}")
texline("\\settowidth{\\plogcoldistfuelwidth}{" .. fueldist .. "}")
texline("\\settowidth{\\plogcolmagwidth}{888}")
texline("\\settowidth{\\plogcoltruewidth}{888}")
texline("\\settowidth{\\plogcollegdistfuelwidth}{" .. legfueldist .. "}")
texline("\\settowidth{\\plogcolgswidth}{(888)}")
texline("\\settowidth{\\plogcoletewidth}{88:88}")
texline("\\settowidth{\\plogcoletawidth}{88:88}")
texline("\\settowidth{\\plogcoltaswidth}{\\narrowfont{}8888/88.8}")
texline("\\settowidth{\\plogcolatmowidth}{\\narrowfont{}8888/-88}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolaltwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcollatlonwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoldistfuelwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoletawidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoletewidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolmagwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcoltruewidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcollegdistfuelwidth}")
texline("\\addtolength{\\plogcolwaypointwidth}{-\\plogcolgswidth}")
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
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoldistfuelwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoletawidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoletewidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolmagwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoltruewidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcollegdistfuelwidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolgswidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcoltaswidth}")
texline("\\addtolength{\\plogtablefullwidth}{\\plogcolatmowidth}")
texline("\\addtolength{\\plogtablefullwidth}{22.0\\tabcolsep}")
texline("\\addtolength{\\plogtablefullwidth}{11.0\\arrayrulewidth}")
texline("")
local tblstart = "\\noindent\\begin{tabular}{|p{\\plogcolwaypointwidth}|p{\\plogcolaltwidth}|p{\\plogcollatlonwidth}|p{\\plogcoldistfuelwidth}|p{\\plogcoletawidth}|p{\\plogcoletewidth}|p{\\plogcolmagwidth}|p{\\plogcoltruewidth}|p{\\plogcollegdistfuelwidth}|p{\\plogcolgswidth}|p{\\plogcoltaswidth}|p{\\plogcolatmowidth}|}"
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
local tblhdr1 = "  \\rowcolor[gray]{0.8}Waypoint & {\\narrowfont{}Altitude} & Latitude & Dist & ETA & ETE & MT & TT & Dist & GS & TAS & Wind \\\\*%"
texline(tblhdr1)
local tblhdr2 = "  \\rowcolor[gray]{0.8}Route & Freq & Longitude & Fuel & ATA & ATE & MH & TH & Fuel & Terr & "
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

local idx = 1
while idx <= #fplan do
   local pgbreakp = rowcnt >= maxrows
   if pgbreakp then
      texline(tblend)
      texline(tblstart)
      texline("  \\hline")
      texline(tblhdr1)
      texline(tblhdr2)
      rowcnt = 0
      rowcol = false
   end
   if idx == 1 then
      pgbreakp = true
   end
   rowcnt = rowcnt + 1
   local rcol = ""
   local pcol = ""
   local ncol = ""
   if rowcol then
      rcol = "\\cellcolor[gray]{0.9}"
      pcol = rcol
   else
      ncol = "\\cellcolor[gray]{0.9}"
   end
   rowcol = not rowcol
   local pgbreakn = rowcnt >= maxrows and idx < #fplan
   local pidx = idx - 1
   local nidx = idx
   if pgbreakp then
      pidx = 0
      pcol = ""
   end
   if pgbreakn or idx >= #fplan then
      nidx = 0
      ncol = ""
   end
   t = rcol .. "\\truncate[]{\\plogcolwaypointwidth}{"
   if string.len(fplan[idx].icaoname) > 5 then
      t = t .. "\\narrowfont{}"
   end
   t = t .. to_latex(fplan[idx].icaoname)
   t = t .. "} & \\multicolumn{1}{r|}{" .. rcol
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
   t = t .. "} & " .. rcol .. "{\\narrowfont{}" .. fplan[idx].latstr
   t = t .. "} & \\multicolumn{1}{r|}{" .. rcol .. fplan[idx].remdiststr
   t = t .. "} & " .. rcol .. " & "
   if pidx >= 1 then
      t = t .. pcol .. " & \\multicolumn{1}{r|}{" .. pcol .. fplan[pidx].mhstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. pcol .. fplan[pidx].thstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. pcol .. fplan[pidx].pathfuelstr
      t = t .. "} & "
      if fplan[pidx].terrain then
         t = t .. "\\multicolumn{1}{r|}{" .. pcol .. "\\narrowfont{}" .. fplan[pidx].terrain .. "}"
      else
         t = t .. pcol
      end
      t = t .. " & \\multicolumn{1}{r|}{" .. pcol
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
   elseif idx == 1 then
      t = t .. "\\multicolumn{1}{r}{" .. fplan.enrtimestr .. "} & \\multicolumn{2}{l}{Enroute} & "
      t = t .. "\\multicolumn{3}{l|}{" .. to_latex(fplan.fuelname) .. " " .. to_latex(fplan.fuelunit) .. "} & "
   else
      t = t .. " & & & & & & "
   end
   t = t .. rcol .. "{\\narrowfont{}" .. fplan[idx].winddirstr .. "/" .. fplan[idx].windspeedstr .. "}"
   texline(t .. " \\\\\\hhline{|~|~|~|~|~|-|-|-|-|-|-|~|}")
   t = rcol
   if nidx >= 1 then
      if not fplan[nidx].ifr then
         t = t .. "VFR"
      elseif fplan[nidx].pathname == "" then
         t = t .. "DCT"
      else
         t = t .. to_latex(fplan[nidx].pathname)
      end
   end
   t = t .. " & " .. rcol .. "{"
   if string.len(fplan[idx].freqstr) > 3 then
      t = t .. "\\narrowfont{}"
   end
   t = t .. fplan[idx].freqstr
   t = t .. "} & " .. rcol .. "{\\narrowfont{}" .. fplan[idx].lonstr
   t = t .. "} & \\multicolumn{1}{r|}{" .. rcol .. fplan[idx].remfuelstr
   t = t .. "} & " .. rcol .. " & "
   if nidx >= 1 then
      t = t .. "\\multicolumn{1}{r|}{" .. ncol .. fplan[nidx].pathtimestr
      t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. fplan[nidx].mtstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. fplan[nidx].ttstr
      t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. fplan[nidx].diststr
      t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. unnilstring(fplan[nidx].gsstr)
      t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. unnilstring(fplan[nidx].tasstr)
      t = t .. "} & "
   else
      t = t .. " & & & & & & "
   end
   t = t .. rcol .. "{\\narrowfont{}" .. fplan[idx].qffstr .. "/" .. fplan[idx].oatstr .. "}"
   -- FIXME
   --t = t .. " & & \\multicolumn{1}{r|}{" .. fplan[1].remdiststr
   --t = t .. "} & \\multicolumn{1}{r|}{" .. fplan[1].remfuelstr
   if not pgbreakn then
      idx = idx + 1
   end
   if pgbreakn or idx > #fplan then
      texline(t .. " \\\\\\hline")
   else
      texline(t .. " \\\\\\hhline{|-|-|-|-|-|~|~|~|~|~|~|-|}")
   end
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
      local idx = 1
      while idx <= #alt do
         local pgbreakp = rowcnt >= maxrows
         if pgbreakp then
            texline(tblend)
            texline(tblstart)
            texline("  \\hline")
            texline(tblhdr1)
            texline(tblhdr2)
            rowcnt = 0
            rowcol = false
         end
         if idx == 1 then
            pgbreakp = true
         end
         rowcnt = rowcnt + 1
         local rcol = ""
         local pcol = ""
         local ncol = ""
         if rowcol then
            rcol = "\\cellcolor[gray]{0.9}"
            pcol = rcol
         else
            ncol = "\\cellcolor[gray]{0.9}"
         end
         rowcol = not rowcol
         local pgbreakn = rowcnt >= maxrows
         local pidx = idx - 1
         local nidx = idx
         if pgbreakp then
            pidx = 0
            pcol = ""
         end
         if pgbreakn or idx >= #alt then
            nidx = 0
            ncol = ""
         end
         t = rcol .. "\\truncate[]{\\plogcolwaypointwidth}{"
         if string.len(alt[idx].icaoname) > 5 then
            t = t .. "\\narrowfont{}"
         end
         t = t .. to_latex(alt[idx].icaoname)
         t = t .. "} & \\multicolumn{1}{r|}{" .. rcol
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
         t = t .. "} & " .. rcol .. "{\\narrowfont{}" .. alt[idx].latstr
         t = t .. "} & \\multicolumn{1}{r|}{" .. rcol .. alt[idx].remdiststr
         t = t .. "} & " .. rcol .. " & "
         if pidx >= 1 then
            t = t .. pcol .. " & \\multicolumn{1}{r|}{" .. pcol .. alt[pidx].mhstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. pcol .. alt[pidx].thstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. pcol .. alt[pidx].pathfuelstr
            t = t .. "} & "
            if alt[pidx].terrain then
               t = t .. "\\multicolumn{1}{r|}{" .. pcol .. "\\narrowfont{}" .. alt[pidx].terrain .. "}"
            else
               t = t .. pcol
            end
            t = t .. " & \\multicolumn{1}{r|}{" .. pcol
            if has_eng_rpmmp then
               if alt[pidx].rpmstr then
                  t = t .. "\\narrowfont{}" .. alt[pidx].rpmstr
                  if alt[pidx].mpstr then
                     t = t .. "/" .. alt[pidx].mpstr
                  end
               end
            elseif has_eng_bhp then
               if alt[pidx].bhpstr then
                  t = t .. alt[pidx].bhpstr
               end
            else
               if alt[pidx].engineprofile then
                  t = t .. "\\truncate[]{\\plogcoltaswidth}{\\narrowfont{}" .. to_latex(alt[pidx].engineprofile) .. "}"
               end
            end
            t = t .. "} & "
         elseif idx == 1 then
            t = t .. "\\multicolumn{1}{r}{" .. alt.enrtimestr .. "} & \\multicolumn{2}{l}{Enroute} & "
            t = t .. "\\multicolumn{3}{l|}{" .. to_latex(alt.fuelname) .. " " .. to_latex(alt.fuelunit) .. "} & "
         else
            t = t .. " & & & & & & "
         end
         t = t .. rcol .. "{\\narrowfont{}" .. alt[idx].winddirstr .. "/" .. alt[idx].windspeedstr .. "}"
         texline(t .. " \\\\\\hhline{|~|~|~|~|~|-|-|-|-|-|-|~|}")
         t = rcol
         if nidx >= 1 then
            if not alt[nidx].ifr then
               t = t .. "VFR"
            elseif alt[nidx].pathname == "" then
               t = t .. "DCT"
            else
               t = t .. to_latex(alt[nidx].pathname)
            end
         end
         t = t .. " & " .. rcol .. "{"
         if string.len(alt[idx].freqstr) > 3 then
            t = t .. "\\narrowfont{}"
         end
         t = t .. alt[idx].freqstr
         t = t .. "} & " .. rcol .. "{\\narrowfont{}" .. alt[idx].lonstr
         t = t .. "} & \\multicolumn{1}{r|}{" .. rcol .. alt[idx].remfuelstr
         t = t .. "} & " .. rcol .. " & "
         if nidx >= 1 then
            t = t .. "\\multicolumn{1}{r|}{" .. ncol .. alt[nidx].pathtimestr
            t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. alt[nidx].mtstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. alt[nidx].ttstr
            t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. alt[nidx].diststr
            t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. unnilstring(alt[nidx].gsstr)
            t = t .. "} & \\multicolumn{1}{r|}{" .. ncol .. unnilstring(alt[nidx].tasstr)
            t = t .. "} & "
         else
            t = t .. " & & & & & & "
         end
         t = t .. rcol .. "{\\narrowfont{}" .. alt[idx].qffstr .. "/" .. alt[idx].oatstr .. "}"
         -- FIXME
         --t = t .. " & & \\multicolumn{1}{r|}{" .. alt[1].remdiststr
         --t = t .. "} & \\multicolumn{1}{r|}{" .. alt[1].remfuelstr
         if not pgbreakn then
            idx = idx + 1
         end
         if pgbreakn or idx > #alt then
            texline(t .. " \\\\\\hline")
         else
            texline(t .. " \\\\\\hhline{|-|-|-|-|-|~|~|~|~|~|~|-|}")
         end
      end
   end
end
texline(tblend)
