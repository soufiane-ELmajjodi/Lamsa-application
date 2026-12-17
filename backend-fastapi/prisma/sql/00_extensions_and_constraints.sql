-- ---------------------------------------------------------------------------
-- Lhla9 — database-level integrity beyond what Prisma expresses.
--
-- Run once after the initial migration, against the same DATABASE_URL:
--   npm run db:constraints
-- The script is idempotent (safe to run again after new migrations).
--
-- Application code already serialises bookings (SERIALIZABLE transaction +
-- advisory lock + revalidation). These constraints are the second layer: even
-- a buggy script or a manual INSERT cannot double-book a professional.
-- ---------------------------------------------------------------------------

CREATE EXTENSION IF NOT EXISTS btree_gist;

-- 1. No two live bookings may overlap for the same professional.
--    Salon-level bookings (professionalId IS NULL) are intentionally allowed to
--    overlap: a salon with several chairs can serve several clients at once.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'booking_no_overlap_per_professional') THEN
    ALTER TABLE "Booking"
      ADD CONSTRAINT booking_no_overlap_per_professional
      EXCLUDE USING gist (
        "professionalId" WITH =,
        tstzrange("startAt", "endAt", '[)') WITH &&
      )
      WHERE (status IN ('PENDING', 'CONFIRMED') AND "professionalId" IS NOT NULL);
  END IF;
END $$;

-- 2. Domain checks — cheap insurance against bad writes.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'review_rating_range') THEN
    ALTER TABLE "Review" ADD CONSTRAINT review_rating_range CHECK (rating BETWEEN 1 AND 5);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'service_price_non_negative') THEN
    ALTER TABLE "Service" ADD CONSTRAINT service_price_non_negative CHECK (price >= 0);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'service_duration_positive') THEN
    ALTER TABLE "Service" ADD CONSTRAINT service_duration_positive CHECK ("durationMinutes" BETWEEN 5 AND 600);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'booking_time_order') THEN
    ALTER TABLE "Booking" ADD CONSTRAINT booking_time_order CHECK ("endAt" > "startAt");
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'opening_hour_minutes_range') THEN
    ALTER TABLE "OpeningHour" ADD CONSTRAINT opening_hour_minutes_range
      CHECK ("opensAtMinutes" BETWEEN 0 AND 1440 AND "closesAtMinutes" BETWEEN 0 AND 1440);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'opening_hour_order') THEN
    ALTER TABLE "OpeningHour" ADD CONSTRAINT opening_hour_order
      CHECK ("isClosed" OR "opensAtMinutes" < "closesAtMinutes");
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'salon_lat_lng_range') THEN
    ALTER TABLE "Salon" ADD CONSTRAINT salon_lat_lng_range
      CHECK (
        (latitude IS NULL OR latitude BETWEEN -90 AND 90) AND
        (longitude IS NULL OR longitude BETWEEN -180 AND 180)
      );
  END IF;
END $$;

-- 3. Useful indexes for the discovery queries (Prisma already created most).
CREATE INDEX IF NOT EXISTS booking_professional_active_idx
  ON "Booking" ("professionalId", "startAt")
  WHERE status IN ('PENDING', 'CONFIRMED');
