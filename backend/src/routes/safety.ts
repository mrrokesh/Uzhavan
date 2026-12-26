import { Router } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { audit } from "../audit.js";
import { requirePermission } from "../permissions.js";
import { currentUser } from "../session.js";
import { asyncHandler, HttpError } from "../http.js";

export const safetyRouter = Router();
export const reportsAdminRouter = Router();

/** Names the other person by something on screen, never by a user id. */
const subject = z.object({
  cropId: z.string().min(1).optional(),
  farmId: z.string().min(1).optional(),
  conversationId: z.string().min(1).optional(),
});

async function resolveSubject(body: z.infer<typeof subject>, userId: string) {
  if (body.conversationId) {
    const convo = await prisma.conversation.findUnique({
      where: { id: body.conversationId },
      include: {
        farm: { select: { ownerId: true, name: true } },
        buyer: { select: { name: true } },
        messages: { orderBy: { createdAt: "desc" }, take: 10 },
      },
    });
    const isBuyer = convo?.buyerId === userId;
    if (!convo || (!isBuyer && convo.farm.ownerId !== userId)) {
      throw new HttpError(404, "Conversation not found");
    }
    const targetId = isBuyer ? convo.farm.ownerId : convo.buyerId;
    const lines = convo.messages
      .reverse()
      .map((m) => `${m.senderId === userId ? "Reporter" : "Reported"}: ${m.body ?? ""}`);
    return { targetId, context: [`Chat with ${isBuyer ? convo.farm.name : convo.buyer.name}`, ...lines].join("\n") };
  }
  if (body.cropId) {
    const crop = await prisma.crop.findUnique({
      where: { id: body.cropId },
      include: { farm: { select: { ownerId: true, name: true } } },
    });
    if (!crop) throw new HttpError(404, "Crop not found");
    return { targetId: crop.farm.ownerId, context: `Listing "${crop.title}" by ${crop.farm.name}` };
  }
  if (body.farmId) {
    const farm = await prisma.farm.findUnique({ where: { id: body.farmId } });
    if (!farm) throw new HttpError(404, "Farm not found");
    return { targetId: farm.ownerId, context: `Farm ${farm.name}` };
  }
  throw new HttpError(400, "Nothing to report");
}

const reportBody = subject.extend({
  reason: z.enum(["SPAM", "FRAUD", "ABUSE", "INAPPROPRIATE", "OTHER"]),
  details: z.string().trim().max(1000).optional(),
});

safetyRouter.post(
  "/reports",
  asyncHandler(async (req, res) => {
    const user = await currentUser(req);
    const { reason, details, ...about } = reportBody.parse(req.body);
    const { targetId, context } = await resolveSubject(about, user.id);
    if (targetId === user.id) throw new HttpError(400, "You can\u2019t report yourself");

    const open = await prisma.report.count({ where: { reporterId: user.id, status: "OPEN" } });
    if (open >= 20) throw new HttpError(429, "You have too many open reports. We\u2019re on it.");

    await prisma.report.create({ data: { reporterId: user.id, targetId, context, reason, details } });
    res.status(201).json({ reported: true });
  }),
);

safetyRouter.get(
  "/blocks",
  asyncHandler(async (req, res) => {
    const user = await currentUser(req);
    const rows = await prisma.block.findMany({
      where: { blockerId: user.id },
      include: { blocked: { select: { name: true, business: true, farm: { select: { name: true } } } } },
      orderBy: { createdAt: "desc" },
    });
    res.json(
      rows.map((r) => ({ id: r.blockedId, name: r.blocked.farm?.name ?? r.blocked.business ?? r.blocked.name })),
    );
  }),
);

safetyRouter.post(
  "/blocks",
  asyncHandler(async (req, res) => {
    const user = await currentUser(req);
    const { targetId } = await resolveSubject(subject.parse(req.body), user.id);
    if (targetId === user.id) throw new HttpError(400, "You can\u2019t block yourself");
    const key = { blockerId: user.id, blockedId: targetId };
    await prisma.block.upsert({ where: { blockerId_blockedId: key }, create: key, update: {} });
    res.status(201).json({ blocked: true });
  }),
);

safetyRouter.delete(
  "/blocks/:userId",
  asyncHandler(async (req, res) => {
    const user = await currentUser(req);
    await prisma.block.deleteMany({ where: { blockerId: user.id, blockedId: String(req.params.userId) } });
    res.json({ blocked: false });
  }),
);

const person = { select: { id: true, name: true, email: true, role: true, status: true } } as const;

reportsAdminRouter.get(
  "/reports",
  asyncHandler(async (req, res) => {
    await requirePermission(req, "USERS_MODERATE");
    const rows = await prisma.report.findMany({
      include: { reporter: person, target: person },
      // OPEN sorts first: it is the first value of the enum.
      orderBy: [{ status: "asc" }, { createdAt: "desc" }],
      take: 200,
    });
    res.json(rows);
  }),
);

reportsAdminRouter.post(
  "/reports/:id",
  asyncHandler(async (req, res) => {
    const staff = await requirePermission(req, "USERS_MODERATE");
    const { status } = z.object({ status: z.enum(["ACTIONED", "DISMISSED"]) }).parse(req.body);
    const id = String(req.params.id);
    const { count } = await prisma.report.updateMany({
      where: { id, status: "OPEN" },
      data: { status, resolvedAt: new Date() },
    });
    if (!count) throw new HttpError(409, "This report is already closed");
    await audit({
      actorId: staff.id,
      action: `REPORT_${status}`,
      targetType: "Report",
      targetId: id,
      summary: `Marked a report ${status.toLowerCase()}`,
    });
    res.json({ status });
  }),
);
