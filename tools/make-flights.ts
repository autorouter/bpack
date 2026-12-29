/**
 * Writes the test flights in flights/, or another directory: `node tools/make-flights.ts [<directory>]`
 *
 * The flights are made up, with simple performance, wind and terrain. They have the fields and the number
 * formats of the data in a real briefing pack. Aerodromes are real, their data is not for navigation;
 * waypoints, airways, aircraft and people are invented.
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { luaString } from "../src/package.ts";

type Lua = string | number | boolean | undefined;

/** prints numbers with six digits, as the router does */
const num = (x: number): string => String(Number(x.toPrecision(6)));
const lua = (x: Lua): string => x === undefined ? "nil" : typeof x === "string" ? luaString(x) : typeof x === "number" ? num(x) : String(x);
const pad = (x: number, digits: number): string => String(Math.round(x)).padStart(digits, "0");
/** pairs name = value; values that are undefined are left out */
const fields = (indent: string, values: Record<string, Lua>): string =>
    Object.entries(values).filter(([, value]) => value !== undefined).map(([key, value]) => `${indent}${key} = ${lua(value)}`).join(",\n");
const inline = (values: Record<string, Lua>): string => Object.entries(values).map(([key, value]) => `${key} = ${lua(value)}`).join(", ");

const DEG = Math.PI / 180;
const wrap = (angle: number): number => (angle % 360 + 360) % 360;
const iso = (time: number): string => new Date(time * 1000).toISOString().slice(0, 19) + "Z";
const hhmm = (seconds: number): string => {
    const minutes = Math.floor((seconds + 30) / 60);
    return `${pad(Math.floor(minutes / 60), 2)}:${pad(minutes % 60, 2)}`;
};
const distStr = (distance: number): string => distance.toFixed(1).padStart(5);

interface Point {
    icao: string;
    name: string;
    type: string;
    lat: number;
    lon: number;
    /** filed altitude or level */
    alt: number;
    /** altitude over the point, if the aircraft climbs or descends there and has not reached alt */
    passes?: number;
    std?: boolean;
    freq?: number;
    /** the leg to the next point */
    pathcode?: string;
    pathname?: string;
    ifr?: boolean;
    stay?: number;
}

const heightOf = (point: Point): number => point.passes ?? point.alt;

/** only aerodromes and navaids have an ICAO identifier besides their name */
const identOf = (point: Point): string => point.icao || point.name;

interface Alternate extends Point {
    cruise: number;
    /** points between the destination and the alternate; without it the alternate has no route */
    via?: Point[];
}

interface Aircraft {
    callsign: string;
    /** if the callsign is a flight number */
    registration?: string;
    manufacturer: string;
    model: string;
    icaotype: string;
    typeclass: string;
    propulsion: string;
    fuelname: string;
    /** unit of the fuel in the aircraft and its name in the flight */
    fuelunit: "usg" | "l" | "kg" | "lb";
    /** unit of all masses, kg if not given */
    massunit?: "lb";
    /** mass per unit of fuel */
    fuelmass: number;
    flow: number;
    tas: number;
    taxifuel: number;
    contingency: number;
    empty: number;
    emptyarm: number;
    fuelarm: number;
    loads: [name: string, mass: number, max: number, arm: number][];
    maxfuel: number;
    /** maximum ramp mass, mtom if not given */
    mrm?: number;
    mtom: number;
    mlm: number;
    mzfm: number;
    envelope: [mass: number, arm: number][];
    bhp?: number;
    rpm?: number;
    mp?: number;
}

/** a person of the passenger form; all of them are invented */
interface Person {
    type: string;
    surname: string;
    forenames: string;
    sex: string;
    born: [day: number, month: number, year: number];
    birthplace: string;
    street: string;
    town: string;
    postcode: string;
}

/** service, frequency (MHz), rank and callsign of a radio frequency */
type Radio = [service: "tower" | "atis" | "afis", freq: number, rank?: string, callsign?: string];

interface Flight {
    title: string;
    departure: string;
    aircraft: Aircraft;
    pic?: string;
    route: Point[];
    alternates?: Alternate[];
    wind: [direction: number, speed: number];
    block: number;
    description?: string;
    remarks?: string;
    colour?: string;
    persons?: Person[];
    /** speeds of the aircraft besides vy and vdescent, made up (kt) */
    speeds?: Record<string, number>;
    /** by aerodrome, in the order of the router, made up; an aerodrome that is not in the source has none */
    frequencies?: Record<string, Radio[]>;
    /** leaves out everything the router leaves out if it does not know it */
    sparse?: boolean;
}

const UNIT = { usg: "USGal", l: "Liter", kg: "kg", lb: "lb" };
const kg = (mass: number, aircraft: Aircraft): number => aircraft.massunit === "lb" ? mass * 0.45359237 : mass;

function leg(a: Point, b: Point): { dist: number; track: number } {
    const [p, q, dl] = [a.lat * DEG, b.lat * DEG, (b.lon - a.lon) * DEG];
    const cos = Math.sin(p) * Math.sin(q) + Math.cos(p) * Math.cos(q) * Math.cos(dl);
    return {
        dist: Math.acos(Math.min(1, cos)) / DEG * 60,
        track: wrap(Math.atan2(Math.sin(dl) * Math.cos(q), Math.cos(p) * Math.sin(q) - Math.sin(p) * Math.cos(q) * Math.cos(dl)) / DEG),
    };
}

interface Leg {
    dist: number;
    track: number;
    heading: number;
    tas: number;
    gs: number;
    time: number;
    fuel: number;
    level: boolean;
}

