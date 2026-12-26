import { randomBytes } from "crypto";
import type { User } from "@prisma/client";
import { hashPassword } from "../auth.js";
import { prisma } from "../db.js";
import { HttpError } from "../http.js";

/**
 * Account deletion.
 *
 * Personal data is erased; orders, payments and payouts stay, attached to an
 * anonymous row, because the other party to each trade needs them and they are
 * accounting records.
 */
export async function deleteAccount(user: User) {
  if (user.role === "ADMIN" || user.role === "STAFF") {
    throw new HttpError(403, "Console accounts are removed by an administrator.");
  }
  const id = user.id;

  const [openOrders, activeTrips, pendingPayouts] = await Promise.all([
    prisma.order.count({
      where: {
        paidAt: { not: null },
        status: { not: "DELIVERED" },
        OR: [{ buyerId: id }, { crop: { farm: { ownerId: id } } }],
      },
    }),
    prisma.truckBooking.count({
      where: {
        driver: { userId: id },
        status: { in: ["ACCEPTED", "ARRIVED_PICKUP", "LOADED", "IN_TRANSIT"] },
      },
    }),
    prisma.payout.count({ where: { farmerId: id, state: { in: ["HELD", "RELEASED", "FAILED"] } } }),
  ]);
  if (openOrders || activeTrips || pendingPayouts) {
    throw new HttpError(
      409,
      "You still have a paid order, a trip or a payout in progress. Delete your account after it is completed.",
    );
  }

  const passwordHash = await hashPassword(randomBytes(32).toString("hex"));

  await prisma.$transaction(async (tx) => {
    const mine = { where: { userId: id } };
    await tx.pushToken.deleteMany(mine);
    await tx.notification.deleteMany(mine);
    await tx.follow.deleteMany(mine);
    await tx.savedCrop.deleteMany(mine);
    await tx.announcementRead.deleteMany(mine);
    await tx.passwordReset.deleteMany(mine);
    await tx.linkedAccount.deleteMany(mine);
    await tx.kycDocument.deleteMany({ where: { ownerId: id } });
    await tx.conversation.deleteMany({ where: { OR: [{ buyerId: id }, { farm: { ownerId: id } }] } });
    await tx.ticket.deleteMany({ where: { raisedById: id } });
    await tx.review.updateMany({ where: { authorId: id }, data: { comment: null } });
    await tx.clientReport.updateMany({ where: { userId: id }, data: { userId: null } });
    await tx.cropRequest.updateMany({
      where: { status: "PENDING", OR: [{ buyerId: id }, { crop: { farm: { ownerId: id } } }] },
      data: { status: "CANCELLED" },
    });

    const farm = await tx.farm.findUnique({ where: { ownerId: id } });
    if (farm) {
      await tx.farmAvatar.deleteMany({ where: { farmId: farm.id } });
      await tx.cropPhoto.deleteMany({ where: { crop: { farmId: farm.id } } });
      await tx.crop.updateMany({
        where: { farmId: farm.id },
        data: { listed: false, about: "", hasCustomPhoto: false },
      });
      await tx.farm.update({
        where: { id: farm.id },
        data: { name: "Closed farm", ownerName: "Deleted user", location: farm.district, hasAvatar: false },
      });
    }

    const driver = await tx.driver.findUnique({ where: { userId: id } });
    if (driver) {
      await tx.driver.update({
        where: { id: driver.id },
        data: { name: "Deleted user", online: false, verified: false },
      });
      await tx.truck.updateMany({
        where: { driverId: driver.id },
        data: { plate: "REMOVED", plateKey: null, rcNumber: null },
      });
    }

    await tx.user.update({
      where: { id },
      data: {
        // Not an email address, so it can never be signed in to or collide.
        email: `deleted-${id}`,
        passwordHash,
        name: "Deleted user",
        phone: "",
        business: null,
        district: null,
        districtKey: null,
        warehouse: null,
        warehouseAddress: null,
        market: null,
        status: "BLOCKED",
        statusReason: "This account was deleted",
        verification: "UNVERIFIED",
        rejectionReason: null,
        gstinEnc: null,
        gstinIndex: null,
        udyamEnc: null,
        udyamIndex: null,
        panEnc: null,
        farmerCardEnc: null,
        farmerCardIndex: null,
        licenceEnc: null,
        licenceIndex: null,
        idLast4: null,
        plusUntil: null,
      },
    });
  });
}
