import assert from "node:assert/strict";
import { cpSync, existsSync, mkdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, test } from "node:test";
import { loadPackage, optionsToLua, optionVariants, PackageError } from "../src/package.ts";

let parent: string;
let dir: string;
const manifest = { schema: 1, id: "sample", version: "1.0.0", title: "Sample", plogversion: 1, plog: { entry: "plog.lua", options: {} as Record<string, unknown> } };

function writeManifest(changes: object = {}): void {
    writeFileSync(join(dir, "package.json"), JSON.stringify({ ...manifest, ...changes }));
}

function problems(): string {
    try {
        loadPackage(dir);
        return "";
    } catch (error) {
        assert.ok(error instanceof PackageError, String(error));
        return error.problems.join("\n");
    }
}

beforeEach(() => {
    parent = mkdtempSync(join(tmpdir(), "bpack-test-"));
    dir = join(parent, "sample");
    mkdirSync(join(dir, "assets"), { recursive: true });
    writeManifest();
    writeFileSync(join(dir, "plog.lua"), "texline('x')\n");
});
afterEach(() => rmSync(parent, { recursive: true, force: true }));

test("accepts a valid package and ignores files of the operating system", () => {
    const { hash } = loadPackage(dir);
    writeFileSync(join(dir, ".DS_Store"), "x");
    writeFileSync(join(dir, "Thumbs.db"), "x");
    assert.equal(loadPackage(dir).hash, hash);
});

test("makes the checksum autorouter makes", () => {
    writeFileSync(join(dir, "assets/a.png"), Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]));
    // of these files, made with: find . -type f -printf '%P\n' | LC_ALL=C sort | xargs sha256sum | sha256sum
    assert.equal(loadPackage(dir).hash, "0b0b66d6e25ace9f517b346e20a76b4a65ab6e3083b22939bae0d2c64e82779c");
});

test("reports files the package may not have", () => {
    writeFileSync(join(dir, "notes.txt"), "x");
    writeFileSync(join(dir, "assets/logo.png"), "no picture");
    writeFileSync(join(dir, "assets/font.ttf"), "x");
    writeFileSync(join(dir, "my table.lua"), "x");
    writeFileSync(join(dir, "crlf.lua"), "x\r\n");
    writeFileSync(join(dir, "con.lua"), "x");
    symlinkSync("plog.lua", join(dir, "link.lua"));
    const found = problems();
    for (const name of [/notes\.txt: only/, /logo\.png: the content/, /font\.ttf: assets/, /my table\.lua: names/, /crlf\.lua: has Windows/, /con\.lua: Windows/, /link\.lua: links/]) {
        assert.match(found, name);
    }
});

test("reports names that differ only in case", (t) => {
    writeFileSync(join(dir, "Table.lua"), "x");
    if (existsSync(join(dir, "table.lua"))) {
        t.skip("the disk has no such names, as usual on Windows and macOS");
        return;
    }
    writeFileSync(join(dir, "table.lua"), "x");
    assert.match(problems(), /only in upper and lower case/);
});

test("reports an entry that is written in another case", () => {
    writeManifest({ plog: { entry: "PLOG.lua" } });
    assert.match(problems(), /PLOG\.lua is not in the package/);
});

test("reports packages that are too large", () => {
    writeFileSync(join(dir, "big.lua"), Buffer.alloc(5 * 1024 * 1024 + 1, 32));
    assert.match(problems(), /larger than 5 MiB/);
    for (let i = 0; i < 200; i++) {
        writeFileSync(join(dir, `f${i}.lua`), "");
    }
    assert.match(problems(), /more than 200 files/);
});

test("reports wrong manifests", () => {
    writeManifest({ id: "other" });
    assert.match(problems(), /not the name of the directory/);
    writeManifest({ version: "1.0", unknown: 1 });
    assert.match(problems(), /\/version/);
    assert.match(problems(), /unknown/);
    writeFileSync(join(dir, "package.json"), "{");
    assert.match(problems(), /not valid JSON/);
    rmSync(join(dir, "package.json"));
    assert.match(problems(), /is missing/);
});

test("reports wrong options", () => {
    const wrong = {
        a: { type: "choice", label: "A", default: "z", choices: [{ value: "x", label: "X" }, { value: "x", label: "Y" }] },
        b: { type: "integer", label: "B", default: 5, minimum: 6, maximum: 4 },
        c: { type: "integer", label: "C", default: 9, minimum: 1, maximum: 4 },
        d: { type: "string", label: "D", default: "abc", maxlength: 2 },
    };
    writeManifest({ plog: { entry: "plog.lua", options: wrong } });
    const found = problems();
    for (const text of [/a\/choices/, /a\/default/, /b\/minimum/, /c\/default/, /d\/default/]) {
        assert.match(found, text);
    }
    writeManifest({ plog: { entry: "plog.lua", options: { a: { type: "bool", label: "A", default: "yes" } } } });
    assert.match(problems(), /options\/a/);
});

test("tries all values of the options", () => {
    writeManifest({ plog: { entry: "plog.lua", options: {
        size: { type: "choice", label: "S", default: "m", choices: [{ value: "s", label: "s" }, { value: "m", label: "m" }] },
        fuel: { type: "bool", label: "F", default: true },
        rows: { type: "integer", label: "R", default: 5, minimum: 1, maximum: 9 },
        note: { type: "string", label: "N", default: "", maxlength: 10 },
    } } });
    assert.deepEqual(optionVariants(loadPackage(dir).manifest).map((variant) => variant.name), ["", "size-s", "fuel-false", "rows-1", "rows-9", "note-long"]);
});

test("escapes option values for Lua", () => {
    assert.equal(optionsToLua({ a: 'x"\\\n', b: true, c: 3 }), 'plog_option_values = {\n  a = "x\\034\\092\\010",\n  b = true,\n  c = 3,\n}\n');
});

test("the standard format is valid", () => {
    cpSync(join(import.meta.dirname, "../examples/standard"), join(parent, "default"), { recursive: true });
    assert.equal(loadPackage(join(parent, "default")).manifest.id, "default");
});
