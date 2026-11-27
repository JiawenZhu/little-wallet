import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, mkdir, copyFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createSplitServer } from "../server/index.js";

const repo = decodeURIComponent(new URL("../", import.meta.url).pathname);

async function startTestServer(env = {}) {
  const root = await mkdtemp(join(tmpdir(), "lw-web-"));
  await mkdir(join(root, "data"));
  await mkdir(join(root, "web"));
  await copyFile(join(repo, "data/demo.json"), join(root, "data/demo.json"));
  let lastOrder = null;
  const paypalRequest = async (method, path, body) => {
    if (path === "/v2/checkout/orders") { lastOrder = body; return { id: "WEB-ORDER-1" }; }
    throw new Error("unexpected " + path);
  };
  const server = await createSplitServer({ root, paypalRequest, env: { PAYPAL_CLIENT_ID: "cid", ...env }, log: () => {} });
  await new Promise(ok => server.listen(0, "127.0.0.1", ok));
  const base = "http://127.0.0.1:" + server.address().port;
  const call = (path, body, headers = {}) => fetch(base + path, {
    method: body !== undefined ? "POST" : "GET",
    headers: { ...(body !== undefined ? { "Content-Type": "application/json" } : {}), ...headers },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  return {
    root, server, base, call, getLastOrder: () => lastOrder,
    async close() {
      server.closeAllConnections?.();
      await new Promise(ok => server.close(ok));
      await rm(root, { recursive: true, force: true });
    },
  };
}

test("web demo splitter mints real PayPal links, tracks Opened -> Paid, and guards live mode & bounds", async () => {
  const ctx = await startTestServer({ SPLIT_APP_KEY: "secret-ios-key", PAYPAL_ENV: "sandbox" });
  try {
    // Public web demo endpoint works without SPLIT_APP_KEY in Sandbox, while /api/splits stays protected.
    assert.equal((await ctx.call("/api/splits", { id: "x" })).status, 401);

    const payload = {
      title: "Sushi Night",
      paidWith: "Apple Pay",
      organizer: { id: "p1", venmo: "@jiawen-z" },
      people: {
        p1: { name: "Jiawen", color: "#5E8B4A" },
        p2: { name: "Sam", color: "#E08A4F" },
        p3: { name: "Mia", color: "#C9637A" },
      },
      lines: [
        { id: "i1", name: "Edamame", price: "10.00", people: ["p1", "p2", "p3"], emoji: "🥟" },
        { id: "i2", name: "Salmon roll", price: "20.00", people: ["p2", "p3"], emoji: "🍣" },
      ],
      extras: "3.00",
    };

    // Cross-origin POST is rejected.
    assert.equal((await ctx.call("/api/demo/splits", payload, { Origin: "https://evil.example" })).status, 403);

    const createdRes = await ctx.call("/api/demo/splits", payload);
    assert.equal(createdRes.status, 200);
    const view = await createdRes.json();
    assert.match(view.id, /^web-/);
    assert.equal(view.total, "33.00");
    assert.equal(view.organizer.name, "Jiawen");
    assert.equal(view.shares.p1, undefined);
    assert.equal(view.shares.p2.status, "sent");
    assert.equal(view.shares.p3.status, "sent");

    // Exact cent check: organizer + Sam + Mia == $33.00.
    const sumCents = Math.round(Number(view.organizer.total) * 100)
      + Math.round(Number(view.shares.p2.total) * 100)
      + Math.round(Number(view.shares.p3.total) * 100);
    assert.equal(sumCents, 3300);

    // Opening Sam's share flips status from sent -> opened and serves Little Wallet branding.
    const samToken = view.shares.p2.token;
    const samPage = await (await ctx.call(`/api/shares/${samToken}`)).json();
    assert.equal(samPage.app.name, "Little Wallet");
    assert.equal(samPage.title, "Sushi Night");
    assert.equal(samPage.total, view.shares.p2.total);

    const afterOpen = await (await ctx.call(`/api/splits/${view.id}`)).json();
    assert.equal(afterOpen.shares.p2.status, "opened");
    assert.equal(afterOpen.shares.p3.status, "sent");

    // Creating a real PayPal Orders v2 order on the web-created share uses exact server amount.
    const orderRes = await ctx.call(`/api/shares/${samToken}/order`, {});
    assert.equal(orderRes.status, 200);
    assert.equal(ctx.getLastOrder().purchase_units[0].amount.value, view.shares.p2.total);
    assert.equal(ctx.getLastOrder().purchase_units[0].soft_descriptor, "LITTLE WALLET");

    // Simulating payment works on web-* splits and updates organizer status to paid.
    const simRes = await ctx.call(`/api/demo/shares/${samToken}/simulate-paid`, { via: "Venmo" });
    assert.equal(simRes.status, 200);
    const afterPay = await (await ctx.call(`/api/splits/${view.id}`)).json();
    assert.equal(afterPay.shares.p2.status, "paid");
    assert.equal(afterPay.shares.p2.paidVia, "Venmo");

    // Pre-seeded demo split cannot be tampered with via simulate-paid.
    assert.equal((await ctx.call("/api/demo/shares/demo-sam/simulate-paid", { via: "Venmo" })).status, 403);

    // Bounds enforcement (>8 people or >$1000 item rejected).
    assert.equal((await ctx.call("/api/demo/splits", { ...payload, lines: [{ name: "Car", price: "2500.00", people: ["p2"] }] })).status, 400);
    const tooManyPeople = Object.fromEntries(Array.from({ length: 9 }, (_, i) => [`u${i}`, { name: `U${i}` }]));
    assert.equal((await ctx.call("/api/demo/splits", { ...payload, organizer: { id: "u0" }, people: tooManyPeople })).status, 400);
  } finally {
    await ctx.close();
  }
});

test("web demo endpoints return 404 when PAYPAL_ENV=live", async () => {
  const ctx = await startTestServer({ PAYPAL_ENV: "live" });
  try {
    assert.equal((await ctx.call("/api/demo/splits", {})).status, 404);
    assert.equal((await ctx.call("/api/demo/shares/demo-sam/simulate-paid", {})).status, 404);
  } finally {
    await ctx.close();
  }
});
