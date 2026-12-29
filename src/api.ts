/**
 * Gets the customer's own flights from autorouter, to try a format with them.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { createInterface } from "node:readline/promises";
import { Writable } from "node:stream";

/** A problem the customer can understand and do something about. */
export class ApiError extends Error {}

const TOKEN_FILE = ".bpack/token.json";
/** autorouter needs up to three minutes to compute a flight */
const TIMEOUT_MS = 200_000;

function apiUrl(): string {
    return (process.env["BPACK_API"] || "https://api.autorouter.aero/v1.0").replace(/\/+$/, "");
}

interface Token {
    api: string;
    token: string;
    /** Unix seconds */
    expires: number;
}

async function request(path: string, init: RequestInit = {}): Promise<Response> {
    try {
        return await fetch(apiUrl() + path, { ...init, signal: AbortSignal.timeout(TIMEOUT_MS) });
    } catch (error) {
        const { name, cause } = error as Error & { cause?: { code?: string; message?: string } };
        throw new ApiError(name === "TimeoutError" ? "autorouter did not answer in time, try again later"
            : `cannot reach ${apiUrl()} (${cause?.code ?? cause?.message ?? String(error)})`);
    }
}

async function json(response: Response): Promise<Record<string, unknown>> {
    try {
        const value: unknown = await response.json();
        return typeof value === "object" && value !== null ? value as Record<string, unknown> : {};
    } catch {
        return {};
    }
}

/** Exchanges the login for a token and keeps only the token. */
export async function login(email: string, password: string): Promise<void> {
    const response = await request("/oauth2/token", {
        method: "POST",
        body: new URLSearchParams({ grant_type: "client_credentials", client_id: email, client_secret: password }),
    });
    const answer = await json(response);
    const { access_token: token, expires_in: lifetime } = answer;
    if (!response.ok || typeof token !== "string") {
        const reason = answer["error_description"] ?? answer["error"] ?? `HTTP ${response.status}`;
        throw new ApiError(answer["error"] === "privileges"
            ? "your account cannot use the API yet. Ask for access at https://www.autorouter.aero/support, and do not try again before"
            : `autorouter refused the login: ${String(reason)}`);
    }
    const data: Token = { api: apiUrl(), token, expires: Math.floor(Date.now() / 1000) + Number(lifetime ?? 0) };
    mkdirSync(dirname(TOKEN_FILE), { recursive: true, mode: 0o700 });
    writeFileSync(TOKEN_FILE, JSON.stringify(data), { mode: 0o600 });
}

/** Asks for the login. The password is not shown, and never stored. */
export async function askLogin(): Promise<[string, string]> {
    if (!process.stdin.isTTY) {
        throw new ApiError("\"bpack login\" asks for your password, so run it yourself in a terminal");
    }
    let muted = false;
    const output = new Writable({
        write(chunk, _encoding, done) {
            if (!muted) {
                process.stdout.write(chunk);
            }
            done();
        },
    });
    const prompt = createInterface({ input: process.stdin, output, terminal: true });
    prompt.on("SIGINT", () => process.exit(130));
    try {
        const email = (await prompt.question("autorouter email: ")).trim();
        const password = prompt.question("Password: ");
        muted = true;
        const answer = await password;
        process.stdout.write("\n");
        return [email, answer];
    } finally {
        prompt.close();
    }
}

async function get(path: string): Promise<Record<string, unknown>> {
    const again = "run \"bpack login\" in a terminal";
    if (!existsSync(TOKEN_FILE)) {
        throw new ApiError(`you are not logged in, ${again}`);
    }
    const { api, token, expires } = JSON.parse(readFileSync(TOKEN_FILE, "utf8")) as Token;
    // a token must not go to another server than the one it is from
    if (api !== apiUrl() || expires <= Date.now() / 1000) {
        throw new ApiError(`your login has expired, ${again}`);
    }
    const response = await request(path, { headers: { Authorization: `Bearer ${token}` } });
    if (response.status === 401) {
        throw new ApiError(`your login has expired, ${again}`);
    }
    const answer = await json(response);
    if (!response.ok) {
        throw new ApiError(`autorouter answered: ${String(answer["error"] || `HTTP ${response.status}`)}` +
            (answer["retryable"] === true ? ", try again later" : ""));
    }
    return answer;
}

export interface OwnFlight {
    /** route ID, or number of a filed flight plan */
    id: string;
    departure: string;
    destination: string;
    callsign: string;
    /** estimated off-block time, UTC */
    eobt: string;
}

async function ownFlights(path: string, id: string, time: string): Promise<OwnFlight[]> {
    const { rows } = await get(path);
    return (Array.isArray(rows) ? rows as Record<string, unknown>[] : []).map((row) => ({
        id: String(row[id]),
        departure: String(row["departure"] ?? ""),
        destination: String(row["destination"] ?? ""),
        callsign: String(row["callsign"] ?? ""),
        eobt: `${new Date(Number(row[time]) * 1000).toISOString().slice(0, 16).replace("T", " ")}Z`,
    }));
}

/** The calculated routes with the latest departure. */
export function routes(): Promise<OwnFlight[]> {
    return ownFlights("/router/logs?sort=departuretime&order=desc&limit=20", "routeid", "departuretime");
}

/** The filed flight plans with the latest departure, also closed ones. */
export function filedFlights(): Promise<OwnFlight[]> {
    return ownFlights("/flightplan/file?sidx=eobt&order=desc&limit=20&showclosed=yes", "flightplanid", "eobt");
}

/**
 * Gets the data of a flight and writes it to flights/private/.
 * @param id route ID, or number of a filed flight plan
 * @returns the file
 */
export async function fetchFlight(id: string, name: string): Promise<string> {
    const { files } = await get(`/flightplan/${/^\d+$/.test(id) ? "file/" : ""}${encodeURIComponent(id)}/briefingdata`);
    const entry = (Array.isArray(files) ? files as { path?: unknown; content?: unknown }[] : [])
        .find((file) => file.path === "plog.lua");
    if (typeof entry?.content !== "string") {
        throw new ApiError("autorouter sent no data for this flight");
    }
    const file = join("flights/private", `${name}.lua`);
    mkdirSync(dirname(file), { recursive: true });
    const title = `-- ${id}, fetched ${new Date().toISOString().slice(0, 16).replace("T", " ")}Z\n`;
    writeFileSync(file, Buffer.concat([Buffer.from(title), Buffer.from(entry.content, "base64")]));
    return file;
}
