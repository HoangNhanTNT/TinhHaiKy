CREATE TABLE "AfkClaim" (
  "accountId" UUID NOT NULL REFERENCES "Account"("id") ON DELETE CASCADE,
  "periodStart" TIMESTAMP(3) NOT NULL,
  "claimedAt" TIMESTAMP(3) NOT NULL,
  "gold" INTEGER NOT NULL CHECK ("gold" >= 0),
  "experience" INTEGER NOT NULL CHECK ("experience" >= 0),
  "goldRemainder" INTEGER NOT NULL CHECK ("goldRemainder" BETWEEN 0 AND 59999),
  "experienceRemainder" INTEGER NOT NULL CHECK ("experienceRemainder" BETWEEN 0 AND 59999),
  PRIMARY KEY ("accountId", "periodStart"),
  CHECK ("claimedAt" > "periodStart" AND ("gold" > 0 OR "experience" > 0))
);
