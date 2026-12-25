-- Message attachments (photos, videos, PDFs and other files).
ALTER TABLE "Message"
  ADD COLUMN IF NOT EXISTS "attachmentUrl" text,
  ADD COLUMN IF NOT EXISTS "attachmentName" text,
  ADD COLUMN IF NOT EXISTS "attachmentType" text,
  ADD COLUMN IF NOT EXISTS "attachmentKind" text,
  ADD COLUMN IF NOT EXISTS "attachmentSize" integer;

-- Instagram-style likes on 24h stories.
CREATE TABLE IF NOT EXISTS "StoryLike" (
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
  "storyId" text NOT NULL REFERENCES "Story"(id) ON DELETE CASCADE,
  "createdAt" timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY ("userId", "storyId")
);

CREATE INDEX IF NOT EXISTS "StoryLike_storyId_idx" ON "StoryLike" ("storyId");
