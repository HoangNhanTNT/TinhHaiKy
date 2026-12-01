ALTER TABLE "Account"
  ADD COLUMN "bayClears" INTEGER NOT NULL DEFAULT 0 CHECK ("bayClears" BETWEEN 0 AND 15),
  ADD COLUMN "gold" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "experience" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "diamonds" INTEGER NOT NULL DEFAULT 0;
CREATE TABLE "BayAttempt" (
  "id" UUID PRIMARY KEY,
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "stage" INTEGER NOT NULL CHECK ("stage" BETWEEN 1 AND 15),
  "formation" INTEGER[] NOT NULL,
  "startedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "finishedAt" TIMESTAMP(3),
  "victory" BOOLEAN,
  "gold" INTEGER NOT NULL DEFAULT 0,
  "experience" INTEGER NOT NULL DEFAULT 0,
  "diamonds" INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX "BayAttempt_accountId_startedAt_idx" ON "BayAttempt"("accountId","startedAt");
CREATE UNIQUE INDEX "BayAttempt_first_clear" ON "BayAttempt"("accountId","stage") WHERE "diamonds" > 0;
