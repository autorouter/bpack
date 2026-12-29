import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";

test("the test flights are those of tools/make-flights.ts", () => {
    const root = join(import.meta.dirname, "..");
    const made = mkdtempSync(join(tmpdir(), "bpack-test-"));
    try {
        execFileSync(process.execPath, [join(root, "tools/make-flights.ts"), made]);
        const names = readdirSync(made);
        assert.deepEqual(readdirSync(join(root, "flights")).filter((name) => name.endsWith(".lua")), names);
        for (const name of names) {
            assert.equal(readFileSync(join(root, "flights", name), "utf8"), readFileSync(join(made, name), "utf8"), name);
        }
    } finally {
        rmSync(made, { recursive: true, force: true });
    }
});

test("docs/data.md describes every field of the test flights", () => {
    const root = join(import.meta.dirname, "..");
    const description = readFileSync(join(root, "docs/data.md"), "utf8");
    const described = new Set([...description.matchAll(/`([a-z]\w*)`/gi)].map((match) => match[1]!));
    const unknown = new Set<string>();
    for (const name of readdirSync(join(root, "flights")).filter((file) => file.endsWith(".lua"))) {
        // without comments and texts, a field is a name before "="
        const data = readFileSync(join(root, "flights", name), "utf8").replace(/^\s*--.*$/gm, "").replace(/"(?:[^"\\]|\\.)*"/g, '""');
        for (const [, field] of data.matchAll(/\b([A-Za-z_]\w*)\s*=/g)) {
            // the formatted fields have the name of the value with str at the end; otherinfo has the indicators of item 18
            if (!described.has(field!) && !described.has(field!.replace(/str$/, "")) && !/^[A-Z]+$/.test(field!)) {
                unknown.add(field!);
            }
        }
    }
    assert.deepEqual([...unknown], []);
});
