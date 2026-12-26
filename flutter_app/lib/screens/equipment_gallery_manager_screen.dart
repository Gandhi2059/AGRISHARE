import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';
import '../widgets/equipment_image_gallery.dart';

/// Owner screen to manage multiple photos for a single equipment listing.
class EquipmentGalleryManagerScreen extends StatefulWidget {
  final String equipmentId;
  final String equipmentName;
  final String? equipmentType;

  const EquipmentGalleryManagerScreen({
    super.key,
    required this.equipmentId,
    required this.equipmentName,
    this.equipmentType,
  });

  @override
  State<EquipmentGalleryManagerScreen> createState() =>
      _EquipmentGalleryManagerScreenState();
}

class _EquipmentGalleryManagerScreenState
    extends State<EquipmentGalleryManagerScreen> {
  static const int _maxImages = 8;

  bool _loading = true;
  bool _uploading = false;
  String? _error;
  List<Map<String, dynamic>> _images = [];

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final eq = await ApiService.equipmentById(widget.equipmentId);
      final rawImages = (eq is Map ? eq['images'] : null) as List? ?? [];
      if (!mounted) return;
      setState(() {
        _images = rawImages
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addPhoto() async {
    if (_images.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum of 8 photos allowed.')),
      );
      return;
    }

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;

    setState(() => _uploading = true);
    try {
      await ApiService.addEquipmentImage(widget.equipmentId, picked);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo added to gallery.')),
      );
      await _loadImages();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _deletePhoto(String imageId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Photo?'),
        content: const Text('This photo will be removed from your listing and storage.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ApiService.deleteEquipmentImage(widget.equipmentId, imageId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo deleted.')),
      );
      await _loadImages();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete photo: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.equipmentName} Photos'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadImages,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadImages,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    EquipmentImageGallery(
                      images: _images,
                      equipmentType: widget.equipmentType,
                      height: 220,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_images.length} / $_maxImages photos',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        ElevatedButton.icon(
                          onPressed: (_uploading || _images.length >= _maxImages)
                              ? null
                              : _addPhoto,
                          icon: _uploading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.add_photo_alternate),
                          label: Text(_uploading ? 'UPLOADING...' : 'ADD PHOTO'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_images.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No photos yet. Add JPEG, PNG, or WebP photos (max 5 MB each).',
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      ..._images.map((img) {
                        final id = img['id']?.toString() ?? '';
                        final isPrimary = img['is_primary'] == true;
                        final url = ApiService.imageUrl(
                          img['public_url']?.toString() ??
                              img['storage_path']?.toString(),
                        );
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 56,
                                height: 56,
                                child: Image.network(
                                  url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.broken_image),
                                ),
                              ),
                            ),
                            title: Text(isPrimary ? 'Primary Photo' : 'Gallery Photo'),
                            subtitle: Text('Order: ${img['display_order'] ?? 0}'),
                            trailing: id.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Delete photo',
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _deletePhoto(id),
                                  )
                                : null,
                          ),
                        );
                      }),
                  ],
                ),
    );
  }
}
