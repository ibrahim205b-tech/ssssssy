import 'package:flutter/material.dart';

/// Icons an administrator can pick for a category. The database stores only the key.
class CategoryIcons {
  CategoryIcons._();

  static const Map<String, (IconData, String)> options = {
    'workers': (Icons.groups_rounded, 'يوميات العمال'),
    'stone_oven': (Icons.local_pizza_rounded, 'فرن حجري'),
    'electric_oven': (Icons.electrical_services_rounded, 'فرن كهربائي'),
    'gas': (Icons.local_fire_department_rounded, 'غاز'),
    'meat': (Icons.set_meal_rounded, 'لحم'),
    'chicken': (Icons.kebab_dining_rounded, 'دجاج'),
    'vegetables': (Icons.eco_rounded, 'خضار'),
    'drinks': (Icons.local_cafe_rounded, 'مشروبات'),
    'cleaning': (Icons.cleaning_services_rounded, 'تنظيف'),
    'electricity': (Icons.bolt_rounded, 'كهرباء'),
    'water': (Icons.water_drop_rounded, 'ماء'),
    'repairs': (Icons.build_rounded, 'صيانة'),
    'packaging': (Icons.inventory_2_rounded, 'تغليف'),
    'other': (Icons.receipt_long_rounded, 'أخرى'),
  };

  static IconData iconFor(String key) =>
      options[key]?.$1 ?? Icons.receipt_long_rounded;
}
