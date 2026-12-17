-- Email verification and password-reset OTP codes.

ALTER TABLE "User" ADD COLUMN "emailVerifiedAt" TIMESTAMP(3) WITH TIME ZONE;

CREATE TABLE "EmailOtp" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "purpose" TEXT NOT NULL,
    "codeHash" TEXT NOT NULL,
    "expiresAt" TIMESTAMP(3) WITH TIME ZONE NOT NULL,
    "consumedAt" TIMESTAMP(3) WITH TIME ZONE,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "EmailOtp_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "EmailOtp_user_purpose_created_idx"
    ON "EmailOtp"("userId", "purpose", "createdAt");

ALTER TABLE "EmailOtp"
    ADD CONSTRAINT "EmailOtp_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
