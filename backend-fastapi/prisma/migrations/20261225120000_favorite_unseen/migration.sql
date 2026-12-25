-- Track favorites the user has not consulted yet (heart icon badge).
ALTER TABLE "Favorite"
  ADD COLUMN IF NOT EXISTS "seenAt" timestamp(3) with time zone;
