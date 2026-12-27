import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/brand.dart';

IconData equipmentIcon(String? type) {
  final t = (type ?? '').toLowerCase();

  if (t.contains('tractor')) return Icons.agriculture_rounded;
  if (t.contains('harvester') || t.contains('combine')) {
    return Icons.grass_rounded;
  }
  if (t.contains('pump') || t.contains('water')) {
    return Icons.water_drop_rounded;
  }
  if (t.contains('tiller') || t.contains('cultivator')) {
    return Icons.build_circle_rounded;
  }
  if (t.contains('plough') || t.contains('plow')) {
    return Icons.construction_rounded;
  }
  if (t.contains('seeder') || t.contains('seed')) {
    return Icons.spa_rounded;
  }
  if (t.contains('sprayer') || t.contains('spray')) {
    return Icons.shower_rounded;
  }
  if (t.contains('mower') || t.contains('cutter')) {
    return Icons.content_cut_rounded;
  }
  if (t.contains('thresher')) return Icons.settings_rounded;

  return Icons.handyman_rounded;
}

class EquipmentVisual extends StatelessWidget {
  final String? type;
  final String? imageUrl;
  final double iconSize;

  const EquipmentVisual({
    super.key,
    this.type,
    this.imageUrl,
    this.iconSize = 48,
  });

  @override
  Widget build(BuildContext context) {
    final image = imageUrl?.trim() ?? '';

    if (image.isNotEmpty && image != 'null') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          ApiService.imageUrl(image),
          width: iconSize + 28,
          height: iconSize + 28,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              equipmentIcon(type),
              size: iconSize,
              color: Brand.primaryGreen,
            );
          },
        ),
      );
    }

    return Icon(
      equipmentIcon(type),
      size: iconSize,
      color: Brand.primaryGreen,
    );
  }
}
