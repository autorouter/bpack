/**
 * Prints a format the way a briefing pack does: LuaLaTeX with the data of a flight, twice.
 */
import { spawn } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { optionsToLua, type OptionValue, type Package } from "./package.ts";

const RUNTIME = join(import.meta.dirname, "../runtime");
/** autorouter stops a briefing pack that takes longer */
const TIMEOUT_MS = 180_000;
/** overfull boxes up to this are not visible */
const OVERFULL_PT = 1;
/** a thin line is up to this high in the small images of the pages; a line of text is higher */
const LINE_PX = 2;

export interface Rendering {
    ok: boolean;
    pages: number;
    /** what stopped the format */
    errors: string[];
    /** what is printed but wrong */
    warnings: string[];
}

/** The commands that print need programs that only the container has. */
export class MissingProgramError extends Error {}

function run(command: string, args: string[], cwd: string, env: Record<string, string> = {}): Promise<{ code: number; timedOut: boolean; output: string }> {
    return new Promise((done, fail) => {
        const child = spawn(command, args, { cwd, env: { ...process.env, ...env }, stdio: ["ignore", "pipe", "pipe"] });
        let output = "";
        let timedOut = false;
        const timer = setTimeout(() => {
            timedOut = true;
            child.kill("SIGKILL");
        }, TIMEOUT_MS);
        child.stdout.on("data", (data: Buffer) => { output += data.toString("latin1"); });
        child.stderr.on("data", (data: Buffer) => { output += data.toString("latin1"); });
        child.on("error", (error: NodeJS.ErrnoException) => fail(error.code === "ENOENT"
            ? new MissingProgramError(`${command} is not installed here. It is in the container, so start this command with ./bpack (bpack on Windows) instead of node`)
            : error));
        child.on("close", (code) => {
            clearTimeout(timer);
            done({ code: code ?? 1, timedOut, output });
        });
    });
}

/**
 * @param data plog.lua of the flight
 * @param target path of the PDF without extension; the pages get the names <target>-<page>.png
 * @param images whether to make images of the pages
 */
export async function render(
    pack: Package, data: string, values: Record<string, OptionValue>, target: string, images: boolean,
): Promise<Rendering> {
    const work = mkdtempSync(join(tmpdir(), "bpack-"));
    try {
        writeFileSync(join(work, "options.lua"), optionsToLua(values));
        for (const name of ["plog.tex", "preamble.tex"]) {
            copyFileSync(join(RUNTIME, name), join(work, name));
        }
        const env = {
            PLOG_DATA: resolve(data),
            PLOG_OPTIONS: join(work, "options.lua"),
            PLOG_LIBRARY: join(RUNTIME, "ploglib.lua"),
            PLOG_ENTRY: resolve(pack.dir, pack.manifest.plog!.entry),
            PLOG_PACKAGE: resolve(pack.dir),
            // LaTeX breaks lines of its log after 79 characters otherwise
            max_print_line: "10000",
        };
        // the second run has the references and table widths of the first
        for (let pass = 1; pass <= 2; pass++) {
            const result = await run("lualatex", ["-interaction=nonstopmode", "-halt-on-error", "-no-shell-escape", "plog.tex"], work, env);
            if (result.timedOut) {
                return failure([`takes longer than ${TIMEOUT_MS / 1000} s`]);
            }
            if (result.code !== 0) {
                return failure(readErrors(readLog(work)));
            }
        }
        const log = readLog(work);
        if (!existsSync(join(work, "plog.pdf"))) {
            return failure(["the format prints nothing"]);
        }
        const pages = Number(/Output written on plog\.pdf \((\d+) page/.exec(log)?.[1] ?? 0);
        // without output there is a PDF, but it has no pages
        const heights = pages === 0 ? [] : await printedHeights(work);
        if (heights.every((height) => height === 0)) {
            return failure(["the format prints nothing"]);
        }
        mkdirSync(join(target, ".."), { recursive: true });
        copyFileSync(join(work, "plog.pdf"), `${target}.pdf`);
        const warnings = [...readWarnings(log), ...await textOutsidePage(work), ...heights.flatMap((height, index) =>
            height === 0 ? [`page ${index + 1} is empty`] : height <= LINE_PX ? [`page ${index + 1} has only a line`] : [])];
        if (images) {
            const result = await run("pdftoppm", ["-png", "-r", "110", "plog.pdf", "page"], work);
            if (result.code !== 0) {
                return failure([`cannot make images of the pages: ${result.output.trim()}`]);
            }
            for (const name of readdirSync(work).filter((file) => /^page-\d+\.png$/.test(file))) {
                copyFileSync(join(work, name), `${target}-${Number(/\d+/.exec(name)![0])}.png`);
            }
        }
        return { ok: true, pages, errors: [], warnings };
    } finally {
        rmSync(work, { recursive: true, force: true });
    }
}

function failure(errors: string[]): Rendering {
    return { ok: false, pages: 0, errors, warnings: [] };
}

function readLog(work: string): string {
    const file = join(work, "plog.log");
    return existsSync(file) ? readFileSync(file, "utf8") : "";
}

/** The error messages of LaTeX ("! ...") and Lua ("<file>.lua:<line>: ...", or any text before a traceback) with the lines that follow them. */
export function readErrors(log: string): string[] {
    const lines = log.split("\n").map((line) => line.trimEnd());
    const starts = (line: string): boolean => /^! (?! ==>)|^\S.*\.lua:\d+: |^\[\\directlua\]:\d+: /.test(line);
    const errors: string[] = [];
    for (let i = 0; i < lines.length; i++) {
        // error() with the level 0 gives no file and line
        if (starts(lines[i]!) || (lines[i] !== "" && lines[i + 1] === "stack traceback:")) {
            const context = lines.slice(i, i + 12);
            const end = context.findIndex((line, index) => index > 0 && (line === "" || starts(line)));
            errors.push(context.slice(0, end < 0 ? undefined : end).join("\n").replaceAll(`${process.cwd()}/`, ""));
        }
    }
    return errors.length > 0 ? errors.slice(0, 3) : [`LaTeX failed without a message:\n${lines.slice(-15).join("\n")}`];
}

/** Problems LaTeX only writes to its log: text wider than its box and characters the font does not have. */
export function readWarnings(log: string): string[] {
    const warnings = new Map<string, number>();
    const add = (text: string): void => { warnings.set(text, (warnings.get(text) ?? 0) + 1); };
    for (const match of log.matchAll(/^Overfull \\([hv])box \((\d+(?:\.\d+)?)pt too (?:wide|high)\)[^\n]*\n?([^\n]*)/gm)) {
        const excess = Number(match[2]);
        if (excess > OVERFULL_PT) {
            const text = match[1] === "h" ? match[3]!.replace(/\\[A-Za-z0-9/()._-]+\/\S*|\[\]/g, "").trim() : "";
            add(`text is ${excess.toFixed(1)} pt too ${match[1] === "h" ? "wide" : "high"} for its place${text ? `: ${text.slice(0, 80)}` : ""}`);
        }
    }
    for (const match of log.matchAll(/^Missing character: There is no (\S+)[^\n]* in font "?(?:name:|file:)?([^:;!"\n]+)/gm)) {
        add(`the font ${match[2]!.trim()} has no character ${match[1]}`);
    }
    // from blocks/layout.lua
    for (const match of log.matchAll(/^bpack warning: (.+)$/gm)) {
        add(match[1]!);
    }
    return [...warnings].map(([text, count]) => count > 1 ? `${text} (${count} times)` : text);
}

