import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/api_service.dart';
import '../../utils/nepal_context.dart';

Future<Position> fetchOwnerGpsPosition() async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    throw Exception('Please enable GPS/location service.');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied) {
    throw Exception('Location permission denied.');
  }
  if (permission == LocationPermission.deniedForever) {
    throw Exception(
      'Location permission is permanently denied. Enable it from app settings.',
    );
  }
  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 20),
    ),
  );
}

Future<XFile?> pickAndCropEquipmentImage(BuildContext context) async {
  final picker = ImagePicker();
  final pickedImage = await picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: 85,
  );
  if (pickedImage == null || !context.mounted) return null;

  final croppedImage = await ImageCropper().cropImage(
    sourcePath: pickedImage.path,
    compressFormat: ImageCompressFormat.jpg,
    compressQuality: 85,
    uiSettings: [
      AndroidUiSettings(
        toolbarTitle: 'Adjust Photo',
        toolbarColor: Colors.green,
        toolbarWidgetColor: Colors.white,
        initAspectRatio: CropAspectRatioPreset.original,
        lockAspectRatio: false,
      ),
      WebUiSettings(
        context: context,
        presentStyle: WebPresentStyle.dialog,
        size: const CropperSize(width: 340, height: 200),
      ),
    ],
  );
  if (croppedImage == null) return null;
  final bytes = await croppedImage.readAsBytes();
  return XFile.fromData(
    bytes,
    name: 'equipment_photo.jpg',
    mimeType: 'image/jpeg',
  );
}

