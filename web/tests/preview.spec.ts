import { expect, test } from "@playwright/test";
import { NextRequest } from "next/server";
import { proxy } from "../preview/proxy";

const origin = "https://preview.example";
const password = "test-fixture";
const key = "__Host-slab-preview";
const previous = process.env.SLAB_PREVIEW_PASSWORD;

test.beforeEach(() => { process.env.SLAB_PREVIEW_PASSWORD = password; });
test.afterEach(() => {
  if (previous === undefined) delete process.env.SLAB_PREVIEW_PASSWORD;
  else process.env.SLAB_PREVIEW_PASSWORD = previous;
});

function login(input: string, path = "/") {
  return proxy(new NextRequest(origin + path, { method: "POST", body: new URLSearchParams({ password: input }) }));
}

function visit(path: string, value = "") {
  return proxy(new NextRequest(origin + path, { headers: { cookie: `${key}=${value}` } }));
}

test("missing password leaves the preview closed", async () => {
  delete process.env.SLAB_PREVIEW_PASSWORD;
  expect((await visit("/")).status).toBe(503);
  expect((await login("")).status).toBe(503);
});

test("login redirects to an absolute same-origin URL and preserves support links", async () => {
  for (const path of ["/", "/support/", "/privacy/"]) {
    const response = await login(password, path);
    expect(response.status).toBe(303);
    expect(response.headers.get("location")).toBe(origin + path);
  }
  expect((await login(password, "/?next=https://elsewhere.example")).headers.get("location")).toBe(origin + "/");
});

test("pages, metadata and scripts require a valid ticket", async () => {
  for (const path of ["/", "/support/", "/privacy/", "/?_rsc=1", "/social.png", "/sitemap.xml", "/_next/static/chunks/app.js"]) {
    const response = await visit(path);
    expect(response.status).toBe(401);
    expect(response.headers.get("cache-control")).toContain("no-store");
    expect(response.headers.get("x-robots-tag")).toContain("noindex");
    expect(await response.text()).not.toContain(password);
  }
});

test("wrong passwords stay on the gate and never set a cookie", async () => {
  const response = await login("wrong");
  expect(response.status).toBe(401);
  expect(response.cookies.getAll()).toHaveLength(0);
  expect(await response.text()).toContain("Incorrect password");
});

test("tickets expire in one day and stop working after tampering or password rotation", async () => {
  const ticket = (await login(password)).cookies.get(key);
  expect(ticket).toMatchObject({ secure: true, httpOnly: true, sameSite: "lax", path: "/", maxAge: 86400 });
  if (!ticket) throw new Error("Missing preview cookie");
  expect(ticket.value).not.toContain(password);
  expect((await visit("/", ticket.value)).headers.get("x-middleware-next")).toBe("1");
  expect((await visit("/", ticket.value + "x")).status).toBe(401);
  process.env.SLAB_PREVIEW_PASSWORD = "rotated";
  expect((await visit("/", ticket.value)).status).toBe(401);
});
