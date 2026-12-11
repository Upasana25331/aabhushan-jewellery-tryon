import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../models/jewellery_item.dart';
import '../services/wishlist.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/heart_button.dart';
import '../widgets/pill_chip.dart';
import 'product_screen.dart';
import 'tryon_screen.dart';

/// Face pieces open the live try-on, rings & bangles open a product page.
void openItem(BuildContext context, JewelleryItem item) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => item.type.canTryOn
          ? TryOnScreen(initialItem: item)
          : ProductScreen(item: item),
    ),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  JewelleryType? _filter; // null = show everything
  bool _savedOnly = false;

  List<JewelleryItem> _visibleItems() {
    Iterable<JewelleryItem> list = catalog;
    if (_filter != null) list = list.where((i) => i.type == _filter);
    if (_savedOnly) list = list.where((i) => Wishlist.instance.contains(i.id));
    return list.toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Wishlist.instance,
          builder: (context, child) {
            final items = _visibleItems();
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header()),
                SliverToBoxAdapter(child: _hero(context)),
                SliverToBoxAdapter(child: _filters()),
                if (items.isEmpty)
                  SliverFillRemaining(hasScrollBody: false, child: _empty())
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.72,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, i) => _ItemCard(item: items[i]),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FINE JEWELLERY',
            style: bodyStyle(
              size: 11.5,
              color: AppColors.goldDark,
              letterSpacing: 3,
              weight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text('Aabhushan', style: displayStyle(size: 42)),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 18),
      padding: const EdgeInsets.fromLTRB(22, 22, 8, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.blush, Color(0xFFF7E9D8)],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Try it on,\nbefore you buy it.',
                    style: displayStyle(size: 29)),
                const SizedBox(height: 8),
                Text(
                  'Point your camera and see earrings, necklaces and tikka on you, live.',
                  style: bodyStyle(size: 13, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 12),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => openItem(context, catalog.first),
                  child: Text('Start trying',
                      style: bodyStyle(
                          color: Colors.white, weight: FontWeight.w500)),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 112,
            child: Image.asset('assets/jewellery/earring_bow_wreath.png'),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _chip(
            PillChip(
              label: 'All',
              selected: _filter == null && !_savedOnly,
              onTap: () => setState(() {
                _filter = null;
                _savedOnly = false;
              }),
            ),
          ),
          for (final type in JewelleryType.values)
            _chip(
              PillChip(
                label: type.label,
                selected: _filter == type,
                onTap: () => setState(() => _filter = type),
              ),
            ),
          _chip(
            PillChip(
              label: 'Saved',
              icon: Icons.favorite_border,
              selected: _savedOnly,
              onTap: () => setState(() => _savedOnly = !_savedOnly),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(Widget child) =>
      Padding(padding: const EdgeInsets.only(right: 8, bottom: 4), child: child);

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.favorite_border, color: AppColors.gold, size: 40),
            const SizedBox(height: 12),
            Text('Nothing here yet', style: displayStyle(size: 24)),
            const SizedBox(height: 6),
            Text(
              'Tap the heart on a piece you love and it will show up here.',
              textAlign: TextAlign.center,
              style: bodyStyle(color: AppColors.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item});

  final JewelleryItem item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: () => openItem(context, item),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.blushLight, AppColors.blush],
            ),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Image.asset(item.asset, fit: BoxFit.contain),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: displayStyle(size: 19),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          formatInr(item.priceInr),
                          style: bodyStyle(
                            color: AppColors.goldDark,
                            weight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          item.type.canTryOn
                              ? Icons.camera_alt_outlined
                              : Icons.visibility_outlined,
                          size: 16,
                          color: AppColors.inkSoft,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          item.type.canTryOn ? 'Try on' : 'View',
                          style: bodyStyle(size: 12, color: AppColors.inkSoft),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: HeartButton(itemId: item.id),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
