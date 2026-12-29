/**
 * Copies the files that a format runs with, the description of the data and the standard format from the router:
 *
 *     node tools/update-runtime.ts <router checkout>/data/bpack
 */
import { copyFileSync, cpSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { containerVersion, versionFile } from "./container-version.ts";

const source = process.argv[2];
if (source === undefined) {
    console.error("Syntax: node tools/update-runtime.ts <router checkout>/data/bpack");
    process.exit(2);
}
const root = join(import.meta.dirname, "..");
for (const name of ["preamble.tex", "ploglib.lua", "package.schema.json"]) {
    copyFileSync(join(source, name), join(root, "runtime", name));
}
copyFileSync(join(source, "data.md"), join(root, "docs/data.md"));
rmSync(join(root, "examples/standard"), { recursive: true, force: true });
cpSync(join(source, "default"), join(root, "examples/standard"), { recursive: true });
// the container is made with the fonts of preamble.tex
writeFileSync(versionFile, `${containerVersion()}\n`);
console.log("Updated runtime/, docs/data.md, examples/standard/ and container/version");
