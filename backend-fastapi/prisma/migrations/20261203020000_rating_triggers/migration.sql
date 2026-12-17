-- Keep salon and professional rating aggregates in sync automatically,
-- including unpublished reviews and row deletions.

CREATE OR REPLACE FUNCTION refresh_salon_rating(target_salon_id text)
RETURNS void
LANGUAGE sql
AS $$
    UPDATE "Salon" s
    SET "ratingAvg" = stats.avg_rating,
        "ratingCount" = stats.review_count
    FROM (
        SELECT ROUND(AVG(rating)::numeric, 2) AS avg_rating,
               COUNT(*)::int AS review_count
        FROM "Review"
        WHERE "salonId" = target_salon_id AND "isPublished" = true
    ) stats
    WHERE s.id = target_salon_id;
$$;

CREATE OR REPLACE FUNCTION refresh_professional_rating(target_professional_id text)
RETURNS void
LANGUAGE sql
AS $$
    UPDATE "Professional" p
    SET "ratingAvg" = stats.avg_rating,
        "ratingCount" = stats.review_count
    FROM (
        SELECT ROUND(AVG(rating)::numeric, 2) AS avg_rating,
               COUNT(*)::int AS review_count
        FROM "Review"
        WHERE "professionalId" = target_professional_id
          AND "isPublished" = true
    ) stats
    WHERE p.id = target_professional_id;
$$;

CREATE OR REPLACE FUNCTION review_rating_refresh()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD."professionalId" IS NOT NULL THEN
            PERFORM refresh_professional_rating(OLD."professionalId");
        END IF;
        PERFORM refresh_salon_rating(OLD."salonId");
        RETURN OLD;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD."professionalId" IS DISTINCT FROM NEW."professionalId"
           AND OLD."professionalId" IS NOT NULL THEN
            PERFORM refresh_professional_rating(OLD."professionalId");
        END IF;
        IF OLD."salonId" IS DISTINCT FROM NEW."salonId" THEN
            PERFORM refresh_salon_rating(OLD."salonId");
        END IF;
    END IF;

    IF NEW."professionalId" IS NOT NULL THEN
        PERFORM refresh_professional_rating(NEW."professionalId");
    END IF;
    PERFORM refresh_salon_rating(NEW."salonId");
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS "Review_rating_refresh" ON "Review";
CREATE TRIGGER "Review_rating_refresh"
AFTER INSERT OR UPDATE OR DELETE ON "Review"
FOR EACH ROW EXECUTE FUNCTION review_rating_refresh();

-- Initial sync for existing data.
SELECT refresh_salon_rating(id) FROM "Salon";
SELECT refresh_professional_rating(id) FROM "Professional";
