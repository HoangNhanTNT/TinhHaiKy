ALTER TABLE "NativeGuildJourney" ADD COLUMN "pityPools" JSONB;
ALTER TABLE "NativeGuildRoll" ADD COLUMN "banner" TEXT NOT NULL DEFAULT 'standard', ADD COLUMN "chosenJob" TEXT NOT NULL DEFAULT '', ADD COLUMN "details" JSONB;
