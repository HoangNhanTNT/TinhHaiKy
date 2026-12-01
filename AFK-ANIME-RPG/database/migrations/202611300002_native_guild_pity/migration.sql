CREATE TABLE "NativeGuildJourney" (
  "id" CHAR(32) PRIMARY KEY,
  "pity" INTEGER NOT NULL DEFAULT 0
);
ALTER TABLE "NativeGuildRoll" ADD COLUMN "profileId" CHAR(32) REFERENCES "NativeGuildJourney"("id");
CREATE INDEX "NativeGuildRoll_profileId_idx" ON "NativeGuildRoll"("profileId");
