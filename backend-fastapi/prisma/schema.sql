--
-- PostgreSQL database dump
--

\restrict OpstYKdcpomJ21W3EHEDfxB3ozYD7IipmacDePDeK5WIwPWvkFtINcTf48E2jgZ

-- Dumped from database version 15.19 (Homebrew)
-- Dumped by pg_dump version 15.19 (Homebrew)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: btree_gist; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;


--
-- Name: EXTENSION btree_gist; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';


--
-- Name: Audience; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public."Audience" AS ENUM (
    'MEN',
    'WOMEN',
    'ALL'
);


--
-- Name: BookingStatus; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public."BookingStatus" AS ENUM (
    'PENDING',
    'CONFIRMED',
    'COMPLETED',
    'CANCELLED',
    'REJECTED',
    'NO_SHOW'
);


--
-- Name: Role; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public."Role" AS ENUM (
    'CLIENT',
    'SALON_OWNER',
    'PROFESSIONAL',
    'ADMIN'
);


--
-- Name: SalonStatus; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public."SalonStatus" AS ENUM (
    'PENDING',
    'APPROVED',
    'SUSPENDED'
);


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: AvailabilityException; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."AvailabilityException" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    "professionalId" text,
    date date NOT NULL,
    "isClosed" boolean DEFAULT true NOT NULL,
    "opensAtMinutes" integer,
    "closesAtMinutes" integer,
    reason text,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: Booking; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Booking" (
    id text NOT NULL,
    "clientId" text NOT NULL,
    "salonId" text NOT NULL,
    "serviceId" text NOT NULL,
    "professionalId" text,
    "startAt" timestamp(3) with time zone NOT NULL,
    "endAt" timestamp(3) with time zone NOT NULL,
    status public."BookingStatus" DEFAULT 'PENDING'::public."BookingStatus" NOT NULL,
    "totalPrice" numeric(10,2) NOT NULL,
    currency text DEFAULT 'MAD'::text NOT NULL,
    notes text,
    "cancelledAt" timestamp(3) with time zone,
    "cancelledById" text,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL,
    CONSTRAINT booking_time_order CHECK (("endAt" > "startAt"))
);


--
-- Name: Category; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Category" (
    id text NOT NULL,
    name text NOT NULL,
    slug text NOT NULL,
    icon text,
    audience public."Audience" DEFAULT 'ALL'::public."Audience" NOT NULL,
    "position" integer DEFAULT 0 NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL
);


--
-- Name: City; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."City" (
    id text NOT NULL,
    name text NOT NULL,
    slug text NOT NULL,
    region text,
    latitude double precision,
    longitude double precision,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL
);


--
-- Name: Notification; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Notification" (
    id text NOT NULL,
    "userId" text NOT NULL,
    type text NOT NULL,
    title text NOT NULL,
    body text NOT NULL,
    "referenceId" text,
    data jsonb,
    "isRead" boolean DEFAULT false NOT NULL,
    "readAt" timestamp(3) with time zone,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: Favorite; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Favorite" (
    "userId" text NOT NULL,
    "salonId" text NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "seenAt" timestamp(3) with time zone
);


--
-- Name: OpeningHour; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."OpeningHour" (
    id text NOT NULL,   
    "salonId" text NOT NULL,
    "dayOfWeek" integer NOT NULL,
    "isClosed" boolean DEFAULT false NOT NULL,
    "opensAtMinutes" integer DEFAULT 540 NOT NULL,
    "closesAtMinutes" integer DEFAULT 1200 NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL,
    CONSTRAINT opening_hour_minutes_range CHECK (((("opensAtMinutes" >= 0) AND ("opensAtMinutes" <= 1440)) AND (("closesAtMinutes" >= 0) AND ("closesAtMinutes" <= 1440)))),
    CONSTRAINT opening_hour_order CHECK (("isClosed" OR ("opensAtMinutes" < "closesAtMinutes")))
);


