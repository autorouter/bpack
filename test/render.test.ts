import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { loadPackage } from "../src/package.ts";
import { readErrors, readWarnings, render, wordsOutside, type Rendering } from "../src/render.ts";

const flight = join(import.meta.dirname, "../flights/vfr-short.lua");
let parent: string;
before(() => { parent = mkdtempSync(join(tmpdir(), "bpack-test-")); });
after(() => rmSync(parent, { recursive: true, force: true }));

function print(lua: string): Promise<Rendering> {
    const dir = join(mkdtempSync(join(parent, "p-")), "sample");
    mkdirSync(dir);
    writeFileSync(join(dir, "package.json"), JSON.stringify({ schema: 1, id: "sample", version: "1.0.0", title: "S", plogversion: 1, plog: { entry: "plog.lua" } }));
    writeFileSync(join(dir, "plog.lua"), lua);
    return render(loadPackage(dir), flight, {}, join(dir, "../out"), false);
}

test("prints a page", async () => {
    assert.deepEqual(await print("texline(to_latex(fplan[1].icaoname))\n"), { ok: true, pages: 1, errors: [], warnings: [] });
});

test("reports Lua errors with file and line", async () => {
    const result = await print("texline('x')\nlocal x = nothing.field\n");
    assert.equal(result.ok, false);
    assert.match(result.errors.join("\n"), /plog\.lua:2: .*nothing/);
});

test("reports Lua errors without a position", async () => {
    const result = await print("texline('x')\nerror('too many columns', 0)\n");
    assert.equal(result.ok, false);
    assert.match(result.errors[0]!, /^too many columns\n[^]*plog\.lua:2/);
});

test("reports LaTeX errors", async () => {
    const result = await print("texline('\\\\unknowncommand')\n");
    assert.equal(result.ok, false);
    assert.match(result.errors.join("\n"), /Undefined control sequence/);
});

test("reports a format that prints nothing", async () => {
    const result = await print("local x = 1\n");
    assert.deepEqual([result.ok, result.errors], [false, ["the format prints nothing"]]);
});

test("reports text that does not fit, characters without a glyph and text outside the paper", async () => {
    const found = (await print([
        "texline('\\\\noindent\\\\parbox{1cm}{\\\\mbox{MUCHTOOWIDE}}')",
        "texline('\\\\noindent 漢')",
        "texline('\\\\noindent\\\\hspace*{18cm}\\\\mbox{OUTSIDEWORD}')", "",
    ].join("\n"))).warnings.join("\n");
    assert.match(found, /text is 49\.1 pt too wide for its place/);
    assert.match(found, /the font Liberation Sans has no character 漢/);
    assert.match(found, /page 1: the text at "O" runs over the edge of the paper/);
});

test("prints any text with to_latex()", async () => {
    const text = String.raw`\\ & % $ # _ { } ~ ^ < > [x] * é Ł Š – → 漢`;
    assert.deepEqual(await print(`texline(to_latex("${text}"))\n`), { ok: true, pages: 1, errors: [], warnings: [] });
});

test("reports empty pages and accepts pages with only a drawing", async () => {
    const result = await print([
        "texline('text\\\\clearpage\\\\null\\\\clearpage')",
        "texline('\\\\rule{5cm}{1cm}')", "",
    ].join("\n"));
    assert.deepEqual([result.pages, result.warnings], [3, ["page 2 is empty"]]);
});

test("reports pages with only a line, and empty pages in landscape", async () => {
    const line = "\\\\noindent\\\\rule{\\\\linewidth}{0.4pt}";
    const result = await print([
        `texline('text\\\\clearpage${line}\\\\clearpage')`,
        `texline('\\\\begin{landscape}text\\\\clearpage${line}\\\\clearpage\\\\mbox{}\\\\end{landscape}')`, "",
    ].join("\n"));
    assert.deepEqual([result.pages, result.warnings], [5, ["page 2 has only a line", "page 4 has only a line", "page 5 is empty"]]);
});

test("reads errors and warnings of a log", () => {
    assert.deepEqual(readErrors("x\n! Bad thing.\nl.3 here\n\ny"), ["! Bad thing.\nl.3 here"]);
    assert.deepEqual(readWarnings("Overfull \\hbox (0.5pt too wide) in paragraph\n[]\nOverfull \\vbox (12.0pt too high) detected at line 3\n"), ["text is 12.0 pt too high for its place"]);
    assert.deepEqual(wordsOutside('<page width="100" height="100"><word xMin="1" yMin="1" xMax="9" yMax="9">in</word><word xMin="95" yMin="1" xMax="101" yMax="9">out</word>'), ['page 1: the text at "out" runs over the edge of the paper']);
});