function legs(points: Point[], flight: Flight): Leg[] {
    const { tas: cruise, flow } = flight.aircraft;
    const top = Math.max(...points.map((point) => point.alt));
    return points.slice(0, -1).map((point, i) => {
        const next = points[i + 1]!;
        const { dist, track } = leg(point, next);
        const climb = heightOf(next) > heightOf(point);
        const descent = heightOf(next) < heightOf(point);
        const tas = cruise * (climb ? 0.7 : descent ? 0.85 : 0.9 + 0.1 * point.alt / top);
        const [direction, speed] = flight.wind;
        const angle = (direction - track) * DEG;
        const drift = Math.asin(speed * Math.sin(angle) / tas);
        const gs = tas * Math.cos(drift) - speed * Math.cos(angle);
        const time = Math.round(dist / gs * 3600);
        const fuel = time / 3600 * flow * (climb ? 1.6 : descent ? 0.6 : 1);
        return { dist, track, heading: wrap(track + drift / DEG), tas, gs, time, fuel, level: !climb && !descent };
    });
}

/** whether the route turns at a point: it is more than 0.5 NM off the line between its neighbours */
function turns(before: Point | undefined, point: Point, next: Point | undefined): boolean {
    if (before === undefined || next === undefined) {
        return true;
    }
    const [there, line] = [leg(before, point), leg(before, next)];
    return Math.abs(there.dist * Math.sin((there.track - line.track) * DEG)) > 0.5;
}

/** the fields of the points and legs of a route; time and fuel count from the take-off */
function printRoute(points: Point[], flight: Flight, takeoff: number, start: { time: number; fuel: number }, tofuel: number, mass: number, indent: string, prefix: string): { list: string; last: string; time: number; fuel: number; dist: number } {
    const { aircraft, wind: [direction, speed], sparse } = flight;
    const ls = legs(points, flight);
    const digits = aircraft.fuelunit === "usg" ? 1 : 0;
    const total = ls.reduce((sum, l) => sum + l.dist, 0);
    const end = { time: start.time + ls.reduce((s, l) => s + l.time, 0), fuel: start.fuel + ls.reduce((s, l) => s + l.fuel, 0) };
    let [time, fuel, dist] = [start.time, start.fuel, 0];
    let last = "";
    const blocks = points.map((point, i) => {
        const l = ls[i];
        const before = points[i - 1];
        const next = points[i + 1];
        const isa = 15 - heightOf(point) * 0.00198;
        const ident = identOf(point);
        const [climbs, climbed] = [next !== undefined && heightOf(next) > heightOf(point), before !== undefined && heightOf(before) < heightOf(point)];
        const [sinks, sank] = [next !== undefined && heightOf(next) < heightOf(point), before !== undefined && heightOf(before) > heightOf(point)];
        const profile = (after: boolean, prior: boolean): string => after && prior ? "continue" : after ? "begin" : prior ? "end" : "level";
        const coordinate = (value: number, width: number, letters: string): string => {
            const minutes = Math.round(Math.abs(value) * 6000) / 100;
            return `${letters[value < 0 ? 1 : 0]}${pad(Math.floor(minutes / 60), width)} ${(minutes % 60).toFixed(2).padStart(5, "0")}`;
        };
        const aloft = speed * (0.4 + 0.6 * heightOf(point) / Math.max(...points.map((p) => p.alt)));
        const values: Record<string, Lua> = {
            icao: point.icao, name: point.name, icaoname: `${point.icao} ${point.name}`.trim(), ident, type: point.type,
            time: undefined, timestr: iso(takeoff + time), flighttime: time, flighttimestr: hhmm(time),
            freq: undefined, freqstr: point.freq ? point.freq.toFixed(3) : "",
            lat: point.lat, lon: point.lon, latstr: coordinate(point.lat, 2, "NS"), lonstr: coordinate(point.lon, 3, "EW"),
            alt: point.alt, altstr: `${point.std ? "F" : "A"}${pad(Math.floor((point.alt + 50) / 100), 3)}`,
            densityalt: point.alt + 600, truealt: point.std ? point.alt * 1.02 : point.alt, pressurealt: point.alt - 60, ta: heightOf(point) * (point.std ? 1.02 : 1),
            altstd: point.std ?? false, climb: profile(climbs, climbed), descent: profile(sinks, sank), stdroute: 0,
            turnpt: turns(before, point, next), winddir: direction, winddirstr: pad(direction, 3), windspeed: aloft, windspeedstr: pad(aloft, 2),
            qff: 1016.4, qffstr: "1016", isaoffs: 5, isaoffsstr: "5", oat: isa + 5, oatstr: String(Math.round(isa + 5)),
            tropopause: sparse ? undefined : 37200, cumdist: dist, cumdiststr: distStr(dist), remdist: total - dist,
            remdiststr: distStr(Math.max(0, total - dist)), mass: kg(mass - fuel * aircraft.fuelmass, aircraft), massstr: pad(kg(mass - fuel * aircraft.fuelmass, aircraft), 1),
            fuel, fuelstr: fuel.toFixed(digits), remfuel: end.fuel - fuel, remfuelstr: Math.abs(end.fuel - fuel).toFixed(digits),
            totremfuel: tofuel - fuel, totremfuelstr: (tofuel - fuel).toFixed(digits),
        };
        const legvalues: Record<string, Lua> = l === undefined ? {} : {
            pathcode: point.pathcode ?? "Direct To", pathname: point.pathname ?? "", ifr: point.ifr ?? true,
            ...(point.stay ? { staynr: 1, stay: point.stay, staystr: hhmm(point.stay) } : {}),
            pathtime: l.time, pathtimestr: hhmm(Math.floor((time + l.time + 30) / 60) * 60 - Math.floor((time + 30) / 60) * 60),
            dist: l.dist, diststr: distStr(l.dist), tt: l.track, ttstr: pad(l.track, 3), th: l.heading, thstr: pad(l.heading, 3),
            mt: wrap(l.track - 4), mtstr: pad(wrap(l.track - 4), 3), mh: wrap(l.heading - 4), mhstr: pad(wrap(l.heading - 4), 3),
            decl: 4, declstr: "004", pathfuel: l.fuel, pathfuelstr: l.fuel.toFixed(digits),
            ...(sparse ? {} : {
                gs: l.gs, gsstr: l.level ? pad(l.gs, 1) : `(${pad(l.gs, 1)})`, tas: l.tas, tasstr: l.level ? pad(l.tas, 1) : `(${pad(l.tas, 1)})`,
                ...(aircraft.bhp ? { bhp: aircraft.bhp, bhpstr: aircraft.bhp.toFixed(1) } : {}),
                ...(aircraft.rpm ? { rpm: aircraft.rpm, rpmstr: String(aircraft.rpm) } : {}),
                ...(aircraft.rpm && aircraft.mp ? { mp: aircraft.mp * 256, mpstr: aircraft.mp.toFixed(1) } : {}),
                terrain: 900 + (i * 737) % 2600, msa: 1900 + (i * 737) % 2600,
            }),
            engineprofile: "Normal",
        };
        // only the main route has the weather at other levels
        const top = Math.max(...points.map((p) => p.alt));
        const levels = prefix !== "fplan" || sparse ? "" : `,\n${indent}  levels = {\n` + Array.from({ length: 13 }, (_, n) => top + (n - 6) * 1000)
            .filter((alt) => alt >= 1000).map((alt) => {
                const isaoffs = 5 - (alt - top) / 1500;
                return `${indent}    { ${inline({ alt, winddir: wrap(direction + (alt - top) / 1000), windspeed: speed * (0.4 + 0.6 * alt / top), isaoffs, oat: 15 - alt * 0.00198 + isaoffs })} }`;
            }).join(",\n") + " }";
        // Unix times and frequencies are whole numbers of more than six digits
        const text = fields(indent + "  ", { ...values, ...legvalues })
            .replace(/^(\s*)timestr/m, `$1time = ${takeoff + time},\n$1timestr`)
            .replace(/^(\s*)freqstr/m, `$1freq = ${Math.round((point.freq ?? 0) * 1e6)},\n$1freqstr`);
        last = text;
        if (l !== undefined) {
            time += l.time;
            fuel += l.fuel;
            dist += l.dist;
        }
        return `${indent}-- ${prefix}[${i + 1}]: ${identOf(point)}\n${indent}{\n${text}${levels} }`;
    });
    return { list: blocks.join(",\n"), last, ...end, dist: total };
}

