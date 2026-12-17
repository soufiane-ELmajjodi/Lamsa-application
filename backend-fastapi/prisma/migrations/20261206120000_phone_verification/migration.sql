-- E-mail is optional for accounts created and verified by phone (WhatsApp OTP).
ALTER TABLE "User" ALTER COLUMN "email" DROP NOT NULL;
ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "phoneVerifiedAt" timestamp(3) with time zone;
