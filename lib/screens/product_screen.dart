import 'package:flutter/material.dart';

import '../models/jewellery_item.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/heart_button.dart';

/// Detail page for pieces that can't be tried on yet (rings & bangles).
class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key, required this.item});

  final JewelleryItem item;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [HeartButton(itemId: item.id), const SizedBox(width: 8)],
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.blushLight, AppColors.blush],
                    ),
                  ),
                  child: Image.asset(item.asset, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 20),
              Text(item.type.label.toUpperCase(),
                  style: bodyStyle(
                    size: 11.5,
                    color: AppColors.goldDark,
                    letterSpacing: 3,
                    weight: FontWeight.w500,
                  )),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: Text(item.name, style: displayStyle(size: 34))),
                  Text(formatInr(item.priceInr),
                      style: bodyStyle(
                        size: 20,
                        color: AppColors.goldDark,
                        weight: FontWeight.w500,
                      )),
                ],
              ),
              const SizedBox(height: 8),
              Text(item.description,
                  style: bodyStyle(size: 15, color: AppColors.inkSoft)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.back_hand_outlined,
                        color: AppColors.goldDark),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ring and bangle try-on is coming soon - it needs hand tracking.',
                        style: bodyStyle(size: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
