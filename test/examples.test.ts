import assert from "node:assert/strict";
import { cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, describe, test } from "node:test";
import { loadPackage, optionVariants } from "../src/package.ts";
import { render, type Rendering } from "../src/render.ts";

const root = join(import.meta.dirname, "..");
const flights = readdirSync(join(root, "flights")).filter((file) => file.endsWith(".lua")).map((file) => file.slice(0, -4));
const examples = ["compact", "large-print", "eurofpl-easa-cat"];
let work: string;
before(() => { work = mkdtempSync(join(tmpdir(), "bpack-examples-")); });
after(() => rmSync(work, { recursive: true, force: true }));

/** prints Lua code that can use the building blocks */
function print(lua: string, flight: string): Promise<Rendering> {
    const dir = join(mkdtempSync(join(work, "p-")), "sample");
    mkdirSync(dir);
    cpSync(join(root, "blocks"), join(dir, "blocks"), { recursive: true });
    writeFileSync(join(dir, "package.json"), JSON.stringify({ schema: 1, id: "sample", version: "1.0.0", title: "S", plogversion: 1, plog: { entry: "plog.lua" } }));
    writeFileSync(join(dir, "plog.lua"), `layout = plog_include("blocks/layout.lua")\nflight = plog_include("blocks/flight.lua")\n${lua}\n`);
    return render(loadPackage(dir), join(root, "flights", `${flight}.lua`), {}, join(dir, "../out"), false);
}

test("the examples have the current building blocks", () => {
    for (const example of examples) {
        assert.deepEqual(readdirSync(join(root, "examples", example, "blocks")), readdirSync(join(root, "blocks")));
        for (const file of readdirSync(join(root, "blocks"))) {
            assert.equal(readFileSync(join(root, "examples", example, "blocks", file), "utf8"), readFileSync(join(root, "blocks", file), "utf8"),
                `examples/${example}/blocks/${file} differs from blocks/${file}`);
        }
    }
});

test("all examples follow the rules for packages", () => {
    for (const example of readdirSync(join(root, "examples"))) {
        loadPackage(join(root, "examples", example));
    }
});

describe("building blocks", { concurrency: 2 }, () => {
    for (const flight of ["ifr-two-alternates", "long-names"]) {
        test(`eurofpl-easa-cat prints ${flight} with all options changed`, async () => {
            const pack = loadPackage(join(root, "examples/eurofpl-easa-cat"));
            const options = { points: "turns", tropopause: false, fuel_flow: false, lmc: false, signature: false, load_manifest: true,
                attestation: "Certified & checked. ".repeat(9), dispatch_notes: "Slot at 10:00, call 100 % & <ops>. ".repeat(28) };
            const { errors, warnings } = await render(pack, join(root, "flights", `${flight}.lua`), options, join(work, "changed", flight), false);
            assert.deepEqual([errors, warnings], [[], []]);
        });
    }
    for (const example of examples) {
        for (const flight of flights) {
            test(`${example} prints ${flight}`, async () => {
                const pack = loadPackage(join(root, "examples", example));
                const { errors, warnings } = await render(pack, join(root, "flights", `${flight}.lua`), optionVariants(pack.manifest)[0]!.values, join(work, example, flight), false);
                assert.deepEqual([errors, warnings], [[], []]);
            });
        }
    }

    test("the code in docs/blocks.md works", async () => {
        const code = [...readFileSync(join(root, "docs/blocks.md"), "utf8").matchAll(/^```lua\n([^]*?)^```$/gm)].map((match) => `do\n${match[1]}end`);
        assert.ok(code.length > 5);
        const { errors, warnings } = await print(code.join("\n"), "ifr-one-alternate");
        assert.deepEqual([errors, warnings], [[], []]);
    });

    test("every column of the navlog prints flights with long and with missing values", async () => {
        // six columns at a time, as all of them do not fit
        const code = `local names = {} for name in pairs(flight.columns) do names[#names + 1] = name end table.sort(names)
            for i = 1, #names, 6 do local columns = { table.unpack(names, i, i + 5) } flight.navlog({ columns = columns }) flight.alternates({ columns = columns, leg = "from" }) end`;
        for (const flight of ["long-names", "missing-values"]) {
            const { errors, warnings } = await print(code, flight);
            assert.deepEqual([errors, warnings], [[], []]);
        }
    });

    for (const grid of [false, true]) {
        test(`the last line of a table ${grid ? "with" : "without"} a grid stays with its last row`, async () => {
            // the same table, starting 0.2 mm lower each time, until it does not fit on the page
            const { pages, errors, warnings } = await print(`local rows = { { "Row 1", 1 }, { "Row 2", 2 }, { "Row 3", 3 } }
                for i = 0, 60 do
                    layout.new_page()
                    texline("\\\\noindent Start\\\\par\\\\vspace*{" .. 22.5 + i * 0.02 .. "cm}")
                    layout.table({ grid = ${grid}, columns = { { title = "A", flex = 1 }, { title = "B" } }, rows = rows })
                    layout.section("Next")
                end`, "vfr-short");
            assert.deepEqual([pages, errors, warnings], [122, [], []]);
        });
    }

    test("the parts of a flight print special characters and tables too wide are reported", async () => {
        const text = String.raw`\\ & % $ # _ { } ~ ^ < > [x] * é Ł – →`;
        const safe = await print(`local t = "${text}" layout.heading(t, t) layout.section(t) layout.text(t) layout.alerts({ t }) layout.box(t, 1) layout.facts({ { t, { t, t } } })
            layout.table({ columns = { { title = t, flex = 1, wrap = true }, { title = t, max = 5 } }, rows = { { t, t }, { span = t } } })`, "vfr-short");
        assert.deepEqual([safe.errors, safe.warnings], [[], []]);
        const wide = await print(`local row, columns = {}, {} for i = 1, 14 do columns[i] = { title = "C" } row[i] = "0123456789" end
            layout.table({ name = "numbers", columns = columns, rows = { row } })`, "vfr-short");
        assert.match(wide.warnings.join("\n"), /the columns of the table "numbers" are printed at \d+ % of their width/);
    });
});
