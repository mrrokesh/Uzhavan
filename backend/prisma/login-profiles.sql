-- Apply once before deploying the multi-profile login handler.
ALTER TABLE "User" ADD COLUMN "loginOwnerId" TEXT,
  ADD CONSTRAINT "User_loginOwnerId_fkey" FOREIGN KEY ("loginOwnerId")
  REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
  ADD CONSTRAINT "User_marketplace_profiles_only" CHECK (
    "loginOwnerId" IS NULL OR
    (role IN ('BUYER','FARMER','DRIVER') AND "loginOwnerId" <> id AND position('@' in email) = 0)
  );
CREATE UNIQUE INDEX "User_loginOwnerId_role_key" ON "User"("loginOwnerId", role);
