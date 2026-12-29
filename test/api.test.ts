import assert from "node:assert/strict";
import { existsSync, mkdtempSync, readFileSync, rmSync, statSync } from "node:fs";
import { createServer, type IncomingMessage, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, test } from "node:test";
import { ApiError, fetchFlight, filedFlights, login, routes } from "../src/api.ts";

let server: Server;
let dir: string;
let requests: { method?: string; url?: string; authorization?: string; body: string }[];
let answer: { status: number; body: unknown };
const cwd = process.cwd();
const TOKEN = { access_token: "abc", token_type: "Bearer", expires_in: 1000 };

async function body(request: IncomingMessage): Promise<string> {
    const chunks: Buffer[] = [];
    for await (const chunk of request) {
        chunks.push(chunk as Buffer);
    }
    return Buffer.concat(chunks).toString();
}

beforeEach(async () => {
    dir = mkdtempSync(join(tmpdir(), "bpack-test-"));
    process.chdir(dir);
    requests = [];
    server = createServer((request, response) => void body(request).then((text) => {
        requests.push({ method: request.method, url: request.url, authorization: request.headers.authorization, body: text });
        response.writeHead(answer.status, { "Content-Type": "application/json" });
        response.end(answer.body === "" ? "" : JSON.stringify(answer.body));
    }));
    await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
    process.env["BPACK_API"] = `http://127.0.0.1:${(server.address() as AddressInfo).port}/v1.0/`;
});
afterEach(async () => {
    process.chdir(cwd);
    delete process.env["BPACK_API"];
    server.closeAllConnections();
    await new Promise((done) => server.close(done));
    rmSync(dir, { recursive: true, force: true });
});

function fails(promise: Promise<unknown>, message: RegExp): Promise<void> {
    return assert.rejects(promise, (error) => error instanceof ApiError && message.test(error.message));
}

test("keeps the token, not the password", async () => {
    answer = { status: 200, body: TOKEN };
    await login("pilot@example.invalid", "s&cret=ä");
    assert.equal(requests[0]?.url, "/v1.0/oauth2/token");
    assert.equal(new URLSearchParams(requests[0]?.body).get("client_secret"), "s&cret=ä");
    assert.doesNotMatch(readFileSync(".bpack/token.json", "utf8"), /cret|pilot/);
    if (process.platform !== "win32") {
        assert.equal(statSync(".bpack/token.json").mode & 0o077, 0);
    }
});

test("explains a refused login and stores nothing", async () => {
    answer = { status: 403, body: { error: "privileges", error_description: "no" } };
    await fails(login("a@example.invalid", "x"), /autorouter\.aero\/support/);
    answer = { status: 401, body: { error: "invalid_client", error_description: "The client credentials are invalid" } };
    await fails(login("a@example.invalid", "x"), /credentials are invalid/);
    assert.equal(existsSync(".bpack"), false);
});

test("gets a filed flight plan and a route, byte for byte", async () => {
    answer = { status: 200, body: TOKEN };
    await login("a@example.invalid", "x");
    const data = Buffer.from([0x61, 0xff, 0xc3, 0xa9, 0x0a]);
    answer = { status: 200, body: { files: [{ path: "later.json", content: "e30=" }, { path: "plog.lua", content: data.toString("base64") }] } };
    const file = await fetchFlight("123", "mine");
    const written = readFileSync(file);
    assert.match(written.toString("latin1"), /^-- 123, fetched \d{4}-/);
    assert.deepEqual(written.subarray(written.indexOf("\n") + 1), data);
    await fetchFlight("EDDH-EDDS-1a", "route");
    assert.deepEqual(requests.slice(1).map((request) => [request.url, request.authorization]), [
        ["/v1.0/flightplan/file/123/briefingdata", "Bearer abc"],
        ["/v1.0/flightplan/EDDH-EDDS-1a/briefingdata", "Bearer abc"],
    ]);
});

test("lists the filed flights", async () => {
    answer = { status: 200, body: TOKEN };
    await login("a@example.invalid", "x");
    answer = { status: 200, body: { total: 1, rows: [{ flightplanid: 7, departure: "EDDH", destination: "EDDS", callsign: "DETSB", eobt: 1804079700 }] } };
    assert.deepEqual(await filedFlights(), [{ id: "7", departure: "EDDH", destination: "EDDS", callsign: "DETSB", eobt: "2027-03-03 13:15Z" }]);
});

test("lists the routes", async () => {
    answer = { status: 200, body: TOKEN };
    await login("a@example.invalid", "x");
    answer = { status: 200, body: { total: 1, rows: [{ routeid: "EDDH-EDDS-1a", departure: "EDDH", destination: "EDDS", callsign: "DETSB", departuretime: 1804079700 }] } };
    assert.deepEqual(await routes(), [{ id: "EDDH-EDDS-1a", departure: "EDDH", destination: "EDDS", callsign: "DETSB", eobt: "2027-03-03 13:15Z" }]);
    assert.equal(requests[1]?.url, "/v1.0/router/logs?sort=departuretime&order=desc&limit=20");
});

test("asks for a new login when there is none, it expired, or is for another server", async () => {
    await fails(filedFlights(), /not logged in/);
    answer = { status: 200, body: { ...TOKEN, expires_in: 0 } };
    await login("a@example.invalid", "x");
    await fails(filedFlights(), /expired/);
    answer = { status: 200, body: TOKEN };
    await login("a@example.invalid", "x");
    answer = { status: 401, body: "" };
    await fails(filedFlights(), /expired/);
    process.env["BPACK_API"] = "http://127.0.0.1:1";
    const before = requests.length;
    await fails(filedFlights(), /expired/);
    assert.equal(requests.length, before);
});

test("passes on what autorouter answers", async () => {
    answer = { status: 200, body: TOKEN };
    await login("a@example.invalid", "x");
    answer = { status: 404, body: { error: "Flight not found", retryable: false } };
    await fails(fetchFlight("1", "x"), /Flight not found$/);
    answer = { status: 504, body: { error: "too slow", retryable: true } };
    await fails(fetchFlight("1", "x"), /too slow, try again later/);
    answer = { status: 500, body: "" };
    await fails(fetchFlight("1", "x"), /HTTP 500/);
    answer = { status: 200, body: { files: [] } };
    await fails(fetchFlight("1", "x"), /no data/);
    assert.equal(existsSync("flights"), false);
});
