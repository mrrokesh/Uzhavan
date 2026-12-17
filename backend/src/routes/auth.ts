import { Prisma } from "@prisma/client";
import { Router } from "express";
import { z } from "zod";
import { hashPassword, needsRehash, signToken, verifyPassword } from "../auth.js";
import { prisma } from "../db.js";
import { env } from "../env.js";
import { currentUser, publicUser } from "../session.js";
import { asyncHandler, HttpError } from "../http.js";
import { resolveDistrict } from "../data/districts.js";
import { normalisePlate } from "../lib/plate.js";
import { LIMITS, callerIp, clear, describeWait, enforce, lockoutSeconds } from "../ratelimit.js";
import { confirmSignupCode, sendSignupCode } from "../notifyEmail.js";

export const authRouter = Router();

const loginBody = z.object({
  email: z.string().trim().email().toLowerCase(),
  password: z.string().min(1),
  appRole: z.enum(["BUYER", "FARMER", "DRIVER"]).optional(),
});

const base = {
  email: z.string().trim().email().toLowerCase(),
  password: z.string().min(8, "Password must be at least 8 characters"),
  name: z.string().trim().min(2, "Enter your name"),
  phone: z.string().trim().min(8, "Enter a phone number"),
  emailCode: z.string().trim().regex(/^[0-9]{6}$/, "The email code is 6 digits"),
};

const registerBody = z.discriminatedUnion("role", [
  z.object({
    ...base,
    role: z.literal("BUYER"),
    business: z.string().trim().min(2, "Enter your business name"),
    district: z.string().trim().min(2, "Enter your district"),
    warehouse: z.string().trim().optional(),
    market: z.string().trim().optional(),
  }),
  z.object({
    ...base,
    role: z.literal("FARMER"),
    farmName: z.string().trim().min(2, "Enter your farm name"),
    district: z.string().trim().min(2, "Enter your district"),
    location: z.string().trim().min(2, "Enter your village / town"),
  }),
  z.object({
    ...base,
    role: z.literal("DRIVER"),
    truckName: z.string().trim().min(2, "Enter your vehicle model"),
    plate: z.string().trim().min(4, "Enter your number plate"),
    capacityTons: z.coerce.number().positive("Enter the load capacity"),
    body: z.enum(["Open body", "Closed body"]).default("Open body"),
    price: z.coerce.number().int().positive("Enter your standard fare"),
    ratePerKm: z.coerce.number().int().min(0).optional(),
  }),
]);

async function issue(userId: string) {
  const user = await prisma.user.findUniqueOrThrow({ where: { id: userId } });
  return { token: signToken(user.id), user: publicUser(user) };
}

authRouter.post(
  "/email/otp",
  asyncHandler(async (req, res) => {
    enforce(req, "email-otp", LIMITS.emailOtp);
    const email = z.string().trim().email().toLowerCase().parse(req.body?.email);
    enforce(req, "email-otp-target", LIMITS.emailOtpTarget, email);
    const sent = await sendSignupCode(email);
    res.json({ sent: true, expiresAt: sent.expiresAt });
  }),
);

authRouter.post(
  "/register",
  asyncHandler(async (req, res) => {
    // Signup is cheap for us and cheap to automate; cap it per address.
    enforce(req, "register", LIMITS.register);
    const body = registerBody.parse(req.body);
    const check = await confirmSignupCode(body.email, body.emailCode);
    if (!check.valid) {
      if (check.attemptsRemaining === 0) {
        throw new HttpError(429, "Too many wrong codes. Send a new one.");
      }
      throw new HttpError(400, "That code is wrong or has expired. Check the email and try again.");
    }
    const passwordHash = await hashPassword(body.password);

    try {
      const user = await prisma.$transaction(async (tx) => {
        if (body.role === "BUYER") {
          return tx.user.create({
            data: {
              email: body.email,
              passwordHash,
              role: "BUYER",
              name: body.name,
              phone: body.phone,
              avatarKey: "buyer",
              business: body.business,
              district: body.district,
              districtKey: resolveDistrict(body.district)?.name ?? null,
              warehouse: body.warehouse?.trim() || `${body.district} Warehouse`,
              warehouseAddress: `${body.district}, Tamil Nadu`,
              market: body.market?.trim() || "Koyambedu Market, Chennai",
            },
          });
        }

        if (body.role === "FARMER") {
          const created = await tx.user.create({
            data: {
              email: body.email,
              passwordHash,
              role: "FARMER",
              name: body.name,
              phone: body.phone,
              avatarKey: "arul",
              district: body.district,
              districtKey: resolveDistrict(body.district)?.name ?? null,
            },
          });
          await tx.farm.create({
            data: {
              ownerId: created.id,
              name: body.farmName,
              ownerName: body.name,
              district: body.district,
              districtKey: resolveDistrict(body.district)?.name ?? null,
              location: `${body.location}, ${body.district}`,
              avatarKey: "arul",
            },
          });
          return created;
        }

        const created = await tx.user.create({
          data: {
            email: body.email,
            passwordHash,
            role: "DRIVER",
            name: body.name,
            phone: body.phone,
            avatarKey: "selvam",
          },
        });
        const driver = await tx.driver.create({
          data: {
            userId: created.id,
            name: body.name,
            photoKey: "selvam",
            verified: false,
            online: false,
          },
        });
        const capacityKg = Math.round(body.capacityTons * 1000);
        await tx.truck.create({
          data: {
            driverId: driver.id,
            name: body.truckName,
            meta: `${body.body} · ${body.capacityTons} ton`,
            capacityTons: body.capacityTons,
            capacityKg,
            price: body.price,
            ratePerKm: body.ratePerKm ?? 0,
            body: body.body,
            plate: body.plate.toUpperCase(),
            plateKey: normalisePlate(body.plate),
            photoKey: capacityKg <= 2000 ? "miniTruck" : capacityKg >= 5000 ? "lcv" : "truck",
          },
        });
        return created;
      });

      res.status(201).json(await issue(user.id));
    } catch (err) {
      if (err instanceof Prisma.PrismaClientKnownRequestError && err.code === "P2002") {
        throw new HttpError(409, "An account with this email already exists");
      }
      throw err;
    }
  }),
);

