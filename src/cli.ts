/**
 * bpack: makes, prints and checks briefing pack formats. Runs in the container, with the repository at /work.
 */
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs";
import { availableParallelism } from "node:os";
import { join, relative } from "node:path";
import { parseArgs } from "node:util";
import { ApiError, askLogin, fetchFlight, filedFlights, login, routes, type OwnFlight } from "./api.ts";
import { loadPackage, optionVariants, PackageError, type Package } from "./package.ts";
import { MissingProgramError, render } from "./render.ts";

const USAGE = `Usage: bpack <command>

  doctor                      show whether everything works
  list                        list the formats and the test flights
  new <id> [--from <format>]  start a format in formats/<id> from "compact", or from another format
  render <format>             print the format for the test flights to build/<id>/
  check <format>              check everything autorouter checks, and print all option values
  login                       log in to autorouter, to try formats with your own flights
  routes                      list your latest routes
  flights                     list your latest filed flight plans
  fetch <id>                  get the data of a flight: a route ID, or the number of a filed flight plan

Options of render and check:
  --flight <name>             only this flight (can be repeated)

Option of fetch:
  --name <name>               name of the flight in flights/private/, instead of the ID

<format> is the name of a directory in formats/ or examples/.`;

class UsageError extends Error {}

/** Path of a format's directory. */
function formatDir(name: string | undefined): string {
    if (name === undefined) {
        throw new UsageError("name a format");
    }
    // a path such as formats/my-format or formats\my-format\ means the same
    const parts = name.split(/[\\/]/).filter((part) => part !== "" && part !== ".");
    const id = parts.at(-1) ?? "";
    const parents = parts.length > 1 ? [parts.at(-2)!] : ["formats", "examples"];
    if (/^[A-Za-z0-9_-]+$/.test(id)) {
        for (const parent of parents) {
            if (["formats", "examples"].includes(parent) && existsSync(join(parent, id))) {
                return join(parent, id);
            }
        }
    }
    throw new UsageError(`there is no format ${name}; "bpack list" shows them`);
}

function directories(parent: string): string[] {
    return existsSync(parent)
        ? readdirSync(parent).filter((name) => statSync(join(parent, name)).isDirectory()).sort() : [];
}

interface Flight {
    name: string;
    file: string;
}

/** The test flights and the customer's own in flights/private/. */
function flights(only: string[] = []): Flight[] {
    const all = ["flights", "flights/private"].flatMap((dir) => existsSync(dir)
        ? readdirSync(dir).filter((file) => file.endsWith(".lua")).sort()
            .map((file) => ({ name: file.slice(0, -4), file: join(dir, file) })) : []);
    for (const name of only) {
        if (!all.some((flight) => flight.name === name)) {
            throw new UsageError(`there is no flight ${name}; "bpack list" shows them`);
        }
    }
    return only.length > 0 ? all.filter((flight) => only.includes(flight.name)) : all;
}

async function doctor(): Promise<number> {
    mkdirSync("build", { recursive: true });
    const probe = "build/.doctor";
    writeFileSync(probe, "");
    rmSync(probe);
    console.log("ok  the container runs and can write to build/");
    const dir = join(import.meta.dirname, "../examples/standard");
    const [flight] = flights();
    if (flight === undefined) {
        console.log("bad flights/ has no test flights");
        return 1;
    }
    const pack = loadPackage(dir);
    const result = await render(pack, flight.file, optionVariants(pack.manifest)[0]!.values, "build/doctor/standard", true);
    if (!result.ok) {
        console.log(`bad the standard format cannot be printed:\n${result.errors.join("\n")}`);
        return 1;
    }
    console.log("ok  the standard format was printed to build/doctor/standard.pdf");
    return 0;
}

function list(): number {
    for (const parent of ["formats", "examples"]) {
        console.log(`${parent}/`);
        for (const name of directories(parent)) {
            try {
                const { manifest } = loadPackage(join(parent, name));
                console.log(`  ${name}  ${manifest.version}  ${manifest.title}`);
            } catch (error) {
                console.log(`  ${name}  (${error instanceof PackageError ? "has problems, see bpack check" : String(error)})`);
            }
        }
    }
    console.log("flights/");
    for (const flight of flights()) {
        const title = /^-- (.*)/.exec(readFileSync(flight.file, "utf8"))?.[1] ?? "";
        console.log(`  ${flight.name}  ${title}`);
    }
    return 0;
}

function create(id: string | undefined, from: string): number {
    if (id === undefined || !/^[a-z0-9][a-z0-9-]{0,63}$/.test(id)) {
        throw new UsageError("name the format with lower case letters, digits and \"-\", e.g. bpack new my-format");
    }
    const target = join("formats", id);
    if (existsSync(target)) {
        throw new UsageError(`${target} exists`);
    }
    const source = loadPackage(formatDir(from));
    mkdirSync("formats", { recursive: true });
    cpSync(source.dir, target, { recursive: true });
    const manifest = { ...source.manifest, id, version: "1.0.0", title: id } as Record<string, unknown>;
    delete manifest["description"];
    writeFileSync(join(target, "package.json"), `${JSON.stringify(manifest, null, 2)}\n`);
    console.log(`Made ${target} from ${source.dir}. Set its title in ${target}/package.json.`);
    return 0;
}

