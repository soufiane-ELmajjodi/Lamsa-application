-- Professional-level reviews and aggregated ratings.

ALTER TABLE "Professional"
    ADD COLUMN "ratingAvg" DECIMAL(3,2),
    ADD COLUMN "ratingCount" INTEGER NOT NULL DEFAULT 0;

ALTER TABLE "Review" ADD COLUMN "professionalId" TEXT;

ALTER TABLE "Review"
    ADD CONSTRAINT "Review_professionalId_fkey"
    FOREIGN KEY ("professionalId") REFERENCES "Professional"(id)
    ON UPDATE CASCADE ON DELETE SET NULL;

CREATE INDEX "Review_professionalId_isPublished_createdAt_idx"
    ON "Review"("professionalId", "isPublished", "createdAt" DESC);

-- Existing reviews belong to the professional of their booking when known.
UPDATE "Review" r
SET "professionalId" = b."professionalId"
FROM "Booking" b
WHERE b."id" = r."bookingId" AND b."professionalId" IS NOT NULL;

-- Backfill aggregated ratings.
UPDATE "Professional" p
SET "ratingAvg" = stats.avg_rating,
    "ratingCount" = stats.review_count
FROM (
    SELECT "professionalId",
           ROUND(AVG(rating)::numeric, 2) AS avg_rating,
           COUNT(*)::int AS review_count
    FROM "Review"
    WHERE "professionalId" IS NOT NULL AND "isPublished" = true
    GROUP BY "professionalId"
) stats
WHERE p."id" = stats."professionalId";