function inside(envelope: [number, number][], mass: number, arm: number): boolean {
    let result = false;
    envelope.forEach(([m1, a1], i) => {
        const [m2, a2] = envelope[(i + 1) % envelope.length]!;
        if ((m1 > mass) !== (m2 > mass) && arm < (a2 - a1) * (mass - m1) / (m2 - m1) + a1) {
            result = !result;
        }
    });
    return result;
}

function print(flight: Flight): string {
    const { aircraft, route, sparse } = flight;
    const eobt = Date.parse(flight.departure) / 1000;
    const taxi = 600;
    const takeoff = eobt + taxi;
    const tofuel = flight.block - aircraft.taxifuel;
    const zeroFuel = aircraft.empty + aircraft.loads.reduce((sum, [, mass]) => sum + mass, 0);
    const tomass = zeroFuel + tofuel * aircraft.fuelmass;
    const main = printRoute(route, flight, takeoff, { time: 0, fuel: 0 }, tofuel, tomass, "    ", "fplan");
    const [first, destination] = [route[0]!, route.at(-1)!];
    const unit = UNIT[aircraft.fuelunit];
    const massunit = aircraft.massunit ?? "kg";
    const holdflow = aircraft.flow * 0.7;
    const holdtime = first.ifr === false ? 1800 : 2700;
    const holdfuel = holdflow * holdtime / 3600;

    const alternates = (flight.alternates ?? []).map((alternate, i) => {
        const points = [destination, ...(alternate.via ?? []), alternate];
        const printed = printRoute(points, flight, takeoff, main, tofuel, tomass, "        ", `fplan.alt[${i + 1}]`);
        const direct = legs([destination, alternate], flight)[0]!;
        const common = fields("        ", {
            cruisealt: alternate.cruise, cruisealtstr: `F${pad(alternate.cruise / 100, 3)}`, holdalt: alternate.alt + 1500,
            holdaltstr: `F${pad((alternate.alt + 1500) / 100, 3)}`, holdtime, holdfuel,
        });
        // without a route the alternate has the fields of a direct leg from the destination
        const legtext = printed.list.slice(printed.list.indexOf("        pathcode"), printed.list.indexOf(" },"))
            .replace(/^ +/gm, "        ").replace("Direct To", "DCT").replace(/^\s*(pathname|ifr) = .*\n/gm, "");
        const shape = alternate.via === undefined ? legtext : `${fields("        ", {
            totdist: printed.dist, gcdist: direct.dist, gcdiststr: distStr(direct.dist), enrtime: printed.time - main.time,
            enrtimestr: hhmm(Math.floor((printed.time - main.time) / 60) * 60), fuelunit: unit, fuelname: aircraft.fuelname,
        })},\n${printed.list}`;
        const point = printed.last.replace(/^ +/gm, "        ");
        return { alternate, common, point, printed, text: `      -- fplan.alt[${i + 1}]: ${alternate.icao}\n      {\n${common},\n${point},\n${shape} }` };
    });

    const gc = leg(first, destination).dist;
    const level = route.reduce((a, b) => b.alt > a.alt ? b : a);
    const speed = `N${pad(aircraft.tas, 4)}`;
    const levelText = `${level.std ? "F" : "A"}${pad(level.alt / 100, 3)}`;
    const atc = `(FPL-${aircraft.callsign}-${first.ifr === false ? "V" : "I"}G -${aircraft.icaotype}/L-SDFGLRY/S -${first.icao}${iso(eobt).slice(11, 16).replace(":", "")} -${speed}${levelText} `
        // calculated points, where a climb ends or a descent begins, are not filed
        + route.slice(1, -1).filter((p) => p.type !== "SYNTHETIC").map((p, i) => `${i === 0 ? "DCT " : ""}${identOf(p)} ${p.pathname || "DCT"}`).join(" ")
        + ` -${destination.icao}${hhmm(main.time).replace(":", "")}${(flight.alternates ?? []).map((a) => ` ${a.icao}`).join("")} -PBN/B2D2 DOF/${iso(eobt).slice(2, 10).replaceAll("-", "")} REG/${aircraft.registration ?? aircraft.callsign}${flight.remarks ? ` RMK/${flight.remarks.toUpperCase()}` : ""})`;

    const engine = inline({ bhp: aircraft.bhp, rpm: aircraft.rpm, mp: aircraft.mp, name: "Normal Cruise", interpolate: true, hold: false, climbname: "", descentname: "" });
    const out = [
        `-- ${flight.title}`,
        "-- Made up for testing, not for navigation. Written by tools/make-flights.ts; docs/data.md explains the fields.",
        "  plogversion = 1", "",
        `  gfs = {${sparse ? "" : ["minref", "maxref", "mineff", "maxeff"].map((name) => {
            const time = name.endsWith("ref") ? Math.floor(eobt / 21600) * 21600 - 21600 : Math.floor(eobt / 10800) * 10800 + (name === "maxeff" ? 10800 : 0);
            return ` ${name}time = ${time}, ${name}timestr = ${lua(iso(time))}`;
        }).join(",")} }`,
        `  service = { name = "autorouter.aero", link = "https://www.autorouter.aero" }`,
        ...(sparse ? [] : [`  atcfpl = ${lua(atc)}`]),
        `  has_eng_bhp = ${!sparse && aircraft.bhp !== undefined}`,
        `  has_eng_rpmmp = ${!sparse && aircraft.rpm !== undefined}`,
        "  fplan = {",
        fields("    ", {
            tofuel, totdist: main.dist, gcdist: gc, totdiststr: distStr(main.dist), gcdiststr: distStr(gc), enrtime: main.time,
            enrtimestr: hhmm(Math.floor(main.time / 60) * 60), fuelunit: unit, fuelname: aircraft.fuelname, taxitime: taxi,
        }) + ",",
        main.list + ",",
        "    -- alternates",
        `    alt = {${alternates.length > 0 ? "\n" + alternates.map((a) => a.text).join(",\n") : ""} } }`,
        `  frequencies = {${Object.entries(flight.frequencies ?? {}).map(([icao, radios]) => `\n    ["${icao}"] = {\n${radios.map(([service, freq, rank, callsign]) =>
            `      { service = "${service}", freq = ${Math.round(freq * 1e6)}, freqstr = "${freq.toFixed(3)}"${rank ? `, rank = "${rank}"` : ""}${callsign ? `, callsign = ${lua(callsign)}` : ""} }`).join(",\n")} }`).join(",")} }`,
        `  routeid = "${first.icao}-${destination.icao}-000000000000"`,
        `  description = ${lua(flight.description ?? "")}`,
        ...(flight.pic ? [`  picname = ${lua(flight.pic)}`] : []),
        ...(sparse ? [] : [`  aircraftid = ${lua(aircraft.callsign)}`]),
        `  aircraft = { otherinfo = { ${flight.remarks ? `RMK = ${lua(flight.remarks)}` : ""} }, ${inline({
            callsign: aircraft.callsign, manufacturer: aircraft.manufacturer, model: aircraft.model, year: sparse ? "" : "2012",
            description: `${aircraft.manufacturer} ${aircraft.model}${sparse ? "" : " (2012)"}`, typeclass: aircraft.typeclass, icaotype: aircraft.icaotype,
            equipment: "SDFGLRY", rvsm: aircraft.propulsion === "turbojet", mnps: false, radio833: true, code_needed: false, transponder: "S", pbn: "B2D2", gnssflags: "GPS,SBAS",
            colormarking: sparse ? "" : flight.colour ?? "WHITE BLUE", emergencyradio: "E", survival: "", lifejackets: "L", dinghies: "",
            picname: flight.pic ?? "", crewcontact: sparse ? "" : "+49 000 0000000", homebase: first.icao, wakecategory: "L",
            mrm: aircraft.mrm ?? aircraft.mtom, mtom: aircraft.mtom, mlm: aircraft.mlm, mzfm: aircraft.mzfm, massunit, mrm_kg: kg(aircraft.mrm ?? aircraft.mtom, aircraft),
            mtom_kg: kg(aircraft.mtom, aircraft), mlm_kg: kg(aircraft.mlm, aircraft), mzfm_kg: kg(aircraft.mzfm, aircraft), vr0: flight.speeds?.vr0, vr1: flight.speeds?.vr1, vx0: flight.speeds?.vx0, vx1: flight.speeds?.vx1,
            vy: sparse ? undefined : Math.round(aircraft.tas * 0.55), vs0: flight.speeds?.vs0, vs1: flight.speeds?.vs1, vno: flight.speeds?.vno, vne: flight.speeds?.vne, vref0: flight.speeds?.vref0,
            vref1: flight.speeds?.vref1, va: flight.speeds?.va, vfe: flight.speeds?.vfe, vgearext: undefined, vgearret: undefined, vdescent: Math.round(aircraft.tas * 0.7),
            fuelmass: aircraft.fuelmass, fuelunit: aircraft.fuelunit, taxifuel: aircraft.taxifuel, taxifuelflow: 0, maxbhp: aircraft.bhp ? Math.round(aircraft.bhp / 0.65) : undefined,
            contingencyfuel: aircraft.contingency, remarks: flight.remarks ?? "", propulsion: aircraft.propulsion, constantspeed: aircraft.propulsion === "constantspeed", freecirculation: true,
        })} }`,
        ...["cruise", "alt"].map((name) => `  engineparams_${name} = { ${engine} }`),
        `  engineparams_hold = { ${inline({ bhp: undefined, rpm: undefined, mp: undefined, name: "", interpolate: true, hold: true })} }`,
        `  fpladdr = {${sparse ? "" : `\n  { type = "aftn", doctype = "icaofpl", addr = "EUCHZMFP" },\n  { type = "aftn", doctype = "icaofpl", addr = "EUCBZMFP" }`} }`,
        ...(flight.persons ? [`  pax = {\n${flight.persons.map(printPerson).join(",\n")} }`] : []),
    ];
    // the router leaves out the mass and balance if the aircraft has none
    if (sparse) {
        return out.join("\n") + "\n";
    }

    const flags = { fixed: false, binary: false, avgas: false, jeta: false, diesel: false, oil: false, gear: false, consumable: false, seating: false, fuel: false };
    const station = (name: string, mass: number, min: number, max: number, arm: number, stationUnit: string, raw: number | undefined, set: Partial<typeof flags>): string =>
        `      { ${inline({ name, ...(raw === undefined ? {} : { massraw: raw }), mass, massmin: min, massmax: max, unit: stationUnit, arm, moment: mass * arm, ...flags, ...set })} }`;
    const jet = aircraft.fuelname === "Jet-A";
    const stations = [
        station("Basic Empty Mass", aircraft.empty, aircraft.empty, aircraft.empty, aircraft.emptyarm, massunit, undefined, { fixed: true }),
        ...aircraft.loads.map(([name, mass, max, arm]) => station(name, mass, 0, max, arm, massunit, mass, { seating: name.startsWith("Seat") })),
        station("Fuel", flight.block * aircraft.fuelmass, 0, aircraft.maxfuel * aircraft.fuelmass, aircraft.fuelarm, unit, flight.block, { avgas: !jet, jeta: jet, fuel: true }),
    ];
    const zfMoment = aircraft.empty * aircraft.emptyarm + aircraft.loads.reduce((sum, [, mass, , arm]) => sum + mass * arm, 0);
    // the first alternate is the one the fuel is planned with
    const altfuel = alternates[0] === undefined ? 0 : alternates[0].printed.fuel - main.fuel;
    const fuels = [0, tofuel - main.fuel - altfuel - holdfuel, tofuel - main.fuel - altfuel, tofuel - main.fuel, tofuel, flight.block];
    const limits = [aircraft.mzfm, aircraft.mlm, aircraft.mlm, aircraft.mlm, aircraft.mtom, aircraft.mrm ?? aircraft.mtom];
    const masses = ["Zero Fuel", "Hold", "Alternate", "Landing", "Take Off", "Ramp"].map((name, i) => {
        const mass = zeroFuel + fuels[i]! * aircraft.fuelmass;
        const moment = zfMoment + fuels[i]! * aircraft.fuelmass * aircraft.fuelarm;
        const arm = moment / mass;
        return { name, mass, moment, arm, masslim: limits[i]!, overmass: mass > limits[i]! * 1.000001, outsideenv: !inside(aircraft.envelope, mass, arm) };
    });
    const arms = aircraft.envelope.map(([, arm]) => arm);
    const envelopeMasses = aircraft.envelope.map(([mass]) => mass);
    const [low, high] = [aircraft.envelope[0]!, aircraft.envelope.at(-1)!];
    const contingency = main.fuel * aircraft.contingency / 100;
    out.push(
        "  massbalance = {", `    fuelunit = "${unit}",`, `    massunit = "${massunit}",`,
        `    armunit = "${massunit === "lb" ? "in" : "m"}",`, "    stations = {", stations.join(",\n") + " },",
        "    envelopes = {",
        `      arms = { ${num(Math.min(...arms))},${num(Math.max(...arms))} }, masses = { ${num(Math.min(...envelopeMasses))},${num(Math.max(...envelopeMasses))} },`,
        `      { name = "Normal",\n        label = { ${num(low[0])},${num((low[1] + high[1]) / 2)}, angle = 0, anchor = "south" }, ${aircraft.envelope.map(([mass, arm]) => `{ ${num(mass)},${num(arm)} }`).join(", ")} } },`,
        "    masses = {", masses.map((mass) => `      { ${inline(mass)} }`).join(",\n") + " },",
        "    graphs = {", `      { ${masses.map((mass, i) => `{ ${num(mass.mass)}, ${num(mass.arm)}, ${i}, 1, { } }`).reverse().join(", ")} } } }`,
        "  fuelplan = {",
        [fields("    ", {
            taxitime: taxi, taxifuelbase: aircraft.taxifuel, taxifuelflow: 0, taxifuel: aircraft.taxifuel, tripfuel: main.fuel,
            contingencyfuel: contingency, contingencytime: Math.round(contingency / aircraft.flow * 3600), contingencypercent: aircraft.contingency,
            contingencyfuelflow: aircraft.flow,
            ...(alternates[0] === undefined ? {} : {
                alternateindex: 1, alternateident: alternates[0].alternate.icao, alternatecruisealt: alternates[0].alternate.cruise, alternatefuel: altfuel,
            }),
            finalreservealt: (alternates[0]?.alternate.alt ?? destination.alt) + 1500, finalreservefuelflow: holdflow, finalreservetime: holdtime, finalreservefuel: holdfuel,
            requiredfuel: aircraft.taxifuel + main.fuel + contingency + altfuel + holdfuel, blockfuel: flight.block,
        }), ...alternates.map(({ common, point, printed }) => {
            const known = `${point}\n${common}`.split("\n").filter((line) => !/^\s*(totremfuel|totremfuelstr|remdist|remdiststr|cruisealtstr|holdaltstr) = /.test(line))
                .map((line) => `      ${line.trim().replace(/,$/, "")}`).join(",\n");
            return `    {\n${known},\n${fields("      ", { alternatetime: printed.time - main.time, alternatefuel: printed.fuel - main.fuel, holdfuelflow: holdflow })} }`;
        })].join(",\n") + " }",
    );
    return out.join("\n") + "\n";
}