--
-- Name: PasswordResetToken; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."PasswordResetToken" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "tokenHash" text NOT NULL,
    "expiresAt" timestamp(3) with time zone NOT NULL,
    "usedAt" timestamp(3) with time zone,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: EmailOtp; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."EmailOtp" (
    id text NOT NULL,
    "userId" text NOT NULL,
    purpose text NOT NULL,
    "codeHash" text NOT NULL,
    "expiresAt" timestamp(3) with time zone NOT NULL,
    "consumedAt" timestamp(3) with time zone,
    attempts integer DEFAULT 0 NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "EmailOtp_pkey" PRIMARY KEY (id)
);


--
-- Name: Professional; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Professional" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    "userId" text,
    "displayName" text NOT NULL,
    title text,
    bio text,
    "avatarUrl" text,
    "isActive" boolean DEFAULT true NOT NULL,
    "ratingAvg" numeric(3,2),
    "ratingCount" integer DEFAULT 0 NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL
);


--
-- Name: ProfessionalService; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."ProfessionalService" (
    "professionalId" text NOT NULL,
    "serviceId" text NOT NULL
);


--
-- Name: RefreshToken; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."RefreshToken" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "tokenHash" text NOT NULL,
    "expiresAt" timestamp(3) with time zone NOT NULL,
    "revokedAt" timestamp(3) with time zone,
    "replacedByTokenId" text,
    "createdByIp" text,
    "userAgent" text,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: Review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Review" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    "clientId" text NOT NULL,
    "bookingId" text NOT NULL,
    "professionalId" text,
    rating integer NOT NULL,
    comment text,
    "isPublished" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL,
    CONSTRAINT review_rating_range CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: Salon; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Salon" (
    id text NOT NULL,
    "ownerId" text NOT NULL,
    name text NOT NULL,
    slug text NOT NULL,
    description text,
    address text NOT NULL,
    district text,
    "cityId" text NOT NULL,
    latitude double precision,
    longitude double precision,
    phone text,
    "coverImage" text,
    "businessCategories" text[] DEFAULT ARRAY[]::text[] NOT NULL,
    specialties text[] DEFAULT ARRAY[]::text[] NOT NULL,
    audience public."Audience" DEFAULT 'ALL'::public."Audience" NOT NULL,
    status public."SalonStatus" DEFAULT 'PENDING'::public."SalonStatus" NOT NULL,
    timezone text DEFAULT 'Africa/Casablanca'::text NOT NULL,
    "ratingAvg" numeric(3,2),
    "ratingCount" integer DEFAULT 0 NOT NULL,
    "minPrice" numeric(10,2),
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL,
    CONSTRAINT salon_lat_lng_range CHECK ((((latitude IS NULL) OR ((latitude >= ('-90'::integer)::double precision) AND (latitude <= (90)::double precision))) AND ((longitude IS NULL) OR ((longitude >= ('-180'::integer)::double precision) AND (longitude <= (180)::double precision)))))
);


--
-- Name: SalonImage; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."SalonImage" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    url text NOT NULL,
    "position" integer DEFAULT 0 NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: Service; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Service" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    "categoryId" text,
    name text NOT NULL,
    description text,
    price numeric(10,2) NOT NULL,
    "durationMinutes" integer NOT NULL,
    audience public."Audience" DEFAULT 'ALL'::public."Audience" NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL,
    CONSTRAINT service_duration_positive CHECK ((("durationMinutes" >= 5) AND ("durationMinutes" <= 600))),
    CONSTRAINT service_price_non_negative CHECK ((price >= (0)::numeric))
);


--
-- Name: User; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."User" (
    id text NOT NULL,
    "fullName" text NOT NULL,
    email text,
    phone text,
    "avatarUrl" text,
    "passwordHash" text NOT NULL,
    role public."Role" DEFAULT 'CLIENT'::public."Role" NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "emailVerifiedAt" timestamp(3) with time zone,
    "phoneVerifiedAt" timestamp(3) with time zone,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone NOT NULL
);


--
-- Name: AvailabilityException AvailabilityException_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."AvailabilityException"
    ADD CONSTRAINT "AvailabilityException_pkey" PRIMARY KEY (id);


--
-- Name: Booking Booking_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Booking"
    ADD CONSTRAINT "Booking_pkey" PRIMARY KEY (id);


