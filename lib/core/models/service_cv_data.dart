/// Service CV Data Models und Konstanten für Formulare
library;

// ============================================================================
// Irakische Provinzen und Städte
// ============================================================================

const Map<String, List<String>> iraqProvincesCities = {
  'بغداد': ['الكاظمية', 'الرصافة', 'الكرخ', 'المنصور', 'بغداد الجديدة', 'الشعب', 'الأعظمية'],
  'البصرة': ['البصرة', 'الزبير', 'أم قصر', 'الفاو'],
  'نينوى (الموصل)': ['الموصل', 'سنجار', 'تلعفر', 'الشرقاط'],
  'أربيل': ['أربيل', 'شقلاوة', 'كويسنجق'],
  'السليمانية': ['السليمانية', 'حلبجة', 'پشدار', 'رانية'],
  'كركوك': ['كركوك', 'الدبوس', 'الحويجة', 'الرياض'],
  'الأنبار': ['الرمادي', 'الفلوجة', 'هيت', 'عنه'],
  'ديالى': ['بعقوبة', 'خانقين', 'كفري', 'الشرقاط'],
  'بابل': ['الحلة', 'الهاشمية', 'المسيب', 'الكفل'],
  'كربلاء': ['كربلاء', 'الهندية', 'عين التمر'],
  'النجف': ['النجف', 'الحيرة', 'الكوفة', 'مشخاب'],
  'واسط': ['الكوت', 'الحفر', 'الحي', 'النعمانية'],
  'ميسان': ['العمارة', 'القرنة', 'علي الغربي', 'أم قصر'],
  'ذي قار': ['الناصرية', 'الشطرة', 'سوق الشيوخ', 'الرفاعي'],
  'القادسية': ['الديوانية', 'الشامية', 'عفك', 'الدغارة'],
  'صلاح الدين': ['تكريت', 'سامراء', 'بيجي', 'الدور'],
  'دهوك': ['دهوك', 'زاخو', 'عمادية', 'سنجار'],
  'المثنى': ['السماوة', 'الوركاء', 'الثرثار', 'الفجر'],
};

const List<String> iraqProvinces = [
  'بغداد',
  'البصرة',
  'نينوى (الموصل)',
  'أربيل',
  'السليمانية',
  'كركوك',
  'الأنبار',
  'ديالى',
  'بابل',
  'كربلاء',
  'النجف',
  'واسط',
  'ميسان',
  'ذي قار',
  'القادسية',
  'صلاح الدين',
  'دهوك',
  'المثنى',
];

// ============================================================================
// Servicekategorien und Titel
// ============================================================================

const Map<String, List<String>> serviceCategories = {
  'الحرفية': [
    'نجارة',
    'حدادة',
    'تصليح الأثاث',
    'النجارة التقليدية',
    'صنع الأبواب والنوافذ',
  ],
  'الكهرباء': [
    'تركيب أسلاك كهربائية',
    'صيانة المولدات',
    'إصلاح الثلاجات',
    'تركيب لوحات التوزيع',
    'صيانة الأجهزة الكهربائية',
  ],
  'السباحة': [
    'تركيب أنابيب',
    'إصلاح الحنفيات',
    'تنظيف الأنابيب',
    'تركيب المراحيض',
    'صيانة خزانات المياه',
  ],
  'النقل': [
    'نقل أثاث',
    'نقل بضائع',
    'تأجير سيارات',
    'خدمات توصيل',
    'نقل بناء ومواد',
  ],
  'التنظيف': [
    'تنظيف منازل',
    'تنظيف مكاتب',
    'تنظيف المتاجر',
    'تنظيف الفلل',
    'خدمات التطهير',
  ],
  'خدمات تقنية': [
    'إصلاح الهاتف',
    'توازن كمبيوتر',
    'خدمات الإنترنت',
    'صيانة أجهزة الحاسوب',
    'شبكات البيانات',
  ],
  'التصميم': [
    'تصميم جرافيك',
    'تصميم ويب',
    'تصميم داخلي',
    'تصميم أثاث',
    'تصميم بناء',
  ],
  'الإصلاح': [
    'إصلاح السيارات',
    'إصلاح الدراجات النارية',
    'إصلاح الأجهزة المنزلية',
    'صيانة الهواتف',
    'إصلاح الساعات',
  ],
  'أعمال البناء': [
    'مقاولات بناء',
    'هدم وإزالة',
    'أساسات عميقة',
    'أعمال ديكور',
    'دهانة وجصية',
  ],
  'أعمال الحدائق': [
    'تصميم حدائق',
    'صيانة النباتات',
    'قص الأشجار',
    'زراعة الورود',
    'تركيب مضخات الري',
  ],
  'التعليم': [
    'دروس خصوصية',
    'تعليم اللغات',
    'تدريب مهارات',
    'دورات تدريبية',
    'تعليم الأطفال',
  ],
  'الصحة والجمال': [
    'حلاقة رجالي',
    'صالون نسائي',
    'مساج وسبا',
    'خدمات تجميل',
    'حلاقة أطفال',
  ],
  'الطهي والمطاعم': [
    'طهي منزلي',
    'خدمات الكيترينج',
    'تصنيع الحلويات',
    'أطعمة صحية',
    'توصيل الطعام',
  ],
  'الخياطة': [
    'خياطة ملابس',
    'التطريز',
    'تصليح الملابس',
    'تصنيع الفساتين',
    'تعديل الملابس',
  ],
};

