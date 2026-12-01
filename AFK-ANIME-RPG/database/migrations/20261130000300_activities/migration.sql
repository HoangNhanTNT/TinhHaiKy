ALTER TABLE "Account" ADD COLUMN "towerCleared" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "expBooks" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "rankBooks" INTEGER NOT NULL DEFAULT 0;
CREATE TABLE "ActivityAttempt" (
  "id" UUID PRIMARY KEY,
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "kind" TEXT NOT NULL,
  "level" INTEGER NOT NULL,
  "mastery" INTEGER NOT NULL,
  "formation" INTEGER[] NOT NULL,
  "startedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "finishedAt" TIMESTAMP(3),
  "victory" BOOLEAN,
  "gold" INTEGER NOT NULL DEFAULT 0,
  "expBooks" INTEGER NOT NULL DEFAULT 0,
  "rankBooks" INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX "ActivityAttempt_accountId_startedAt_idx" ON "ActivityAttempt"("accountId","startedAt");