--
-- Name: Category Category_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Category"
    ADD CONSTRAINT "Category_pkey" PRIMARY KEY (id);


--
-- Name: City City_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."City"
    ADD CONSTRAINT "City_pkey" PRIMARY KEY (id);


--
-- Name: Favorite Favorite_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Favorite"
    ADD CONSTRAINT "Favorite_pkey" PRIMARY KEY ("userId", "salonId");


--
-- Name: OpeningHour OpeningHour_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."OpeningHour"
    ADD CONSTRAINT "OpeningHour_pkey" PRIMARY KEY (id);


--
-- Name: PasswordResetToken PasswordResetToken_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."PasswordResetToken"
    ADD CONSTRAINT "PasswordResetToken_pkey" PRIMARY KEY (id);


--
-- Name: ProfessionalService ProfessionalService_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."ProfessionalService"
    ADD CONSTRAINT "ProfessionalService_pkey" PRIMARY KEY ("professionalId", "serviceId");


--
-- Name: Professional Professional_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Professional"
    ADD CONSTRAINT "Professional_pkey" PRIMARY KEY (id);


--
-- Name: RefreshToken RefreshToken_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."RefreshToken"
    ADD CONSTRAINT "RefreshToken_pkey" PRIMARY KEY (id);


--
-- Name: Review Review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Review"
    ADD CONSTRAINT "Review_pkey" PRIMARY KEY (id);


--
-- Name: SalonImage SalonImage_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."SalonImage"
    ADD CONSTRAINT "SalonImage_pkey" PRIMARY KEY (id);


--
-- Name: Salon Salon_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Salon"
    ADD CONSTRAINT "Salon_pkey" PRIMARY KEY (id);


--
-- Name: Service Service_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Service"
    ADD CONSTRAINT "Service_pkey" PRIMARY KEY (id);


--
-- Name: User User_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."User"
    ADD CONSTRAINT "User_pkey" PRIMARY KEY (id);


--
-- Name: Booking booking_no_overlap_per_professional; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Booking"
    ADD CONSTRAINT booking_no_overlap_per_professional EXCLUDE USING gist ("professionalId" WITH =, tstzrange("startAt", "endAt", '[)'::text) WITH &&) WHERE (((status = ANY (ARRAY['PENDING'::public."BookingStatus", 'CONFIRMED'::public."BookingStatus"])) AND ("professionalId" IS NOT NULL)));


--
-- Name: AvailabilityException_professionalId_date_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "AvailabilityException_professionalId_date_idx" ON public."AvailabilityException" USING btree ("professionalId", date);


--
-- Name: AvailabilityException_salonId_date_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "AvailabilityException_salonId_date_idx" ON public."AvailabilityException" USING btree ("salonId", date);


--
-- Name: Booking_clientId_startAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Booking_clientId_startAt_idx" ON public."Booking" USING btree ("clientId", "startAt" DESC);


--
-- Name: Booking_professionalId_startAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Booking_professionalId_startAt_idx" ON public."Booking" USING btree ("professionalId", "startAt");


--
-- Name: Booking_salonId_startAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Booking_salonId_startAt_idx" ON public."Booking" USING btree ("salonId", "startAt");


--
-- Name: Booking_status_startAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Booking_status_startAt_idx" ON public."Booking" USING btree (status, "startAt");


--
-- Name: Category_isActive_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Category_isActive_idx" ON public."Category" USING btree ("isActive");


--
-- Name: Category_name_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "Category_name_key" ON public."Category" USING btree (name);


--
-- Name: Category_slug_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "Category_slug_key" ON public."Category" USING btree (slug);


--
-- Name: City_name_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "City_name_key" ON public."City" USING btree (name);


--
-- Name: City_slug_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "City_slug_idx" ON public."City" USING btree (slug);


--
-- Name: City_slug_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "City_slug_key" ON public."City" USING btree (slug);


--
-- Name: Favorite_userId_createdAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Favorite_userId_createdAt_idx" ON public."Favorite" USING btree ("userId", "createdAt" DESC);