const List<String> servicePriceOptions = [
  'سعر ثابت',
  'حسب الاتفاق',
  'كل ساعة',
  'كل يوم',
];

const List<String> serviceDurationOptions = [
  'يوم واحد',
  '2-3 أيام',
  'أسبوع واحد',
  'أكثر من أسبوع',
  'حسب احتياج المشروع',
];

// ============================================================================
// Beschreibungsbausteine für Dienstleistungen
// ============================================================================

const List<String> serviceDescriptionTemplates = [
  'لدي خبرة واسعة في هذا المجال',
  'أقدم خدمات عالية الجودة',
  'أعمل بأسعار منافسة',
  'أضمن رضاك عن العمل',
  'أستخدم أفضل الأدوات والمعدات',
  'لدي فريق احترافي متدرب',
  'أقدم استشارات مجانية',
  'أنجز العمل في الوقت المحدد',
  'خدمة ما بعد البيع متوفرة',
  'أتقبل جميع أنواع الدفع',
];

// ============================================================================
// نماذج البيانات
// ============================================================================

class ServiceCvData {
  // Personal Info
  String? fullName;
  String? phoneCountryCode; // +964
  String? phoneNumber;
  String? province;
  String? city;
  String? district;

  // Service Details
  String? serviceCategory;
  String? serviceTitle;
  List<String>? selectedDescriptions;
  String? priceOption;
  String? duration;
  List<String>? imageUrls; // Optional image URLs

  // Location
  String? locationProvince;
  String? locationCity;
  String? locationDistrict;
  double? gpsLatitude;
  double? gpsLongitude;

  // Contact
  bool allowPhone;
  bool allowWhatsApp;
  bool allowTelegram;

  ServiceCvData({
    this.fullName,
    this.phoneCountryCode = '+964',
    this.phoneNumber,
    this.province,
    this.city,
    this.district,
    this.serviceCategory,
    this.serviceTitle,
    this.selectedDescriptions,
    this.priceOption,
    this.duration,
    this.imageUrls,
    this.locationProvince,
    this.locationCity,
    this.locationDistrict,
    this.gpsLatitude,
    this.gpsLongitude,
    this.allowPhone = false,
    this.allowWhatsApp = false,
    this.allowTelegram = false,
  });

  // For Firestore serialization
  Map<String, dynamic> toJson() => {
    'fullName': fullName,
    'phoneCountryCode': phoneCountryCode,
    'phoneNumber': phoneNumber,
    'province': province,
    'city': city,
    'district': district,
    'serviceCategory': serviceCategory,
    'serviceTitle': serviceTitle,
    'selectedDescriptions': selectedDescriptions,
    'priceOption': priceOption,
    'duration': duration,
    'imageUrls': imageUrls,
    'locationProvince': locationProvince,
    'locationCity': locationCity,
    'locationDistrict': locationDistrict,
    'gpsLatitude': gpsLatitude,
    'gpsLongitude': gpsLongitude,
    'allowPhone': allowPhone,
    'allowWhatsApp': allowWhatsApp,
    'allowTelegram': allowTelegram,
    'createdAt': DateTime.now().toIso8601String(),
  };

  factory ServiceCvData.fromJson(Map<String, dynamic> json) => ServiceCvData(
    fullName: json['fullName'] as String?,
    phoneCountryCode: json['phoneCountryCode'] as String? ?? '+964',
    phoneNumber: json['phoneNumber'] as String?,
    province: json['province'] as String?,
    city: json['city'] as String?,
    district: json['district'] as String?,
    serviceCategory: json['serviceCategory'] as String?,
    serviceTitle: json['serviceTitle'] as String?,
    selectedDescriptions: (json['selectedDescriptions'] as List?)?.cast<String>(),
    priceOption: json['priceOption'] as String?,
    duration: json['duration'] as String?,
    imageUrls: (json['imageUrls'] as List?)?.cast<String>(),
    locationProvince: json['locationProvince'] as String?,
    locationCity: json['locationCity'] as String?,
    locationDistrict: json['locationDistrict'] as String?,
    gpsLatitude: json['gpsLatitude'] as double?,
    gpsLongitude: json['gpsLongitude'] as double?,
    allowPhone: json['allowPhone'] as bool? ?? false,
    allowWhatsApp: json['allowWhatsApp'] as bool? ?? false,
    allowTelegram: json['allowTelegram'] as bool? ?? false,
  );
}
