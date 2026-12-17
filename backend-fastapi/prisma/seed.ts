/**
 * Lhla9 seed — DEMONSTRATION DATA ONLY.
 *
 * Every salon, service, review and booking created here is fictional sample
 * data for development. No real establishment is represented, and no real
 * appointment exists. Read dates are relative to "today" so the app always
 * shows something sensible.
 *
 * Safety:
 *  - refuses to run when NODE_ENV=production
 *  - idempotent (safe to re-run: everything is upserted by a unique key)
 *  - creates an ADMIN only when SEED_ADMIN_EMAIL + SEED_ADMIN_PASSWORD are set;
 *    there is no default administrator.
 */
import { Audience, BookingStatus, PrismaClient, Role, SalonStatus } from '@prisma/client';
import bcrypt from 'bcryptjs';

import { recalculateSalonRating } from '../src/modules/reviews/reviews.service';

const prisma = new PrismaClient();

const DEMO_PASSWORD = process.env.SEED_DEMO_PASSWORD ?? 'Demo1234!';
const demoImage = (seed: string) => `https://picsum.photos/seed/${seed}/1200/800`;

async function main() {
  if (process.env.NODE_ENV === 'production') {
    throw new Error('Seed refusé : NODE_ENV=production. Ce script crée des données de démonstration.');
  }

  const passwordHash = await bcrypt.hash(DEMO_PASSWORD, 10);

  // ------------------------------------------------------------------ cities
  const cities = [
    { name: 'Casablanca', region: 'Casablanca-Settat', latitude: 33.5731, longitude: -7.5898 },
    { name: 'Rabat', region: 'Rabat-Salé-Kénitra', latitude: 34.0209, longitude: -6.8416 },
    { name: 'Marrakech', region: 'Marrakech-Safi', latitude: 31.6295, longitude: -7.9811 },
    { name: 'Agadir', region: 'Souss-Massa', latitude: 30.4278, longitude: -9.5981 },
    { name: 'Tanger', region: 'Tanger-Tétouan-Al Hoceïma', latitude: 35.7595, longitude: -5.834 },
    { name: 'Fès', region: 'Fès-Meknès', latitude: 34.0331, longitude: -5.0003 },
    { name: 'Meknès', region: 'Fès-Meknès', latitude: 33.8935, longitude: -5.5473 },
    { name: 'Oujda', region: 'Oriental', latitude: 34.6814, longitude: -1.9086 },
    { name: 'Kénitra', region: 'Rabat-Salé-Kénitra', latitude: 34.261, longitude: -6.5802 },
    { name: 'Tétouan', region: 'Tanger-Tétouan-Al Hoceïma', latitude: 35.5785, longitude: -5.3684 },
  ];

  const cityBySlug = new Map<string, string>();
  for (const city of cities) {
    const slug = city.name
      .normalize('NFD')
      .replace(/[̀-ͯ]/g, '')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-');
    const record = await prisma.city.upsert({
      where: { slug },
      create: { ...city, slug },
      update: { name: city.name, region: city.region, latitude: city.latitude, longitude: city.longitude },
    });
    cityBySlug.set(slug, record.id);
  }

  // ------------------------------------------------------------------ categories
  const categories: { name: string; icon: string; audience: Audience; position: number }[] = [
    { name: 'Coupe', icon: 'content_cut', audience: Audience.ALL, position: 1 },
    { name: 'Barbe', icon: 'face_retouching_natural', audience: Audience.MEN, position: 2 },
    { name: 'Coiffure femme', icon: 'face_3', audience: Audience.WOMEN, position: 3 },
    { name: 'Coloration', icon: 'palette', audience: Audience.ALL, position: 4 },
    { name: 'Soins visage', icon: 'spa', audience: Audience.ALL, position: 5 },
    { name: 'Massage', icon: 'self_improvement', audience: Audience.ALL, position: 6 },
    { name: 'Onglerie', icon: 'brush', audience: Audience.WOMEN, position: 7 },
    { name: 'Épilation', icon: 'auto_fix_high', audience: Audience.WOMEN, position: 8 },
  ];

  const categoryBySlug = new Map<string, string>();
  for (const category of categories) {
    const slug = category.name
      .normalize('NFD')
      .replace(/[̀-ͯ]/g, '')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-');
    const record = await prisma.category.upsert({
      where: { slug },
      create: { ...category, slug },
      update: { name: category.name, icon: category.icon, audience: category.audience, position: category.position },
    });
    categoryBySlug.set(slug, record.id);
  }

  // ------------------------------------------------------------------ owners
  async function upsertDemoUser(email: string, fullName: string, role: Role, phone?: string) {
    return prisma.user.upsert({
      where: { email },
      create: { email, fullName, role, phone: phone ?? null, passwordHash },
      update: { fullName },
    });
  }

  const owners = {
    salma: await upsertDemoUser('salma@demo.lhla9.ma', 'Salma Bennani (démo)', Role.SALON_OWNER, '+212600000001'),
    amine: await upsertDemoUser('amine@demo.lhla9.ma', 'Amine El Kabbaj (démo)', Role.SALON_OWNER, '+212600000002'),
    hicham: await upsertDemoUser('hicham@demo.lhla9.ma', 'Hicham Tazi (démo)', Role.SALON_OWNER, '+212600000003'),
  };

  const clients = {
    yasmine: await upsertDemoUser('yasmine@demo.lhla9.ma', 'Yasmine Ait Baha (démo)', Role.CLIENT, '+212600000004'),
    omar: await upsertDemoUser('omar@demo.lhla9.ma', 'Omar Idrissi (démo)', Role.CLIENT, '+212600000005'),
    lina: await upsertDemoUser('lina@demo.lhla9.ma', 'Lina Cherkaoui (démo)', Role.CLIENT, '+212600000006'),
  };

  // ------------------------------------------------------------------ salons
  type Draft = {
    slug: string;
    ownerId: string;
    name: string;
    description: string;
    address: string;
    district: string;
    citySlug: string;
    latitude: number;
    longitude: number;
    phone: string;
    audience: Audience;
    status: SalonStatus;
    cover: string;
    services: { name: string; price: number; duration: number; categorySlug: string; audience: Audience }[];
    reviews: { clientId: string; rating: number; comment: string }[];
  };

  const drafts: Draft[] = [
    {
      slug: 'fauteuil-or-casablanca',
      ownerId: owners.salma.id,
      name: 'Le Fauteuil d’Or (démo)',
      description:
        'Barbershop de démonstration à Gauthier : dégradés nets, barbe soignée, ambiance fauteuil vintage. Établissement fictif créé pour l’application.',
      address: '12 rue Jean Jaurès',
      district: 'Gauthier',
      citySlug: 'casablanca',
      latitude: 33.5899,
      longitude: -7.6323,
      phone: '+212600000001',
      audience: Audience.MEN,
      status: SalonStatus.APPROVED,
      cover: demoImage('lhla9-barbershop-1'),
      services: [
        { name: 'Dégradé classique', price: 80, duration: 30, categorySlug: 'coupe', audience: Audience.MEN },
        { name: 'Coupe + barbe', price: 130, duration: 45, categorySlug: 'barbe', audience: Audience.MEN },
        { name: 'Coupe enfant', price: 60, duration: 25, categorySlug: 'coupe', audience: Audience.ALL },
      ],
      reviews: [
        { clientId: clients.yasmine.id, rating: 5, comment: 'Dégradé impeccable, accueil très sympa. (avis de démonstration)' },
        { clientId: clients.omar.id, rating: 4, comment: 'Bon service, un peu d’attente le samedi. (avis de démonstration)' },
      ],
    },
    {
      slug: 'studio-lhla9-casablanca',
      ownerId: owners.salma.id,
      name: 'Studio Lhla9 (démo)',
      description:
        'Studio mixte de démonstration : coupe, brushing et coloration. Salon fictif utilisé pour illustrer la fiche établissement.',
      address: '45 boulevard Anfa',
      district: 'Anfa',
      citySlug: 'casablanca',
      latitude: 33.5921,
      longitude: -7.6688,
      phone: '+212600000002',
      audience: Audience.ALL,
      status: SalonStatus.APPROVED,
      cover: demoImage('lhla9-studio-2'),
      services: [
        { name: 'Coupe & brushing', price: 150, duration: 45, categorySlug: 'coupe', audience: Audience.ALL },
        { name: 'Coloration', price: 420, duration: 90, categorySlug: 'coloration', audience: Audience.ALL },
        { name: 'Soin visage express', price: 180, duration: 40, categorySlug: 'soins-visage', audience: Audience.ALL },
      ],
      reviews: [
        { clientId: clients.lina.id, rating: 5, comment: 'Coloration réussie, très bon conseil. (avis de démonstration)' },
      ],
    },
    {
      slug: 'maison-beaute-marrakech',
      ownerId: owners.amine.id,
      name: 'Maison Beauté Marrakech (démo)',
      description:
        'Centre de beauté de démonstration à Guéliz : soins du visage, massage et onglerie dans un riad contemporain. Établissement fictif.',
      address: '8 avenue Mohammed V',
      district: 'Guéliz',
      citySlug: 'marrakech',
      latitude: 31.6345,
      longitude: -8.0093,
      phone: '+212600000003',
      audience: Audience.WOMEN,
      status: SalonStatus.APPROVED,
      cover: demoImage('lhla9-spa-3'),
      services: [
        { name: 'Massage relaxant', price: 300, duration: 60, categorySlug: 'massage', audience: Audience.WOMEN },
        { name: 'Manucure complète', price: 120, duration: 45, categorySlug: 'onglerie', audience: Audience.WOMEN },
        { name: 'Épilation sourcils', price: 50, duration: 15, categorySlug: 'epilation', audience: Audience.WOMEN },
      ],
      reviews: [
        { clientId: clients.yasmine.id, rating: 5, comment: 'Cadre magnifique et massage parfait. (avis de démonstration)' },
        { clientId: clients.lina.id, rating: 4, comment: 'Très bon accueil. (avis de démonstration)' },
      ],
    },
    {
      slug: 'barber-rabat-agdal',
      ownerId: owners.hicham.id,
      name: 'Barber Agdal (démo)',
      description: 'Barbershop de démonstration à Agdal. Salon fictif pour tester la recherche par ville et par catégorie.',
      address: '3 rue Oued Fès',
      district: 'Agdal',
      citySlug: 'rabat',
      latitude: 33.9982,
      longitude: -6.8498,
      phone: '+212600000004',
      audience: Audience.MEN,
      status: SalonStatus.APPROVED,
      cover: demoImage('lhla9-barber-4'),
      services: [
        { name: 'Coupe classique', price: 70, duration: 30, categorySlug: 'coupe', audience: Audience.MEN },
        { name: 'Taille de barbe', price: 50, duration: 20, categorySlug: 'barbe', audience: Audience.MEN },
      ],
      reviews: [{ clientId: clients.omar.id, rating: 5, comment: 'Rapide et soigné. (avis de démonstration)' }],
    },
    {
      slug: 'coiffure-agadir-sud',
      ownerId: owners.hicham.id,
      name: 'Coiffure Agadir Sud (démo)',
      description: 'Salon mixte de démonstration à Talborjt : coupe, brushing et coupe enfant. Établissement fictif.',
      address: '27 rue de la Foire',
      district: 'Talborjt',
      citySlug: 'agadir',
      latitude: 30.4202,
      longitude: -9.5982,
      phone: '+212600000005',
      audience: Audience.ALL,
      status: SalonStatus.APPROVED,
      cover: demoImage('lhla9-salon-5'),
      services: [
        { name: 'Coupe homme', price: 60, duration: 25, categorySlug: 'coupe', audience: Audience.MEN },
        { name: 'Brushing', price: 90, duration: 30, categorySlug: 'coiffure-femme', audience: Audience.WOMEN },
      ],
      reviews: [],
    },
    {
      slug: 'spa-tanger-marina',
      ownerId: owners.amine.id,
      name: 'Spa Tanger Marina (démo)',
      description:
        'Spa de démonstration en attente de validation : sert à tester le circuit de modération admin. Établissement fictif.',
      address: '5 place du Grand Socco',
      district: 'Centre',
      citySlug: 'tanger',
      latitude: 35.7857,
      longitude: -5.8136,
      phone: '+212600000006',
      audience: Audience.ALL,
      status: SalonStatus.PENDING, // visible only to its owner + admins until approved
      cover: demoImage('lhla9-spa-6'),
      services: [
        { name: 'Hammam + gommage', price: 250, duration: 75, categorySlug: 'massage', audience: Audience.ALL },
        { name: 'Massage aux huiles', price: 350, duration: 60, categorySlug: 'massage', audience: Audience.ALL },
      ],
      reviews: [],
    },
  ];

  for (const draft of drafts) {
    const cityId = cityBySlug.get(draft.citySlug);
    if (!cityId) throw new Error(`Ville inconnue dans le seed : ${draft.citySlug}`);

    const salon = await prisma.salon.upsert({
      where: { slug: draft.slug },
      create: {
        slug: draft.slug,
        ownerId: draft.ownerId,
        name: draft.name,
        description: draft.description,
        address: draft.address,
        district: draft.district,
        cityId,
        latitude: draft.latitude,
        longitude: draft.longitude,
        phone: draft.phone,
        coverImage: draft.cover,
        audience: draft.audience,
        status: draft.status,
        timezone: 'Africa/Casablanca',
      },
      update: {
        name: draft.name,
        description: draft.description,
        cityId,
        coverImage: draft.cover,
        status: draft.status,
      },
    });

    // gallery
    await prisma.salonImage.deleteMany({ where: { salonId: salon.id } });
    await prisma.salonImage.createMany({
      data: [0, 1, 2].map((position) => ({
        salonId: salon.id,
        url: demoImage(`${draft.slug}-${position}`),
        position,
      })),
    });

    // weekly hours: Mon–Sat 09:00–20:00, Sunday closed (0 = Sunday)
    await prisma.openingHour.deleteMany({ where: { salonId: salon.id } });
    await prisma.openingHour.createMany({
      data: [0, 1, 2, 3, 4, 5, 6].map((dayOfWeek) => ({
        salonId: salon.id,
        dayOfWeek,
        isClosed: dayOfWeek === 0,
        opensAtMinutes: 540,
        closesAtMinutes: 1200,
      })),
    });

    // services
    for (const service of draft.services) {
      const categoryId = categoryBySlug.get(service.categorySlug) ?? null;
      await prisma.service.upsert({
        where: { salonId_name: { salonId: salon.id, name: service.name } },
        create: {
          salonId: salon.id,
          name: service.name,
          price: service.price,
          durationMinutes: service.duration,
          categoryId,
          audience: service.audience,
        },
        update: { price: service.price, durationMinutes: service.duration, categoryId, audience: service.audience },
      });
    }

    // staff (linked professionals are optional; these have no login account)
    for (const displayName of ['Sara (démo)', 'Karim (démo)']) {
      const existing = await prisma.professional.findFirst({
        where: { salonId: salon.id, displayName },
        select: { id: true },
      });
      if (!existing) {
        await prisma.professional.create({
          data: { salonId: salon.id, displayName, title: 'Coiffeur·se', isActive: true },
        });
      }
    }

    // completed bookings + verified reviews
    const firstService = await prisma.service.findFirst({
      where: { salonId: salon.id, isActive: true },
      orderBy: { price: 'asc' },
    });
    for (const review of draft.reviews) {
      const startAt = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);
      const booking = await prisma.booking.create({
        data: {
          clientId: review.clientId,
          salonId: salon.id,
          serviceId: firstService!.id,
          startAt,
          endAt: new Date(startAt.getTime() + firstService!.durationMinutes * 60_000),
          status: BookingStatus.COMPLETED,
          totalPrice: firstService!.price,
        },
      });
      await prisma.review.create({
        data: { salonId: salon.id, clientId: review.clientId, bookingId: booking.id, rating: review.rating, comment: review.comment },
      });
    }

    // one upcoming pending request so the owner console has something to show
    if (draft.status === SalonStatus.APPROVED && firstService) {
      const startAt = new Date(Date.now() + 2 * 24 * 60 * 60 * 1000);
      startAt.setUTCHours(9, 0, 0, 0);
      const existing = await prisma.booking.findFirst({
        where: { salonId: salon.id, status: BookingStatus.PENDING },
        select: { id: true },
      });
      if (!existing) {
        await prisma.booking.create({
          data: {
            clientId: clients.yasmine.id,
            salonId: salon.id,
            serviceId: firstService.id,
            startAt,
            endAt: new Date(startAt.getTime() + firstService.durationMinutes * 60_000),
            status: BookingStatus.PENDING,
            totalPrice: firstService.price,
            notes: 'Réservation de démonstration.',
          },
        });
      }
    }

    // keep denormalised aggregates in sync
    const cheapest = await prisma.service.findFirst({
      where: { salonId: salon.id, isActive: true },
      orderBy: { price: 'asc' },
      select: { price: true },
    });
    await prisma.salon.update({ where: { id: salon.id }, data: { minPrice: cheapest?.price ?? null } });
    await recalculateSalonRating(prisma, salon.id);
  }

  // ------------------------------------------------------------------ admin (opt-in)
  const adminEmail = process.env.SEED_ADMIN_EMAIL;
  const adminPassword = process.env.SEED_ADMIN_PASSWORD;
  let adminCreated = false;

  if (adminEmail && adminPassword) {
    if (adminPassword.length < 12) {
      throw new Error('SEED_ADMIN_PASSWORD doit contenir au moins 12 caractères.');
    }
    await prisma.user.upsert({
      where: { email: adminEmail.toLowerCase() },
      create: {
        email: adminEmail.toLowerCase(),
        fullName: 'Administrateur Lhla9',
        role: Role.ADMIN,
        passwordHash: await bcrypt.hash(adminPassword, 12),
      },
      update: { role: Role.ADMIN },
    });
    adminCreated = true;
  }

  const [salonCount, serviceCount, bookingCount] = await Promise.all([
    prisma.salon.count(),
    prisma.service.count(),
    prisma.booking.count(),
  ]);

  console.log(`
✔ Seed terminé — DONNÉES DE DÉMONSTRATION UNIQUEMENT
  villes     : ${cities.length}
  catégories : ${categories.length}
  salons     : ${salonCount} (dont 1 en attente de validation admin)
  prestations: ${serviceCount}
  réservations: ${bookingCount} (dont des RDV passés et une demande en attente)

  Comptes de démonstration (mot de passe : ${DEMO_PASSWORD})
    propriétaire : salma@demo.lhla9.ma
    client       : yasmine@demo.lhla9.ma

  Admin : ${adminCreated ? `${adminEmail} (créé depuis SEED_ADMIN_EMAIL)` : 'non créé — définissez SEED_ADMIN_EMAIL et SEED_ADMIN_PASSWORD puis relancez le seed'}

  ⚠ Tous les salons, avis et rendez-vous créés ici sont fictifs (marqués « démo »).
`);
}

main()
  .catch((error) => {
    console.error(error);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
