-- The 7-day free trial is offered with the BASIC plan only.
-- Existing subscriptions keep their current dates and status.
UPDATE "SubscriptionPlan" SET "trialDays" = 0 WHERE code IN ('PRO', 'BUSINESS');
UPDATE "SubscriptionPlan" SET "trialDays" = 7 WHERE code = 'BASIC';