--
-- Name: OpeningHour_salonId_dayOfWeek_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "OpeningHour_salonId_dayOfWeek_key" ON public."OpeningHour" USING btree ("salonId", "dayOfWeek");


--
-- Name: PasswordResetToken_tokenHash_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "PasswordResetToken_tokenHash_key" ON public."PasswordResetToken" USING btree ("tokenHash");


--
-- Name: PasswordResetToken_userId_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "PasswordResetToken_userId_idx" ON public."PasswordResetToken" USING btree ("userId");


--
-- Name: EmailOtp_user_purpose_created_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "EmailOtp_user_purpose_created_idx" ON public."EmailOtp" USING btree ("userId", purpose, "createdAt");


--
-- Name: ProfessionalService_serviceId_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "ProfessionalService_serviceId_idx" ON public."ProfessionalService" USING btree ("serviceId");


--
-- Name: Professional_salonId_isActive_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Professional_salonId_isActive_idx" ON public."Professional" USING btree ("salonId", "isActive");


--
-- Name: Professional_userId_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "Professional_userId_key" ON public."Professional" USING btree ("userId");


--
-- Name: RefreshToken_expiresAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "RefreshToken_expiresAt_idx" ON public."RefreshToken" USING btree ("expiresAt");


--
-- Name: RefreshToken_tokenHash_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "RefreshToken_tokenHash_key" ON public."RefreshToken" USING btree ("tokenHash");


--
-- Name: RefreshToken_userId_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "RefreshToken_userId_idx" ON public."RefreshToken" USING btree ("userId");


--
-- Name: Review_bookingId_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "Review_bookingId_key" ON public."Review" USING btree ("bookingId");


--
-- Name: Review_clientId_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Review_clientId_idx" ON public."Review" USING btree ("clientId");


--
-- Name: Review_salonId_isPublished_createdAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Review_salonId_isPublished_createdAt_idx" ON public."Review" USING btree ("salonId", "isPublished", "createdAt" DESC);
CREATE INDEX "Review_professionalId_isPublished_createdAt_idx" ON public."Review" USING btree ("professionalId", "isPublished", "createdAt" DESC);
CREATE INDEX "Notification_user_created_idx" ON public."Notification" USING btree ("userId", "createdAt" DESC);
CREATE INDEX "Notification_user_unread_idx" ON public."Notification" USING btree ("userId", "isRead");


--
-- Name: SalonImage_salonId_position_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "SalonImage_salonId_position_idx" ON public."SalonImage" USING btree ("salonId", "position");


--
-- Name: Salon_cityId_status_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Salon_cityId_status_idx" ON public."Salon" USING btree ("cityId", status);


--
-- Name: Salon_ownerId_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Salon_ownerId_idx" ON public."Salon" USING btree ("ownerId");


--
-- Name: Salon_slug_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "Salon_slug_key" ON public."Salon" USING btree (slug);


--
-- Name: Salon_status_createdAt_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Salon_status_createdAt_idx" ON public."Salon" USING btree (status, "createdAt" DESC);


--
-- Name: Salon_status_minPrice_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Salon_status_minPrice_idx" ON public."Salon" USING btree (status, "minPrice");


--
-- Name: Salon_status_ratingAvg_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Salon_status_ratingAvg_idx" ON public."Salon" USING btree (status, "ratingAvg" DESC);


--
-- Name: Service_categoryId_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Service_categoryId_idx" ON public."Service" USING btree ("categoryId");


--
-- Name: Service_salonId_isActive_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "Service_salonId_isActive_idx" ON public."Service" USING btree ("salonId", "isActive");


--
-- Name: Service_salonId_name_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "Service_salonId_name_key" ON public."Service" USING btree ("salonId", name);


--
-- Name: User_email_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "User_email_key" ON public."User" USING btree (email);


--
-- Name: User_isActive_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "User_isActive_idx" ON public."User" USING btree ("isActive");


--
-- Name: User_phone_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX "User_phone_key" ON public."User" USING btree (phone);


--
-- Name: User_role_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "User_role_idx" ON public."User" USING btree (role);