authRouter.post(
  "/login",
  asyncHandler(async (req, res) => {
    const { email, password, appRole } = loginBody.parse(req.body);

    // Burst protection for the address, before anything touches the database.
    enforce(req, "login", LIMITS.login);

    const user = await prisma.user.findUnique({ where: { email } });

    // An account frozen by repeated failures. Checked before the password so a
    // locked account can't be probed at leisure, and always temporary.
    if (user?.lockedUntil && user.lockedUntil > new Date()) {
      const wait = Math.ceil((user.lockedUntil.getTime() - Date.now()) / 1000);
      throw new HttpError(
        429,
        `Too many failed attempts. Try again in ${describeWait(wait)}, or reset your password.`,
      );
    }

    // Same error either way, so this can't be used to discover which emails
    // are registered.
    if (!user || user.loginOwnerId || !(await verifyPassword(password, user.passwordHash))) {
      if (user) {
        const failures = user.failedLogins + 1;
        const freeze = lockoutSeconds(failures);
        await prisma.user.update({
          where: { id: user.id },
          data: {
            failedLogins: failures,
            lockedUntil: freeze > 0 ? new Date(Date.now() + freeze * 1000) : null,
          },
        });
      }
      throw new HttpError(401, "Email or password is incorrect");
    }

    if (user.status === "BLOCKED") {
      throw new HttpError(
        403,
        user.statusReason
          ? `Your account is blocked: ${user.statusReason}. Contact ${env.supportEmail} to appeal.`
          : `Your account is blocked. Contact ${env.supportEmail} to appeal.`,
      );
    }
    if (user.status === "SUSPENDED") {
      throw new HttpError(
        403,
        user.statusReason
          ? `Your account is temporarily suspended: ${user.statusReason}.`
          : "Your account is temporarily suspended. Contact support.",
      );
    }

    // Transparently upgrade hashes made with an older pepper or a lower cost
    // factor, so raising BCRYPT_ROUNDS migrates everyone without a reset.
    if (needsRehash(user.passwordHash)) {
      await prisma.user.update({
        where: { id: user.id },
        data: { passwordHash: await hashPassword(password) },
      });
    }

    // A success clears both counters. One correct password should not leave
    // someone throttled for the rest of the window.
    if (user.failedLogins > 0 || user.lockedUntil) {
      await prisma.user.update({
        where: { id: user.id },
        data: { failedLogins: 0, lockedUntil: null, lastLoginAt: new Date() },
      });
    } else {
      await prisma.user.update({ where: { id: user.id }, data: { lastLoginAt: new Date() } });
    }
    clear(`login:${callerIp(req)}`);

    // Only pre-provisioned profiles can share a login. Never send a
    // console token to a mobile client requesting a marketplace role.
    if (appRole && (user.role === "ADMIN" || user.role === "STAFF")) {
      const profile = await prisma.user.findUnique({
        where: { loginOwnerId_role: { loginOwnerId: user.id, role: appRole } },
      });
      if (!profile || profile.status !== "ACTIVE") {
        throw new HttpError(403, "This profile is unavailable.");
      }
      res.json({ token: signToken(profile.id), user: publicUser({ ...profile, email: user.email }) });
      return;
    }
    res.json({ token: signToken(user.id), user: publicUser(user) });
  }),
);

authRouter.get(
  "/me",
  asyncHandler(async (req, res) => {
    const user = await currentUser(req);
    res.json({ user: publicUser(user) });
  }),
);
