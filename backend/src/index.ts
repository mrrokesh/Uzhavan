import compression from "compression";
import cors from "cors";
import express from "express";
import fs from "fs";
import morgan from "morgan";
import path from "path";
import { fileURLToPath } from "url";
import { env } from "./env.js";
import { prisma } from "./db.js";
import { errorHandler, notFound } from "./http.js";
import { startTicketSweeper } from "./tickets/assignment.js";
import { startPayoutSweeper } from "./payouts.js";
import { payoutsRouter, adminPayoutsRouter } from "./routes/payouts.js";
import { authRouter } from "./routes/auth.js";
import { errorsRouter } from "./routes/errors.js";
import { passwordRouter } from "./routes/password.js";
import { reviewsRouter } from "./routes/reviews.js";
import { chatRouter } from "./routes/chat.js";
import { reportsAdminRouter, safetyRouter } from "./routes/safety.js";
import { assistantRouter } from "./routes/assistant.js";
import { notificationsRouter } from "./routes/notifications.js";
import { meRouter } from "./routes/me.js";
import { legalRouter } from "./routes/legal.js";
import { verificationRouter } from "./routes/verification.js";
import { moderationRouter } from "./routes/moderation.js";
import { adminRouter } from "./routes/admin.js";
import { ticketsRouter } from "./routes/tickets.js";
import { appRouter } from "./routes/app.js";
import { announcementsRouter, adminAnnouncementsRouter } from "./routes/announcements.js";
import { paymentsRouter, webhookRouter, gatewayRouter, registerGatewayRoutes } from "./routes/payments.js";
import { requireAdmin } from "./session.js";
import { encrypt } from "./crypto.js";
import { modeForKey } from "./payments/razorpay.js";
import { cropsRouter } from "./routes/crops.js";
import { farmsRouter } from "./routes/farms.js";
import { farmerRouter } from "./routes/farmer.js";
import { driverRouter } from "./routes/driver.js";
import { trucksRouter } from "./routes/trucks.js";
import { requestsRouter } from "./routes/requests.js";
import { ordersRouter } from "./routes/orders.js";
import { bookingsRouter } from "./routes/bookings.js";

const app = express();

app.use(compression());
app.use(
  cors({
    origin: env.corsOrigin === "*" ? true : env.corsOrigin.split(",").map((s) => s.trim()),
  }),
);
// Razorpay signs the exact bytes it sends, so the webhook has to see them
// before any JSON parser rewrites the body.
app.use("/api/webhooks", webhookRouter);

// KYC documents arrive base64-encoded in the JSON body, which inflates them by
// ~4/3. Allow headroom over MAX_UPLOAD_MB so a file at the limit still fits.
app.use(express.json({ limit: `${Math.ceil((env.maxUploadBytes / 1024 / 1024) * 4 * 1.4)}mb` }));
app.use(morgan("dev"));

app.get("/api/health", async (_req, res) => {
  try {
    await prisma.$queryRaw`SELECT 1`;
    res.json({ ok: true, db: "up" });
  } catch {
    res.status(503).json({ ok: false, db: "down" });
  }
});

// The admin console is built into backend/admin and served from this same host.
// Compiled output lives in dist/, so the folder is one level up from this file
// both in src/ (dev) and dist/ (production).
const adminDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../admin");
const adminIndex = path.join(adminDir, "index.html");
const adminReady = fs.existsSync(adminIndex);

app.use(legalRouter);
app.use(express.static(adminDir, { index: false, maxAge: "1h" }));

// Health checks call GET / without asking for HTML. A browser gets the console.
app.get("/", (req, res) => {
  if (adminReady && (req.get("accept") ?? "").includes("text/html")) {
    res.sendFile(adminIndex);
    return;
  }
  res.json({ ok: true, service: "Uzhavan API" });
});

app.get("/favicon.ico", (_req, res) => {
  res.status(204).end();
});

app.use("/api/errors", errorsRouter);
app.use("/api/auth", authRouter);
app.use("/api/auth/password", passwordRouter);
app.use("/api/me", meRouter);
app.use("/api/verification", verificationRouter);
app.use("/api/app", appRouter);
app.use("/api/tickets", ticketsRouter);
app.use("/api/announcements", announcementsRouter);
app.use("/api/payments", paymentsRouter);
app.use("/api/payouts", payoutsRouter);
app.use("/api", reviewsRouter);
app.use("/api", chatRouter);
app.use("/api", safetyRouter);
app.use("/api/assistant", assistantRouter);
app.use("/api/notifications", notificationsRouter);
app.use("/api/admin", adminPayoutsRouter);
app.use("/api/admin/announcements", adminAnnouncementsRouter);
app.use("/api/admin", gatewayRouter);
app.use("/api/admin", moderationRouter);
app.use("/api/admin", reportsAdminRouter);
app.use("/api/admin", adminRouter);
app.use("/api/crops", cropsRouter);
app.use("/api/farms", farmsRouter);
app.use("/api/farmer", farmerRouter);
app.use("/api/driver", driverRouter);
app.use("/api/trucks", trucksRouter);
app.use("/api/requests", requestsRouter);
app.use("/api/orders", ordersRouter);
app.use("/api/bookings", bookingsRouter);

// Console routes such as /verification are handled by the browser app.
app.use((req, res, next) => {
  if (req.method !== "GET" && req.method !== "HEAD") return next();
  if (req.path.startsWith("/api")) return next();
  if (!adminReady || !(req.get("accept") ?? "").includes("text/html")) return next();
  res.sendFile(adminIndex);
});

app.use(notFound);
app.use(errorHandler);

registerGatewayRoutes(gatewayRouter, { requireAdmin, encrypt, modeForKey });

const server = app.listen(env.port, () => {
  console.log(`Uzhavan API listening on http://localhost:${env.port}`);
});

// Force-assigns tickets left unattended past TICKET_ESCALATION_HOURS.
const sweeper = startTicketSweeper();
// Farmers waiting on money must not depend on an admin opening the console.
const payoutSweeper = startPayoutSweeper();

/**
 * A backstop, not a licence to ignore errors.
 *
 * Node terminates the process on an unhandled rejection, which is right for a
 * script and wrong for a server: a background chore that trips over a dropped
 * connection should not take every in-flight request down with it. Anything
 * landing here is a bug worth fixing at its source — hence the loud log.
 */
process.on("unhandledRejection", (reason) => {
  console.error("Unhandled promise rejection:", reason instanceof Error ? reason.stack : reason);
});

async function shutdown() {
  clearInterval(sweeper);
  clearInterval(payoutSweeper);
  server.close();
  await prisma.$disconnect();
  process.exit(0);
}
process.on("SIGINT", shutdown);
process.on("SIGTERM", shutdown);