--
-- Name: booking_professional_active_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX booking_professional_active_idx ON public."Booking" USING btree ("professionalId", "startAt") WHERE (status = ANY (ARRAY['PENDING'::public."BookingStatus", 'CONFIRMED'::public."BookingStatus"]));


--
-- Name: AvailabilityException AvailabilityException_professionalId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."AvailabilityException"
    ADD CONSTRAINT "AvailabilityException_professionalId_fkey" FOREIGN KEY ("professionalId") REFERENCES public."Professional"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: AvailabilityException AvailabilityException_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."AvailabilityException"
    ADD CONSTRAINT "AvailabilityException_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Booking Booking_clientId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Booking"
    ADD CONSTRAINT "Booking_clientId_fkey" FOREIGN KEY ("clientId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Booking Booking_professionalId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Booking"
    ADD CONSTRAINT "Booking_professionalId_fkey" FOREIGN KEY ("professionalId") REFERENCES public."Professional"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: Booking Booking_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Booking"
    ADD CONSTRAINT "Booking_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Booking Booking_serviceId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Booking"
    ADD CONSTRAINT "Booking_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."Service"(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: Favorite Favorite_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Favorite"
    ADD CONSTRAINT "Favorite_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Favorite Favorite_userId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Favorite"
    ADD CONSTRAINT "Favorite_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: OpeningHour OpeningHour_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."OpeningHour"
    ADD CONSTRAINT "OpeningHour_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: PasswordResetToken PasswordResetToken_userId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."PasswordResetToken"
    ADD CONSTRAINT "PasswordResetToken_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: EmailOtp EmailOtp_userId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."EmailOtp"
    ADD CONSTRAINT "EmailOtp_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: ProfessionalService ProfessionalService_professionalId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."ProfessionalService"
    ADD CONSTRAINT "ProfessionalService_professionalId_fkey" FOREIGN KEY ("professionalId") REFERENCES public."Professional"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: ProfessionalService ProfessionalService_serviceId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."ProfessionalService"
    ADD CONSTRAINT "ProfessionalService_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."Service"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Professional Professional_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Professional"
    ADD CONSTRAINT "Professional_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Professional Professional_userId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Professional"
    ADD CONSTRAINT "Professional_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: RefreshToken RefreshToken_userId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."RefreshToken"
    ADD CONSTRAINT "RefreshToken_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Review Review_bookingId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Review"
    ADD CONSTRAINT "Review_bookingId_fkey" FOREIGN KEY ("bookingId") REFERENCES public."Booking"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Review Review_clientId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Review"
    ADD CONSTRAINT "Review_clientId_fkey" FOREIGN KEY ("clientId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Review Review_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Review"
    ADD CONSTRAINT "Review_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Review Review_professionalId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Review"
    ADD CONSTRAINT "Review_professionalId_fkey" FOREIGN KEY ("professionalId") REFERENCES public."Professional"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: Notification Notification_userId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Notification"
    ADD CONSTRAINT "Notification_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: SalonImage SalonImage_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."SalonImage"
    ADD CONSTRAINT "SalonImage_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Salon Salon_cityId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Salon"
    ADD CONSTRAINT "Salon_cityId_fkey" FOREIGN KEY ("cityId") REFERENCES public."City"(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: Salon Salon_ownerId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Salon"
    ADD CONSTRAINT "Salon_ownerId_fkey" FOREIGN KEY ("ownerId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Service Service_categoryId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Service"
    ADD CONSTRAINT "Service_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES public."Category"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: Service Service_salonId_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Service"
    ADD CONSTRAINT "Service_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict OpstYKdcpomJ21W3EHEDfxB3ozYD7IipmacDePDeK5WIwPWvkFtINcTf48E2jgZ
-- Messaging between clients and salons/professionals.

CREATE TABLE "Conversation" (
    "id" TEXT NOT NULL,
    "clientId" TEXT NOT NULL,
    "salonId" TEXT NOT NULL,
    "professionalId" TEXT,
    "lastMessageAt" TIMESTAMP(3) WITH TIME ZONE,
    "createdAt" TIMESTAMP(3) WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Conversation_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "Conversation_client_salon_key" UNIQUE ("clientId", "salonId")
);

CREATE INDEX "Conversation_clientId_idx" ON "Conversation"("clientId");
CREATE INDEX "Conversation_salonId_idx" ON "Conversation"("salonId");
CREATE INDEX "Conversation_lastMessageAt_idx" ON "Conversation"("lastMessageAt" DESC);

CREATE TABLE "Message" (
    "id" TEXT NOT NULL,
    "conversationId" TEXT NOT NULL,
    "senderId" TEXT NOT NULL,
    "body" TEXT NOT NULL,
    "attachmentUrl" TEXT,
    "attachmentName" TEXT,
    "attachmentType" TEXT,
    "attachmentKind" TEXT,
    "attachmentSize" INTEGER,
    "readAt" TIMESTAMP(3) WITH TIME ZONE,
    "createdAt" TIMESTAMP(3) WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Message_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "Message_conversationId_createdAt_idx" ON "Message"("conversationId", "createdAt");
CREATE INDEX "Message_senderId_idx" ON "Message"("senderId");

ALTER TABLE "Conversation"
    ADD CONSTRAINT "Conversation_clientId_fkey"
    FOREIGN KEY ("clientId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "Conversation"
    ADD CONSTRAINT "Conversation_salonId_fkey"
    FOREIGN KEY ("salonId") REFERENCES "Salon"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "Conversation"
    ADD CONSTRAINT "Conversation_professionalId_fkey"
    FOREIGN KEY ("professionalId") REFERENCES "Professional"("id") ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE "Message"
    ADD CONSTRAINT "Message_conversationId_fkey"
    FOREIGN KEY ("conversationId") REFERENCES "Conversation"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "Message"
    ADD CONSTRAINT "Message_senderId_fkey"
    FOREIGN KEY ("senderId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Name: Post; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Post" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    "authorId" text NOT NULL,
    "mediaUrl" text NOT NULL,
    "mediaType" text DEFAULT 'IMAGE'::text NOT NULL,
    caption text,
    theme text,
    "likeCount" integer DEFAULT 0 NOT NULL,
    "commentCount" integer DEFAULT 0 NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "Post_pkey" PRIMARY KEY (id)
);

CREATE INDEX "Post_salon_created_idx" ON public."Post" USING btree ("salonId", "createdAt");
CREATE INDEX "Post_theme_created_idx" ON public."Post" USING btree (theme, "createdAt");

CREATE TABLE public."PostLike" (
    "userId" text NOT NULL,
    "postId" text NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "PostLike_pkey" PRIMARY KEY ("userId", "postId")
);

CREATE TABLE public."PostComment" (
    id text NOT NULL,
    "postId" text NOT NULL,
    "userId" text NOT NULL,
    body text NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "PostComment_pkey" PRIMARY KEY (id)
);

CREATE INDEX "PostComment_post_created_idx" ON public."PostComment" USING btree ("postId", "createdAt");

ALTER TABLE ONLY public."Post"
    ADD CONSTRAINT "Post_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE ONLY public."Post"
    ADD CONSTRAINT "Post_authorId_fkey" FOREIGN KEY ("authorId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE ONLY public."PostLike"
    ADD CONSTRAINT "PostLike_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE ONLY public."PostLike"
    ADD CONSTRAINT "PostLike_postId_fkey" FOREIGN KEY ("postId") REFERENCES public."Post"(id) ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE ONLY public."PostComment"
    ADD CONSTRAINT "PostComment_postId_fkey" FOREIGN KEY ("postId") REFERENCES public."Post"(id) ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE ONLY public."PostComment"
    ADD CONSTRAINT "PostComment_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

--
-- Subscriptions (migration 20261206210000_subscriptions)
--

CREATE TABLE public."SubscriptionPlan" (
    id text NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    description text,
    price numeric(10,2) NOT NULL,
    currency text DEFAULT 'MAD'::text NOT NULL,
    interval text DEFAULT 'MONTH'::text NOT NULL,
    "trialDays" integer DEFAULT 7 NOT NULL,
    rank integer DEFAULT 1 NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "SubscriptionPlan_pkey" PRIMARY KEY (id),
    CONSTRAINT "SubscriptionPlan_code_key" UNIQUE (code)
);

CREATE TABLE public."SubscriptionFeature" (
    id text NOT NULL,
    "planId" text NOT NULL,
    "featureKey" text NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "SubscriptionFeature_pkey" PRIMARY KEY (id),
    CONSTRAINT "SubscriptionFeature_plan_feature_key" UNIQUE ("planId", "featureKey")
);

CREATE TABLE public."Subscription" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "planId" text NOT NULL,
    status text DEFAULT 'TRIAL'::text NOT NULL,
    "startedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "trialEndsAt" timestamp(3) with time zone,
    "currentPeriodEnd" timestamp(3) with time zone NOT NULL,
    "cancelledAt" timestamp(3) with time zone,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "Subscription_pkey" PRIMARY KEY (id),
    CONSTRAINT "Subscription_userId_key" UNIQUE ("userId")
);

CREATE TABLE public."SubscriptionPayment" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "subscriptionId" text,
    "planId" text NOT NULL,
    amount numeric(10,2) NOT NULL,
    currency text DEFAULT 'MAD'::text NOT NULL,
    status text DEFAULT 'PENDING'::text NOT NULL,
    provider text DEFAULT 'MANUAL'::text NOT NULL,
    "providerReference" text,
    notes text,
    "verifiedAt" timestamp(3) with time zone,
    "verifiedById" text,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "SubscriptionPayment_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."SubscriptionHistory" (
    id text NOT NULL,
    "subscriptionId" text NOT NULL,
    "userId" text NOT NULL,
    "eventType" text NOT NULL,
    "fromPlanId" text,
    "toPlanId" text,
    details jsonb,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "SubscriptionHistory_pkey" PRIMARY KEY (id)
);

ALTER TABLE ONLY public."SubscriptionFeature"
    ADD CONSTRAINT "SubscriptionFeature_planId_fkey" FOREIGN KEY ("planId") REFERENCES public."SubscriptionPlan"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."SubscriptionPayment"
    ADD CONSTRAINT "SubscriptionPayment_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."SubscriptionPayment"
    ADD CONSTRAINT "SubscriptionPayment_subscriptionId_fkey" FOREIGN KEY ("subscriptionId") REFERENCES public."Subscription"(id) ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE ONLY public."SubscriptionPayment"
    ADD CONSTRAINT "SubscriptionPayment_planId_fkey" FOREIGN KEY ("planId") REFERENCES public."SubscriptionPlan"(id) ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE ONLY public."SubscriptionPayment"
    ADD CONSTRAINT "SubscriptionPayment_verifiedById_fkey" FOREIGN KEY ("verifiedById") REFERENCES public."User"(id) ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE ONLY public."Subscription"
    ADD CONSTRAINT "Subscription_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."Subscription"
    ADD CONSTRAINT "Subscription_planId_fkey" FOREIGN KEY ("planId") REFERENCES public."SubscriptionPlan"(id) ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE ONLY public."SubscriptionHistory"
    ADD CONSTRAINT "SubscriptionHistory_subscriptionId_fkey" FOREIGN KEY ("subscriptionId") REFERENCES public."Subscription"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."SubscriptionHistory"
    ADD CONSTRAINT "SubscriptionHistory_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Business features (migration 20261207200000_business_features)
--

CREATE TABLE public."Department" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    name text NOT NULL,
    description text,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "Department_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."Promotion" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    "serviceId" text,
    title text NOT NULL,
    description text,
    kind text DEFAULT 'PROMOTION'::text NOT NULL,
    "discountType" text DEFAULT 'PERCENT'::text NOT NULL,
    value numeric(10,2) NOT NULL,
    "startsAt" timestamp(3) with time zone NOT NULL,
    "endsAt" timestamp(3) with time zone NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "Promotion_pkey" PRIMARY KEY (id)
);

CREATE INDEX "Promotion_salon_active_idx"
    ON public."Promotion" USING btree ("salonId", "isActive", "startsAt", "endsAt");
CREATE INDEX "Promotion_service_idx" ON public."Promotion" USING btree ("serviceId");

ALTER TABLE public."Service" ADD COLUMN "departmentId" text;
CREATE INDEX "Service_department_idx" ON public."Service" USING btree ("departmentId");

CREATE TABLE public."ProfessionalSchedule" (
    id text NOT NULL,
    "professionalId" text NOT NULL,
    "dayOfWeek" integer NOT NULL,
    "isClosed" boolean DEFAULT false NOT NULL,
    "opensAtMinutes" integer DEFAULT 540 NOT NULL,
    "closesAtMinutes" integer DEFAULT 1200 NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "ProfessionalSchedule_pkey" PRIMARY KEY (id),
    CONSTRAINT "ProfessionalSchedule_day_key" UNIQUE ("professionalId", "dayOfWeek")
);

ALTER TABLE public."Booking" ADD COLUMN "originalPrice" numeric(10,2);
ALTER TABLE public."Booking" ADD COLUMN "discountAmount" numeric(10,2) DEFAULT 0 NOT NULL;
ALTER TABLE public."Booking" ADD COLUMN "promotionId" text;
CREATE INDEX "Booking_promotion_idx" ON public."Booking" USING btree ("promotionId");

ALTER TABLE ONLY public."Department"
    ADD CONSTRAINT "Department_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."Promotion"
    ADD CONSTRAINT "Promotion_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."Promotion"
    ADD CONSTRAINT "Promotion_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."Service"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."Service"
    ADD CONSTRAINT "Service_departmentId_fkey" FOREIGN KEY ("departmentId") REFERENCES public."Department"(id) ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE ONLY public."ProfessionalSchedule"
    ADD CONSTRAINT "ProfessionalSchedule_professionalId_fkey" FOREIGN KEY ("professionalId") REFERENCES public."Professional"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."Booking"
    ADD CONSTRAINT "Booking_promotionId_fkey" FOREIGN KEY ("promotionId") REFERENCES public."Promotion"(id) ON DELETE SET NULL ON UPDATE CASCADE;

--
-- Stories (migration 20261207180000_stories)
--

CREATE TABLE public."Story" (
    id text NOT NULL,
    "salonId" text NOT NULL,
    "authorId" text NOT NULL,
    "mediaUrl" text NOT NULL,
    "mediaType" text DEFAULT 'IMAGE'::text NOT NULL,
    caption text,
    "expiresAt" timestamp(3) with time zone NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "Story_pkey" PRIMARY KEY (id)
);

CREATE INDEX "Story_salon_created_idx" ON public."Story" USING btree ("salonId", "createdAt");
CREATE INDEX "Story_expiry_idx" ON public."Story" USING btree ("expiresAt", "isActive");

CREATE TABLE public."StoryView" (
    "userId" text NOT NULL,
    "storyId" text NOT NULL,
    "viewedAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "StoryView_pkey" PRIMARY KEY ("userId", "storyId")
);

CREATE TABLE public."StoryLike" (
    "userId" text NOT NULL,
    "storyId" text NOT NULL,
    "createdAt" timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "StoryLike_pkey" PRIMARY KEY ("userId", "storyId")
);

CREATE INDEX "StoryLike_storyId_idx" ON public."StoryLike" USING btree ("storyId");

ALTER TABLE ONLY public."Story"
    ADD CONSTRAINT "Story_salonId_fkey" FOREIGN KEY ("salonId") REFERENCES public."Salon"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."Story"
    ADD CONSTRAINT "Story_authorId_fkey" FOREIGN KEY ("authorId") REFERENCES public."User"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."StoryView"
    ADD CONSTRAINT "StoryView_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."StoryView"
    ADD CONSTRAINT "StoryView_storyId_fkey" FOREIGN KEY ("storyId") REFERENCES public."Story"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."StoryLike"
    ADD CONSTRAINT "StoryLike_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE ONLY public."StoryLike"
    ADD CONSTRAINT "StoryLike_storyId_fkey" FOREIGN KEY ("storyId") REFERENCES public."Story"(id) ON DELETE CASCADE ON UPDATE CASCADE;
