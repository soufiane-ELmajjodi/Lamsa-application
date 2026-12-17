-- BUSINESS is no longer offered. The row and its features are kept so any
-- grandfathered subscription keeps its data; only new selection is disabled.
UPDATE "SubscriptionPlan" SET "isActive" = false WHERE code = 'BUSINESS';
