CREATE TABLE IF NOT EXISTS "Story" (
  id text PRIMARY KEY,
  "salonId" text NOT NULL REFERENCES "Salon"(id) ON DELETE CASCADE,
  "authorId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
  "mediaUrl" text NOT NULL,
  "mediaType" text NOT NULL DEFAULT 'IMAGE',
  caption text,
  "expiresAt" timestamptz(3) NOT NULL,
  "isActive" boolean NOT NULL DEFAULT true,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS "Story_salon_created_idx" ON "Story" ("salonId", "createdAt");
CREATE INDEX IF NOT EXISTS "Story_expiry_idx" ON "Story" ("expiresAt", "isActive");

CREATE TABLE IF NOT EXISTS "StoryView" (
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
  "storyId" text NOT NULL REFERENCES "Story"(id) ON DELETE CASCADE,
  "viewedAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY ("userId", "storyId")
);