const aerodrome = (icao: string, name: string, lat: number, lon: number, alt: number, leg: Partial<Point> = {}): Point => ({ icao, name, type: "ARPT", lat, lon, alt, ...leg });

const GERMANY = { name: "Germany", alpha3: "DEU" };

function printPerson(person: Person, index: number): string {
    const date = ([day, month, year]: [number, number, number]): string => `{ ${inline({ day, month, year })} }`;
    const address = `{ ${inline({ streetaddress: person.street, locality: person.town, postalcode: person.postcode })}, country = { ${inline({ id: 276, string: GERMANY.name, alpha3: GERMANY.alpha3, jerseygar: 11 })} } }`;
    return `    { ${inline({
        surname: person.surname, forenames: person.forenames, placeofbirth: person.birthplace, nationality: GERMANY.name, nationality_alpha3: GERMANY.alpha3,
        telephone: "+49 000 0000000", email: `person${index + 1}@example.com`, type: person.type, sex: person.sex,
    })},\n      dateofbirth = ${date(person.born)},\n      traveldocument = { ${inline({
        nature: "", country: GERMANY.name, country_alpha3: GERMANY.alpha3, number: `TEST0000${index + 1}`, type: "passport",
    })}, expiry = ${date([31, 12, 2030])} },\n      homeaddress = ${address},\n      visitingaddress = ${address} }`;
}

