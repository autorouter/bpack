-- Large letters in landscape, with only what is needed in flight and room to write
local layout = plog_include("blocks/layout.lua")
local flight = plog_include("blocks/flight.lua")

local size = options.size == "larger" and "Large" or "large"
local table_settings = {
   size = size, grid = true, height = 0.95, padding = 1.5,
   columns = { "ident", "route", "level", "mh", "dist", "gs", "ete", "eta", "ata", "fob", "fobactual" }
}

layout.landscape(function()
   flight.heading()
   layout.alerts(flight.warnings())
   flight.navlog(table_settings)
   flight.alternates(table_settings)
   flight.frequencies({ size = size })
   layout.need(7)
   layout.columns(
      function() flight.fuel({ size = size }) end,
      function()
         layout.box("ATIS", 2.5)
         layout.box("Clearance", 2.5)
      end
   )
end)
