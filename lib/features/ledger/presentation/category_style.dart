import 'package:material_ui/material_ui.dart';

import '../../../core/db/database.dart';
import '../../../core/design/tokens.dart';

/// Icons are stored as keys so the icon font can be tree-shaken.
const Map<String, IconData> categoryIcons = {
  'restaurant': Icons.restaurant_rounded,
  'cart': Icons.shopping_bag_rounded,
  'bus': Icons.directions_bus_rounded,
  'health': Icons.local_pharmacy_rounded,
  'home': Icons.chair_rounded,
  'movie': Icons.movie_rounded,
  'bolt': Icons.bolt_rounded,
  'more': Icons.more_horiz_rounded,
  'work': Icons.work_rounded,
  'savings': Icons.savings_rounded,
  'coffee': Icons.local_cafe_rounded,
};

/// Pastel per category icon: the card color in lists and charts.
const Map<String, Color> categoryPastels = {
  'restaurant': CofreColors.peach,
  'cart': CofreColors.mint,
  'bus': CofreColors.sky,
  'health': CofreColors.rose,
  'home': CofreColors.sand,
  'movie': CofreColors.lilac,
  'bolt': CofreColors.butter,
  'more': CofreColors.slate,
  'work': CofreColors.mint,
  'savings': CofreColors.lime,
  'coffee': CofreColors.peach,
};

IconData iconFor(CategoryRow c) => categoryIcons[c.icon] ?? Icons.label;

/// The category's pastel; falls back to its stored color.
Color colorFor(CategoryRow c) => categoryPastels[c.icon] ?? Color(c.color);

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key, this.radius = 18});
  final CategoryRow category;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = colorFor(category);
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      child: Icon(
        iconFor(category),
        color: CofreColors.onPastel,
        size: radius * 1.05,
      ),
    );
  }
}
