import 'package:flutter/material.dart';

// ألوان الهوية: أخضر عميق + ذهبي + كريمي
const Color kPrimary = Color(0xFF0B6A52);
const Color kPrimaryDark = Color(0xFF064436);
const Color kGold = Color(0xFFC9A24B);
const Color kGoldLight = Color(0xFFE9D28F);
const Color kCream = Color(0xFFF8F4EA);

// إعدادات Cloudinary
const String cloudName = 'xdjz61tm';
const String uploadPreset = 'shoply';


const List<String> kCategories = [
  'مواد غذائية',
  'ملابس',
  'إلكترونيات',
  'مواد بناء',
  'أدوات منزلية',
  'عطور وتجميل',
  'قطع غيار',
  'أدوات مكتبية',
  'زراعة ومعدات',
  'طاقة شمسية',
];

// نسبة العمولة الافتراضية إلى أن تحددها من إعدادات المنصة
const num kDefaultCommissionPercent = 5;

const Map<String, IconData> kCategoryIcons = {
  'مواد غذائية': Icons.shopping_basket,
  'ملابس': Icons.checkroom,
  'إلكترونيات': Icons.smartphone,
  'مواد بناء': Icons.construction,
  'أدوات منزلية': Icons.kitchen,
  'عطور وتجميل': Icons.spa,
  'قطع غيار': Icons.settings,
  'أدوات مكتبية': Icons.edit,
  'زراعة ومعدات': Icons.agriculture,
  'طاقة شمسية': Icons.solar_power,
};

const Map<String, String> kCategorySubtitles = {
  'مواد غذائية': 'بن وعسل وتمور',
  'ملابس': 'رجالي ونسائي وأطفال',
  'إلكترونيات': 'جوالات وإكسسوارات',
  'مواد بناء': 'حديد وأسمنت ودهانات',
  'أدوات منزلية': 'مطبخ وأواني وأجهزة',
  'عطور وتجميل': 'عطور، بخور، عناية',
  'قطع غيار': 'محركات وفرامل وفلاتر',
  'أدوات مكتبية': 'قرطاسية ومعدات مكتب',
  'زراعة ومعدات': 'معدات وري وأسمدة',
  'طاقة شمسية': 'ألواح وبطاريات',
};