/** How much of each page is printed, see printedHeight(). Empty pages come from tables that are higher than a page. */
async function printedHeights(work: string): Promise<number[]> {
    const result = await run("pdftoppm", ["-gray", "-r", "36", "plog.pdf", "small"], work);
    if (result.code !== 0) {
        throw new Error(`cannot make images of the pages: ${result.output.trim()}`);
    }
    return readdirSync(work).filter((file) => /^small-\d+\.pgm$/.test(file)).sort()
        .map((file) => printedHeight(readFileSync(join(work, file))));
}

/**
 * Pixels from the top to the bottom of everything printed on a page, without the page number: 0 if there is nothing else.
 * @param pgm grey image of a page in the format PGM, one byte per pixel
 */
export function printedHeight(pgm: Buffer): number {
    const header = /^P5\s+(\d+)\s+(\d+)\s+255\s/.exec(pgm.subarray(0, 50).toString("latin1"));
    if (header === null) {
        throw new Error("the image of a page is not a PGM file");
    }
    const [width, height] = [Number(header[1]), Number(header[2])];
    const pixels = pgm.subarray(header[0].length);
    // the margin of 2 cm with the page number is at the bottom, and at the left of pages in landscape
    const margin = Math.ceil(Math.max(width, height) * 2 / 29.7);
    const [left, bottom] = width > height ? [margin, height] : [0, height - margin];
    const printed: number[] = [];
    for (let y = 0; y < bottom; y++) {
        if (pixels.subarray(y * width + left, (y + 1) * width).some((pixel) => pixel !== 255)) {
            printed.push(y);
        }
    }
    return printed.length === 0 ? 0 : printed.at(-1)! - printed[0]! + 1;
}

/** Words that cross the edge of the paper; LaTeX does not report them if a format positions its text itself. */
async function textOutsidePage(work: string): Promise<string[]> {
    const { code, output } = await run("pdftotext", ["-bbox", "plog.pdf", "words.html"], work);
    if (code !== 0) {
        return [`cannot read the text of the PDF: ${output.trim()}`];
    }
    // pdftotext has the words of a landscape page as one reads them, but its size as if it were upright
    const info = await run("pdfinfo", ["-f", "1", "-l", "-1", "plog.pdf"], work);
    const turned = new Set([...info.output.matchAll(/^Page\s+(\d+) rot:\s+(?:90|270)$/gm)].map((match) => Number(match[1])));
    return wordsOutside(readFileSync(join(work, "words.html"), "utf8"), turned);
}

export function wordsOutside(html: string, turned: ReadonlySet<number> = new Set()): string[] {
    const found: string[] = [];
    let page = 0;
    let width = 0;
    let height = 0;
    for (const match of html.matchAll(/<page width="([\d.]+)" height="([\d.]+)"|<word xMin="(-?[\d.]+)" yMin="(-?[\d.]+)" xMax="(-?[\d.]+)" yMax="(-?[\d.]+)">([^<]*)/g)) {
        if (match[1] !== undefined) {
            page++;
            [width, height] = turned.has(page) ? [Number(match[2]), Number(match[1])] : [Number(match[1]), Number(match[2])];
        } else if (Number(match[3]) < 0 || Number(match[4]) < 0 || Number(match[5]) > width || Number(match[6]) > height) {
            found.push(`page ${page}: the text at "${match[7]}" runs over the edge of the paper`);
        }
    }
    return found.length > 5 ? [...found.slice(0, 5), `and ${found.length - 5} more places`] : found;
}