function listOwn(flights: OwnFlight[], none: string): number {
    const width = Math.max(...flights.map(({ id }) => id.length));
    for (const flight of flights) {
        console.log(`${flight.id.padEnd(width)}  ${flight.eobt}  ${flight.departure}-${flight.destination}  ${flight.callsign}`);
    }
    console.log(flights.length > 0 ? "\nGet one with: bpack fetch <id> --name <name>" : none);
    return 0;
}

async function fetchData(id: string | undefined, name: string | undefined): Promise<number> {
    if (id === undefined || !/^[A-Za-z0-9-]+$/.test(id)) {
        throw new UsageError("name the flight: a route ID (\"bpack routes\" shows them), or the number of a filed flight plan (\"bpack flights\")");
    }
    const target = name ?? id;
    if (!/^[A-Za-z0-9_-]+$/.test(target)) {
        throw new UsageError("the name of a flight can only have letters, digits, \"-\" and \"_\"");
    }
    if (existsSync(join("flights", `${target}.lua`))) {
        throw new UsageError(`${target} is the name of a test flight, choose another one`);
    }
    console.log("autorouter computes the flight, this can take some minutes ...");
    const file = await fetchFlight(id, target);
    console.log(`Wrote ${file}. It is a real flight and can have names and phone numbers.\nPrint it with: bpack render <format> --flight ${target}`);
    return 0;
}

function load(dir: string): Package | undefined {
    try {
        return loadPackage(dir);
    } catch (error) {
        if (!(error instanceof PackageError)) {
            throw error;
        }
        console.log(`${dir} breaks rules of autorouter:`);
        error.problems.forEach((problem) => console.log(`  ${problem}`));
        return undefined;
    }
}

async function print(name: string | undefined, only: string[], check: boolean): Promise<number> {
    const pack = load(formatDir(name));
    if (pack === undefined) {
        return 1;
    }
    if (pack.manifest.plog === undefined) {
        console.log(`${pack.dir} has no PLOG, there is nothing to print.`);
        return 0;
    }
    const selected = flights(only);
    const variants = optionVariants(pack.manifest);
    const jobs = selected.flatMap((flight, index) =>
        // rendering shows every flight with the defaults and every option value with the first flight
        variants.filter((variant) => check || index === 0 || variant.name === "")
            .map((variant) => ({ flight, variant })));
    const out = join("build", pack.manifest.id);
    rmSync(out, { recursive: true, force: true });
    let failed = 0;
    let warned = 0;
    const next = jobs.values();
    const worker = async (): Promise<void> => {
        for (const { flight, variant } of next) {
            const target = join(out, variant.name === "" ? flight.name : `${flight.name}--${variant.name}`);
            const result = await render(pack, flight.file, variant.values, target, true);
            const label = relative("build", target).replaceAll("\\", "/");
            const lines = [...result.errors, ...result.warnings].map((text) => `\n      ${text.replaceAll("\n", "\n      ")}`);
            console.log(result.ok
                ? `${result.warnings.length > 0 ? "warn" : "ok  "}  build/${label}.pdf  ${result.pages} page${result.pages === 1 ? "" : "s"}${lines.join("")}`
                : `FAIL  ${label}${lines.join("")}`);
            failed += result.ok ? 0 : 1;
            warned += result.warnings.length > 0 ? 1 : 0;
        }
    };
    // a run of LuaLaTeX needs a processor and some hundred MB
    await Promise.all(Array.from({ length: Math.min(4, availableParallelism()) }, worker));
    console.log(`\n${jobs.length} printed: ${jobs.length - failed - warned} ok, ${warned} with warnings, ${failed} failed`);
    if (check) {
        console.log(`Checksum of ${pack.manifest.id} ${pack.manifest.version}: ${pack.hash}`);
    }
    return failed > 0 || (check && warned > 0) ? 1 : 0;
}

async function main(argv: string[]): Promise<number> {
    const { values, positionals } = parseArgs({
        args: argv, allowPositionals: true,
        options: {
            help: { type: "boolean", short: "h" },
            from: { type: "string", default: "compact" },
            flight: { type: "string", multiple: true, default: [] },
            name: { type: "string" },
        },
    });
    const [command, name, ...rest] = positionals;
    if (values.help || command === undefined || command === "help") {
        console.log(USAGE);
        return 0;
    }
    if (rest.length > 0) {
        throw new UsageError(`"${rest.join(" ")}" is too much`);
    }
    switch (command) {
        case "doctor": return doctor();
        case "list": return list();
        case "new": return create(name, values.from);
        case "render": return print(name, values.flight, false);
        case "check": return print(name, values.flight, true);
        case "login":
            await login(...await askLogin());
            console.log("You are logged in. \"bpack routes\" shows your latest routes.");
            return 0;
        case "routes": return listOwn(await routes(), "You have not calculated any routes.");
        case "flights": return listOwn(await filedFlights(), "You have not filed any flight plans.");
        case "fetch": return fetchData(name, values.name);
        default: throw new UsageError(`there is no command ${command}`);
    }
}

// as the first process of the container it would ignore Ctrl-C otherwise
for (const signal of ["SIGINT", "SIGTERM"] as const) {
    process.on(signal, () => process.exit(130));
}
try {
    process.exitCode = await main(process.argv.slice(2));
} catch (error) {
    if (error instanceof ApiError || error instanceof MissingProgramError) {
        console.error(`bpack: ${error.message}`);
        process.exit(1);
    }
    const usage = error instanceof UsageError || (error as { code?: string }).code?.startsWith("ERR_PARSE_ARGS");
    console.error(usage ? `bpack: ${(error as Error).message}\n\n${USAGE}` : error);
    process.exitCode = 2;
}
