/// Lamsa UI translations.
///
/// The app is authored in French: the French text is the source string and the
/// key of [kStrings]. [translate] returns English or Darija (Arabic script)
/// for a source string, and the source itself when the UI is in French.
///
/// Adding a new UI sentence: keep it in French in the widget and add its
/// English + Darija translations here (or a pattern below when it embeds data).
const Map<String, ({String en, String ar})> kStrings = {
  // ── Navigation & shell ────────────────────────────────────────────────────
  'Accueil': (en: 'Home', ar: 'الرئيسية'),
  'Explorer': (en: 'Explore', ar: 'استكشف'),
  'Favoris': (en: 'Favorites', ar: 'المفضلة'),
  'Voir le salon': (en: 'View salon', ar: 'شوف الصالون'),
  'Votre agenda': (en: 'Your agenda', ar: 'أجندتك'),
  'Votre sélection': (en: 'Your selection', ar: 'اختياراتك'),
  'Réservations': (en: 'Bookings', ar: 'الحجوزات'),
  'Profil': (en: 'Profile', ar: 'الحساب'),
  'Réserver une prestation': (en: 'Book a service', ar: 'احجز خدمة'),
  'Seuls les clients peuvent réserver.': (
    en: 'Only clients can book.',
    ar: 'غير العملاء لي يقدرو يحجزو.',
  ),
  'Réservation réservée aux clients': (
    en: 'Booking is for clients',
    ar: 'الحجز خاص بالعملاء',
  ),
  'Seuls les clients peuvent appeler les professionnels.': (
    en: 'Only clients can call professionals.',
    ar: 'غير العملاء لي يقدرو يعيطو على المهنيين.',
  ),
  'Gérer mon salon': (en: 'Manage my salon', ar: 'سيّر الصالون ديالك'),
  'Tous les outils sont inclus gratuitement.': (
    en: 'All tools are included for free.',
    ar: 'جميع الأدوات متوفرة بالمجان.',
  ),

  // ── Common actions ───────────────────────────────────────────────────────
  'Réessayer': (en: 'Try again', ar: 'عاود المحاولة'),
  'Actualiser': (en: 'Refresh', ar: 'حدّث'),
  'Rechercher': (en: 'Search', ar: 'قلب'),
  'Ma ville': (en: 'My city', ar: 'مدينتي'),
  'Annuler': (en: 'Cancel', ar: 'إلغاء'),
  'Continuer': (en: 'Continue', ar: 'كمل'),
  'Retour': (en: 'Back', ar: 'رجوع'),
  'Voir tout': (en: 'See all', ar: 'شوف الكل'),
  'Se connecter': (en: 'Sign in', ar: 'تسجيل الدخول'),
  'Voir': (en: 'View', ar: 'شوف'),
  'Aucun salon géolocalisé dans cette ville pour le moment.': (en: 'No geolocated salon in this city yet.', ar: 'ما كاين حتى صالون محدد فالخريطة فهاد المدينة دابا.'),
  'Aucune adresse sur la carte': (en: 'No addresses on the map', ar: 'ما كاين حتى عنوان فالخريطة'),
  'Touchez un point pour voir le salon': (en: 'Tap a pin to see the salon', ar: 'دق على نقطة باش تشوف الصالون'),
  'Recentrer': (en: 'Recenter', ar: 'توسيط'),
  'Tout le Maroc': (en: 'All Morocco', ar: 'كامل المغرب'),
  'Carte': (en: 'Map', ar: 'الخريطة'),
  'Se déconnecter': (en: 'Sign out', ar: 'تسجيل الخروج'),
  'Créer un compte': (en: 'Create an account', ar: 'دير حساب'),
  'Découvrir': (en: 'Discover', ar: 'اكتشف'),
  'Réserver': (en: 'Book', ar: 'احجز'),
  'Réserver maintenant': (en: 'Book now', ar: 'احجز دابا'),
  'Bientôt': (en: 'Soon', ar: 'قريباً'),
  'Prestations bientôt disponibles': (
    en: 'Services coming soon',
    ar: 'الخدمات قريباً',
  ),
  'Envoyer le lien': (en: 'Send the link', ar: 'صيفط الرابط'),
  'Publier mon avis': (en: 'Publish my review', ar: 'نشر التقييم'),
  'Partager': (en: 'Share', ar: 'شارك'),
  'Appeler': (en: 'Call', ar: 'اتصل'),
  'Itinéraire': (en: 'Directions', ar: 'الاتجاهات'),
  'Garder': (en: 'Keep', ar: 'خليها'),
  'Réinitialiser': (en: 'Reset', ar: 'إعادة تعيين'),
  'Afficher les résultats': (en: 'Show results', ar: 'ورّي النتائج'),
  'Utiliser': (en: 'Use', ar: 'استعمل'),
  'Passer': (en: 'Skip', ar: 'تجاوز'),
  'Suivant': (en: 'Next', ar: 'التالي'),
  'Commencer': (en: 'Start', ar: 'ابدأ'),
  'Fermer': (en: 'Close', ar: 'سد'),
  'Aide & support': (en: 'Help & support', ar: 'المساعدة والدعم'),
  'Questions fréquentes': (en: 'Frequently asked questions', ar: 'أسئلة شائعة'),
  'Le centre d’aide arrive bientôt.': (
    en: 'The help center is coming soon.',
    ar: 'مركز المساعدة قريباً.',
  ),

  // ── Greetings & home ─────────────────────────────────────────────────────
  'Bonjour': (en: 'Good morning', ar: 'صباح الخير'),
  'Bel après-midi': (en: 'Good afternoon', ar: 'مسا الخير'),
  'Bonsoir': (en: 'Good evening', ar: 'مسا الخير'),
  'Votre prochain moment de beauté commence ici.': (
    en: 'Your next beauty moment starts here.',
    ar: 'لحظة الجمال الجاية ديالك كتبدا هنا.',
  ),
  'Choisir une ville': (en: 'Choose a city', ar: 'اختار مدينة'),
  'Me localiser': (en: 'Locate me', ar: 'حدد موقعي'),
  'Près de moi': (en: 'Near me', ar: 'قريب مني'),
  'Rechercher un salon, un soin…': (
    en: 'Search a salon, a treatment…',
    ar: 'قلّب على صالون ولا خدمة…',
  ),
  'L’ART DU SOIN': (en: 'THE ART OF CARE', ar: 'فن العناية'),
  'Votre rituel beauté\ncommence ici': (
    en: 'Your beauty ritual\nstarts here',
    ar: 'روتين الجمال ديالك\nكيبدا هنا',
  ),
  'Des adresses choisies, des experts passionnés.': (
    en: 'Hand-picked addresses, passionate experts.',
    ar: 'عناوين مختارة وخبراء متحمسين.',
  ),
  'Explorer les salons': (en: 'Explore salons', ar: 'استكشف الصالونات'),
  'Toutes les adresses sont dans la sélection Top Rated.': (en: 'Every address is in the Top Rated selection.', ar: 'جميع العناوين كاينين فاختيار الأعلى تقييماً.'),
  'Les autres salons': (en: 'Other salons', ar: 'صالونات أخرى'),
  'Tous les salons': (en: 'All salons', ar: 'جميع الصالونات'),
  'Les adresses les mieux notées par la communauté.': (en: 'The community’s highest-rated addresses.', ar: 'العناوين اللي عندها أعلى تقييم عند المجتمع.'),
  'Top Rated': (en: 'Top Rated', ar: 'الأعلى تقييماً'),
  'Tous': (en: 'All', ar: 'الكل'),
  'Hommes': (en: 'Men', ar: 'الرجال'),
  'Femmes': (en: 'Women', ar: 'النساء'),
  'NOS SERVICES': (en: 'OUR SERVICES', ar: 'خدماتنا'),
  'Tous les services': (en: 'All services', ar: 'جميع الخدمات'),
  'Barbier, massage, beauté et bien-être.': (
    en: 'Barber, massage, beauty and wellness.',
    ar: 'حلاقة، مساج، تجميل ورفاهية.',
  ),
  'PRESTATIONS': (en: 'SERVICES', ar: 'الخدمات'),
  'À réserver maintenant': (en: 'Book right now', ar: 'احجز دابا'),
  'Les prestations des adresses disponibles.': (
    en: 'Services from available addresses.',
    ar: 'خدمات الصالونات المتوفرة.',
  ),
  'SÉLECTION LAMSA': (en: 'LAMSA SELECTION', ar: 'اختيار LAMSA'),
  'Adresses en vedette': (en: 'Featured addresses', ar: 'عناوين مميزة'),
  'Nos coups de cœur du moment.': (
    en: 'Our current favorites.',
    ar: 'المفضلين ديالنا دابا.',
  ),
  'EXPERTS': (en: 'EXPERTS', ar: 'الخبراء'),
  'Top professionnels': (en: 'Top professionals', ar: 'أفضل المحترفين'),
  'Les équipes des adresses les mieux notées.': (
    en: 'The teams from the best-rated addresses.',
    ar: 'فرق الصالونات اللي عندها أحسن التقييمات.',
  ),
  'BONS PLANS': (en: 'GREAT DEALS', ar: 'عروض مزيانة'),
  'À petits prix': (en: 'At low prices', ar: 'بأثمنة مزيانة'),
  'La beauté accessible, sans compromis.': (
    en: 'Beauty within reach, without compromise.',
    ar: 'الجمال فمتناول يدك، بلا تنازلات.',
  ),
  'PRÈS DE VOUS': (en: 'NEAR YOU', ar: 'قريب منك'),
  'Triés par distance réelle.': (
    en: 'Sorted by real distance.',
    ar: 'مرتبين حسب المسافة الحقيقية.',
  ),
  'Activez votre position pour affiner.': (
    en: 'Enable your location to refine.',
    ar: 'فعّل موقعك باش نضبطو النتائج.',
  ),
  'LAMSA · L’excellence beauté au Maroc': (
    en: 'LAMSA · Beauty excellence in Morocco',
    ar: 'LAMSA · التميز في الجمال بالمغرب',
  ),
  'Position activée — salons triés par distance.': (
    en: 'Location enabled — salons sorted by distance.',
    ar: 'تحدد الموقع — الصالونات مرتبين حسب المسافة.',
  ),
  'Impossible de récupérer votre position.': (
    en: 'Unable to get your location.',
    ar: 'ما قدرناش نلقاو الموقع ديالك.',
  ),

  // ── Service categories (API data mapped for display) ─────────────────────
  'Coupe': (en: 'Haircut', ar: 'الحلاقة'),
  'Barbe': (en: 'Beard', ar: 'اللحية'),
  'Coiffure femme': (en: 'Women’s hair', ar: 'تصفيف الشعر النسائي'),
  'Coloration': (en: 'Coloring', ar: 'الصباغة'),
  'Soins visage': (en: 'Facial care', ar: 'العناية بالوجه'),
  'Massage': (en: 'Massage', ar: 'المساج'),
  'Onglerie': (en: 'Nails', ar: 'الأظافر'),
  'Épilation': (en: 'Waxing', ar: 'إزالة الشعر'),
  'Coupes & dégradés': (en: 'Cuts & fades', ar: 'قصات وتدريجات'),
  'Barbe & rasage': (en: 'Beard & shaving', ar: 'اللحية والحلاقة'),
  'Brushing & coiffage': (en: 'Blow-dry & styling', ar: 'براشينغ وتصفيف'),
  'Couleur & mèches': (en: 'Color & highlights', ar: 'لون وخصلات'),
  'Soins du visage': (en: 'Facial care', ar: 'العناية بالوجه'),
  'Détente & bien-être': (en: 'Relaxation & wellness', ar: 'استرخاء وراحة'),
  'Manucure & pédicure': (en: 'Manicure & pedicure', ar: 'مانيكير وباديكير'),
  'Épilation & cire': (en: 'Waxing & hair removal', ar: 'إزالة الشعر بالشمع'),
  'Prestations': (en: 'Services', ar: 'الخدمات'),

  // ── Explore / filters ────────────────────────────────────────────────────
  'Salon, soin, quartier…': (
    en: 'Salon, treatment, district…',
    ar: 'صالون، خدمة، حي…',
  ),
  'Filtres': (en: 'Filters', ar: 'الفلاتر'),
  'Trier par': (en: 'Sort by', ar: 'رتّب حسب'),
  'Recommandés': (en: 'Recommended', ar: 'موصى به'),
  'Mieux notés': (en: 'Best rated', ar: 'الأعلى تقييماً'),
  'Prix croissant': (en: 'Price: low to high', ar: 'الثمن: من الأقل'),
  'Prix décroissant': (en: 'Price: high to low', ar: 'الثمن: من الأعلى'),
  'Budget maximum': (en: 'Maximum budget', ar: 'الميزانية القصوى'),
  'Tous les soins': (en: 'All treatments', ar: 'جميع الخدمات'),
  'Catégories': (en: 'Categories', ar: 'الفئات'),
  'Tout': (en: 'All', ar: 'الكل'),
  'Toutes les villes': (en: 'All cities', ar: 'جميع المدن'),
  'Aucun résultat': (en: 'No results', ar: 'ما كاينش نتائج'),
  'Essayez un autre mot-clé, une autre ville ou élargissez vos filtres.': (
    en: 'Try another keyword or city, or widen your filters.',
    ar: 'جرب كلمة أخرى ولا مدينة أخرى، ولا وسّع الفلاتر.',
  ),
  'Des adresses réelles, publiées par leurs propriétaires.': (
    en: 'Real addresses, published by their owners.',
    ar: 'عناوين حقيقية، منشورة من أصحابها.',
  ),
  'Serveur injoignable': (en: 'Server unreachable', ar: 'الخادم ما كاينش'),
  'Vérifiez que l’API Lamsa est démarrée.': (
    en: 'Check that the Lamsa API is running.',
    ar: 'تأكد أن API ديال Lamsa خدام.',
  ),

  // ── Salon card / detail ──────────────────────────────────────────────────
  'Nouveau': (en: 'New', ar: 'جديد'),
  'Nouveau salon.': (en: 'New salon.', ar: 'صالون جديد.'),
  'Populaire': (en: 'Popular', ar: 'مشهور'),
  'Prix sur demande': (en: 'Price on request', ar: 'الثمن عند الطلب'),
  'Sur devis': (en: 'On quote', ar: 'على الطلب'),
  'À PARTIR DE': (en: 'STARTING FROM', ar: 'ابتداءً من'),
  'TARIF': (en: 'PRICE', ar: 'الثمن'),
  'Ajouter aux favoris': (en: 'Add to favorites', ar: 'زيد فالمفضلة'),
  'Retirer des favoris': (en: 'Remove from favorites', ar: 'حيّد من المفضلة'),
  'Salon actif': (en: 'Active salon', ar: 'صالون نشط'),
  'Fermé': (en: 'Closed', ar: 'مغلق'),
  'Horaires non renseignés': (
    en: 'Hours not provided',
    ar: 'الأوقات ما مدخلةش',
  ),
  'Horaires non renseignés.': (
    en: 'Hours not provided.',
    ar: 'الأوقات ما مدخلةش.',
  ),
  'Professionnels': (en: 'Professionals', ar: 'المحترفين'),
  'Services & tarifs': (en: 'Services & prices', ar: 'الخدمات والأثمنة'),
  'ÉQUIPE': (en: 'TEAM', ar: 'الفريق'),
  'AVIS': (en: 'REVIEWS', ar: 'التقييمات'),
  'ADRESSE': (en: 'ADDRESS', ar: 'العنوان'),
  'HORAIRES': (en: 'OPENING HOURS', ar: 'أوقات العمل'),
  'GALERIE': (en: 'GALLERY', ar: 'المعرض'),
  'DISPONIBILITÉS': (en: 'AVAILABILITY', ar: 'التوفر'),
  'Prochains créneaux': (en: 'Next slots', ar: 'المواعيد القادمة'),
  'Quand nous trouver': (en: 'When to find us', ar: 'فوقاش تلقانا'),
  'Nous rendre visite': (en: 'Visit us', ar: 'زورونا'),
  'L’ambiance': (en: 'The atmosphere', ar: 'الجو'),
  'Ils en parlent': (en: 'What they say', ar: 'شنو كيقولو'),
  'Note globale du salon': (
    en: 'Overall salon rating',
    ar: 'التقييم العام للصالون',
  ),
  'Aucun avis pour le moment. Soyez le premier à partager votre expérience.': (
    en: 'No reviews yet. Be the first to share your experience.',
    ar: 'ما كاينش تقييمات دابا. كون أول واحد يشارك تجربته.',
  ),
  'Pas encore d’avis': (en: 'No reviews yet', ar: 'ما كاينش تقييمات'),
  'Aujourd’hui': (en: 'Today', ar: 'اليوم'),
  'Réservez directement votre moment.': (
    en: 'Book your moment directly.',
    ar: 'احجز لحظتك مباشرة.',
  ),
  'Adresse copiée dans le presse-papiers.': (
    en: 'Address copied to clipboard.',
    ar: 'العنوان تنسخ.',
  ),
  'Ajouté à vos favoris.': (
    en: 'Added to your favorites.',
    ar: 'تزاد فالمفضلة.',
  ),
  'Retiré de vos favoris.': (
    en: 'Removed from your favorites.',
    ar: 'تحيّد من المفضلة.',
  ),
  'Impossible d’appeler ce numéro.': (
    en: 'Unable to call this number.',
    ar: 'ما قدرناش نتصلو بهاد الرقم.',
  ),
  'Impossible d’ouvrir la carte.': (
    en: 'Unable to open the map.',
    ar: 'ما قدرناش نحلو الخريطة.',
  ),
  'En attente': (en: 'Pending', ar: 'في الانتظار'),

  // ── Booking flow ─────────────────────────────────────────────────────────
  'Choisissez votre soin': (
    en: 'Choose your treatment',
    ar: 'اختار الخدمة ديالك',
  ),
  'Aucune prestation': (en: 'No services', ar: 'ما كاينش خدمات'),
  'Promotion en cours': (en: 'Current promotion', ar: 'عرض خاص دابا'),
  'Promotion appliquée': (en: 'Promotion applied', ar: 'العرض مطبق'),
  'Prix initial': (en: 'Original price', ar: 'الثمن الأصلي'),
  'Offre valable sur toutes les prestations': (
    en: 'Valid on all services',
    ar: 'صالح على جميع الخدمات',
  ),
  'Offre valable sur cette prestation': (
    en: 'Valid on this service',
    ar: 'صالح على هاد الخدمة',
  ),
  'Ce salon n’a pas encore publié ses prestations.': (
    en: 'This salon has not published its services yet.',
    ar: 'هاد الصالون ما نشرش الخدمات ديالو دابا.',
  ),
  'Avec qui ?': (en: 'With whom?', ar: 'مع من؟'),
  'Peu importe': (en: 'Anyone', ar: 'أي واحد'),
  'Facultatif — laissez le salon choisir pour vous.': (
    en: 'Optional — let the salon choose for you.',
    ar: 'اختياري — خلي الصالون يختار ليك.',
  ),
  'Le salon choisira le professionnel idéal': (
    en: 'The salon will choose the ideal professional',
    ar: 'الصالون غادي يختار المحترف المناسب',
  ),
  'Choisissez le moment qui vous convient.': (
    en: 'Choose the time that suits you.',
    ar: 'اختار الوقت اللي يناسبك.',
  ),
  'Date & créneau': (en: 'Date & slot', ar: 'التاريخ والموعد'),
  'Date': (en: 'Date', ar: 'التاريخ'),
  'Essayez une autre date.': (en: 'Try another date.', ar: 'جرب تاريخ آخر.'),
  'Aucun créneau disponible': (en: 'No slots available', ar: 'ما كاينش مواعيد متوفرة'),
  'Recherche des créneaux…': (en: 'Finding slots…', ar: 'كنقلب على المواعيد…'),
  'Choisissez une date pour voir les horaires.': (en: 'Choose a date to see the times.', ar: 'ختار تاريخ باش تشوف المواعيد.'),
  'Votre créneau': (en: 'Your slot', ar: 'الموعد ديالك'),
  'Soir': (en: 'Evening', ar: 'المسا'),
  'Après-midi': (en: 'Afternoon', ar: 'العشية'),
  'Matin': (en: 'Morning', ar: 'الصباح'),
  'Date & heure': (en: 'Date & time', ar: 'التاريخ والوقت'),
  'Auj.': (en: 'Today', ar: 'اليوم'),
  'Lun': (en: 'Mon', ar: 'اثنين'),
  'Mar': (en: 'Tue', ar: 'ثلاثاء'),
  'Mer': (en: 'Wed', ar: 'أربعاء'),
  'Jeu': (en: 'Thu', ar: 'خميس'),
  'Ven': (en: 'Fri', ar: 'جمعة'),
  'Sam': (en: 'Sat', ar: 'سبت'),
  'Dim': (en: 'Sun', ar: 'أحد'),
  'Heure': (en: 'Time', ar: 'الوقت'),
  'Aucun créneau disponible ce jour-là.': (
    en: 'No slot available that day.',
    ar: 'ما كاينش موعد متوفر فهاد النهار.',
  ),
  'Impossible de charger les créneaux.': (
    en: 'Unable to load slots.',
    ar: 'ما قدرناش نحملو المواعيد.',
  ),
  'Sélectionnez d’abord une date.': (
    en: 'Select a date first.',
    ar: 'اختار التاريخ الأول.',
  ),
  'La disponibilité est confirmée par le salon après votre demande.': (
    en: 'Availability is confirmed by the salon after your request.',
    ar: 'الصالون كيأكد التوفر من بعد الطلب ديالك.',
  ),
  'Presque terminé': (en: 'Almost done', ar: 'باقي شوية'),
  'VÉRIFICATION': (en: 'CHECK', ar: 'التحقق'),
  'Prestation': (en: 'Service', ar: 'الخدمة'),
  'Professionnel': (en: 'Professional', ar: 'المحترف'),
  'Durée': (en: 'Duration', ar: 'المدة'),
  'Total': (en: 'Total', ar: 'المجموع'),
  'Vérifiez les informations avant de confirmer votre demande.': (
    en: 'Check the information before confirming your request.',
    ar: 'تأكد من المعلومات قبل ما تأكد الطلب ديالك.',
  ),
  'Votre demande sera envoyée au salon. Vous serez notifié dès la confirmation du créneau.':
      (
        en: 'Your request will be sent to the salon. You will be notified once the slot is confirmed.',
        ar: 'الطلب ديالك غادي يتصيفط للصالون. غادي تتعلم ملي يتأكد الموعد.',
      ),
  'Aucun paiement n’est demandé maintenant.': (
    en: 'No payment is required now.',
    ar: 'ما كاينش خلاص مطلوب دابا.',
  ),
  'Impossible d’enregistrer la réservation pour le moment.': (
    en: 'Unable to save the booking right now.',
    ar: 'ما قدرناش نسجلو الحجز دابا.',
  ),
  'Demande envoyée': (en: 'Request sent', ar: 'الطلب تصيفط'),
  'Statut : en attente de confirmation': (
    en: 'Status: awaiting confirmation',
    ar: 'الحالة: في انتظار التأكيد',
  ),
  'Votre créneau est réservé en attente de confirmation par le salon.': (
    en: 'Your slot is booked and awaiting confirmation from the salon.',
    ar: 'الموعد ديالك محجوز وفانتظار تأكيد الصالون.',
  ),
  'Voir mes réservations': (en: 'See my bookings', ar: 'شوف الحجوزات ديالي'),
  'Retour à l’accueil': (en: 'Back to home', ar: 'رجوع للرئيسية'),

  // ── Favorites ────────────────────────────────────────────────────────────
  'Aucun favori': (en: 'No favorites', ar: 'ما كاينش مفضلة'),
  'Vos favoris vous attendent': (
    en: 'Your favorites are waiting',
    ar: 'المفضلة ديالك كتسناك',
  ),
  'Connectez-vous pour retrouver vos adresses.': (
    en: 'Sign in to find your addresses.',
    ar: 'دخل باش تلقى العناوين ديالك.',
  ),
  'Connectez-vous pour enregistrer vos salons préférés et les retrouver ici.': (
    en: 'Sign in to save your favorite salons and find them here.',
    ar: 'دخل باش تسجل الصالونات المفضلة ديالك وتلقاهم هنا.',
  ),
  'Ajoutez un salon avec le cœur pour le retrouver ici.': (
    en: 'Add a salon with the heart to find it here.',
    ar: 'زيد صالون بالقلب باش تلقاه هنا.',
  ),

  // ── Bookings ─────────────────────────────────────────────────────────────
  'Mes réservations': (en: 'My bookings', ar: 'الحجوزات ديالي'),
  'Mes favoris': (en: 'My favorites', ar: 'المفضلة ديالي'),
  'Demandes de vos clients': (
    en: 'Your clients’ requests',
    ar: 'طلبات العملاء ديالك',
  ),
  'Réservations, messages et avis': (
    en: 'Bookings, messages and reviews',
    ar: 'الحجوزات، الرسائل والتقييمات',
  ),
  'Vos rendez-vous, au même endroit': (
    en: 'Your appointments, all in one place',
    ar: 'المواعيد ديالك، فبلاصة وحدة',
  ),
  'Connectez-vous pour retrouver vos réservations et gérer vos créneaux.': (
    en: 'Sign in to find your bookings and manage your slots.',
    ar: 'دخل باش تلقى الحجوزات ديالك وتدير المواعيد.',
  ),
  'Connectez-vous pour suivre vos rendez-vous.': (
    en: 'Sign in to follow your appointments.',
    ar: 'دخل باش تتبع المواعيد ديالك.',
  ),
  'Aucune réservation': (en: 'No bookings', ar: 'ما كاينش حجوزات'),
  'Vos réservations apparaîtront ici.': (
    en: 'Your bookings will appear here.',
    ar: 'الحجوزات ديالك غادي يبانو هنا.',
  ),
  'Réservez votre prochain moment beauté depuis l’accueil.': (
    en: 'Book your next beauty moment from the home page.',
    ar: 'احجز لحظة الجمال الجاية من الصفحة الرئيسية.',
  ),
  'Toutes': (en: 'All', ar: 'الكل'),
  'À venir': (en: 'Upcoming', ar: 'القادمة'),
  'Passées': (en: 'Past', ar: 'السابقة'),
  'Annuler la réservation ?': (en: 'Cancel the booking?', ar: 'تلغي الحجز؟'),
  'Réservation annulée.': (en: 'Booking cancelled.', ar: 'الحجز تلغى.'),
  'Laisser un avis': (en: 'Leave a review', ar: 'خلي تقييم'),
  'Votre avis': (en: 'Your review', ar: 'التقييم ديالك'),
  'Partagez votre expérience (facultatif)': (
    en: 'Share your experience (optional)',
    ar: 'شارك تجربتك (اختياري)',
  ),
  'Merci pour votre avis !': (
    en: 'Thank you for your review!',
    ar: 'شكراً على التقييم!',
  ),

  // ── Notifications ───────────────────────────────────────────────────────
  'Notifications': (en: 'Notifications', ar: 'الإشعارات'),
  'Restez informé': (en: 'Stay informed', ar: 'بقى على اطلاع'),
  'Aucune notification': (en: 'No notifications', ar: 'ما كاينش إشعارات'),
  'Les confirmations et rappels de vos réservations apparaîtront ici.': (
    en: 'Confirmations and reminders for your bookings will appear here.',
    ar: 'تأكيدات وتذكيرات الحجوزات ديالك غادي يبانو هنا.',
  ),
  'Connectez-vous pour suivre les confirmations et rappels de vos rendez-vous.':
      (
        en: 'Sign in to follow confirmations and reminders for your appointments.',
        ar: 'دخل باش تتبع تأكيدات وتذكيرات المواعيد ديالك.',
      ),
  'Demande en attente': (en: 'Pending request', ar: 'طلب في الانتظار'),
  'Réservation confirmée': (en: 'Booking confirmed', ar: 'الحجز تأكد'),
  'Réservation annulée': (en: 'Booking cancelled', ar: 'الحجز تلغى'),
  'Prestation terminée': (en: 'Service completed', ar: 'الخدمة كملت'),

  // ── Profile ──────────────────────────────────────────────────────────────
  'MON COMPTE': (en: 'MY ACCOUNT', ar: 'الحساب ديالي'),
  'MON ACTIVITÉ': (en: 'MY ACTIVITY', ar: 'النشاط ديالي'),
  'POURQUOI LAMSA': (en: 'WHY LAMSA', ar: 'علاش LAMSA'),
  'Préférences': (en: 'Preferences', ar: 'التفضيلات'),
  'Apparence, ville, compte': (
    en: 'Appearance, city, account',
    ar: 'المظهر، المدينة، الحساب',
  ),
  'Apparence': (en: 'Appearance', ar: 'المظهر'),
  'Automatique': (en: 'Automatic', ar: 'تلقائي'),
  'Clair': (en: 'Light', ar: 'فاتح'),
  'Sombre': (en: 'Dark', ar: 'غامق'),
  'Espace professionnel': (en: 'Professional space', ar: 'المجال المهني'),
  'Mon abonnement': (en: 'My subscription', ar: 'الاشتراك ديالي'),
  'Choisir un plan et voir toutes les fonctionnalités': (
    en: 'Choose a plan and see all features',
    ar: 'اختار صيغة وشوف جميع المميزات',
  ),
  'Administration Lamsa': (
    en: 'Lamsa administration',
    ar: 'إدارة لامسة',
  ),
  'Comptes, plans, méthodes et paiements': (
    en: 'Accounts, plans, methods and payments',
    ar: 'الحسابات، الصيغ، طرق الدفع والأداءات',
  ),
  'Photo de profil': (en: 'Profile photo', ar: 'صورة الملف الشخصي'),
  'Ajoutez ou remplacez votre photo.': (
    en: 'Add or replace your photo.',
    ar: 'زيد أو بدّل الصورة ديالك.',
  ),
  'Gérez votre salon et votre équipe': (
    en: 'Manage your salon and your team',
    ar: 'سيّر الصالون والفريق ديالك',
  ),
  'Tout sous la main': (en: 'Everything at hand', ar: 'كلشي فمتناول يدك'),
  'Retrouvez vos coups de cœur et vos rendez-vous au même endroit.': (
    en: 'Find your favorites and appointments in one place.',
    ar: 'لقى المفضلين ديالك والمواعيد فبلاصة وحدة.',
  ),
  'Connectez-vous pour réserver vos soins, suivre vos rendez-vous et retrouver vos adresses favorites.':
      (
        en: 'Sign in to book treatments, follow your appointments and find your favorite addresses.',
        ar: 'دخل باش تحجز الخدمات، تتبع المواعيد وتلقى العناوين المفضلة ديالك.',
      ),
  'Vous êtes déconnecté.': (en: 'You are signed out.', ar: 'خرجتي من الحساب.'),
  'À bientôt sur Lamsa': (
    en: 'See you soon on Lamsa',
    ar: 'نشوفوك قريب فLAMSA',
  ),
  'Une expérience pensée pour vous': (
    en: 'An experience designed for you',
    ar: 'تجربة مصممة ليك',
  ),
  'Votre beauté,\nà votre rythme.': (
    en: 'Your beauty,\nat your own pace.',
    ar: 'جمالك،\nفالوقت اللي بغيتي.',
  ),
  'Des salons et professionnels vérifiés, notés par la communauté.': (
    en: 'Verified salons and professionals, rated by the community.',
    ar: 'صالونات ومحترفين موثوقين، مقيّمين من المجتمع.',
  ),
  'Réservez en quelques secondes': (
    en: 'Book in a few seconds',
    ar: 'احجز فشي ثواني',
  ),
  'Des créneaux en temps réel, sans appel ni attente.': (
    en: 'Real-time slots, no calls or waiting.',
    ar: 'مواعيد فورية، بلا اتصالات ولا انتظار.',
  ),
  'Vos favoris, toujours là': (
    en: 'Your favorites, always there',
    ar: 'المفضلة ديالك، دايماً هنا',
  ),
  'Suivi de vos réservations': (
    en: 'Track your bookings',
    ar: 'تتبع الحجوزات ديالك',
  ),
  'Des adresses sélectionnées': (en: 'Selected addresses', ar: 'عناوين مختارة'),

  // ── Settings ─────────────────────────────────────────────────────────────
  'Paramètres': (en: 'Settings', ar: 'الإعدادات'),
  'APPARENCE': (en: 'APPEARANCE', ar: 'المظهر'),
  'Choisissez votre ambiance': (en: 'Choose your mood', ar: 'اختار الجو ديالك'),
  'Lamsa s’adapte à votre environnement.': (
    en: 'Lamsa adapts to your environment.',
    ar: 'LAMSA كيتأقلم مع المحيط ديالك.',
  ),
  'LOCALISATION': (en: 'LOCATION', ar: 'الموقع'),
  'Votre ville': (en: 'Your city', ar: 'المدينة ديالك'),
  'Les salons affichés dépendent de votre ville.': (
    en: 'The salons shown depend on your city.',
    ar: 'الصالونات اللي كتبان كتعتمد على المدينة ديالك.',
  ),
  'Ville favorite': (en: 'Favorite city', ar: 'المدينة المفضلة'),
  'Choisir dans la liste': (en: 'Choose from the list', ar: 'اختار من اللائحة'),
  'Modifier l’établissement': (en: 'Edit the business', ar: 'بدّل المؤسسة'),
  'Enregistrer': (en: 'Save', ar: 'سجل'),
  'Modifier mon profil': (en: 'Edit profile', ar: 'تعديل الملف الشخصي'),
  'Nom et téléphone': (en: 'Name and phone', ar: 'الاسم والهاتف'),
  'Mettez à jour votre nom et votre numéro.': (
    en: 'Update your name and phone number.',
    ar: 'حدّث الاسم ورقم الهاتف.',
  ),
  'Nom invalide': (en: 'Invalid name', ar: 'الاسم غير صالح'),
  'Profil mis à jour.': (en: 'Profile updated.', ar: 'تم تحديث الملف الشخصي.'),
  'L’adresse e-mail ne peut pas être modifiée ici.': (
    en: 'The email address cannot be changed here.',
    ar: 'لا يمكن تغيير البريد الإلكتروني هنا.',
  ),
  'Impossible d’enregistrer vos informations.': (
    en: 'Unable to save your information.',
    ar: 'تعذّر حفظ معلوماتك.',
  ),
  'PHOTO DE PROFIL': (en: 'PROFILE PHOTO', ar: 'صورة الملف الشخصي'),
  'Changer la photo': (en: 'Change photo', ar: 'بدّل الصورة'),
  'Retirer la photo': (en: 'Remove photo', ar: 'حيد الصورة'),
  'Photo de profil mise à jour.': (
    en: 'Profile photo updated.',
    ar: 'تم تحديث صورة الملف الشخصي.',
  ),
  'Photo de profil retirée.': (
    en: 'Profile photo removed.',
    ar: 'تم حذف صورة الملف الشخصي.',
  ),
  'Impossible de choisir cette image.': (
    en: 'Unable to choose this image.',
    ar: 'تعذّر اختيار هذه الصورة.',
  ),
  'Établissement mis à jour.': (en: 'Business updated.', ar: 'المؤسسة تحدّثت.'),
  'Impossible de mettre à jour l’établissement.': (
    en: 'Unable to update the business.',
    ar: 'ما قدرناش نبدلو المؤسسة.',
  ),

  // ── Salon photos ────────────────────────────────────────────────────────
  'Photos': (en: 'Photos', ar: 'الصور'),
  'Couverture, logo et réalisations.': (
    en: 'Cover, logo and your work.',
    ar: 'الغلاف، الشعار والأعمال ديالك.',
  ),
  'Ajouter': (en: 'Add', ar: 'زيد'),
  'Aucune photo pour le moment. Ajoutez votre première photo.': (
    en: 'No photo yet. Add your first photo.',
    ar: 'ما كايناش صور دابا. زيد أول صورة ديالك.',
  ),
  'Couverture': (en: 'Cover', ar: 'الغلاف'),
  'Définir comme couverture': (en: 'Set as cover', ar: 'خليها غلاف'),
  'Reculer': (en: 'Move back', ar: 'رجع للور'),
  'Avancer': (en: 'Move forward', ar: 'قدم للقدام'),
  'Supprimer': (en: 'Delete', ar: 'حيّد'),
  'Supprimer cette photo ?': (
    en: 'Delete this photo?',
    ar: 'تحيّد هاد الصورة؟',
  ),
  'Cette action est définitive.': (
    en: 'This action cannot be undone.',
    ar: 'هاد العملية ما كترجعش.',
  ),
  'Impossible de sélectionner des photos.': (
    en: 'Unable to select photos.',
    ar: 'ما قدرناش نختارو الصور.',
  ),
  'Photo ajoutée.': (en: 'Photo added.', ar: 'الصورة تزادت.'),
  'Impossible d’ajouter les photos.': (
    en: 'Unable to add the photos.',
    ar: 'ما قدرناش نزيدو الصور.',
  ),
  'Photos mises à jour.': (en: 'Photos updated.', ar: 'الصور تحدّثت.'),
  'Impossible de modifier les photos.': (
    en: 'Unable to update the photos.',
    ar: 'ما قدرناش نبدلو الصور.',
  ),
  'Maximum 12 photos par salon.': (
    en: 'Maximum 12 photos per salon.',
    ar: '12 صورة كحد أقصى لكل صالون.',
  ),

  // ── Messaging ───────────────────────────────────────────────────────────
  'Message': (en: 'Message', ar: 'رسالة'),
  'Messages': (en: 'Messages', ar: 'الرسائل'),
  'Mes messages': (en: 'My messages', ar: 'الرسائل ديالي'),
  'Vos conversations avec les salons': (
    en: 'Your conversations with salons',
    ar: 'المحادثات ديالك مع الصالونات',
  ),
  'Votre message…': (en: 'Your message…', ar: 'الرسالة ديالك…'),
  'Envoyer': (en: 'Send', ar: 'صيفط'),
  'Aucun message pour le moment.\nÉcrivez le premier message.': (
    en: 'No message yet.\nWrite the first message.',
    ar: 'ما كايناش رسائل دابا.\nكتب أول رسالة.',
  ),
  'Impossible de charger les messages.': (
    en: 'Unable to load messages.',
    ar: 'ما قدرناش نحملو الرسائل.',
  ),
  'Impossible d’envoyer le message.': (
    en: 'Unable to send the message.',
    ar: 'ما قدرناش نصيفطو الرسالة.',
  ),
  'Impossible d’ouvrir la conversation.': (
    en: 'Unable to open the conversation.',
    ar: 'ما قدرناش نحلو المحادثة.',
  ),
  'Aucune conversation': (en: 'No conversation', ar: 'ما كايناش محادثات'),
  'Essayez un autre mot-clé.': (en: 'Try another keyword.', ar: 'جرب كلمة أخرى.'),
  'Reconnexion…': (en: 'Reconnecting…', ar: 'كنعاود الاتصال…'),
  'Temps réel': (en: 'Live', ar: 'مباشر'),
  'Reconnectez-vous pour retrouver vos messages.': (en: 'Sign in again to find your messages.', ar: 'دخل من جديد باش تلقى الرسائل ديالك.'),
  'Session expirée': (en: 'Session expired', ar: 'الجلسة سالات'),
  'Rechercher une conversation…': (en: 'Search a conversation…', ar: 'قلّب على محادثة…'),
  'Vos échanges': (en: 'Your conversations', ar: 'المحادثات ديالك'),
  'Les échanges avec les salons et vos clients apparaîtront ici.': (
    en: 'Your exchanges with salons and clients will appear here.',
    ar: 'المحادثات ديالك مع الصالونات والزبائن غادي يبانو هنا.',
  ),
  'Impossible de charger les conversations.': (
    en: 'Unable to load conversations.',
    ar: 'ما قدرناش نحملو المحادثات.',
  ),
  'Aucune conversation pour le moment.': (
    en: 'No conversation at the moment.',
    ar: 'ما كايناش محادثات دابا.',
  ),
  'Avis reçus': (en: 'Reviews received', ar: 'التقييمات المستلمة'),
  'Aucun avis pour le moment.': (
    en: 'No review yet.',
    ar: 'ما كايناش تقييمات دابا.',
  ),

  // ── Services & opening hours (owner) ────────────────────────────────────
  'Vos services visibles par les clients.': (
    en: 'Your services shown to clients.',
    ar: 'الخدمات ديالك اللي كيبانو للزبائن.',
  ),
  'Ajoutez votre première prestation pour recevoir des réservations.': (
    en: 'Add your first service to start receiving bookings.',
    ar: 'زيد أول خدمة باش تبدا تتوصل بالحجوزات.',
  ),
  'Nouvelle prestation': (en: 'New service', ar: 'خدمة جديدة'),
  'Modifier la prestation': (en: 'Edit service', ar: 'بدّل الخدمة'),
  'Nom de la prestation': (en: 'Service name', ar: 'اسم الخدمة'),
  'Description (facultatif)': (
    en: 'Description (optional)',
    ar: 'الوصف (اختياري)',
  ),
  'Prix (DH)': (en: 'Price (DH)', ar: 'الثمن (درهم)'),
  'Durée (minutes)': (en: 'Duration (minutes)', ar: 'المدة (دقائق)'),
  'Prestation enregistrée.': (en: 'Service saved.', ar: 'الخدمة تسجلت.'),
  'Impossible d’enregistrer la prestation.': (
    en: 'Unable to save the service.',
    ar: 'ما قدرناش نسجلو الخدمة.',
  ),
  'Impossible de modifier la prestation.': (
    en: 'Unable to update the service.',
    ar: 'ما قدرناش نبدلو الخدمة.',
  ),
  'Renseignez un nom, un prix et une durée valides.': (
    en: 'Enter a valid name, price and duration.',
    ar: 'دخل اسم وثمن ومدة صحيحين.',
  ),
  'Horaires d’ouverture': (en: 'Opening hours', ar: 'أوقات العمل'),
  'Les clients réservent dans ces créneaux.': (
    en: 'Clients book within these hours.',
    ar: 'الزبائن كيحجزو فهاد الأوقات.',
  ),
  'Modifier': (en: 'Edit', ar: 'بدّل'),
  'Définissez vos jours et heures de réservation.': (
    en: 'Set your booking days and hours.',
    ar: 'حدد أيام وساعات الحجز ديالك.',
  ),
  'Horaires enregistrés.': (
    en: 'Opening hours saved.',
    ar: 'أوقات العمل تسجلت.',
  ),
  'Impossible d’enregistrer les horaires.': (
    en: 'Unable to save the opening hours.',
    ar: 'ما قدرناش نسجلو أوقات العمل.',
  ),
  'L’ouverture doit précéder la fermeture.': (
    en: 'Opening time must be before closing time.',
    ar: 'وقت الفتح خاصو يكون قبل وقت السد.',
  ),
  'Créer depuis mes spécialités': (
    en: 'Create from my specialties',
    ar: 'ديرهم من التخصصات ديالي',
  ),
  'Une prestation par spécialité sera créée. Vous pourrez ajuster chaque tarif ensuite.':
      (
        en: 'One service per specialty will be created. You can adjust each price afterwards.',
        ar: 'غادي تتدار خدمة لكل تخصص. تقدر تبدّل كل ثمن من بعد.',
      ),
  'Tarif de départ (DH)': (
    en: 'Starting price (DH)',
    ar: 'الثمن الابتدائي (درهم)',
  ),
  'Ajouter manuellement': (en: 'Add manually', ar: 'زيد يدوياً'),
  'Créer': (en: 'Create', ar: 'دير'),
  'Prestation créée.': (en: 'Service created.', ar: 'الخدمة تدارت.'),
  'Impossible de créer les prestations.': (
    en: 'Unable to create the services.',
    ar: 'ما قدرناش نديرو الخدمات.',
  ),
  'Renseignez un prix et une durée valides.': (
    en: 'Enter a valid price and duration.',
    ar: 'دخل ثمن ومدة صحيحين.',
  ),
  'Nouvelle réservation': (en: 'New booking', ar: 'حجز جديد'),
  'Les nouvelles réservations et changements de statut apparaîtront ici.': (
    en: 'New bookings and status changes will appear here.',
    ar: 'الحجوزات الجديدة وتغييرات الحالة غادي يبانو هنا.',
  ),
  'Impossible de charger les notifications.': (
    en: 'Unable to load notifications.',
    ar: 'ما قدرناش نحملو الإشعارات.',
  ),
  'Réservations du salon': (en: 'Salon bookings', ar: 'حجوزات الصالون'),
  'Les demandes de vos clients sont dans votre espace professionnel.': (
    en: 'Your clients’ requests are in your professional space.',
    ar: 'طلبات الزبائن ديالك كاينين فالمجال المهني ديالك.',
  ),
  'Localisation exacte': (en: 'Exact location', ar: 'الموقع بالضبط'),
  'Localisation obligatoire': (en: 'Location required', ar: 'الموقع إلزامي'),
  'Ajoutez la position exacte de votre salon pour apparaître sur la carte.': (
    en: 'Add your salon’s exact position to appear on the map.',
    ar: 'زيد الموقع بالضبط ديال الصالون ديالك باش يبان فالخريطة.',
  ),
  'Définir la localisation': (en: 'Set the location', ar: 'حدد الموقع'),
  'Votre salon apparaît à cette position sur la carte.': (
    en: 'Your salon appears at this position on the map.',
    ar: 'الصالون ديالك كيبان فهاد الموقع فالخريطة.',
  ),
  'Touchez la carte pour placer le point exact de votre salon.': (
    en: 'Tap the map to place your salon’s exact point.',
    ar: 'قيس الخريطة باش تحط النقطة بالضبط ديال الصالون ديالك.',
  ),
  'Ma position': (en: 'My location', ar: 'موقعي'),
  'Position enregistrée.': (en: 'Location saved.', ar: 'الموقع تسجل.'),
  'Impossible d’enregistrer la position.': (
    en: 'Unable to save the location.',
    ar: 'ما قدرناش نسجلو الموقع.',
  ),
  'Aucune position définie.': (
    en: 'No position set.',
    ar: 'ما كايناش نقطة محددة.',
  ),
  'Placez le point exact de votre établissement sur la carte.': (
    en: 'Place your business’s exact point on the map.',
    ar: 'حط النقطة بالضبط ديال المؤسسة ديالك فالخريطة.',
  ),
  'Choisir sur la carte': (en: 'Choose on the map', ar: 'اختار فالخريطة'),
  'Modifier la position': (en: 'Edit the position', ar: 'بدّل الموقع'),
  'Recommandée pour apparaître sur la carte.': (
    en: 'Recommended to appear on the map.',
    ar: 'مستحسن باش تبان فالخريطة.',
  ),
  'Définissez la localisation exacte sur la carte.': (
    en: 'Set the exact location on the map.',
    ar: 'حدد الموقع بالضبط فالخريطة.',
  ),
  'COMPTE': (en: 'ACCOUNT', ar: 'الحساب'),
  'Votre compte': (en: 'Your account', ar: 'الحساب ديالك'),
  'Retrouvez vos réservations et favoris': (
    en: 'Find your bookings and favorites',
    ar: 'لقى الحجوزات والمفضلة ديالك',
  ),
  'Fermer la session sur cet appareil': (
    en: 'Sign out on this device',
    ar: 'سد الجلسة فهاد الجهاز',
  ),
  'À PROPOS': (en: 'ABOUT', ar: 'حول'),
  'Version': (en: 'Version', ar: 'النسخة'),
  '1.0.0 · L’excellence beauté au Maroc': (
    en: '1.0.0 · Beauty excellence in Morocco',
    ar: '1.0.0 · التميز في الجمال بالمغرب',
  ),
  'Fait avec soin pour les salons et leurs clients.': (
    en: 'Made with care for salons and their clients.',
    ar: 'مصنوع بعناية للصالونات وزبائنهم.',
  ),
  'LANGUE': (en: 'LANGUAGE', ar: 'اللغة'),
  'Langue de l’application': (en: 'App language', ar: 'لغة التطبيق'),
  'Choisissez la langue de l’interface.': (
    en: 'Choose the interface language.',
    ar: 'اختار لغة الواجهة.',
  ),

  // ── Onboarding ───────────────────────────────────────────────────────────
  'TROUVEZ VOTRE STYLE': (en: 'FIND YOUR STYLE', ar: 'لقى الستايل ديالك'),
  'Les meilleurs\nbarbiers près de vous': (
    en: 'The best\nbarbers near you',
    ar: 'أحسن\nالحلاقين قريب منك',
  ),
  'Découvrez des adresses sélectionnées, comparez les services et réservez en quelques secondes.':
      (
        en: 'Discover selected addresses, compare services and book in seconds.',
        ar: 'اكتشف عناوين مختارة، قارن الخدمات، واحجز فشي ثواني.',
      ),
  'UNE EXPÉRIENCE SANS ATTENTE': (
    en: 'A WAIT-FREE EXPERIENCE',
    ar: 'تجربة بلا انتظار',
  ),
  'Réservez le créneau\nqui vous ressemble': (
    en: 'Book the slot\nthat suits you',
    ar: 'احجز الموعد\nاللي يشبهك',
  ),
  'Choisissez votre soin, votre professionnel et votre horaire. Confirmation immédiate, zéro appel.':
      (
        en: 'Choose your treatment, your professional and your time. Instant confirmation, zero calls.',
        ar: 'اختار الخدمة، المحترف والوقت. تأكيد فوري، بلا اتصالات.',
      ),
  'VOTRE BEAUTÉ, VOTRE RITUEL': (
    en: 'YOUR BEAUTY, YOUR RITUAL',
    ar: 'جمالك، الروتين ديالك',
  ),
  'Des soins d’exception,\nà votre rythme': (
    en: 'Exceptional care,\nat your own pace',
    ar: 'عناية استثنائية،\nفالوقت اللي بغيتي',
  ),
  'Suivez vos rendez-vous, retrouvez vos adresses favorites et laissez-vous inspirer.':
      (
        en: 'Follow your appointments, find your favorite addresses and get inspired.',
        ar: 'تبع المواعيد ديالك، لقى العناوين المفضلة وخليك تلهم.',
      ),

  // ── Auth ─────────────────────────────────────────────────────────────────
  'L’excellence beauté,\nà portée de main.': (
    en: 'Beauty excellence,\nwithin reach.',
    ar: 'التميز في الجمال،\nفمتناول يدك.',
  ),
  'L’excellence beauté, à portée de main.': (
    en: 'Beauty excellence, within reach.',
    ar: 'التميز في الجمال، فمتناول يدك.',
  ),
  'Réservez les meilleurs salons et professionnels du Maroc.': (
    en: 'Book the best salons and professionals in Morocco.',
    ar: 'احجز أحسن الصالونات والمحترفين فالمغرب.',
  ),
  'Bienvenue': (en: 'Welcome', ar: 'مرحباً'),
  'Connectez-vous pour réserver vos prestations.': (
    en: 'Sign in to book your treatments.',
    ar: 'دخل باش تحجز الخدمات ديالك.',
  ),
  'Adresse e-mail': (en: 'Email address', ar: 'البريد الإلكتروني'),
  'Mot de passe': (en: 'Password', ar: 'كلمة السر'),
  'Mot de passe oublié ?': (en: 'Forgot password?', ar: 'نسيتي كلمة السر؟'),
  'Pas encore de compte ?': (en: 'No account yet?', ar: 'مازال ما عندكش حساب؟'),
  'E-mail requis': (en: 'Email required', ar: 'البريد الإلكتروني مطلوب'),
  'E-mail invalide': (en: 'Invalid email', ar: 'البريد الإلكتروني غير صحيح'),
  'Mot de passe requis': (en: 'Password required', ar: 'كلمة السر مطلوبة'),
  'Connexion impossible pour le moment.': (
    en: 'Unable to sign in right now.',
    ar: 'ما قدرناش ندخلوك دابا.',
  ),
  'Mot de passe oublié': (en: 'Forgot password', ar: 'نسيتي كلمة السر'),
  'Saisissez votre e-mail pour recevoir un lien de réinitialisation.': (
    en: 'Enter your email to receive a reset link.',
    ar: 'دخل البريد الإلكتروني باش توصل برابط إعادة التعيين.',
  ),
  'Veuillez saisir un e-mail valide.': (
    en: 'Please enter a valid email.',
    ar: 'عافاك دخل بريد إلكتروني صحيح.',
  ),
  'E-mail envoyé': (en: 'Email sent', ar: 'البريد تصيفط'),
  'Consultez votre boîte de réception et suivez les instructions.': (
    en: 'Check your inbox and follow the instructions.',
    ar: 'شوف صندوق الوارد ديالك وتبع التعليمات.',
  ),
  'Impossible de réinitialiser pour le moment.': (
    en: 'Unable to reset right now.',
    ar: 'ما قدرناش نعيدو التعيين دابا.',
  ),

  // ── Registration ─────────────────────────────────────────────────────────
  'Quel type de compte souhaitez-vous créer ?': (
    en: 'What type of account do you want to create?',
    ar: 'شنو نوع الحساب اللي بغيتي تدير؟',
  ),
  'Client': (en: 'Client', ar: 'زبون'),
  'Je souhaite réserver des rendez-vous et découvrir des services.': (
    en: 'I want to book appointments and discover services.',
    ar: 'بغيت نحجز المواعيد ونكتشف الخدمات.',
  ),
  'Je souhaite inscrire mon établissement et proposer mes services.': (
    en: 'I want to register my business and offer my services.',
    ar: 'بغيت نسجل المؤسسة ديالي ونقدم الخدمات ديالي.',
  ),
  'Vos informations': (en: 'Your information', ar: 'المعلومات ديالك'),
  'Votre établissement': (en: 'Your business', ar: 'المؤسسة ديالك'),
  'Votre compte professionnel': (
    en: 'Your professional account',
    ar: 'الحساب المهني ديالك',
  ),
  'Nom complet': (en: 'Full name', ar: 'الاسم الكامل'),
  'Téléphone': (en: 'Phone', ar: 'الهاتف'),
  'Nom de l’établissement': (en: 'Business name', ar: 'اسم المؤسسة'),
  'Ville': (en: 'City', ar: 'المدينة'),
  'Adresse professionnelle': (en: 'Business address', ar: 'عنوان المؤسسة'),
  'Présentation (facultatif)': (
    en: 'Presentation (optional)',
    ar: 'تعريف (اختياري)',
  ),
  'URL du logo ou de la photo (facultatif)': (
    en: 'Logo or photo URL (optional)',
    ar: 'رابط الشعار ولا الصورة (اختياري)',
  ),
  'Services proposés': (en: 'Services offered', ar: 'الخدمات المقترحة'),
  'Sélectionnez vos spécialités. Vous pourrez les compléter depuis votre espace professionnel.':
      (
        en: 'Select your specialties. You can complete them from your professional space.',
        ar: 'اختار التخصصات ديالك. تقدر تكملهم من المجال المهني ديالك.',
      ),
  'Autres prestations': (en: 'Other services', ar: 'خدمات أخرى'),
  'Séparez les prestations par une virgule': (
    en: 'Separate services with a comma',
    ar: 'فرّق بين الخدمات بفاصلة',
  ),
  'Quelle est votre activité professionnelle ?': (
    en: 'What is your professional activity?',
    ar: 'شنو هو النشاط المهني ديالك؟',
  ),
  'Personnalisez votre espace selon vos activités.': (
    en: 'Customize your space according to your activities.',
    ar: 'خصص المجال ديالك حسب الأنشطة ديالك.',
  ),
  'Une expérience adaptée à vos besoins, en quelques étapes.': (
    en: 'An experience tailored to your needs, in a few steps.',
    ar: 'تجربة مناسبة ليك، فشي خطوات.',
  ),
  'Créez votre profil établissement et commencez à préparer vos services.': (
    en: 'Create your business profile and start preparing your services.',
    ar: 'دير الملف ديال المؤسسة وبدا تحضر الخدمات ديالك.',
  ),
  'Renseignez vos coordonnées pour créer votre compte client.': (
    en: 'Enter your details to create your client account.',
    ar: 'دخل المعلومات ديالك باش تدير حساب الزبون.',
  ),
  'Créer mon compte': (en: 'Create my account', ar: 'دير الحساب ديالي'),
  'Créer mon espace professionnel': (
    en: 'Create my professional space',
    ar: 'دير المجال المهني ديالي',
  ),
  'En continuant, vous acceptez nos conditions d’utilisation.': (
    en: 'By continuing, you accept our terms of use.',
    ar: 'بالاستمرار، راك كتوافق على شروط الاستخدام.',
  ),
  'Nom complet requis': (en: 'Full name required', ar: 'الاسم الكامل مطلوب'),
  'Téléphone requis': (en: 'Phone required', ar: 'الهاتف مطلوب'),
  'Numéro marocain invalide (ex. 0612345678)': (
    en: 'Invalid Moroccan number (e.g. 0612345678)',
    ar: 'رقم مغربي غير صحيح (مثلاً 0612345678)',
  ),
  'Nom de l’établissement requis': (
    en: 'Business name required',
    ar: 'اسم المؤسسة مطلوب',
  ),
  'Ville requise': (en: 'City required', ar: 'المدينة مطلوبة'),
  'Adresse complète requise': (
    en: 'Full address required',
    ar: 'العنوان الكامل مطلوب',
  ),
  'Saisissez une URL commençant par http:// ou https://': (
    en: 'Enter a URL starting with http:// or https://',
    ar: 'دخل رابط كيبدا بـ http:// ولا https://',
  ),
  'Au moins 8 caractères': (
    en: 'At least 8 characters',
    ar: '8 حروف على الأقل',
  ),
  'Ajoutez au moins une lettre': (
    en: 'Add at least one letter',
    ar: 'زيد حرف واحد على الأقل',
  ),
  'Ajoutez au moins un chiffre': (
    en: 'Add at least one digit',
    ar: 'زيد رقم واحد على الأقل',
  ),
  'Choisissez un type de compte.': (
    en: 'Choose an account type.',
    ar: 'اختار نوع الحساب.',
  ),
  'Sélectionnez au moins une activité.': (
    en: 'Select at least one activity.',
    ar: 'اختار نشاط واحد على الأقل.',
  ),
  'Sélectionnez au moins une activité professionnelle.': (
    en: 'Select at least one professional activity.',
    ar: 'اختار نشاط مهني واحد على الأقل.',
  ),
  'Inscription impossible pour le moment.': (
    en: 'Unable to sign up right now.',
    ar: 'ما قدرناش نسجلو دابا.',
  ),
  'Inscription rapide': (en: 'Quick sign-up', ar: 'تسجيل سريع'),
  'Continuer avec Google': (en: 'Continue with Google', ar: 'تابع مع Google'),
  'Continuer avec Apple': (en: 'Continue with Apple', ar: 'تابع مع Apple'),
  'ou': (en: 'or', ar: 'أو'),
  'La connexion Google n’est pas encore configurée.': (
    en: 'Google sign-in is not configured yet.',
    ar: 'تسجيل الدخول عبر Google مازال ما مفعّلش.',
  ),
  'La connexion Apple n’est pas encore configurée.': (
    en: 'Apple sign-in is not configured yet.',
    ar: 'تسجيل الدخول عبر Apple مازال ما مفعّلش.',
  ),
  'Connexion Google annulée.': (
    en: 'Google sign-in cancelled.',
    ar: 'تم إلغاء الدخول عبر Google.',
  ),
  'Connexion Apple annulée.': (
    en: 'Apple sign-in cancelled.',
    ar: 'تم إلغاء الدخول عبر Apple.',
  ),
  'Connexion Google indisponible sur cet appareil.': (
    en: 'Google sign-in is unavailable on this device.',
    ar: 'الدخول عبر Google ما متوفرش فهاد الجهاز.',
  ),
  'Connexion Apple indisponible sur cet appareil.': (
    en: 'Apple sign-in is unavailable on this device.',
    ar: 'الدخول عبر Apple ما متوفرش فهاد الجهاز.',
  ),
  'Connexion Google impossible pour le moment.': (
    en: 'Unable to sign in with Google right now.',
    ar: 'ما قدرناش ندخلو عبر Google دابا.',
  ),
  'Connexion Apple impossible pour le moment.': (
    en: 'Unable to sign in with Apple right now.',
    ar: 'ما قدرناش ندخلو عبر Apple دابا.',
  ),
  'Connexion rapide': (en: 'Quick sign-in', ar: 'دخول سريع'),
  'Compte vérifié avec Google': (
    en: 'Account verified with Google',
    ar: 'حساب متأكد عبر Google',
  ),
  'Compte vérifié avec Apple': (
    en: 'Account verified with Apple',
    ar: 'حساب متأكد عبر Apple',
  ),
  'Complétez uniquement les informations manquantes pour créer votre compte.': (
    en: 'Only fill in the missing details to create your account.',
    ar: 'كمّل غير المعلومات الناقصة باش تصاوب حسابك.',
  ),
  'Numéro de téléphone (facultatif)': (
    en: 'Phone number (optional)',
    ar: 'رقم الهاتف (اختياري)',
  ),
  'Requis pour votre établissement.': (
    en: 'Required for your business.',
    ar: 'ضروري لصالونك.',
  ),
  'Utilisé par les professionnels pour vous joindre.': (
    en: 'Used by professionals to contact you.',
    ar: 'كيستعملوه المهنيين باش يتواصلو معاك.',
  ),
  'Un compte non vérifié existe déjà avec cet e-mail. Connectez-vous ou terminez sa vérification.': (
    en: 'An unverified account already uses this e-mail. Sign in or finish its verification.',
    ar: 'كاين حساب ما متأكدش بنفس هاد الإيميل. دخل ولا كمّل التحقق ديالو.',
  ),
  'Session d’inscription expirée. Recommencez avec Google ou Apple.': (
    en: 'Sign-up session expired. Start again with Google or Apple.',
    ar: 'صلاحية جلسة التسجيل سالات. عاود بدا مع Google ولا Apple.',
  ),
  'Vérifiez votre e-mail': (
    en: 'Verify your e-mail',
    ar: 'تأكد من الإيميل ديالك',
  ),
  'Vérifiez votre WhatsApp': (
    en: 'Verify your WhatsApp',
    ar: 'تأكد من رقم واتساب ديالك',
  ),
  'Code WhatsApp': (en: 'WhatsApp code', ar: 'رمز واتساب'),
  'Vous recevrez votre code de vérification sur WhatsApp.': (
    en: 'You will receive your verification code on WhatsApp.',
    ar: 'غادي توصلك كود التحقق عبر واتساب.',
  ),
  'Vérifier mon numéro': (en: 'Verify my number', ar: 'تأكيد الرقم ديالي'),
  'Vérifier mon e-mail': (en: 'Verify my e-mail', ar: 'تأكيد الإيميل ديالي'),
  'Saisissez le code à 6 chiffres.': (
    en: 'Enter the 6-digit code.',
    ar: 'دخل الكود ديال 6 أرقام.',
  ),
  'Un nouveau code vous a été envoyé.': (
    en: 'A new code has been sent.',
    ar: 'تصيفط ليك كود جديد.',
  ),
  'Numéro vérifié.': (en: 'Number verified.', ar: 'تم تأكيد الرقم.'),
  'Adresse e-mail vérifiée.': (
    en: 'E-mail address verified.',
    ar: 'تم تأكيد الإيميل.',
  ),
  'Code expiré. Renvoyez un code.': (
    en: 'Code expired. Resend a code.',
    ar: 'صلاحية الكود سالات. عاود طلب كود.',
  ),
  'Renvoyer le code': (en: 'Resend code', ar: 'عاود صيفط الكود'),
  'Vérification impossible pour le moment.': (
    en: 'Unable to verify right now.',
    ar: 'ما قدرناش نتأكدو دابا.',
  ),
  'Impossible de renvoyer le code pour le moment.': (
    en: 'Unable to resend the code right now.',
    ar: 'ما قدرناش نعاودو نصيفطو الكود دابا.',
  ),
  'Afficher': (en: 'Show', ar: 'وري'),
  'Masquer': (en: 'Hide', ar: 'خبي'),

  // Professional activities (register chips)
  'Barber / Barbier': (en: 'Barber', ar: 'حلاق'),
  'Coiffeur / Coiffeuse': (en: 'Hairdresser', ar: 'مصفف/ة شعر'),
  'Salon de beauté / Esthétique': (
    en: 'Beauty / Aesthetics salon',
    ar: 'صالون تجميل',
  ),
  'Massage & Bien-être': (en: 'Massage & Wellness', ar: 'مساج ورفاهية'),
  'Spa & Hammam': (en: 'Spa & Hammam', ar: 'سبا وحمام'),
  'Manucure & Pédicure': (en: 'Manicure & Pedicure', ar: 'مانيكير وباديكير'),
  'Beauté du regard': (en: 'Eye beauty', ar: 'جمال العيون'),
  'Soins du corps': (en: 'Body care', ar: 'العناية بالجسم'),
  'Autres services': (en: 'Other services', ar: 'خدمات أخرى'),
  'Coupes, dégradés, barbe et rasage.': (
    en: 'Cuts, fades, beard and shaving.',
    ar: 'قصات، تدريجات، لحية وحلاقة.',
  ),
  'Coupe, coloration et coiffage.': (
    en: 'Cut, coloring and styling.',
    ar: 'قص، صباغة وتصفيف.',
  ),
  'Soins beauté et mise en valeur.': (
    en: 'Beauty care and enhancement.',
    ar: 'عناية بالجمال وإبراز.',
  ),
  'Massages relaxants et bien-être.': (
    en: 'Relaxing massages and wellness.',
    ar: 'مساج للاسترخاء ورفاهية.',
  ),
  'Hammam, sauna et rituels du corps.': (
    en: 'Hammam, sauna and body rituals.',
    ar: 'حمام، ساونا وطقوس الجسم.',
  ),
  'Rituels experts et soins de la peau.': (
    en: 'Expert rituals and skin care.',
    ar: 'طقوس مختصة وعناية بالبشرة.',
  ),
  'Beauté des mains, des pieds et des ongles.': (
    en: 'Beauty for hands, feet and nails.',
    ar: 'جمال اليدين والرجلين والأظافر.',
  ),
  'Cils, sourcils et maquillage du regard.': (
    en: 'Lashes, brows and eye makeup.',
    ar: 'رموش، حواجب ومكياج العيون.',
  ),
  'Gommages, enveloppements et soins ciblés.': (
    en: 'Scrubs, wraps and targeted care.',
    ar: 'تقشير، لفافات وعناية مركزة.',
  ),
  'Ajoutez toute autre prestation à votre activité.': (
    en: 'Add any other service to your activity.',
    ar: 'زيد أي خدمة أخرى للنشاط ديالك.',
  ),
  'Coupes': (en: 'Cuts', ar: 'قصات'),
  'Rasage': (en: 'Shaving', ar: 'حلاقة'),
  'Taille de barbe': (en: 'Beard trim', ar: 'تحديد اللحية'),
  'Soins de la peau': (en: 'Skin care', ar: 'العناية بالبشرة'),
  'Manucure': (en: 'Manicure', ar: 'مانيكير'),
  'Pédicure': (en: 'Pedicure', ar: 'باديكير'),
  'Massage relaxant': (en: 'Relaxing massage', ar: 'مساج للاسترخاء'),
  'Massage thérapeutique': (en: 'Therapeutic massage', ar: 'مساج علاجي'),
  'Bien-être': (en: 'Wellness', ar: 'رفاهية'),
  'Hammam': (en: 'Hammam', ar: 'حمام'),
  'Sauna': (en: 'Sauna', ar: 'ساونا'),
  'Soin du corps': (en: 'Body care', ar: 'العناية بالجسم'),
  'Nettoyage profond': (en: 'Deep cleansing', ar: 'تنظيف عميق'),
  'Hydratation': (en: 'Hydration', ar: 'ترطيب'),
  'Soin anti-âge': (en: 'Anti-aging care', ar: 'عناية مضادة للشيخوخة'),
  'Nail art': (en: 'Nail art', ar: 'فن الأظافر'),
  'Vernis': (en: 'Nail polish', ar: 'طلاء الأظافر'),
  'Soins des mains': (en: 'Hand care', ar: 'العناية باليدين'),
  'Dégradé': (en: 'Fade', ar: 'تدريج'),
  'Manucure masculine': (en: 'Men’s manicure', ar: 'مانيكير الرجال'),
  'Pour elle': (en: 'For her', ar: 'لها'),
  'Pour lui': (en: 'For him', ar: 'له'),
  'Beauté & soins': (en: 'Beauty & care', ar: 'جمال وعناية'),
  'Coiffure & soins': (en: 'Hair & grooming', ar: 'تصفيف وعناية'),
  'Extensions de cils': (en: 'Lash extensions', ar: 'تركيب الرموش'),
  'Rehaussement de cils': (en: 'Lash lift', ar: 'رفع الرموش'),
  'Soin des sourcils': (en: 'Brow care', ar: 'العناية بالحواجب'),
  'Gommage': (en: 'Scrub', ar: 'تقشير'),
  'Enveloppement': (en: 'Body wrap', ar: 'لف الجسم'),

  // ── City picker ─────────────────────────────────────────────────────────
  'Choisissez votre ville': (en: 'Choose your city', ar: 'اختار المدينة ديالك'),
  'Rechercher une ville': (en: 'Search a city', ar: 'قلّب على مدينة'),
  'Aucune ville trouvée': (en: 'No city found', ar: 'ما لقيناش المدينة'),

  // ── Provider space ──────────────────────────────────────────────────────
  'Aucun salon': (en: 'No salon', ar: 'ما كاينش صالون'),
  'Aucun salon n’est rattaché à ce compte.': (
    en: 'No salon is linked to this account.',
    ar: 'ما كاينش صالون مرتبط بهاد الحساب.',
  ),
  'Connectez-vous avec un compte professionnel.': (
    en: 'Sign in with a professional account.',
    ar: 'دخل بحساب مهني.',
  ),
  'Demandes en attente': (en: 'Pending requests', ar: 'طلبات في الانتظار'),
  'Refuser': (en: 'Decline', ar: 'رفض'),
  'Terminer': (en: 'Complete', ar: 'كمل'),
  'Confirmée': (en: 'Confirmed', ar: 'مؤكدة'),
  'Confirmées': (en: 'Confirmed', ar: 'مؤكدة'),
  'Terminée': (en: 'Completed', ar: 'مكملة'),
  'Terminées': (en: 'Completed', ar: 'مكملة'),
  'Annulée': (en: 'Cancelled', ar: 'ملغاة'),
  'Annulées': (en: 'Cancelled', ar: 'ملغاة'),
  'Aucune réservation pour le moment.': (
    en: 'No booking at the moment.',
    ar: 'ما كاينش حجوزات دابا.',
  ),
  'Aucune réservation dans ce filtre.': (
    en: 'No booking in this filter.',
    ar: 'ما كاينش حجوزات فهاد الفلتر.',
  ),
  'Réservation mise à jour.': (en: 'Booking updated.', ar: 'الحجز تحدّث.'),
  'Impossible de modifier cette réservation.': (
    en: 'Unable to update this booking.',
    ar: 'ما قدرناش نبدلو هاد الحجز.',
  ),
  'Aucune demande en attente.': (
    en: 'No pending request.',
    ar: 'ما كاينش طلب فانتظار.',
  ),
  'Activez un professionnel pour le rendre visible aux clients.': (
    en: 'Activate a professional to make them visible to clients.',
    ar: 'فعّل محترف باش يبان للزبائن.',
  ),
  'Aucun professionnel dans ce salon.': (
    en: 'No professional in this salon.',
    ar: 'ما كاينش محترف فهاد الصالون.',
  ),
  'Confirmer': (en: 'Confirm', ar: 'أكد'),
  'Impossible de charger les demandes.': (
    en: 'Unable to load requests.',
    ar: 'ما قدرناش نحملو الطلبات.',
  ),
  'Impossible de charger votre espace professionnel.': (
    en: 'Unable to load your professional space.',
    ar: 'ما قدرناش نحملو المجال المهني ديالك.',
  ),
  'Impossible de confirmer cette réservation.': (
    en: 'Unable to confirm this booking.',
    ar: 'ما قدرناش نأكدو هاد الحجز.',
  ),
  'Impossible de modifier ce professionnel.': (
    en: 'Unable to update this professional.',
    ar: 'ما قدرناش نبدلو هاد المحترف.',
  ),
  'Beauté / Esthétique': (en: 'Beauty / Aesthetics', ar: 'تجميل'),
  'Coiffure': (en: 'Hairdressing', ar: 'تصفيف الشعر'),

  // ── Legacy client page ──────────────────────────────────────────────────
  'Prendre rendez-vous': (en: 'Book an appointment', ar: 'احجز موعد'),
  'Renseignez votre nom et votre numéro pour prendre rendez-vous.': (
    en: 'Enter your name and number to book an appointment.',
    ar: 'دخل الاسم والرقم ديالك باش تحجز موعد.',
  ),
  'Numéro de téléphone': (en: 'Phone number', ar: 'رقم الهاتف'),
  'Le nom est requis': (en: 'Name is required', ar: 'الاسم مطلوب'),
  'Le numéro est requis': (en: 'Number is required', ar: 'الرقم مطلوب'),
  'Numéro invalide': (en: 'Invalid number', ar: 'الرقم غير صحيح'),
  'Localisation': (en: 'Location', ar: 'الموقع'),
  'Position actuelle': (en: 'Current position', ar: 'الموقع الحالي'),
  'Activez votre position pour que le coiffeur localise votre salon.': (
    en: 'Enable your location so the barber can locate your salon.',
    ar: 'فعّل الموقع باش الحلاق يلقى الصالون ديالك.',
  ),
  'Localisation obtenue avec succès.': (
    en: 'Location obtained successfully.',
    ar: 'الموقع تحصلنا عليه بنجاح.',
  ),
  'Veuillez d’abord activer votre localisation.': (
    en: 'Please enable your location first.',
    ar: 'عافاك فعّل الموقع ديالك الأول.',
  ),

  // ── Empty / error states ────────────────────────────────────────────────
  'Aucun professionnel disponible pour le moment.': (
    en: 'No professional available at the moment.',
    ar: 'ما كاينش محترف متوفر دابا.',
  ),
  'Aucun professionnel\ndisponible pour le moment.': (
    en: 'No professional\navailable at the moment.',
    ar: 'ما كاينش محترف\nمتوفر دابا.',
  ),
  'Soyez le premier à rejoindre notre communauté !': (
    en: 'Be the first to join our community!',
    ar: 'كون أول واحد ينضم للمجتمع ديالنا!',
  ),
  'LA COMMUNAUTÉ LAMSA': (en: 'THE LAMSA COMMUNITY', ar: 'مجتمع LAMSA'),
  'OFFRE DU MOMENT': (en: 'CURRENT OFFER', ar: 'عرض اللحظة'),

  // ── Server messages shown in the UI ─────────────────────────────────────
  'E-mail ou mot de passe incorrect.': (
    en: 'Incorrect email or password.',
    ar: 'البريد الإلكتروني ولا كلمة السر غالطين.',
  ),
  'Un compte existe déjà avec cet e-mail.': (
    en: 'An account already exists with this email.',
    ar: 'كاين حساب بهاد البريد الإلكتروني.',
  ),
  'Un compte existe déjà avec ce numéro de téléphone.': (
    en: 'An account already exists with this phone number.',
    ar: 'كاين حساب بهاد الرقم.',
  ),
  'Cette adresse e-mail est réservée.': (
    en: 'This email address is reserved.',
    ar: 'هاد البريد الإلكتروني محجوز.',
  ),
  'Ce compte est désactivé.': (
    en: 'This account is disabled.',
    ar: 'هاد الحساب معطل.',
  ),
  'Impossible de joindre le serveur Lamsa.': (
    en: 'Unable to reach the Lamsa server.',
    ar: 'ما قدرناش نوصلو لخادم LAMSA.',
  ),
  'Le serveur met trop de temps à répondre.': (
    en: 'The server is taking too long to respond.',
    ar: 'الخادم كياخد وقت بزاف باش يجاوب.',
  ),
  'Salon introuvable.': (en: 'Salon not found.', ar: 'الصالون ما لقيناهش.'),
  'Connectez-vous pour enregistrer vos salons favoris.': (
    en: 'Sign in to save your favorite salons.',
    ar: 'دخل باش تسجل الصالونات المفضلة ديالك.',
  ),
  'Story': (en: 'Story', ar: 'ستوري'),
  'Post': (en: 'Post', ar: 'بوست'),
  'Débloquer': (en: 'Unlock', ar: 'فتح'),
  'SALON': (en: 'SALON', ar: 'الصالون'),
  'Légende (facultatif)': (en: 'Caption (optional)', ar: 'الكابسيون (اختياري)'),
  'Légende': (en: 'Caption', ar: 'الكابسيون'),
  'Département': (en: 'Department', ar: 'القسم'),
  'Aucun département': (en: 'No department', ar: 'بلا قسم'),
  'Confirmer le mot de passe': (en: 'Confirm password', ar: 'أكد كلمة السر'),
  'E-mail ou téléphone': (en: 'Email or phone', ar: 'الإيميل ولا التيليفون'),
  'E-mail ou téléphone requis': (
    en: 'Email or phone required',
    ar: 'الإيميل ولا التيليفون مطلوب',
  ),
  'E-mail ou numéro marocain invalide': (
    en: 'Invalid email or Moroccan number',
    ar: 'الإيميل ولا الرقم المغربي ماشي صحيح',
  ),
  'Nouveau mot de passe': (en: 'New password', ar: 'كلمة السر الجديدة'),
  'Impossible de retirer la photo.': (
    en: 'Could not remove the photo.',
    ar: 'ما قدرناش نحيدو الصورة.',
  ),
  'rendez-vous à venir': (en: 'upcoming appointments', ar: 'مواعيد جاية'),
  '24h/24': (en: 'Open 24/7', ar: '24 ساعة على 24'),
};