/** made-up waypoints between two aerodromes */
function between(a: Point, b: Point, count: number, alt: number, seed: number, airway: (i: number) => string): Point[] {
    const [vowels, consonants] = ["AEIOU", "BDGKLMNPRSTVX"];
    return Array.from({ length: count }, (_, i) => {
        const part = (i + 1) / (count + 1);
        const n = seed + i * 31;
        const name = [0, 1, 2, 3, 4].map((k) => k % 2 === 1 ? vowels[(n * (k + 3) + k) % 5] : consonants[(n * (k + 2) + k * 5) % 13]).join("");
        const pathname = airway(i);
        return {
            icao: "", name, type: "INT", alt, std: true, pathname, pathcode: pathname === "" ? "Direct To" : "Airway",
            lat: a.lat + (b.lat - a.lat) * part + 0.12 * Math.sin(n), lon: a.lon + (b.lon - a.lon) * part + 0.15 * Math.cos(n),
        };
    });
}

const c172: Aircraft = {
    callsign: "DETST", manufacturer: "Cessna", model: "172S Skyhawk", icaotype: "C172", typeclass: "L1PEL", propulsion: "fixedpitch", fuelname: "AVGAS",
    fuelunit: "l", fuelmass: 0.72, flow: 34, tas: 115, taxifuel: 5, contingency: 10, empty: 765, emptyarm: 1.02, fuelarm: 1.22,
    loads: [["Seats, Front", 155, 250, 0.94], ["Seats, Rear", 0, 200, 1.85], ["Baggage", 12, 54, 2.41]], maxfuel: 201, mtom: 1157, mlm: 1157, mzfm: 1157,
    envelope: [[680, 0.89], [885, 0.89], [1157, 1.04], [1157, 1.2], [680, 1.2]], bhp: 117, rpm: 2400,
};
const sr22: Aircraft = {
    callsign: "DETSB", manufacturer: "Cirrus", model: "SR22", icaotype: "SR22", typeclass: "L1PEL", propulsion: "constantspeed", fuelname: "AVGAS",
    fuelunit: "usg", fuelmass: 2.72, flow: 15.5, tas: 172, taxifuel: 1.5, contingency: 5, empty: 1030, emptyarm: 3.53, fuelarm: 3.93,
    loads: [["Seats, Front", 165, 250, 3.64], ["Seats, Rear", 60, 250, 4.57], ["Baggage", 20, 59, 5.28]], maxfuel: 92, mtom: 1633, mlm: 1633, mzfm: 1542,
    envelope: [[950, 3.5], [1220, 3.5], [1633, 3.62], [1633, 3.76], [950, 3.76]], bhp: 202, rpm: 2500, mp: 21.5,
};
const tbm: Aircraft = {
    callsign: "DFTST", manufacturer: "Socata", model: "TBM 850", icaotype: "TBM8", typeclass: "L1TEL", propulsion: "turboprop", fuelname: "Jet-A",
    fuelunit: "kg", fuelmass: 1, flow: 175, tas: 300, taxifuel: 12, contingency: 5, empty: 2160, emptyarm: 4.7, fuelarm: 4.82,
    loads: [["Seats, Crew", 85, 250, 4.53], ["Seats, Intermediate", 80, 300, 5.65], ["Seats, Rear", 0, 300, 6.78], ["Cargo", 15, 100, 7.7]], maxfuel: 866, mtom: 3354, mlm: 3186, mzfm: 2736,
    envelope: [[2000, 4.6], [2835, 4.65], [3354, 4.7], [3354, 4.95], [2000, 4.95]], bhp: 700,
};
const jet: Aircraft = {
    callsign: "TST302", registration: "DCTST", manufacturer: "Example", model: "Twin Jet", icaotype: "C550", typeclass: "L2JEB", propulsion: "turbojet", fuelname: "Jet-A",
    fuelunit: "lb", massunit: "lb", fuelmass: 1, flow: 1000, tas: 380, taxifuel: 200, contingency: 5, empty: 8300, emptyarm: 284, fuelarm: 286,
    loads: [["Nose Baggage", 150, 350, 74], ["Seats, Row 1", 0, 400, 170], ["Seats, Row 2", 180, 400, 212], ["Seats, Row 3", 360, 400, 244], ["Seats, Row 4", 360, 400, 274], ["Cabin Aft", 0, 350, 321], ["Tail Baggage", 60, 200, 442]],
    maxfuel: 5000, mrm: 13500, mtom: 13300, mlm: 12700, mzfm: 11000, envelope: [[6000, 276.1], [8500, 276.1], [13300, 279.6], [13500, 280], [13500, 285.9], [6000, 285.9]],
};

