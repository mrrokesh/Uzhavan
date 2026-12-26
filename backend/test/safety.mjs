// Reporting and blocking, against a running API.
const BASE = process.env.UZHAVAN_API ?? "http://127.0.0.1:4000/api";

let pass = 0;
let fail = 0;
const ok = (name, cond, extra = "") => {
  if (cond) {
    pass++;
    console.log(`  ok   ${name}`);
  } else {
    fail++;
    console.log(`  FAIL ${name}${extra ? ` — ${extra}` : ""}`);
  }
};

async function withRetry(fn, tries = 4) {
  let last;
  for (let i = 0; i < tries; i += 1) {
    last = await fn();
    if (last.status !== 503) return last;
    await new Promise((r) => setTimeout(r, 250 * (i + 1)));
  }
  return last;
}

async function callOnce(path, { method = "GET", token, body } = {}) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      "Content-Type": "application/json",
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let data = null;
  try {
    data = text ? JSON.parse(text) : null;
  } catch {
    data = text;
  }
  return { status: res.status, data };
}

const call = (path, options) => withRetry(() => callOnce(path, options));

const login = async (email, password = "uzhavan123") => {
  const r = await call("/auth/login", { method: "POST", body: { email, password } });
  if (r.status !== 200) throw new Error(`login ${email}: ${r.status}`);
  return r.data.token;
};

const run = async () => {
  const { PrismaClient } = await import("@prisma/client");
  const prisma = new PrismaClient();

  const buyer = await login("karthik@uzhavan.app");
  const farmer = await login("arul@uzhavan.app");
  const stranger = await login("muthu@uzhavan.app");
  const admin = await login("admin@uzhavan.app");

  const farmId = (await call("/farmer/summary", { token: farmer })).data.farm.id;
  const crops = async () => (await call(`/crops?farmId=${farmId}`, { token: buyer })).data.crops;
  const before = await crops();
  const cropId = before[0]?.id;
  ok("the farm has a listing to start with", !!cropId);

  const convo = (await call("/conversations", { method: "POST", token: buyer, body: { farmId } })).data.id;
  const say = (token) => call(`/conversations/${convo}/messages`, { method: "POST", token, body: { body: "hello" } });
  await say(farmer);
  const list = async (token) => (await call("/conversations", { token })).data.map((c) => c.id);

  console.log("Reporting");
  const report = (token, body) => call("/reports", { method: "POST", token, body });
  ok("signing in is required", (await report(undefined, { cropId, reason: "SPAM" })).status === 401);
  ok("a listing can be reported", (await report(buyer, { cropId, reason: "FRAUD" })).status === 201);
  ok("a chat can be reported", (await report(farmer, { conversationId: convo, reason: "ABUSE", details: "rude" })).status === 201);
  ok("an outsider can't report the chat", (await report(stranger, { conversationId: convo, reason: "ABUSE" })).status === 404);
  ok("you can't report yourself", (await report(farmer, { cropId, reason: "SPAM" })).status === 400);
  ok("a made-up reason is rejected", (await report(buyer, { cropId, reason: "NOPE" })).status === 400);

  ok("a buyer can't read reports", (await call("/admin/reports", { token: buyer })).status === 403);
  const rows = (await call("/admin/reports", { token: admin })).data;
  const chatReport = rows.find((r) => r.reason === "ABUSE" && r.status === "OPEN");
  ok("staff see the reported messages", chatReport?.context.includes("hello"), chatReport?.context);
  const close = () => call(`/admin/reports/${chatReport.id}`, { method: "POST", token: admin, body: { status: "DISMISSED" } });
  ok("staff can close a report", (await close()).status === 200);
  ok("but only once", (await close()).status === 409);

  console.log("\nBlocking");
  ok("a buyer can block from a listing", (await call("/blocks", { method: "POST", token: buyer, body: { cropId } })).status === 201);
  ok("blocking twice is harmless", (await call("/blocks", { method: "POST", token: buyer, body: { farmId } })).status === 201);
  ok("their listings disappear", (await crops()).length === 0);
  ok("the chat leaves the buyer's list", !(await list(buyer)).includes(convo));
  ok("and the farmer's", !(await list(farmer)).includes(convo));
  ok("the buyer can't send", (await say(buyer)).status === 403);
  ok("the farmer can't send", (await say(farmer)).status === 403);
  ok("nor restart the chat", (await call("/conversations", { method: "POST", token: buyer, body: { farmId } })).status === 403);
  ok("the demand board still loads", (await call("/farmer/demand", { token: farmer })).status === 200);

  const blocked = (await call("/blocks", { token: buyer })).data;
  ok("the block is listed with a name", blocked.length === 1 && !!blocked[0].name, JSON.stringify(blocked));
  await call(`/blocks/${blocked[0].id}`, { method: "DELETE", token: farmer });
  ok("the blocked person can't lift it", (await say(farmer)).status === 403);
  await call(`/blocks/${blocked[0].id}`, { method: "DELETE", token: buyer });
  ok("unblocking restores listings", (await crops()).length === before.length);
  ok("and messaging", (await say(buyer)).status === 201);

  await prisma.report.deleteMany({});
  await prisma.conversation.deleteMany({ where: { id: convo } });
  await prisma.$disconnect();
  console.log(`\n${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
};

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