/// Patterns for strings that embed runtime data (counts, names, prices…).
/// Each renderer receives the match, the language code and a [localize]
/// helper for captured French fragments.
final List<_TranslationPattern> _patterns = [
  _TranslationPattern(
    RegExp(r'^(Bonjour|Bel après-midi|Bonsoir)(, .+)?$'),
    (m, lang, l) => '${l(m[1]!)}${m[2] ?? ''}',
  ),

  // ── Counts ───────────────────────────────────────────────────────────────
  _TranslationPattern(RegExp(r'^(\d+) adresses? enregistrées?$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 saved address' : '$n saved addresses',
      _ => n == 1 ? 'عنوان محفوظ واحد' : '${m[1]} عناوين محفوظة',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) adresses?$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 address' : '$n addresses',
      _ => n == 1 ? 'عنوان واحد' : '${m[1]} عناوين',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) réservations?$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 booking' : '$n bookings',
      _ => n == 1 ? 'حجز واحد' : '${m[1]} حجوزات',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) rendez-vous$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 appointment' : '$n appointments',
      _ => n == 1 ? 'موعد واحد' : '${m[1]} مواعيد',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) notifications?$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 notification' : '$n notifications',
      _ => n == 1 ? 'إشعار واحد' : '${m[1]} إشعارات',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) créneaux$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 slot' : '$n slots',
      _ => n == 1 ? 'موعد واحد' : '${m[1]} مواعيد',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) conversations?$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 conversation' : '$n conversations',
      _ => n == 1 ? 'محادثة وحدة' : '${m[1]} محادثات',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) non lus?$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 unread' : '$n unread',
      _ => n == 1 ? 'واحد ما مقروءش' : '${m[1]} ما مقروءينش',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) avis$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 review' : '$n reviews',
      _ => n == 1 ? 'تقييم واحد' : '${m[1]} تقييم',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) avis vérifiés?$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 verified review' : '$n verified reviews',
      _ => n == 1 ? 'تقييم واحد مؤكد' : '${m[1]} تقييمات مؤكدة',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) soins disponibles$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 treatment available' : '$n treatments available',
      _ => n == 1 ? 'خدمة واحدة متوفرة' : '${m[1]} خدمات متوفرة',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) expert\(s\) à votre écoute$'), (
    m,
    lang,
    l,
  ) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' =>
        n == 1 ? '1 expert at your service' : '$n experts at your service',
      _ => n == 1 ? 'خبير واحد فخدمتك' : '${m[1]} خبراء فخدمتك',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) à confirmer$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 to confirm' : '$n to confirm',
      _ => n == 1 ? 'واحد للتأكيد' : '${m[1]} للتأكيد',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) actif\(s\)$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 active' : '$n active',
      _ => n == 1 ? 'نشط واحد' : '${m[1]} نشطين',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) activité(?:s)? sélectionnée(?:s)?$'), (
    m,
    lang,
    l,
  ) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 activity selected' : '$n activities selected',
      _ => n == 1 ? 'نشاط واحد مختار' : '${m[1]} أنشطة مختارة',
    };
  }),
  _TranslationPattern(
    RegExp(r'^ÉTAPE (\d+) SUR (\d+)$'),
    (m, lang, l) => switch (lang) {
      'en' => 'STEP ${m[1]} OF ${m[2]}',
      _ => 'الخطوة ${m[1]} من ${m[2]}',
    },
  ),

  // ── Prices & opening ─────────────────────────────────────────────────────
  _TranslationPattern(
    RegExp(r'^Dès (.+) DH$'),
    (m, lang, l) => switch (lang) {
      'en' => 'From ${m[1]} DH',
      _ => 'من ${m[1]} درهم',
    },
  ),
  _TranslationPattern(
    RegExp(r'^dès (.+)$'),
    (m, lang, l) => switch (lang) {
      'en' => 'from ${m[1]}',
      _ => 'من ${m[1]}',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Ouvert (.+)$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Open ${m[1]}',
      _ => 'مفتوح ${m[1]}',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Autour de (.+)$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Around ${m[1]}',
      _ => 'حول ${m[1]}',
    },
  ),

  // ── Provider space ───────────────────────────────────────────────────────
  _TranslationPattern(
    RegExp(r'^(.+) · visible par les clients$'),
    (m, lang, l) => switch (lang) {
      'en' => '${l(m[1]!)} · visible to clients',
      _ => '${l(m[1]!)} · كيبان للزبائن',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) · masqué$'),
    (m, lang, l) => switch (lang) {
      'en' => '${l(m[1]!)} · hidden',
      _ => '${l(m[1]!)} · مخفي',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) est maintenant actif\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} is now active.',
      _ => '${m[1]} ولا نشط.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) est maintenant inactif\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} is now inactive.',
      _ => '${m[1]} ولا غير نشط.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Confirmer la réservation de (.+)$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Confirm ${m[1]}’s booking',
      _ => 'أكد الحجز ديال ${m[1]}',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Réservation confirmée pour (.+)\.$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Booking confirmed for ${m[1]}.',
      _ => 'الحجز تأكد لـ ${m[1]}.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Réservation refusée pour (.+)\.$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Booking declined for ${m[1]}.',
      _ => 'الحجز ترفض لـ ${m[1]}.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Prestation terminée pour (.+)\.$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Service completed for ${m[1]}.',
      _ => 'الخدمة كملت لـ ${m[1]}.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Réservation annulée pour (.+)\.$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Booking cancelled for ${m[1]}.',
      _ => 'الحجز تلغى لـ ${m[1]}.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Activer ou désactiver (.+)$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Activate or deactivate ${m[1]}',
      _ => 'فعّل ولا عطّل ${m[1]}',
    },
  ),

  // ── Notifications & bookings ─────────────────────────────────────────────
  _TranslationPattern(
    RegExp(r'^(.+) chez (.+) — en attente de confirmation\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} at ${m[2]} — awaiting confirmation.',
      _ => '${m[1]} عند ${m[2]} — فانتظار التأكيد.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) chez (.+) le (.+) à (.+)\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} at ${m[2]} on ${m[3]} at ${m[4]}.',
      _ => '${m[1]} عند ${m[2]} نهار ${m[3]} مع ${m[4]}.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) chez (.+) le (.+)\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} at ${m[2]} on ${m[3]}.',
      _ => '${m[1]} عند ${m[2]} نهار ${m[3]}.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^Partagez votre expérience chez (.+) et aidez la communauté\.$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Share your experience at ${m[1]} and help the community.',
      _ => 'شارك تجربتك عند ${m[1]} وعاون المجتمع.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) chez (.+)\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} at ${m[2]}.',
      _ => '${m[1]} عند ${m[2]}.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) ajouté aux favoris\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} added to favorites.',
      _ => '${m[1]} تزاد فالمفضلة.',
    },
  ),
  _TranslationPattern(
    RegExp(r'^(.+) retiré des favoris\.$'),
    (m, lang, l) => switch (lang) {
      'en' => '${m[1]} removed from favorites.',
      _ => '${m[1]} تحيّد من المفضلة.',
    },
  ),

  // ── Legacy client page ──────────────────────────────────────────────────
  _TranslationPattern(
    RegExp(r'^Rendez-vous demandé pour (.+) 💇\n?$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Appointment requested for ${m[1]} 💇',
      _ => 'طلب موعد لـ ${m[1]} 💇',
    },
  ),

  _TranslationPattern(RegExp(r'^(\d+) photos? ajoutées?\.$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 photo added.' : '$n photos added.',
      _ => n == 1 ? 'صورة وحدة تزادت.' : '${m[1]} صور تزادو.',
    };
  }),
  _TranslationPattern(RegExp(r'^(\d+) prestations? créées?\.$'), (m, lang, l) {
    final n = int.parse(m[1]!);
    return switch (lang) {
      'en' => n == 1 ? '1 service created.' : '$n services created.',
      _ => n == 1 ? 'خدمة وحدة تدارت.' : '${m[1]} خدمات تدارو.',
    };
  }),

  // Generic "Title — description" (registration activities, data pairs).
  _TranslationPattern(
    RegExp(r'^(.+) — (.+)$'),
    (m, lang, l) => '${l(m[1]!)} — ${l(m[2]!)}',
  ),
  _TranslationPattern(
    RegExp(r'^Note (.+) sur 5\.$'),
    (m, lang, l) => switch (lang) {
      'en' => 'Rated ${m[1]} out of 5.',
      _ => 'التقييم ${m[1]} من 5.',
    },
  ),
];

class _TranslationPattern {
  _TranslationPattern(this.regexp, this.render);

  final RegExp regexp;
  final String Function(
    RegExpMatch match,
    String lang,
    String Function(String) localize,
  )
  render;
}

/// Translates a French source string for [languageCode] (`fr`, `en` or `ar`).
String translate(String source, String languageCode) {
  if (languageCode == 'fr' || source.isEmpty) return source;
  final entry = kStrings[source];
  if (entry != null) {
    return languageCode == 'ar' ? entry.ar : entry.en;
  }
  for (final pattern in _patterns) {
    final match = pattern.regexp.firstMatch(source);
    if (match != null) {
      return pattern.render(
        match,
        languageCode,
        (fragment) => translate(fragment, languageCode),
      );
    }
  }
  return source;
}
