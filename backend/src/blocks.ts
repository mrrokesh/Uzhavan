import { prisma } from "./db.js";
import { HttpError } from "./http.js";

/** Everyone this user has blocked, or been blocked by. */
export async function blockedIds(userId: string): Promise<string[]> {
  const rows = await prisma.block.findMany({
    where: { OR: [{ blockerId: userId }, { blockedId: userId }] },
  });
  return rows.map((r) => (r.blockerId === userId ? r.blockedId : r.blockerId));
}

/** Stops contact between two people when either has blocked the other. */
export async function assertNotBlocked(a: string, b: string) {
  if ((await blockedIds(a)).includes(b)) {
    throw new HttpError(403, "You can\u2019t message this person");
  }
}