const egelsbach = aerodrome("EDFE", "EGELSBACH", 49.96, 8.6458, 384);
const stuttgart = aerodrome("EDDS", "STUTTGART", 48.6899, 9.222, 1276);
const hamburg = aerodrome("EDDH", "HAMBURG", 53.6304, 9.9882, 53);
const bern = aerodrome("LSZB", "BERN-BELP", 46.9122, 7.4992, 1675);
const heraklion = aerodrome("LGIR", "IRAKLION / NIKOS KAZANTZAKIS", 35.3397, 25.1803, 115);
const zurich = aerodrome("LSZH", "ZURICH", 47.4581, 8.5481, 1416);
const vfr = { ifr: false, pathcode: "Direct To" };

const flights: Record<string, Flight> = {
    "vfr-short": {
        title: "Short VFR flight, no alternate, fuel in litres, RPM", departure: "2027-05-12T08:30:00Z", aircraft: c172, pic: "Alex Muster", wind: [240, 12], block: 110,
        frequencies: { EDRY: [["afis", 118.015, undefined, "SPEYER INFORMATION"]] },
        route: [
            { ...egelsbach, ...vfr },
            { icao: "", name: "SIERRA", type: "VFRREPPT", lat: 49.9, lon: 8.62, alt: 2500, ...vfr },
            { icao: "", name: "493824N0083112E", type: "USER", lat: 49.64, lon: 8.52, alt: 2500, ...vfr },
            aerodrome("EDRY", "SPEYER", 49.3028, 8.4514, 312),
        ],
    },
    "ifr-one-alternate": {
        title: "IFR flight on airways, one alternate with a route, fuel in USG, RPM and manifold pressure", departure: "2027-03-03T13:15:00Z", aircraft: sr22, pic: "Alex Muster",
        frequencies: { EDDH: [["tower", 118.005, "primary", "HAMBURG TOWER"], ["tower", 119.005, "alternate", "HAMBURG TOWER"], ["atis", 124.005, undefined, "HAMBURG ATIS"]], EDDS: [["tower", 118.025, "primary", "STUTTGART TOWER"], ["tower", 119.025, undefined, "STUTTGART TOWER"], ["tower", 121.025, undefined, "STUTTGART TOWER"], ["atis", 124.025]] },
        wind: [270, 28], block: 62, description: "Business trip",
        speeds: { vr0: 67, vr1: 72, vx0: 79, vx1: 82, vs0: 60, vs1: 70, vno: 175, vne: 200, vref0: 78, vref1: 86, va: 135, vfe: 110 },
        persons: [
            { type: "captain", surname: "Muster", forenames: "Alex", sex: "other", born: [1, 2, 1980], birthplace: "Musterstadt", street: "Musterweg 1", town: "Musterstadt", postcode: "00000" },
            { type: "pax", surname: "Beispiel", forenames: "Kim", sex: "female", born: [29, 2, 1992], birthplace: "Beispielhausen", street: "Beispielallee 2", town: "Beispielhausen", postcode: "00001" },
        ],
        route: [
            { ...hamburg, pathcode: "SID", pathname: "TEST1A" },
            { icao: "HAX", name: "HAXBERG", type: "VORDME", lat: 52.9, lon: 9.9, alt: 9000, std: true, freq: 113.35, pathcode: "Airway", pathname: "Z99" },
            ...between(hamburg, stuttgart, 6, 10000, 7, (i) => i < 3 ? "Z99" : i === 4 ? "" : "T98").slice(1),
            { ...stuttgart },
        ],
        alternates: [{ ...egelsbach, cruise: 7000, via: [{ icao: "", name: "KOBAR", type: "INT", lat: 49.3, lon: 9.0, alt: 7000, std: true }] }],
    },
    "ifr-two-alternates": {
        title: "Long IFR flight on several pages, two alternates (one without a route), a STAY, fuel in kg", departure: "2027-07-20T22:40:00Z", aircraft: tbm, pic: "Kim Beispiel",
        frequencies: { EDDH: [["tower", 118.005, "primary", "HAMBURG TOWER"], ["tower", 119.005, "alternate", "HAMBURG TOWER"], ["atis", 124.005, undefined, "HAMBURG ATIS"]], LGIR: [["tower", 118.035, undefined, "IRAKLION TOWER"], ["tower", 257.8, "military", "IRAKLION TOWER"]], LGKR: [["tower", 118.045, undefined, "KERKIRA TOWER"], ["atis", 124.045]] },
        wind: [310, 45], block: 850,
        route: [
            { ...hamburg, pathcode: "SID", pathname: "TEST2B" },
            ...between(hamburg, heraklion, 34, 27000, 3, (i) => i % 5 === 4 ? "" : `UL${900 + Math.floor(i / 5)}`).map((point, i, all) => ({
                ...point, alt: i === 0 ? 15000 : i === all.length - 1 ? 12000 : 27000,
                ...(i === 12 ? { stay: 1200 } : {}), ...(i === all.length - 1 ? { pathcode: "STAR", pathname: "TEST3C" } : {}),
            })),
            { ...heraklion },
        ],
        alternates: [
            { ...aerodrome("LGSA", "CHANIA / IOANNIS DASKALOGIANNIS", 35.5317, 24.1497, 490), cruise: 9000, via: [{ icao: "", name: "TOMIR", type: "INT", lat: 35.5, lon: 24.7, alt: 9000, std: true }] },
            { ...aerodrome("LGKR", "KERKYRA / IOANNIS KAPODISTRIAS", 39.6019, 19.9117, 6), cruise: 24000 },
        ],
    },
    "jet-high-level": {
        title: "Business jet at FL350: flight number, points where climb and descent end or begin, masses and fuel in lb", departure: "2027-10-14T08:10:00Z", aircraft: jet, pic: "Kim Beispiel",
        frequencies: { EDDH: [["tower", 118.005, "primary", "HAMBURG TOWER"], ["tower", 119.005, "alternate", "HAMBURG TOWER"], ["atis", 124.005, undefined, "HAMBURG ATIS"]], LSZB: [["tower", 118.055, "primary", "BERN TOWER"], ["atis", 124.055, undefined, "BERN ATIS"]], LSZH: [["tower", 118.065, "primary", "ZURICH TOWER"], ["atis", 124.065, undefined, "ZURICH ATIS"]] },
        wind: [230, 80], block: 3900, remarks: "Test flight",
        route: [
            { ...hamburg, pathcode: "SID", pathname: "TEST4C" },
            { icao: "HAX", name: "HAXBERG", type: "VORDME", lat: 53.25, lon: 9.9, alt: 35000, passes: 11900, std: true, freq: 113.35, pathcode: "Airway", pathname: "UL16" },
            { icao: "", name: "DALUN", type: "INT", lat: 52.8, lon: 9.7, alt: 35000, passes: 22500, std: true, pathcode: "Airway", pathname: "UL16" },
            { icao: "", name: "521200N0093000E", type: "SYNTHETIC", lat: 52.2, lon: 9.5, alt: 35000, std: true, pathcode: "Airway", pathname: "UL16" },
            ...between(aerodrome("", "", 52.2, 9.5, 0), aerodrome("", "", 48.2, 8.6, 0), 7, 35000, 11, (i) => i < 4 ? "UL16" : i === 4 ? "" : "UM24"),
            { icao: "", name: "481200N0083600E", type: "SYNTHETIC", lat: 48.2, lon: 8.6, alt: 35000, std: true, pathcode: "Airway", pathname: "UM24" },
            { icao: "TGO", name: "TANGOBERG", type: "VOR", lat: 47.75, lon: 8.1, alt: 35000, passes: 20000, std: true, freq: 112.5, pathcode: "STAR", pathname: "TEST2C" },
            { ...bern },
        ],
        alternates: [{ ...zurich, cruise: 15000, via: [
            { icao: "", name: "470200N0074500E", type: "SYNTHETIC", lat: 47.03, lon: 7.75, alt: 15000, std: true },
            { icao: "", name: "471500N0081000E", type: "SYNTHETIC", lat: 47.25, lon: 8.17, alt: 15000, std: true },
        ] }],
    },
    "overweight": {
        title: "Too heavy and outside the envelope, with too little fuel for the reserve", departure: "2027-08-08T06:00:00Z", aircraft: {
            ...sr22, loads: [["Seats, Front", 210, 250, 3.64], ["Seats, Rear", 235, 250, 4.57], ["Baggage", 59, 59, 5.28]],
        }, pic: "Alex Muster", wind: [200, 20], block: 40,
        route: [{ ...hamburg }, ...between(hamburg, zurich, 5, 8000, 17, () => ""), { ...zurich }],
        alternates: [{ ...bern, cruise: 8000 }],
    },
    "missing-values": {
        title: "Everything missing that can be missing: pilot, ATC flight plan, weather times, ground speeds, terrain, mass and balance", departure: "2027-01-31T10:00:00Z", sparse: true,
        aircraft: { ...c172, bhp: undefined, rpm: undefined } as Aircraft, wind: [90, 10], block: 120,
        route: [{ ...egelsbach, ...vfr }, { icao: "", name: "", type: "USER", lat: 49.5, lon: 8.9, alt: 3000, ...vfr }, { ...stuttgart }],
    },
    "long-names": {
        title: "Long names and texts with special and accented characters, crossing midnight and west of Greenwich", departure: "2027-12-31T23:10:00Z",
        frequencies: { EGMD: [["tower", 118.075, "other", "LYDD & ROMNEY MARSH_TOWER #1 (100%)"], ["afis", 118.085]] },
        aircraft: { ...sr22, callsign: "GTEST99", manufacturer: "Société Générale d'Aéronautique & Fils", model: "SR22T_Special #7 {100%} ~ Édition Anniversaire" },
        pic: "Maximiliane-Ångström Wójcik-Šťastná de la Peña y García", wind: [350, 35], block: 85,
        description: "50% \\ $100 & <test>_#1 {braces} ~tilde^caret \"quoted\" – déjà vu", remarks: "Crew & passengers: 100% on time_#1, call before arrival ~10 min {gate}",
        colour: "WHITE WITH THIN GOLDEN AND DARK GREEN STRIPES",
        persons: [{
            type: "captain", surname: "Wójcik-Šťastná de la Peña y García", forenames: "Maximiliane-Ångström", sex: "female", born: [31, 12, 1975],
            birthplace: "Łódź & Umgebung", street: "Straße des 17. Juni #100 {Hinterhaus} ~ 3_b", town: "Neustadt an der Weinstraße", postcode: "00002",
        }],
        route: [
            aerodrome("EGMD", "LYDD / LONDON ASHFORD INTERNATIONAL AIRPORT & BUSINESS CENTRE", 50.9561, 0.9392, 13, { pathcode: "VFR Departure", pathname: "VERY LONG DEPARTURE 1A" }),
            { icao: "", name: "ÅÄÖ-ŁÓDŹ_WAYPOINT #1 WITH A VERY LONG NAME", type: "FPLWPT", lat: 50.4, lon: -0.8, alt: 11000, std: true, pathcode: "Airway", pathname: "UN862" },
            { icao: "", name: "5012N00230W", type: "FPLWPT", lat: 50.2, lon: -2.5, alt: 11000, std: true },
            aerodrome("LFRB", "BREST-BRETAGNE / GUIPAVAS – AÉROPORT INTERNATIONAL", 48.4472, -4.4217, 325),
        ],
        alternates: [{ ...aerodrome("LFRQ", "QUIMPER-CORNOUAILLE / PLUGUFFAN – AÉRODROME DÉPARTEMENTAL", 47.975, -4.1678, 297), cruise: 5000 }],
    },
};

const target = process.argv[2] ?? join(import.meta.dirname, "../flights");
mkdirSync(target, { recursive: true });
for (const [name, flight] of Object.entries(flights)) {
    writeFileSync(join(target, `${name}.lua`), print(flight));
    console.log(`${name}.lua`);
}
