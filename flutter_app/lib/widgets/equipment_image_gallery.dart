import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'equipment_visual.dart';

/// Swipeable multi-image gallery with dot indicators and safe fallbacks.
class EquipmentImageGallery extends StatefulWidget {
  final List<dynamic> images;
  final String? fallbackImageUrl;
  final String? equipmentType;
  final double height;
  final BorderRadius borderRadius;

  const EquipmentImageGallery({
    super.key,
    this.images = const [],
    this.fallbackImageUrl,
    this.equipmentType,
    this.height = 230,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
  });

  @override
  State<EquipmentImageGallery> createState() => _EquipmentImageGalleryState();
}

class _EquipmentImageGalleryState extends State<EquipmentImageGallery> {
  final PageController _controller = PageController();
  int _currentIndex = 0;

  List<String> _resolvedUrls() {
    final urls = <String>[];
    for (final raw in widget.images) {
      if (raw is Map) {
        final candidate =
            raw['public_url']?.toString() ?? raw['storage_path']?.toString();
        if (candidate != null && candidate.trim().isNotEmpty) {
          final url = ApiService.imageUrl(candidate);
          if (url.isNotEmpty && !urls.contains(url)) urls.add(url);
        }
      } else if (raw is String && raw.trim().isNotEmpty) {
        final url = ApiService.imageUrl(raw);
        if (url.isNotEmpty && !urls.contains(url)) urls.add(url);
      }
    }
    if (urls.isEmpty &&
        widget.fallbackImageUrl != null &&
        widget.fallbackImageUrl!.trim().isNotEmpty) {
      final url = ApiService.imageUrl(widget.fallbackImageUrl);
      if (url.isNotEmpty) urls.add(url);
    }
    return urls;
  }

  @override
  Widget build(BuildContext context) {
    final urls = _resolvedUrls();

    if (urls.isEmpty) {
      return Container(
        height: widget.height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: widget.borderRadius,
        ),
        child: Center(
          child: Icon(
            equipmentIcon(widget.equipmentType),
            size: 86,
            color: Colors.green.shade700,
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: urls.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                return Image.network(
                  urls[index],
                  width: double.infinity,
                  height: widget.height,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      color: Colors.green.shade50,
                      child: const Center(child: CircularProgressIndicator()),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.green.shade50,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              equipmentIcon(widget.equipmentType),
                              size: 68,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Image unavailable',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            if (urls.length > 1) ...[
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${_currentIndex + 1} / ${urls.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(urls.length, (i) {
                    final active = i == _currentIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 18 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active ? Colors.white : Colors.white60,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
