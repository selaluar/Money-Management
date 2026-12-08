import 'package:flutter/material.dart';

/// Ikon kategori disimpan sebagai kunci string agar aman untuk backup dan
/// tree-shaking ikon tetap berjalan.
class CategoryIcons {
  CategoryIcons._();

  static const Map<String, IconData> map = {
    'work': Icons.work_outline_rounded,
    'courier': Icons.delivery_dining_outlined,
    'salary': Icons.account_balance_wallet_outlined,
    'bonus': Icons.workspace_premium_outlined,
    'tip': Icons.volunteer_activism_outlined,
    'business': Icons.storefront_outlined,
    'freelance': Icons.laptop_mac_outlined,
    'food': Icons.restaurant_outlined,
    'fuel': Icons.local_gas_station_outlined,
    'service': Icons.build_outlined,
    'transport': Icons.directions_bus_outlined,
    'groceries': Icons.shopping_basket_outlined,
    'health': Icons.medical_services_outlined,
    'education': Icons.school_outlined,
    'internet': Icons.wifi_rounded,
    'bills': Icons.receipt_long_outlined,
    'entertainment': Icons.movie_outlined,
    'shopping': Icons.shopping_bag_outlined,
    'home': Icons.home_outlined,
    'family': Icons.family_restroom_outlined,
    'gift': Icons.card_giftcard_outlined,
    'invest': Icons.trending_up_rounded,
    'savings': Icons.savings_outlined,
    'phone': Icons.smartphone_outlined,
    'coffee': Icons.local_cafe_outlined,
    'parking': Icons.local_parking_outlined,
    'pet': Icons.pets_outlined,
    'sport': Icons.fitness_center_outlined,
    'travel': Icons.flight_outlined,
    'charity': Icons.favorite_border_rounded,
    'debt': Icons.credit_card_outlined,
    'other': Icons.category_outlined,
  };

  static IconData of(String? key) => map[key] ?? Icons.category_outlined;

  static List<String> get keys => map.keys.toList();
}

class MethodIcons {
  MethodIcons._();
  static IconData of(String method) => switch (method) {
        'Tunai' => Icons.payments_outlined,
        'Transfer Bank' => Icons.account_balance_outlined,
        'E-Wallet' => Icons.account_balance_wallet_outlined,
        'QRIS' => Icons.qr_code_2_rounded,
        'Kartu Debit' => Icons.credit_card_outlined,
        'Kartu Kredit' => Icons.credit_score_outlined,
        _ => Icons.more_horiz_rounded,
      };
}
