/**
 * The rules of a package: the same as those of autorouter when a package is submitted.
 */
import { createHash } from "node:crypto";
import { lstatSync, readFileSync, readdirSync } from "node:fs";
import { basename, join } from "node:path";
import { Ajv2020 } from "ajv/dist/2020.js";

export type OptionValue = string | number | boolean;

export interface Option {
    type: "choice" | "bool" | "integer" | "string";
    label: string;
    default: OptionValue;
    choices?: { value: string; label: string }[];
    minimum?: number;
    maximum?: number;
    maxlength?: number;
}

export interface Manifest {
    schema: 1;
    id: string;
    version: string;
    title: string;
    branding?: { logo?: string };
    icaofpl?: { template: string };
    plog?: { entry: string; options?: Record<string, Option> };
}

export interface Package {
    dir: string;
    manifest: Manifest;
    /** content of the files by path */
    files: Map<string, Buffer>;
    hash: string;
}

/** A package that breaks rules, with one line for each problem. */
export class PackageError extends Error {
    readonly problems: string[];

    constructor(problems: string[]) {
        super(problems.join("\n"));
        this.problems = problems;
    }
}

const MAX_ENTRIES = 200;
const MAX_BYTES = 5 * 1024 * 1024;
const MAX_PATH = 200;
const NAME = /^[A-Za-z0-9_-][A-Za-z0-9._-]*$/;
/** files that Windows, macOS and editors leave behind; they are neither checked nor packed */
const LEFTOVERS = /^(\.DS_Store|\._.*|Thumbs\.db|desktop\.ini|.*~|.*\.sw[op])$/i;
/** names Windows cannot create, with any extension */
const WINDOWS_NAMES = /^(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.|$)/i;

const ASSET_CONTENT: Record<string, (content: Buffer) => boolean> = {
    pdf: (content) => content.subarray(0, 5).toString("latin1") === "%PDF-",
    png: (content) => content.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])),
    jpg: (content) => content.subarray(0, 3).equals(Buffer.from([0xff, 0xd8, 0xff])),
    jpeg: (content) => content.subarray(0, 3).equals(Buffer.from([0xff, 0xd8, 0xff])),
};

const schema = JSON.parse(readFileSync(join(import.meta.dirname, "../runtime/package.schema.json"), "utf8")) as object;
const validate = new Ajv2020({ allErrors: true, strict: false }).compile(schema);

/** @throws PackageError if the package breaks a rule */
export function loadPackage(dir: string): Package {
    const problems: string[] = [];
    const files = readFiles(dir, problems);
    const text = files.get("package.json");
    if (text === undefined) {
        throw new PackageError([...problems, "package.json is missing"]);
    }
    let manifest: Manifest;
    try {
        manifest = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(text)) as Manifest;
    } catch (error) {
        throw new PackageError([...problems, `package.json is not valid JSON: ${(error as Error).message}`]);
    }
    if (validate(manifest)) {
        problems.push(...checkManifest(manifest, files));
        if (manifest.id !== basename(dir) && !dir.split(/[\\/]/).includes("examples")) {
            problems.push(`package.json /id: "${manifest.id}" is not the name of the directory, "${basename(dir)}"`);
        }
    } else {
        for (const error of validate.errors ?? []) {
            // the errors of all alternatives of an option type are reported, too; "oneOf" itself says nothing
            if (error.keyword !== "oneOf" && error.keyword !== "const") {
                const name = (error.params as { additionalProperty?: string; unevaluatedProperty?: string });
                const extra = name.additionalProperty ?? name.unevaluatedProperty;
                problems.push(`package.json ${error.instancePath || "/"}: ${error.message}${extra ? ` (${extra})` : ""}`);
            }
        }
        if (problems.length === 0) {
            problems.push("package.json does not follow runtime/package.schema.json");
        }
    }
    if (problems.length > 0) {
        throw new PackageError([...new Set(problems)]);
    }
    return { dir, manifest, files, hash: hashFiles(files) };
}

function readFiles(dir: string, problems: string[]): Map<string, Buffer> {
    const files = new Map<string, Buffer>();
    let entries = 0;
    let bytes = 0;
    const visit = (parent: string): void => {
        const seen = new Map<string, string>();
        for (const name of readdirSync(join(dir, parent)).sort()) {
            if (LEFTOVERS.test(name)) {
                continue;
            }
            const path = parent === "" ? name : `${parent}/${name}`;
            if (++entries > MAX_ENTRIES) {
                continue;
            }
            if (!NAME.test(name)) {
                problems.push(`${path}: names may only have letters, digits, ".", "_" and "-" and not start with "."`);
            }
            if (WINDOWS_NAMES.test(name) || name.endsWith(".")) {
                problems.push(`${path}: Windows cannot store a file of this name`);
            }
            if (path.length > MAX_PATH) {
                problems.push(`${path}: the path is longer than ${MAX_PATH} characters`);
            }
            const other = seen.get(name.toLowerCase());
            if (other !== undefined) {
                problems.push(`${path}: differs from ${other} only in upper and lower case`);
            }
            seen.set(name.toLowerCase(), name);
            const stat = lstatSync(join(dir, path));
            if (stat.isDirectory()) {
                visit(path);
            } else if (!stat.isFile()) {
                problems.push(`${path}: links and special files are not allowed`);
            } else {
                bytes += stat.size;
                if (bytes <= MAX_BYTES) {
                    const content = readFileSync(join(dir, path));
                    files.set(path, content);
                    checkContent(path, content, problems);
                }
            }
        }
    };
    visit("");
    if (entries > MAX_ENTRIES) {
        problems.push(`the package has more than ${MAX_ENTRIES} files and directories`);
    }
    if (bytes > MAX_BYTES) {
        problems.push(`the package is larger than ${MAX_BYTES / 1024 / 1024} MiB`);
    }
    return files;
}