/// Reusable Add/Edit Equipment dialog supporting Nepal provinces, district,
/// municipality, GPS coordinates, pricing modes, and image cropping.
Future<bool> showOwnerEquipmentFormDialog({
  required BuildContext context,
  Map<String, dynamic>? existing,
}) async {
  final isEdit = existing != null;
  final id = existing?['id']?.toString().trim() ?? '';

  final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
  final initialCategory = existing != null
      ? NepalContext.normalizeCategory(existing['type'])
      : NepalContext.equipmentCategories.first;
  String selectedCategory = NepalContext.equipmentCategories.contains(initialCategory)
      ? initialCategory
      : NepalContext.equipmentCategories.first;

  final brandCtrl = TextEditingController(text: existing?['brand']?.toString() ?? '');
  final modelCtrl = TextEditingController(text: existing?['model']?.toString() ?? '');
  final plateCtrl = TextEditingController(text: existing?['number_plate']?.toString() ?? '');
  final mfgYearCtrl = TextEditingController(text: existing?['manufacturing_year']?.toString() ?? '');
  final buyYearCtrl = TextEditingController(text: existing?['purchase_year']?.toString() ?? '');
  final usageCtrl = TextEditingController(text: existing?['usage_duration']?.toString() ?? '');
  final purposeCtrl = TextEditingController(text: existing?['purpose']?.toString() ?? '');
  final hourPriceCtrl = TextEditingController(text: existing?['price_per_hour']?.toString() ?? '');
  final dayPriceCtrl = TextEditingController(text: existing?['price_per_day']?.toString() ?? '');
  final locationCtrl = TextEditingController(text: existing?['location']?.toString() ?? '');
  final districtCtrl = TextEditingController(text: existing?['district']?.toString() ?? '');
  final municipalityCtrl = TextEditingController(text: existing?['municipality']?.toString() ?? '');
  final descCtrl = TextEditingController(text: existing?['description']?.toString() ?? '');

  final existingProvince = existing?['province']?.toString().trim() ?? '';
  String? selectedProvince = NepalContext.provinces.contains(existingProvince)
      ? existingProvince
      : null;

  const conditions = ['New', 'Good', 'Used', 'Old'];
  String selectedCondition = existing?['equipment_condition']?.toString() ?? 'Good';
  if (!conditions.contains(selectedCondition)) selectedCondition = 'Good';

  final rawRental = (existing?['rental_type'] ?? 'both').toString().toLowerCase().trim();
  String selectedRentalType = (rawRental == 'hourly' || rawRental == 'hourly only')
      ? 'Hourly Only'
      : (rawRental == 'daily' || rawRental == 'per day only')
          ? 'Per Day Only'
          : 'Both';

  String selectedStatus = existing?['status']?.toString() ?? 'available';
  XFile? selectedImage;
  double? lat = double.tryParse(existing?['latitude']?.toString() ?? '');
  double? lng = double.tryParse(existing?['longitude']?.toString() ?? '');
  bool gettingLocation = false;
  bool saving = false;

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text(isEdit ? 'Edit Equipment' : 'Add Equipment'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: () async {
                  final img = await pickAndCropEquipmentImage(ctx);
                  if (img != null) setDialogState(() => selectedImage = img);
                },
                child: Container(
                  height: 140,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.green),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: selectedImage != null
                      ? FutureBuilder(
                          future: selectedImage!.readAsBytes(),
                          builder: (_, snap) => snap.hasData
                              ? Image.memory(snap.data!, fit: BoxFit.cover)
                              : const Center(child: CircularProgressIndicator()),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_a_photo, size: 38, color: Colors.green),
                            Text(isEdit ? 'Replace Primary Photo (Optional)' : 'Select Equipment Photo'),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Equipment Name *'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedCategory,
                decoration: const InputDecoration(labelText: 'Category *'),
                items: NepalContext.equipmentCategories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedCategory = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: brandCtrl, decoration: const InputDecoration(labelText: 'Brand')),
              const SizedBox(height: 10),
              TextField(controller: modelCtrl, decoration: const InputDecoration(labelText: 'Model')),
              const SizedBox(height: 10),
              TextField(controller: plateCtrl, decoration: const InputDecoration(labelText: 'Number Plate (Optional)')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: mfgYearCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Mfg Year'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: buyYearCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Purchase Year'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedCondition,
                decoration: const InputDecoration(labelText: 'Condition'),
                items: conditions
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedCondition = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: usageCtrl, decoration: const InputDecoration(labelText: 'Usage Duration')),
              const SizedBox(height: 10),
              TextField(controller: purposeCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Purpose / Main Use')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedRentalType,
                decoration: const InputDecoration(labelText: 'Rental Type'),
                items: const [
                  DropdownMenuItem(value: 'Hourly Only', child: Text('Hourly Only')),
                  DropdownMenuItem(value: 'Per Day Only', child: Text('Per Day Only')),
                  DropdownMenuItem(value: 'Both', child: Text('Both Hourly & Per Day')),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedRentalType = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: hourPriceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'NPR / Hour'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: dayPriceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'NPR / Day'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedProvince ?? '',
                decoration: const InputDecoration(labelText: 'Province (Nepal)'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Select Province')),
                  ...NepalContext.provinces
                      .map((p) => DropdownMenuItem(value: p, child: Text(p))),
                ],
                onChanged: (v) => setDialogState(
                  () => selectedProvince = (v == null || v.isEmpty) ? null : v,
                ),
              ),
              const SizedBox(height: 10),
              TextField(controller: districtCtrl, decoration: const InputDecoration(labelText: 'District')),
              const SizedBox(height: 10),
              TextField(controller: municipalityCtrl, decoration: const InputDecoration(labelText: 'Municipality / Rural Municipality')),
              const SizedBox(height: 10),
              TextField(controller: locationCtrl, decoration: const InputDecoration(labelText: 'Address / Tole / Landmark')),
              const SizedBox(height: 10),
              if (isEdit) ...[
                DropdownButtonFormField<String>(
                  initialValue: selectedStatus == 'unavailable' ? 'unavailable' : 'available',
                  decoration: const InputDecoration(labelText: 'Availability Status'),
                  items: const [
                    DropdownMenuItem(value: 'available', child: Text('Available')),
                    DropdownMenuItem(value: 'unavailable', child: Text('Unavailable')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedStatus = v);
                  },
                ),
                const SizedBox(height: 10),
              ],
              OutlinedButton.icon(
                onPressed: gettingLocation
                    ? null
                    : () async {
                        setDialogState(() => gettingLocation = true);
                        try {
                          final pos = await fetchOwnerGpsPosition();
                          setDialogState(() {
                            lat = pos.latitude;
                            lng = pos.longitude;
                          });
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('Location error: $e')),
                            );
                          }
                        } finally {
                          setDialogState(() => gettingLocation = false);
                        }
                      },
                icon: const Icon(Icons.my_location),
                label: Text(gettingLocation ? 'Getting GPS...' : 'Capture GPS Location'),
              ),
              if (lat != null && lng != null)
                Text(
                  'GPS: ${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}',
                  style: const TextStyle(color: Colors.green, fontSize: 12),
                ),
              const SizedBox(height: 10),
              TextField(controller: descCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: saving
                ? null
                : () async {
                    final name = nameCtrl.text.trim();
                    final hourPrice = double.tryParse(hourPriceCtrl.text.trim());
                    final dayPrice = double.tryParse(dayPriceCtrl.text.trim());
                    final mfgYear = int.tryParse(mfgYearCtrl.text.trim());
                    final buyYear = int.tryParse(buyYearCtrl.text.trim());

                    final needsHourly = selectedRentalType == 'Hourly Only' || selectedRentalType == 'Both';
                    final needsDaily = selectedRentalType == 'Per Day Only' || selectedRentalType == 'Both';

                    if (name.isEmpty ||
                        (needsHourly && (hourPrice == null || hourPrice <= 0)) ||
                        (needsDaily && (dayPrice == null || dayPrice <= 0))) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Name and valid NPR prices are required.')),
                      );
                      return;
                    }

                    final payload = <String, dynamic>{
                      'name': name,
                      'type': selectedCategory,
                      'brand': brandCtrl.text.trim(),
                      'model': modelCtrl.text.trim(),
                      'number_plate': plateCtrl.text.trim(),
                      'manufacturing_year': mfgYear,
                      'purchase_year': buyYear,
                      'equipment_condition': selectedCondition,
                      'usage_duration': usageCtrl.text.trim(),
                      'purpose': purposeCtrl.text.trim(),
                      'price_per_hour': hourPrice ?? 0,
                      'price_per_day': dayPrice ?? 0,
                      'rental_type': selectedRentalType,
                      'province': selectedProvince ?? '',
                      'district': districtCtrl.text.trim(),
                      'municipality': municipalityCtrl.text.trim(),
                      'location': locationCtrl.text.trim(),
                      'latitude': lat,
                      'longitude': lng,
                      'description': descCtrl.text.trim(),
                      'status': selectedStatus,
                    };

                    setDialogState(() => saving = true);
                    try {
                      final response = isEdit
                          ? await ApiService.updateEquipment(id, payload, selectedImage)
                          : await ApiService.addEquipment(payload, selectedImage);
                      if (!dialogCtx.mounted) return;
                      Navigator.pop(dialogCtx, true);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              response['message']?.toString() ??
                                  (isEdit ? 'Equipment updated.' : 'Equipment added.'),
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      setDialogState(() => saving = false);
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Failed: $e')),
                        );
                      }
                    }
                  },
            icon: const Icon(Icons.save),
            label: Text(saving ? 'Saving...' : (isEdit ? 'Update' : 'Save Equipment')),
          ),
        ],
      ),
    ),
  );

  nameCtrl.dispose();
  brandCtrl.dispose();
  modelCtrl.dispose();
  plateCtrl.dispose();
  mfgYearCtrl.dispose();
  buyYearCtrl.dispose();
  usageCtrl.dispose();
  purposeCtrl.dispose();
  hourPriceCtrl.dispose();
  dayPriceCtrl.dispose();
  locationCtrl.dispose();
  districtCtrl.dispose();
  municipalityCtrl.dispose();
  descCtrl.dispose();

  return result == true;
}
