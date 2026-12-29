import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { chmodSync, copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { delimiter, join } from "node:path";
import { after, before, beforeEach, test } from "node:test";
import { containerVersion, versionFile } from "../tools/container-version.ts";

/*
 * The start scripts bpack and bpack.cmd with a program in place of Docker that only writes down how it was called. So
 * this also runs where no container can be started, like GitHub's computers with Windows and macOS.
 */

const windows = process.platform === "win32";
const root = join(import.meta.dirname, "..");
const image = `localhost/bpack:${readFileSync(versionFile, "utf8").trim()}`;
let work: string;
let repository: string;

const SHELL = `#!/bin/sh
echo "$@" >> "$FAKE/calls"
case "$1" in
    --version) echo "Docker version 29.0.0" ;;
    image) test -f "$FAKE/image" ;;
    build) test ! -f "$FAKE/broken" && touch "$FAKE/image" ;;
    run) exit 7 ;;
esac
`;
const CSHARP = `using System; using System.IO;
public static class Fake { public static int Main(string[] args) {
    string dir = Environment.GetEnvironmentVariable("FAKE");
    File.AppendAllText(Path.Combine(dir, "calls"), string.Join(" ", args) + "\\n");
    string image = Path.Combine(dir, "image");
    if (args[0] == "image") return File.Exists(image) ? 0 : 1;
    if (args[0] == "build") { if (File.Exists(Path.Combine(dir, "broken"))) return 1; File.WriteAllText(image, ""); }
    return args[0] == "run" ? 7 : 0;
} }`;

before(() => {
    work = mkdtempSync(join(tmpdir(), "bpack-start-"));
    // a name as Windows gives it to a second download
    repository = join(work, "my bpack (1)");
    mkdirSync(repository);
    for (const name of ["bpack", "bpack.cmd"]) {
        copyFileSync(join(root, name), join(repository, name));
    }
    cpSync(join(root, "container"), join(repository, "container"), { recursive: true });
    mkdirSync(join(work, "bin"));
    if (windows) {
        writeFileSync(join(work, "fake.cs"), CSHARP);
        execFileSync("powershell.exe", ["-NoProfile", "-Command",
            `Add-Type -TypeDefinition (Get-Content -Raw '${join(work, "fake.cs")}') -OutputType ConsoleApplication -OutputAssembly '${join(work, "bin", "docker.exe")}'`]);
    } else {
        writeFileSync(join(work, "bin/docker"), SHELL);
        chmodSync(join(work, "bin/docker"), 0o755);
    }
});
after(() => rmSync(work, { recursive: true, force: true }));
beforeEach(() => {
    for (const name of ["calls", "image", "broken"]) {
        rmSync(join(work, name), { force: true });
    }
});

function start(args: string[], more: Record<string, string> = {}): { status: number | null; stdout: string; stderr: string; calls: string[] } {
    const env: Record<string, string | undefined> = { ...process.env, FAKE: work, ...more };
    const path = Object.keys(env).find((name) => name.toUpperCase() === "PATH") ?? "PATH";
    env[path] = join(work, "bin") + delimiter + env[path];
    if (!("BPACK_IMAGE" in more)) {
        delete env["BPACK_IMAGE"];
    }
    delete env["BPACK_ENGINE"];
    const result = windows
        ? spawnSync("cmd.exe", ["/d", "/s", "/c", `""${join(repository, "bpack.cmd")}" ${args.join(" ")}"`], { env, encoding: "utf8", windowsVerbatimArguments: true })
        : spawnSync(join(repository, "bpack"), args, { env, encoding: "utf8" });
    const calls = existsSync(join(work, "calls")) ? readFileSync(join(work, "calls"), "utf8").trim().split("\n") : [];
    return { ...result, calls: calls.filter((call) => !/^(info|--version)/.test(call)) };
}

test("container/version fits the files the container is made from", () => {
    assert.equal(readFileSync(versionFile, "utf8").trim(), containerVersion(), "run: node tools/container-version.ts");
});

test("builds the container at the first start only", () => {
    const first = start(["check", "my-format"]);
    assert.equal(first.status, 7, first.stderr); // the exit status of the container
    assert.equal(first.stdout, "");
    assert.match(first.stderr, /Preparing the container/);
    assert.equal(first.calls.length, 3, first.calls.join("\n"));
    assert.equal(first.calls[0], `image inspect ${image}`);
    assert.ok(first.calls[1]!.startsWith(`build --tag ${image} --file `), first.calls[1]);
    assert.ok(first.calls[1]!.endsWith("my bpack (1)"), first.calls[1]);
    assert.match(first.calls[2]!, /^run --rm --network=none .*my bpack \(1\):\/work localhost\/bpack:\w+ check my-format$/);

    const second = start(["routes"]);
    assert.equal(second.stderr, "");
    assert.equal(second.calls.length, 5, second.calls.join("\n"));
    assert.doesNotMatch(second.calls[4]!, /--network=none/);
});

test("explains it if the container cannot be built", () => {
    writeFileSync(join(work, "broken"), "");
    const { status, stderr, calls } = start(["list"]);
    assert.equal(status, 69);
    assert.match(stderr, /could not be prepared/);
    assert.equal(calls.length, 2);
});

test("takes the container in BPACK_IMAGE without a build", () => {
    const { status, calls } = start(["list"], { BPACK_IMAGE: "example/own:1" });
    assert.equal(status, 7);
    assert.equal(calls.length, 1);
    assert.match(calls[0]!, /example\/own:1 list$/);
});
