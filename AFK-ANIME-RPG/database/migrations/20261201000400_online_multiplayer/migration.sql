ALTER TABLE "Account"
  ADD COLUMN "displayName" TEXT NOT NULL DEFAULT '',
  ADD COLUMN "heroGender" TEXT NOT NULL DEFAULT 'female',
  ADD COLUMN "jobId" TEXT NOT NULL DEFAULT 'swordsman',
  ADD COLUMN "jobTier" INTEGER NOT NULL DEFAULT 1,
  ADD COLUMN "heroRank" TEXT NOT NULL DEFAULT 'F',
  ADD COLUMN "stamina" INTEGER NOT NULL DEFAULT 120,
  ADD COLUMN "staminaUpdatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ADD COLUMN "tickets" INTEGER NOT NULL DEFAULT 10,
  ADD COLUMN "pity" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "starShards" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "arenaRating" INTEGER NOT NULL DEFAULT 1000,
  ADD COLUMN "arenaWins" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "arenaLosses" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "formation" INTEGER[] NOT NULL DEFAULT ARRAY[0,1,2,3,4,5]::INTEGER[];

CREATE TABLE "AccountHero" (
  "id" UUID PRIMARY KEY,
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "heroId" TEXT NOT NULL,
  "evolution" INTEGER NOT NULL DEFAULT 1,
  "fragments" INTEGER NOT NULL DEFAULT 0,
  "pulls" INTEGER NOT NULL DEFAULT 1,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX "AccountHero_accountId_heroId_key" ON "AccountHero"("accountId", "heroId");
CREATE INDEX "AccountHero_accountId_idx" ON "AccountHero"("accountId");

CREATE TABLE "AccountRoll" (
  "id" CHAR(32) PRIMARY KEY,
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "banner" TEXT NOT NULL,
  "jobTier" INTEGER NOT NULL,
  "count" INTEGER NOT NULL,
  "pityBefore" INTEGER NOT NULL,
  "pityAfter" INTEGER NOT NULL,
  "heroes" JSONB NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "AccountRoll_accountId_createdAt_idx" ON "AccountRoll"("accountId", "createdAt");

CREATE TABLE "AccountQuestClaim" (
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "questKey" TEXT NOT NULL,
  "dayKey" TEXT NOT NULL,
  "claimedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY ("accountId", "questKey", "dayKey")
);

CREATE TABLE "WorldBoss" (
  "id" INTEGER PRIMARY KEY DEFAULT 1,
  "season" INTEGER NOT NULL DEFAULT 1,
  "name" TEXT NOT NULL DEFAULT 'Hải Vương Vực Thẳm',
  "hp" INTEGER NOT NULL DEFAULT 500000,
  "maxHp" INTEGER NOT NULL DEFAULT 500000,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE "WorldBossHit" (
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "season" INTEGER NOT NULL,
  "damage" INTEGER NOT NULL DEFAULT 0,
  "hits" INTEGER NOT NULL DEFAULT 0,
  "lastHitAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY ("accountId", "season")
);
CREATE INDEX "WorldBossHit_season_damage_idx" ON "WorldBossHit"("season", "damage");

CREATE TABLE "ArenaMatch" (
  "id" UUID PRIMARY KEY,
  "challengerId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "defenderId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "winnerId" UUID NOT NULL,
  "challengerPower" INTEGER NOT NULL,
  "defenderPower" INTEGER NOT NULL,
  "ratingDelta" INTEGER NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "ArenaMatch_challengerId_createdAt_idx" ON "ArenaMatch"("challengerId", "createdAt");
CREATE INDEX "ArenaMatch_defenderId_createdAt_idx" ON "ArenaMatch"("defenderId", "createdAt");

CREATE TABLE "HarborChatMessage" (
  "id" UUID PRIMARY KEY,
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "senderName" TEXT NOT NULL,
  "senderRank" TEXT NOT NULL,
  "text" VARCHAR(240) NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "HarborChatMessage_createdAt_idx" ON "HarborChatMessage"("createdAt");
