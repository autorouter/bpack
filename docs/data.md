# Data of a PLOG format

A PLOG format gets the data of the flight as global Lua variables. They are defined in the file `plog.lua`,
which is loaded before the format runs. This page describes all of them.

## Conventions

These hold unless a description says otherwise.

- Distances are in NM, altitudes in ft, speeds in kt and angles in degrees.
- Times are Unix times (seconds since 1970-01-01 00:00 UTC). Durations are in seconds.
- Fuel quantities are in the unit `fplan.fuelunit`, except in `aircraft`.
- Many fields have a second field with `str` at the end of the name. It has the same value formatted for
  printing, e.g. `alt = 8000` and `altstr = "F080"`. The descriptions don't list these fields one by one.
- A field that is unknown or doesn't apply is absent (`nil`). So check a field before you calculate with it.
- Texts can contain any character. Print them with `to_latex()`.

## Overview

The variables are defined in this order:

| Variable | Content |
|---|---|
| [`plogversion`](#plogversion) | Version of the layout of the data |
| [`gfs`](#gfs) | Weather model data used |
| [`service`](#service) | Service that made the briefing pack |
| [`atcfpl`](#atcfpl) | ATC flight plan message |
| [`has_eng_bhp`, `has_eng_rpmmp`](#has_eng_bhp-has_eng_rpmmp) | Whether the legs have engine settings |
| [`fplan`](#fplan) | The route and the alternates |
| [`frequencies`](#frequencies) | Tower, ATIS and AFIS frequencies of the aerodromes |
| [`routeid`, `description`](#routeid-description) | Route ID and description |
| [`picname`](#picname) | Pilot in command |
| [`aircraftid`](#aircraftid) | Aircraft identification |
| [`aircraft`](#aircraft) | The aircraft |
| [`engineparams_cruise`, `engineparams_alt`, `engineparams_hold`](#engineparams_cruise-engineparams_alt-engineparams_hold) | Engine settings |
| [`fpladdr`](#fpladdr) | Addressees of the flight plan |
| [`pax`](#pax) | Persons on board |
| [`massbalance`](#massbalance) | Mass and balance |
| [`fuelplan`](#fuelplan) | Fuel plan |

## plogversion

Version of the layout of the data. It is raised on incompatible changes. New fields don't raise it.

## gfs

The GFS weather model data used for winds and temperatures. Only known times are present.

| Field | Meaning |
|---|---|
| `minreftime`, `maxreftime` | Oldest and newest model run |
| `minefftime`, `maxefftime` | Range of the forecast times used, for the flight and its alternates |

## service

The service that made the briefing pack.

| Field | Meaning |
|---|---|
| `name` | Name |
| `link` | Web link |

## atcfpl

The ATC flight plan message in ICAO format. Absent if there is none.

## has_eng_bhp, has_eng_rpmmp

`has_eng_bhp` is `true` if any leg has a power setting (`bhp`), `has_eng_rpmmp` if any leg has an RPM or a
manifold pressure (`rpm`, `mp`). A format can leave out these columns otherwise.

## fplan

The route. `fplan` has summary fields and, as its list part, the points of the route: `fplan[1]` is the
departure aerodrome, `fplan[#fplan]` the destination. Each point except the last also has the fields of the leg
to the next point.

### Summary fields

| Field | Meaning |
|---|---|
| `tofuel` | Fuel on board at take-off |
| `totdist`, `gcdist` | Route distance and great circle distance |
| `enrtime` | En-route time (s); `enrtimestr` is "hh:mm" |
| `fuelunit` | Unit of all fuel quantities: "USGal", "Liter", "Quart", "kg" or "lb" |
| `fuelname` | Fuel type, e.g. "AVGAS" or "Jet-A" |
| `taxitime` | Time from off-block to take-off (s) |
| `alt` | The [alternates](#alternates), not an altitude |

### Point fields

| Field | Meaning |
|---|---|
| `icao`, `name`, `icaoname` | ICAO identifier, name, and both combined |
| `ident` | Identifier of the point |
| `type` | "ARPT", "VOR", "VORDME", "DME", "NDB", "NDBDME", "VORTAC", "TACAN", "INT", "FPLWPT", "VFRREPPT", "USER", "SYNTHETIC", ... |
| `time` | Estimated time over the point; `timestr` is in ISO 8601 |
| `flighttime` | Time since take-off (s); `flighttimestr` is "hh:mm" |
| `freq` | Navaid frequency (Hz), 0 if none |
| `lat`, `lon` | Position (degrees, north and east positive) |
| `alt` | Filed altitude or level; `altstr` is e.g. "F080" or "A045" |
| `altstd` | `true` if `alt` is a flight level, `false` if it is an altitude |
| `ta` | Altitude that the aircraft reaches at the point according to its climb and descent performance |
| `truealt`, `pressurealt`, `densityalt` | True, pressure and density altitude of `alt` |
| `climb`, `descent` | "begin", "end" or "continue" where a climb or descent begins, ends or passes through; "level" otherwise |
| `stdroute` | Whether the leg from the point follows a published standard route: 2 if the whole standard route is flown, 1 if only part of it, 0 if none |
| `turnpt` | `true` if the route turns at the point |
| `winddir`, `windspeed` | Wind direction (degrees true) and speed (kt) |
| `qff` | QFF (hPa) |
| `isaoffs` | Temperature deviation from ISA (K) at the altitude that the aircraft reaches at the point (`ta`) |
| `oat` | Outside air temperature (°C) at the same altitude as `isaoffs`: `ta`, not the planned `alt`. For an alternate without a route, both are for its elevation |
| `tropopause` | Tropopause altitude |
| `levels` | Wind and temperature over the point at other levels, only on the main route, see [below](#other-levels) |
| `cumdist`, `remdist` | Distance flown since departure and distance remaining to the destination; on the way to an alternate, since the destination and remaining to the alternate |
| `mass` | Aircraft mass (kg); on the way to an alternate and there, it is the one after the missed approach, as for `totremfuel` |
| `fuel` | Fuel used since take-off |
| `remfuel` | Fuel still needed to the destination; on the way to an alternate, to the alternate |
| `totremfuel` | Fuel on board (`tofuel` - `fuel`); on the way to an alternate and there, the fuel for a missed approach at the destination (`fuelplan.missedapproachfuel`), if any, is deducted, too |

### Other levels

`levels` lets a format compare the planned level with the levels below and above it. It is a list from low to high,
every 1,000 ft up to 6,000 ft below and above the highest planned level of the route. All points have the same
levels, so a format can average each level over the cruise.

Compare the levels with each other, not with the fields of the point. Those are for the altitude that the aircraft
reaches there, and a point that the router adds, such as the top of climb (`type` "SYNTHETIC"), has the weather of a
neighbouring point.

| Field | Meaning |
|---|---|
| `alt` | Pressure altitude (ft) |
| `winddir`, `windspeed`, `isaoffs`, `oat` | As the fields of the point, for the same time |

`levels` is absent if there is no weather data for the point, and a value is absent if only it is unknown. Levels
below 1,000 ft or above the top of the weather model are left out.

### Leg fields

They describe the leg to the next point.

| Field | Meaning |
|---|---|
| `pathcode` | "Airway", "Direct To", "SID", "STAR", "Approach", "Transition", "VFR Departure", "VFR Arrival", "VFR Transition" or "None" |
| `pathname` | Name of the airway or procedure |
| `ifr` | `true` if the leg is flown under IFR |
| `staynr`, `stay` | STAY number and duration (s); only at a STAY |
| `pathtime` | Leg time (s); `pathtimestr` is "hh:mm" |
| `dist` | Leg distance |
| `tt`, `th` | True track and true heading |
| `mt`, `mh` | Magnetic track and magnetic heading |
| `decl` | Magnetic declination |
| `pathfuel` | Fuel used on the leg |
| `tas`, `gs` | True airspeed and ground speed; `tasstr` and `gsstr` are in parentheses if the value is an average over a climb or descent |
| `bhp`, `rpm`, `mp` | Power (bhp), RPM and manifold pressure; `mp` is in units of 1/256 inHg, `mpstr` in inHg |
| `terrain` | Highest terrain along the leg |
| `msa` | Minimum safe altitude |
| `engineprofile` | Name of the engine setting used on the leg |

### Alternates

`fplan.alt` is the list of the destination alternates. It is empty if there is none. Each alternate has the
point fields of the alternate aerodrome and:

| Field | Meaning |
|---|---|
| `cruisealt` | Cruising altitude to the alternate; `cruisealtstr` is e.g. "F070" |
| `holdalt` | Altitude of the hold at the alternate; `holdaltstr` is e.g. "F070" |
| `holdtime` | Duration of the hold (s) |
| `holdfuel` | Fuel for the hold |

`time`, `flighttime` and `fuel` continue those of the route: they count from the take-off.

- If the briefing pack has a route to the alternate, `fplan.alt[i]` is laid out like `fplan`: it also has the
  summary fields `totdist`, `gcdist`, `enrtime` (from the destination), `fuelunit` and `fuelname`, and as its list
  part the points of the route from the destination.
- Otherwise it has no list part, but the leg fields of a direct leg from the destination. There, `pathcode` is
  "DCT", and `pathname` and `ifr` are absent.

## frequencies

Radio frequencies of the tower, ATIS and AFIS at the departure and destination aerodromes and the destination
alternates. The key is the ICAO identifier, the field `icao` of the point, and the value is a list:

```lua
for _, f in ipairs(frequencies[fplan[1].icao] or {}) do
  if f.service == "atis" then tex.print(to_latex(f.freqstr)) end
end
```

| Field | Meaning |
|---|---|
| `service` | "tower", "atis" or "afis" |
| `freq` | Frequency (Hz); `freqstr` is in MHz, e.g. "118.805" |
| `rank` | "primary", "alternate", "emergency", "guard", "civil", "military" or "other"; absent if unknown |
| `callsign` | Callsign, in English if known, e.g. "STUTTGART TOWER" |

The list has the services in this order. Within a service, the frequencies of the civil VHF band come before the
military ones, and primary ones come first, so a format with space for only one can print the first. A tower's
frequencies can include those of its ground or delivery positions.

The data is from the European AIS Database (EAD), which isn't complete. An aerodrome without any frequency is absent,
e.g. all in the United Kingdom, France and Italy, so leave the field empty then: it doesn't mean that there is no
tower or ATIS. The distress frequencies 121.500 and 243.000 and the frequencies of VORs that broadcast the ATIS are
left out. Hours of operation aren't taken into account.

The data is valid at the departure time for the departure aerodrome, and at the estimated time of arrival for the
destination and the alternates. An aerodrome with more than one of these roles has the data for the first one.

## routeid, description

The autorouter route ID and the description of the route.

## picname

Name of the pilot in command. Absent if unknown.

## aircraftid

Aircraft identification. Absent if unknown.

## aircraft

| Field | Meaning |
|---|---|
| `callsign`, `manufacturer`, `model`, `year`, `description` | The aircraft |
| `icaotype` | ICAO type designator |
| `typeclass` | ICAO Doc 8643 class: description, number of engines, engine type, approach and wake turbulence category, e.g. "L1TEL" |
| `wakecategory` | Wake turbulence category |
| `otherinfo` | Other information of item 18 by indicator, e.g. `{ RMK = "...", OPR = "..." }` |
| `equipment`, `transponder`, `pbn`, `gnssflags`, `rvsm`, `mnps`, `radio833`, `code_needed` | Equipment and capabilities (items 10 and 18) |
| `colormarking`, `emergencyradio`, `survival`, `lifejackets`, `dinghies`, `picname`, `crewcontact`, `remarks` | Supplementary information (item 19) |
| `homebase` | Home base |
| `massunit` | Mass unit of the aircraft |
| `mrm`, `mtom`, `mlm`, `mzfm` | Maximum ramp, take-off, landing and zero fuel mass in `massunit` |
| `mrm_kg`, `mtom_kg`, `mlm_kg`, `mzfm_kg` | The same in kg |
| `vr0`, `vr1`, `vx0`, `vx1`, `vy`, `vs0`, `vs1`, `vno`, `vne`, `vref0`, `vref1`, `va`, `vfe`, `vgearext`, `vgearret`, `vdescent` | Speeds (kt IAS) |
| `fuelunit` | Fuel unit of the aircraft: "usg", "l", "qt", "kg" or "lb" |
| `fuelmass` | Mass of one fuel unit in `massunit` |
| `taxifuel`, `taxifuelflow` | Taxi fuel and taxi fuel flow (per hour) in the fuel unit of the aircraft |
| `contingencyfuel` | Contingency fuel (percent of the trip fuel) |
| `maxbhp` | Maximum power (bhp) |
| `propulsion` | "fixedpitch", "constantspeed", "turboprop" or "turbojet" |
| `constantspeed` | `true` if `propulsion` is "constantspeed" |
| `freecirculation` | `true` if it is in free circulation (customs status) |

## engineparams_cruise, engineparams_alt, engineparams_hold

The engine settings for cruise, for the legs to the alternates and for the hold.

| Field | Meaning |
|---|---|
| `name` | Name of the setting |
| `bhp`, `rpm`, `mp` | Power, RPM and manifold pressure; absent if the setting is given by its name |
| `interpolate`, `hold` | Whether values are interpolated, and whether it is a setting for holding |
| `climbname`, `descentname` | Names of the climb and descent profiles; not in `engineparams_hold` |

## fpladdr

List of the addressees of the flight plan.

| Field | Meaning |
|---|---|
| `type` | "aftn", "sita", "email" or "fax" |
| `doctype` | Document that is sent, e.g. "icaofpl" |
| `addr` | Address |

## pax

List of the persons on board, from the passenger form. Absent if it isn't filled in.

| Field | Meaning |
|---|---|
| `type` | "captain", "copilot", "crew" or "pax" |
| `surname`, `forenames` | Name |
| `sex` | "male", "female" or "other" |
| `dateofbirth` | Table with the numbers `day`, `month` and `year` |
| `placeofbirth` | Place of birth |
| `nationality`, `nationality_alpha3` | Name and ISO 3166 code of the country, e.g. "Germany" and "DEU" |
| `telephone`, `email` | Contact |
| `traveldocument` | `type` ("passport", "idcard" or "other"), `nature` (description of another type), `number`, `country`, `country_alpha3` (issuing country) and `expiry` (like `dateofbirth`) |
| `homeaddress`, `visitingaddress` | `streetaddress`, `locality`, `postalcode` and `country`, a table with the name `string`, the ISO 3166 code `alpha3`, and the numbers `id` and `jerseygar` |

## massbalance

Mass and balance. Absent if the briefing pack doesn't include it.

| Field | Meaning |
|---|---|
| `fuelunit` | Unit of the fuel quantities in `fuelplan` |
| `massunit` | Unit of all masses here: the mass unit of the aircraft's mass and balance data |
| `armunit` | Unit of all arms here, e.g. "in", "cm" or "m". Moments are in `armunit` times `massunit` |
| `stations` | List of the loading stations |
| `envelopes` | Envelopes and ranges of the graph |
| `masses` | List of the mass states |
| `graphs` | Lines of the graph |

Each entry of `stations`:

| Field | Meaning |
|---|---|
| `name` | Name |
| `mass`, `massmin`, `massmax` | Mass and its limits |
| `arm`, `moment` | Arm and moment |
| `unit`, `massraw` | Unit and value as loaded, e.g. a fuel volume |
| `fixed`, `binary`, `avgas`, `jeta`, `diesel`, `oil`, `gear`, `consumable`, `seating`, `fuel` | Flags that describe the station |

`envelopes` has the fields `arms` and `masses`, the `{ min, max }` ranges of the graph. Its list part has one entry
for each envelope: `name`, `label`, and the outline as a list of `{ mass, arm }` pairs.
`label` is the position of the name, `{ mass, arm }`, with the fields `angle` (degrees) and `anchor` ("north" or
"south").

`masses` lists the states "Zero Fuel", "Hold", "Alternate", "Landing", "Take Off" and "Ramp", in this order:

| Field | Meaning |
|---|---|
| `name` | Name of the state |
| `mass`, `arm`, `moment` | Mass, arm and moment |
| `masslim` | Limit of the mass |
| `overmass` | `true` if the mass is above the limit |
| `outsideenv` | `true` if the point is outside every envelope |

`graphs` has one line for each combination of consumables. Each point of a line is
`{ mass, arm, i, named, { consumable points } }`. `masses[i + 1]` is the mass state. `named` is 1 if the point is that
mass state, and 0 if it lies between two of them.

## fuelplan

The fuel plan. Only present together with `massbalance`. Fuel is in `massbalance.fuelunit`, fuel flows are per hour.

| Field | Meaning |
|---|---|
| `taxitime`, `taxifuelbase`, `taxifuelflow`, `taxifuel` | Taxi: time, fuel set for the aircraft, fuel flow and planned fuel |
| `tripfuel` | Trip fuel |
| `contingencyfuel`, `contingencytime`, `contingencypercent`, `contingencyfuelflow` | Contingency fuel, the time it lasts, its percentage of the trip fuel and the fuel flow |
| `alternateindex`, `alternateident` | Alternate that the fuel plan uses: index in `fplan.alt` and identifier |
| `alternatecruisealt`, `alternatefuel` | Cruising altitude and fuel to this alternate |
| `finalreservealt`, `finalreservefuelflow`, `finalreservetime`, `finalreservefuel` | Final reserve: altitude, fuel flow, time and fuel |
| `requiredfuel` | Sum of the planned fuel |
| `blockfuel` | Fuel loaded |

The list part has one entry for each alternate. It has the [point fields](#point-fields) of the alternate aerodrome
(counting from the take-off), except `remdist` and `totremfuel`, and:

| Field | Meaning |
|---|---|
| `cruisealt`, `holdalt`, `holdtime`, `holdfuel` | As in `fplan.alt`, but without `cruisealtstr` and `holdaltstr` |
| `holdfuelflow` | Fuel flow in the hold |
| `alternatetime`, `alternatefuel` | Time (s) and fuel from the destination to the alternate |
