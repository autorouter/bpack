-- EuroFPL EASA CAT: the navigation log of EuroFPL, two panels on a page, with fuel plan and load manifest.
-- Boxes without a value are for the crew to write in.
--
-- form.lua    draws the panels and their cells
-- navlog.lua  route and alternates
-- fuel.lua    fuel plan, crew, aircraft and the box for notes, with the flight plan as filed
-- mass.lua    load manifest
plog_include("navlog.lua")
plog_include("fuel.lua")
plog_include("mass.lua")