function checkContent(path: string, content: Buffer, problems: string[]): void {
    if (path === "package.json") {
        return;
    }
    if (path.startsWith("assets/")) {
        const extension = /\.([a-z]+)$/.exec(path)?.[1] ?? "";
        const matches = ASSET_CONTENT[extension];
        if (matches === undefined) {
            problems.push(`${path}: assets must be .pdf, .png, .jpg or .jpeg files, in lower case`);
        } else if (!matches(content)) {
            problems.push(`${path}: the content is not ${extension.toUpperCase()}`);
        }
    } else if (!path.endsWith(".lua")) {
        problems.push(`${path}: only package.json, .lua files and files in assets/ are allowed`);
    } else if (content.includes("\r")) {
        problems.push(`${path}: has Windows line endings; save it with LF line endings`);
    }
}

function checkManifest(manifest: Manifest, files: Map<string, Buffer>): string[] {
    const problems: string[] = [];
    const named: [string, string | undefined][] = [
        ["/branding/logo", manifest.branding?.logo],
        ["/icaofpl/template", manifest.icaofpl?.template],
        ["/plog/entry", manifest.plog?.entry],
    ];
    for (const [pointer, path] of named) {
        if (path !== undefined && !files.has(path)) {
            problems.push(`package.json ${pointer}: ${path} is not in the package (upper and lower case matter)`);
        }
    }
    for (const [name, option] of Object.entries(manifest.plog?.options ?? {})) {
        const pointer = `package.json /plog/options/${name}`;
        const values = option.choices?.map((choice) => choice.value) ?? [];
        if (new Set(values).size !== values.length) {
            problems.push(`${pointer}/choices: has the same value more than once`);
        }
        if (option.type === "integer" && option.minimum! > option.maximum!) {
            problems.push(`${pointer}/minimum: is larger than maximum`);
        } else if (!isValidValue(option, option.default)) {
            problems.push(`${pointer}/default: is not a value the option can have`);
        }
    }
    return problems;
}

export function isValidValue(option: Option, value: unknown): boolean {
    switch (option.type) {
        case "choice":
            return option.choices!.some((choice) => choice.value === value);
        case "bool":
            return typeof value === "boolean";
        case "integer":
            return Number.isSafeInteger(value) && (value as number) >= option.minimum! && (value as number) <= option.maximum!;
        case "string":
            return typeof value === "string" && [...value].length <= option.maxlength! && !/[\x00-\x1f\x7f]/.test(value);
    }
}

/** Checksum of a package: SHA-256 of the list "<SHA-256>  <path>" of its files, sorted by path. */
export function hashFiles(files: Map<string, Buffer>): string {
    const sha256 = (data: string | Buffer): string => createHash("sha256").update(data).digest("hex");
    // names are ASCII, so the default order is the order of the bytes
    return sha256([...files.keys()].sort().map((path) => `${sha256(files.get(path)!)}  ${path}\n`).join(""));
}

/** The defaults, then for every option the other values worth a look, one option changed at a time. */
export function optionVariants(manifest: Manifest): { name: string; values: Record<string, OptionValue> }[] {
    const options = Object.entries(manifest.plog?.options ?? {});
    const defaults = Object.fromEntries(options.map(([name, option]) => [name, option.default]));
    const variants = [{ name: "", values: defaults }];
    for (const [name, option] of options) {
        const candidates: OptionValue[] =
            option.type === "choice" ? option.choices!.map((choice) => choice.value)
            : option.type === "bool" ? [true, false]
            : option.type === "integer" ? [option.minimum!, option.maximum!]
            : ["", "Wg 100% & <T_x#1>\\~{}^$".repeat(50).slice(0, option.maxlength)];
        for (const value of new Set(candidates)) {
            if (value !== option.default) {
                const label = option.type === "string" ? (value === "" ? "empty" : "long") : String(value);
                variants.push({ name: `${name}-${label}`, values: { ...defaults, [name]: value } });
            }
        }
    }
    return variants;
}

export function luaString(value: string): string {
    return `"${[...Buffer.from(value, "utf8")]
        .map((byte) => byte < 0x20 || byte >= 0x7f || byte === 0x22 || byte === 0x5c
            ? `\\${String(byte).padStart(3, "0")}` : String.fromCharCode(byte))
        .join("")}"`;
}

export function optionsToLua(values: Record<string, OptionValue>): string {
    const lines = Object.entries(values)
        .map(([name, value]) => `  ${name} = ${typeof value === "string" ? luaString(value) : String(value)},\n`);
    return `plog_option_values = {\n${lines.join("")}}\n`;
}
