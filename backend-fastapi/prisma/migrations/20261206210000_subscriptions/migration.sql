CREATE TABLE IF NOT EXISTS "SubscriptionPlan" (
  id text PRIMARY KEY,
  code text NOT NULL UNIQUE,
  name text NOT NULL,
  description text,
  price numeric(10,2) NOT NULL,
  currency text NOT NULL DEFAULT 'MAD',
  interval text NOT NULL DEFAULT 'MONTH',
  "trialDays" integer NOT NULL DEFAULT 7,
  rank integer NOT NULL DEFAULT 1,
  "isActive" boolean NOT NULL DEFAULT true,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS "SubscriptionFeature" (
  id text PRIMARY KEY,
  "planId" text NOT NULL REFERENCES "SubscriptionPlan"(id) ON DELETE CASCADE,
  "featureKey" text NOT NULL,
  enabled boolean NOT NULL DEFAULT true,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE ("planId", "featureKey")
);

CREATE TABLE IF NOT EXISTS "Subscription" (
  id text PRIMARY KEY,
  "userId" text NOT NULL UNIQUE REFERENCES "User"(id) ON DELETE CASCADE,
  "planId" text NOT NULL REFERENCES "SubscriptionPlan"(id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'TRIAL',
  "startedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "trialEndsAt" timestamptz(3),
  "currentPeriodEnd" timestamptz(3) NOT NULL,
  "cancelledAt" timestamptz(3),
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS "SubscriptionPayment" (
  id text PRIMARY KEY,
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
  "subscriptionId" text REFERENCES "Subscription"(id) ON DELETE SET NULL,
  "planId" text NOT NULL REFERENCES "SubscriptionPlan"(id) ON DELETE RESTRICT,
  amount numeric(10,2) NOT NULL,
  currency text NOT NULL DEFAULT 'MAD',
  status text NOT NULL DEFAULT 'PENDING',
  provider text NOT NULL DEFAULT 'MANUAL',
  "providerReference" text,
  notes text,
  "verifiedAt" timestamptz(3),
  "verifiedById" text REFERENCES "User"(id) ON DELETE SET NULL,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS "SubscriptionHistory" (
  id text PRIMARY KEY,
  "subscriptionId" text NOT NULL REFERENCES "Subscription"(id) ON DELETE CASCADE,
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
  "eventType" text NOT NULL,
  "fromPlanId" text,
  "toPlanId" text,
  details jsonb,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO "SubscriptionPlan" (id, code, name, description, price, rank, "trialDays")
VALUES
  ('plan_basic', 'BASIC', 'Basic', 'Profil, prestations, photos et réservations.', 49, 1, 7),
  ('plan_pro', 'PRO', 'Pro', 'Portfolio vidéo, promotions, statistiques et visibilité premium.', 99, 2, 7),
  ('plan_business', 'BUSINESS', 'Business', 'Équipe, plannings, rapports et multi-branche.', 199, 3, 7)
ON CONFLICT (id) DO NOTHING;

INSERT INTO "SubscriptionFeature" (id, "planId", "featureKey", enabled) VALUES
  ('feat_basic_profile','plan_basic','profile_management',true),
  ('feat_basic_services','plan_basic','services_management',true),
  ('feat_basic_photos','plan_basic','portfolio_photos',true),
  ('feat_basic_bookings','plan_basic','reservations',true),
  ('feat_basic_calendar','plan_basic','calendar',true),
  ('feat_basic_reviews','plan_basic','reviews',true),
  ('feat_basic_visibility','plan_basic','standard_visibility',true),
  ('feat_pro_profile','plan_pro','profile_management',true),
  ('feat_pro_services','plan_pro','services_management',true),
  ('feat_pro_photos','plan_pro','portfolio_photos',true),
  ('feat_pro_bookings','plan_pro','reservations',true),
  ('feat_pro_calendar','plan_pro','calendar',true),
  ('feat_pro_reviews','plan_pro','reviews',true),
  ('feat_pro_visibility','plan_pro','standard_visibility',true),
  ('feat_pro_video','plan_pro','video_portfolio',true),
  ('feat_pro_promotions','plan_pro','promotions',true),
  ('feat_pro_stats','plan_pro','advanced_stats',true),
  ('feat_pro_premium','plan_pro','premium_visibility',true),
  ('feat_pro_reports','plan_pro','monthly_reports',true),
  ('feat_biz_profile','plan_business','profile_management',true),
  ('feat_biz_services','plan_business','services_management',true),
  ('feat_biz_photos','plan_business','portfolio_photos',true),
  ('feat_biz_bookings','plan_business','reservations',true),
  ('feat_biz_calendar','plan_business','calendar',true),
  ('feat_biz_reviews','plan_business','reviews',true),
  ('feat_biz_visibility','plan_business','standard_visibility',true),
  ('feat_biz_video','plan_business','video_portfolio',true),
  ('feat_biz_promotions','plan_business','promotions',true),
  ('feat_biz_stats','plan_business','advanced_stats',true),
  ('feat_biz_premium','plan_business','premium_visibility',true),
  ('feat_biz_reports','plan_business','monthly_reports',true),
  ('feat_biz_staff','plan_business','staff_management',true),
  ('feat_biz_employee_accounts','plan_business','employee_accounts',true),
  ('feat_biz_employee_schedules','plan_business','employee_schedules',true),
  ('feat_biz_employee_stats','plan_business','employee_stats',true),
  ('feat_biz_business_reports','plan_business','business_reports',true),
  ('feat_biz_multibranch','plan_business','multi_branch',true),
  ('feat_biz_priority','plan_business','priority_support',true)
ON CONFLICT ("planId", "featureKey") DO NOTHING;

-- Existing professional owners receive the 7-day PRO trial (chosen migration).
INSERT INTO "Subscription" (id, "userId", "planId", status, "startedAt", "trialEndsAt", "currentPeriodEnd")
SELECT
  'sub_' || md5(u.id || '-trial-20261206'),
  u.id,
  'plan_pro',
  'TRIAL',
  NOW(),
  NOW() + INTERVAL '7 days',
  NOW() + INTERVAL '7 days'
FROM "User" u
WHERE u.role = 'SALON_OWNER'
  AND NOT EXISTS (SELECT 1 FROM "Subscription" s WHERE s."userId" = u.id);

INSERT INTO "SubscriptionHistory" (id, "subscriptionId", "userId", "eventType", "toPlanId", details)
SELECT
  'hist_' || md5(u.id || '-trial-20261206'),
  s.id,
  u.id,
  'TRIAL_STARTED',
  'plan_pro',
  jsonb_build_object('days', 7, 'source', 'migration')
FROM "User" u
JOIN "Subscription" s ON s."userId" = u.id
WHERE u.role = 'SALON_OWNER'
  AND s."planId" = 'plan_pro'
  AND s.status = 'TRIAL'
ON CONFLICT (id) DO NOTHING;
