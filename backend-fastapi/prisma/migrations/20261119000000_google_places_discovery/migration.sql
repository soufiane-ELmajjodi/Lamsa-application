-- Google Maps discovery: imported places become salons owned by a system
-- account, with Google provenance kept separate from Lhla9 reviews.

ALTER TABLE "Salon"
    ADD COLUMN "source" TEXT NOT NULL DEFAULT 'LHLA9',
    ADD COLUMN "googlePlaceId" TEXT,
    ADD COLUMN "googleMapsUrl" TEXT,
    ADD COLUMN "googleRating" DECIMAL(2, 1),
    ADD COLUMN "googleRatingCount" INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN "importedAt" TIMESTAMPTZ(3);

CREATE UNIQUE INDEX "Salon_googlePlaceId_key" ON "Salon"("googlePlaceId");
CREATE INDEX "Salon_source_idx" ON "Salon"("source");
