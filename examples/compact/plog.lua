-- The whole flight on as few pages as possible
local layout = plog_include("blocks/layout.lua")
local flight = plog_include("blocks/flight.lua")

flight.heading()
layout.alerts(flight.warnings())
flight.summary({}, { columns = 6 })

layout.section("Route")
flight.navlog({ size = "footnotesize" })

flight.alternates({ size = "footnotesize" })
flight.frequencies({ size = "footnotesize" })

if options.massbalance and massbalance then
   layout.need(9.5)
   layout.columns(
      { function() flight.fuel({ size = "footnotesize" }) flight.masses({ size = "footnotesize" }) end, width = 0.42 },
      function() flight.loading({ size = "footnotesize" }) flight.envelope(4) end
   )
else
   flight.fuel({ size = "footnotesize" })
end

if options.profile then
   flight.profile(3.2)
end
flight.atc_flightplan()
