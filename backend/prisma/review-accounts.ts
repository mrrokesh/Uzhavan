import "dotenv/config";
import readline from "node:readline";
import { Writable } from "node:stream";
import { PrismaClient } from "@prisma/client";
import { hashPassword } from "../src/auth.js";

/**
 * Create (or reset) the accounts Google Play reviewers sign in with.
 *
 *   npx tsx prisma/review-accounts.ts
 *
 * The password is typed at a hidden prompt and never printed or stored in
 * plain text. Writes to whatever DATABASE_URL points at. The addresses end in
 * .invalid, so no password-reset mail can ever reach anyone.
 */
const prisma = new PrismaClient();
const API = process.env.UZHAVAN_API ?? "https://uzhavan.host.rokeshcloud.com/api";
const BUYER = "play-review-buyer@uzhavan.invalid";
const FARMER = "play-review-farmer@uzhavan.invalid";
const DRIVER = "play-review-driver@uzhavan.invalid";

function askHidden(question: string): Promise<string> {
  let muted = false;
  const output = new Writable({
    write(chunk, _enc, done) {
      if (!muted) process.stdout.write(chunk);
      done();
    },
  });
  const rl = readline.createInterface({ input: process.stdin, output, terminal: true });
  return new Promise((resolve) => {
    rl.question(question, (answer) => {
      rl.close();
      process.stdout.write("\n");
      resolve(answer);
    });
    muted = true;
  });
}

async function main() {
  if (!process.stdin.isTTY) throw new Error("Run this in your own Terminal window.");

  const password = await askHidden("Reviewer password (8+ characters, not one you use elsewhere): ");
  if (password.length < 8) throw new Error("Use at least 8 characters.");
  if ((await askHidden("Type it again: ")) !== password) throw new Error("The two didn't match.");

  const passwordHash = await hashPassword(password);
  const reset = { passwordHash, verification: "VERIFIED", status: "ACTIVE", failedLogins: 0, lockedUntil: null } as const;
  const place = { district: "Salem", districtKey: "Salem" };

  await prisma.user.upsert({
    where: { email: BUYER },
    update: reset,
    create: {
      ...reset,
      ...place,
      email: BUYER,
      role: "BUYER",
      name: "Play Reviewer",
      phone: "0000000000",
      avatarKey: "buyer",
      business: "Play Review Traders",
      warehouse: "Salem Warehouse",
      warehouseAddress: "Salem, Tamil Nadu",
      market: "Koyambedu Market, Chennai",
    },
  });

  const farmer = await prisma.user.upsert({
    where: { email: FARMER },
    update: reset,
    create: { ...reset, ...place, email: FARMER, role: "FARMER", name: "Play Reviewer", phone: "0000000000", avatarKey: "arul" },
  });
  await prisma.farm.upsert({
    where: { ownerId: farmer.id },
    update: {},
    create: { ...place, ownerId: farmer.id, name: "Play Review Farm", ownerName: "Play Reviewer", location: "Attur, Salem", avatarKey: "arul" },
  });

  const driverUser = await prisma.user.upsert({
    where: { email: DRIVER },
    update: reset,
    create: { ...reset, email: DRIVER, role: "DRIVER", name: "Play Reviewer", phone: "0000000000", avatarKey: "selvam" },
  });
  // Offline so no real buyer is offered a truck that will never turn up.
  const driver = await prisma.driver.upsert({
    where: { userId: driverUser.id },
    update: { verified: true, online: false },
    create: { userId: driverUser.id, name: "Play Reviewer", photoKey: "selvam", verified: true, online: false },
  });
  await prisma.truck.upsert({
    where: { driverId: driver.id },
    update: {},
    create: {
      driverId: driver.id,
      name: "Play Review Truck",
      meta: "Open body · 3 ton",
      capacityTons: 3,
      capacityKg: 3000,
      price: 1000,
      body: "Open body",
      plate: "TN00XX0000",
      plateKey: "TN00XX0000",
      photoKey: "truck",
    },
  });

  for (const [email, appRole] of [[BUYER, "BUYER"], [FARMER, "FARMER"], [DRIVER, "DRIVER"]]) {
    const res = await fetch(`${API}/auth/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password, appRole }),
    });
    console.log(`${res.ok ? "OK    " : "FAILED"} ${email} sign-in${res.ok ? "" : ` (HTTP ${res.status})`}`);
    if (!res.ok) process.exitCode = 1;
  }
}

main()
  .catch((err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
