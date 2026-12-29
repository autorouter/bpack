/**
 * Writes container/version, the tag of the container. The start scripts build the container again when it changes:
 *
 *     node tools/container-version.ts
 */
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
export const versionFile = join(root, "container/version");

/** A checksum of the files the container is made from. */
export function containerVersion(): string {
    const hash = createHash("sha256");
    for (const file of ["container/Containerfile", "container/warmup.tex", "runtime/preamble.tex", "package.json", "package-lock.json"]) {
        hash.update(`${file}\n${readFileSync(join(root, file), "utf8").replaceAll("\r\n", "\n")}\n`);
    }
    return hash.digest("hex").slice(0, 12);
}

if (import.meta.main) {
    writeFileSync(versionFile, `${containerVersion()}\n`);
    console.log(`container/version is ${containerVersion()}`);
}
