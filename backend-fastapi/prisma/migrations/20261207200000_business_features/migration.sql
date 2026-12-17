-- Business/PRO feature layer: promotions, departments, employee accounts and
-- per-employee schedules. Additive only; existing rows are preserved.

CREATE TABLE IF NOT EXISTS "Department" (
  id text PRIMARY KEY,
  "salonId" text NOT NULL REFERENCES "Salon"(id) ON DELETE CASCADE,
  name text NOT NULL,
  description text,
  "isActive" boolean NOT NULL DEFAULT true,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS "Promotion" (
  id text PRIMARY KEY,
  "salonId" text NOT NULL REFERENCES "Salon"(id) ON DELETE CASCADE,
  "serviceId" text REFERENCES "Service"(id) ON DELETE CASCADE,
  title text NOT NULL,
  description text,
  kind text NOT NULL DEFAULT 'PROMOTION',
  "discountType" text NOT NULL DEFAULT 'PERCENT',
  value numeric(10,2) NOT NULL,
  "startsAt" timestamptz(3) NOT NULL,
  "endsAt" timestamptz(3) NOT NULL,
  "isActive" boolean NOT NULL DEFAULT true,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS "Promotion_salon_active_idx"
  ON "Promotion" ("salonId", "isActive", "startsAt", "endsAt");
CREATE INDEX IF NOT EXISTS "Promotion_service_idx" ON "Promotion" ("serviceId");

ALTER TABLE "Service" ADD COLUMN IF NOT EXISTS "departmentId" text
  REFERENCES "Department"(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS "Service_department_idx" ON "Service" ("departmentId");

CREATE TABLE IF NOT EXISTS "ProfessionalSchedule" (
  id text PRIMARY KEY,
  "professionalId" text NOT NULL REFERENCES "Professional"(id) ON DELETE CASCADE,
  "dayOfWeek" integer NOT NULL,
  "isClosed" boolean NOT NULL DEFAULT false,
  "opensAtMinutes" integer NOT NULL DEFAULT 540,
  "closesAtMinutes" integer NOT NULL DEFAULT 1200,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE ("professionalId", "dayOfWeek")
);

ALTER TABLE "Booking" ADD COLUMN IF NOT EXISTS "originalPrice" numeric(10,2);
ALTER TABLE "Booking" ADD COLUMN IF NOT EXISTS "discountAmount" numeric(10,2) NOT NULL DEFAULT 0;
ALTER TABLE "Booking" ADD COLUMN IF NOT EXISTS "promotionId" text
  REFERENCES "Promotion"(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS "Booking_promotion_idx" ON "Booking" ("promotionId");

INSERT INTO "SubscriptionFeature" (id, "planId", "featureKey", enabled) VALUES
  ('feat_biz_departments', 'plan_business', 'departments', true)
ON CONFLICT ("planId", "featureKey") DO NOTHING;
