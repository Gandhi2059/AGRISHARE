import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

import '../services/api_service.dart';
import '../widgets/equipment_visual.dart';
import 'owner_payment_details_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() =>
      _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState
    extends State<OwnerDashboardScreen> {

  static const List<String> equipmentCategories = [
    'Tractors',
    'Seed Drills',
    'Rotavators',
    'Water Pumps',
    'Power Tillers',
    'Sprayers',
  ];

  String _categoryName(dynamic value) {
    final raw = (value ?? '').toString().trim().toLowerCase();
    const aliases = {
      'tractor': 'Tractors',
      'tractors': 'Tractors',
      'seed drill': 'Seed Drills',
      'seed drills': 'Seed Drills',
      'rotavator': 'Rotavators',
      'rotavators': 'Rotavators',
      'water pump': 'Water Pumps',
      'water pumps': 'Water Pumps',
      'power tiller': 'Power Tillers',
      'power tillers': 'Power Tillers',
      'sprayer': 'Sprayers',
      'sprayers': 'Sprayers',
    };
    return aliases[raw] ?? (value?.toString().trim().isNotEmpty == true
        ? value.toString().trim()
        : 'Other Equipment');
  }

  String _rentalType(dynamic value) {
    final type = (value ?? 'Both').toString().trim().toLowerCase();
    if (type == 'hourly' || type == 'hourly only') {
      return 'Hourly Only';
    }
    if (type == 'daily' || type == 'per day only') {
      return 'Per Day Only';
    }
    return 'Both';
  }

  late Future<List> equipment;
  late Future<List> bookings;

  @override
  void initState() {
    super.initState();
    equipment = ApiService.ownerEquipment();
    bookings = ApiService.ownerBookings();
  }

  Future<Position> getCurrentPosition() async {
    final serviceEnabled =
        await Geolocator.isLocationServiceEnabled();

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

  Future<void> refreshData() async {
    setState(() {
      equipment = ApiService.ownerEquipment();
      bookings = ApiService.ownerBookings();
    });

    await Future.wait([equipment, bookings]);
  }

  Future<XFile?> pickImage(BuildContext context) async {
    final picker = ImagePicker();

    final pickedImage = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );

    if (pickedImage == null || !context.mounted) {
      return null;
    }

    final croppedImage = await ImageCropper().cropImage(
      sourcePath: pickedImage.path,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 90,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Adjust Photo',
          toolbarColor: Colors.green,
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.original,
          lockAspectRatio: false,
          aspectRatioPresets: const [
            CropAspectRatioPreset.original,
            CropAspectRatioPreset.square,
            CropAspectRatioPreset.ratio4x3,
            CropAspectRatioPreset.ratio16x9,
          ],
        ),
        WebUiSettings(
          context: context,
          presentStyle: WebPresentStyle.dialog,
          size: const CropperSize(width: 340, height: 200),
          movable: true,
          rotatable: false,
          scalable: false,
          zoomable: false,
          zoomOnTouch: false,
          zoomOnWheel: false,
          cropBoxMovable: true,
          cropBoxResizable: true,
          guides: false,
          center: false,
          translations: const WebTranslations(
            title: 'Crop Image',
            rotateLeftTooltip: 'Rotate left',
            rotateRightTooltip: 'Rotate right',
            cancelButton: 'Cancel',
            cropButton: 'OK',
          ),
        ),
      ],
    );

    if (croppedImage == null) {
      return null;
    }

    final bytes = await croppedImage.readAsBytes();

    return XFile.fromData(
      bytes,
      name: 'equipment_photo.jpg',
      mimeType: 'image/jpeg',
    );
  }

  // ADD EQUIPMENT

  Future<void> addEquipment() async {
    final nameController = TextEditingController();
    final typeController = TextEditingController(text: 'Tractors');
    final brandController = TextEditingController();
    final modelController = TextEditingController();
    final numberPlateController = TextEditingController();
    final manufacturingYearController = TextEditingController();
    final purchaseYearController = TextEditingController();
    final usageDurationController = TextEditingController();
    final purposeController = TextEditingController();
    final hourPriceController = TextEditingController();
    final dayPriceController = TextEditingController();
    final locationController = TextEditingController();
    final descriptionController = TextEditingController();

    String selectedCondition = 'Good';
    String selectedRentalType = 'Both';

    XFile? selectedImage;
    double? selectedLatitude;
    double? selectedLongitude;
    bool isGettingLocation = false;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Equipment'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        final image = await pickImage(context);
                        if (image != null) {
                          setDialogState(() {
                            selectedImage = image;
                          });
                        }
                      },
                      child: Container(
                        height: 150,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.green),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: selectedImage == null
                            ? const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo,
                                      size: 40, color: Colors.green),
                                  Text('Select Equipment Photo'),
                                ],
                              )
                            : FutureBuilder(
                                future: selectedImage!.readAsBytes(),
                                builder: (context, snapshot) {
                                  if (!snapshot.hasData) {
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }
                                  return Image.memory(
                                    snapshot.data!,
                                    fit: BoxFit.cover,
                                  );
                                },
                              ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Equipment Name',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue: equipmentCategories.first,
                      decoration: const InputDecoration(
                        labelText: 'Equipment Category',
                        prefixIcon: Icon(Icons.category),
                        border: OutlineInputBorder(),
                      ),
                      items: equipmentCategories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          typeController.text = value;
                        }
                      },
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: brandController,
                      decoration: const InputDecoration(
                        labelText: 'Brand',
                        hintText: 'e.g. Mahindra',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: modelController,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: numberPlateController,
                      decoration: const InputDecoration(
                        labelText: 'Number Plate (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: manufacturingYearController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Manufacturing Year',
                        hintText: 'e.g. 2020',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: purchaseYearController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Purchase Year',
                        hintText: 'e.g. 2021',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue: selectedCondition,
                      decoration: const InputDecoration(
                        labelText: 'Equipment Condition',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'New',
                          child: Text('New'),
                        ),
                        DropdownMenuItem(
                          value: 'Good',
                          child: Text('Good'),
                        ),
                        DropdownMenuItem(
                          value: 'Used',
                          child: Text('Used'),
                        ),
                        DropdownMenuItem(
                          value: 'Old',
                          child: Text('Old'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedCondition = value;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: usageDurationController,
                      decoration: const InputDecoration(
                        labelText: 'Usage Duration',
                        hintText: 'e.g. 3 years',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: purposeController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Purpose / Main Use',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: hourPriceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price per Hour (Rs.)',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: dayPriceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price per Day (Rs.)',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue: selectedRentalType,
                      decoration: const InputDecoration(
                        labelText: 'Rental Type',
                        prefixIcon: Icon(Icons.schedule),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Hourly Only',
                          child: Text('Hourly Only'),
                        ),
                        DropdownMenuItem(
                          value: 'Per Day Only',
                          child: Text('Per Day Only'),
                        ),
                        DropdownMenuItem(
                          value: 'Both',
                          child: Text('Both Hourly & Per Day'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedRentalType = value);
                        }
                      },
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: locationController,
                      decoration: const InputDecoration(
                        labelText: 'Location',
                        hintText: 'e.g. Butwal, Rupandehi',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    OutlinedButton.icon(
                      onPressed: isGettingLocation
                          ? null
                          : () async {
                              setDialogState(() {
                                isGettingLocation = true;
                              });

                              try {
                                final position =
                                    await getCurrentPosition();

                                setDialogState(() {
                                  selectedLatitude =
                                      position.latitude;
                                  selectedLongitude =
                                      position.longitude;
                                });
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Location error: $e'),
                                    ),
                                  );
                                }
                              } finally {
                                setDialogState(() {
                                  isGettingLocation = false;
                                });
                              }
                            },
                      icon: const Icon(Icons.my_location),
                      label: Text(
                        isGettingLocation
                            ? 'Getting Location...'
                            : 'Get Current GPS Location',
                      ),
                    ),

                    if (selectedLatitude != null &&
                        selectedLongitude != null)
                      Text(
                        'GPS: ${selectedLatitude!.toStringAsFixed(6)}, '
                        '${selectedLongitude!.toStringAsFixed(6)}',
                        style: const TextStyle(color: Colors.green),
                      ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
                            actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext, false);
                  },
                  child: const Text('Cancel'),
                ),

                ElevatedButton.icon(
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final type = typeController.text.trim();

                    final hourPrice = double.tryParse(
                      hourPriceController.text.trim(),
                    );

                    final dayPrice = double.tryParse(
                      dayPriceController.text.trim(),
                    );

                    final manufacturingYear =
                        int.tryParse(
                      manufacturingYearController.text.trim(),
                    );

                    final purchaseYear = int.tryParse(
                      purchaseYearController.text.trim(),
                    );

                    final needsHourly =
                        selectedRentalType == 'Hourly Only' ||
                        selectedRentalType == 'Both';
                    final needsDaily =
                        selectedRentalType == 'Per Day Only' ||
                        selectedRentalType == 'Both';

                    if (name.isEmpty ||
                        type.isEmpty ||
                        (needsHourly && (hourPrice == null || hourPrice <= 0)) ||
                        (needsDaily && (dayPrice == null || dayPrice <= 0))) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Name, type and valid prices are required.',
                          ),
                        ),
                      );
                      return;
                    }

                    if ((manufacturingYearController.text.trim().isNotEmpty &&
                            manufacturingYear == null) ||
                        (purchaseYearController.text.trim().isNotEmpty &&
                            purchaseYear == null)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Enter a valid year.'),
                        ),
                      );
                      return;
                    }

                    try {
                      final response =
                          await ApiService.addEquipment(
                        {
                          'name': name,
                          'type': type,
                          'brand': brandController.text.trim(),
                          'model': modelController.text.trim(),
                          'number_plate':
                              numberPlateController.text.trim(),
                          'manufacturing_year': manufacturingYear,
                          'purchase_year': purchaseYear,
                          'equipment_condition': selectedCondition,
                          'usage_duration':
                              usageDurationController.text.trim(),
                          'purpose': purposeController.text.trim(),
                          'price_per_hour': hourPrice ?? 0,
                          'price_per_day': dayPrice ?? 0,
                          'rental_type': selectedRentalType,
                          'location': locationController.text.trim(),
                          'latitude': selectedLatitude,
                          'longitude': selectedLongitude,
                          'description':
                              descriptionController.text.trim(),
                          'status': 'available',
                        },
                        selectedImage,
                      );

                      if (!mounted || !dialogContext.mounted) {
                        return;
                      }

                      Navigator.pop(dialogContext, true);

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            response['message'] ??
                                'Equipment added successfully.',
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Failed to add equipment: $e',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Save Equipment'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    typeController.dispose();
    brandController.dispose();
    modelController.dispose();
    numberPlateController.dispose();
    manufacturingYearController.dispose();
    purchaseYearController.dispose();
    usageDurationController.dispose();
    purposeController.dispose();
    hourPriceController.dispose();
    dayPriceController.dispose();
    locationController.dispose();
    descriptionController.dispose();

    if (result == true && mounted) {
      await refreshData();
    }
  }
  // =========================================================
  // EDIT EQUIPMENT
  // =========================================================

  Future<void> editEquipment(Map item) async {
    final id = item['id']?.toString().trim();

    if (id == null || id.isEmpty) return;

    final nameController = TextEditingController(
      text: item['name']?.toString() ?? '',
    );

    final typeController = TextEditingController(
      text: _categoryName(item['type']),
    );

    final brandController = TextEditingController(
      text: item['brand']?.toString() ?? '',
    );

    final modelController = TextEditingController(
      text: item['model']?.toString() ?? '',
    );

    final numberPlateController = TextEditingController(
      text: item['number_plate']?.toString() ?? '',
    );

    final manufacturingYearController = TextEditingController(
      text: item['manufacturing_year']?.toString() ?? '',
    );

    final purchaseYearController = TextEditingController(
      text: item['purchase_year']?.toString() ?? '',
    );

    final usageDurationController = TextEditingController(
      text: item['usage_duration']?.toString() ?? '',
    );

    final purposeController = TextEditingController(
      text: item['purpose']?.toString() ?? '',
    );

    final hourPriceController = TextEditingController(
      text: item['price_per_hour']?.toString() ?? '',
    );

    final dayPriceController = TextEditingController(
      text: item['price_per_day']?.toString() ?? '',
    );

    final locationController = TextEditingController(
      text: item['location']?.toString() ?? '',
    );

    final descriptionController = TextEditingController(
      text: item['description']?.toString() ?? '',
    );

    String selectedCondition =
        item['equipment_condition']?.toString() ?? 'Good';
    String selectedRentalType = _rentalType(item['rental_type']);

    const conditions = [
      'New',
      'Good',
      'Used',
      'Old',
    ];

    if (!conditions.contains(selectedCondition)) {
      selectedCondition = 'Good';
    }

    String selectedStatus =
        item['status']?.toString() ?? 'available';

    XFile? selectedImage;

    double? selectedLatitude =
        double.tryParse(item['latitude']?.toString() ?? '');

    double? selectedLongitude =
        double.tryParse(item['longitude']?.toString() ?? '');

    bool isGettingLocation = false;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.edit, color: Colors.green),
                  SizedBox(width: 8),
                  Text('Edit Equipment'),
                ],
              ),

              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // PHOTO
                    GestureDetector(
                      onTap: () async {
                        final image = await pickImage(context);

                        if (image != null) {
                          setDialogState(() {
                            selectedImage = image;
                          });
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        height: 150,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green),
                        ),
                        child: selectedImage != null
                            ? FutureBuilder(
                                future: selectedImage!.readAsBytes(),
                                builder: (context, snapshot) {
                                  if (!snapshot.hasData) {
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }

                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.memory(
                                      snapshot.data!,
                                      fit: BoxFit.cover,
                                    ),
                                  );
                                },
                              )
                            : item['image_url'] != null &&
                                    item['image_url'].toString().isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      ApiService.imageUrl(item['image_url']),
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) {
                                        return EquipmentVisual(
                                          type: item['type']?.toString(),
                                          iconSize: 50,
                                        );
                                      },
                                    ),
                                  )
                                : const Center(
                                    child: Icon(
                                      Icons.add_a_photo,
                                      size: 42,
                                      color: Colors.green,
                                    ),
                                  ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // NAME
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Equipment Name',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.agriculture),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // CATEGORY / TYPE
                    DropdownButtonFormField<String>(
                      initialValue: equipmentCategories.contains(
                        _categoryName(typeController.text),
                      )
                          ? _categoryName(typeController.text)
                          : equipmentCategories.first,
                      decoration: const InputDecoration(
                        labelText: 'Equipment Category',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: equipmentCategories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => typeController.text = value);
                        }
                      },
                    ),

                    const SizedBox(height: 12),

                    // BRAND
                    TextField(
                      controller: brandController,
                      decoration: const InputDecoration(
                        labelText: 'Brand',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.business),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // MODEL
                    TextField(
                      controller: modelController,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.settings),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // NUMBER PLATE
                    TextField(
                      controller: numberPlateController,
                      decoration: const InputDecoration(
                        labelText: 'Number Plate (if applicable)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.confirmation_number),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // MANUFACTURING YEAR
                    TextField(
                      controller: manufacturingYearController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Manufacturing Year',
                        hintText: 'e.g. 2020',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.factory),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // PURCHASE YEAR
                    TextField(
                      controller: purchaseYearController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Purchase Year',
                        hintText: 'e.g. 2022',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.shopping_cart),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // CONDITION
                    DropdownButtonFormField<String>(
                      initialValue: selectedCondition,
                      decoration: const InputDecoration(
                        labelText: 'Equipment Condition',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.verified),
                      ),
                      items: conditions.map((condition) {
                        return DropdownMenuItem(
                          value: condition,
                          child: Text(condition),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedCondition = value;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 12),

                    // USAGE DURATION
                    TextField(
                      controller: usageDurationController,
                      decoration: const InputDecoration(
                        labelText: 'Usage Duration',
                        hintText: 'e.g. 3 years',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.timer),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // PURPOSE
                    TextField(
                      controller: purposeController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Purpose',
                        hintText: 'What is this equipment used for?',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.work),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // PRICE PER HOUR
                    TextField(
                      controller: hourPriceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price per Hour (NPR)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.currency_rupee),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // PRICE PER DAY
                    TextField(
                      controller: dayPriceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price per Day (NPR)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.currency_rupee),
                      ),
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue: selectedRentalType,
                      decoration: const InputDecoration(
                        labelText: 'Rental Type',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.schedule),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Hourly Only',
                          child: Text('Hourly Only'),
                        ),
                        DropdownMenuItem(
                          value: 'Per Day Only',
                          child: Text('Per Day Only'),
                        ),
                        DropdownMenuItem(
                          value: 'Both',
                          child: Text('Both Hourly & Per Day'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedRentalType = value);
                        }
                      },
                    ),

                    const SizedBox(height: 12),

                    // LOCATION
                    TextField(
                      controller: locationController,
                      decoration: const InputDecoration(
                        labelText: 'Location',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_on),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // GPS LOCATION
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: isGettingLocation
                            ? null
                            : () async {
                                setDialogState(() {
                                  isGettingLocation = true;
                                });

                                try {
                                  final position =
                                      await getCurrentPosition();

                                  setDialogState(() {
                                    selectedLatitude = position.latitude;
                                    selectedLongitude = position.longitude;
                                  });
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Location error: $e'),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (context.mounted) {
                                    setDialogState(() {
                                      isGettingLocation = false;
                                    });
                                  }
                                }
                              },
                        icon: isGettingLocation
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location),
                        label: Text(
                          isGettingLocation
                              ? 'Getting Location...'
                              : 'Get Current GPS Location',
                        ),
                      ),
                    ),

                    if (selectedLatitude != null &&
                        selectedLongitude != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'GPS: ${selectedLatitude!.toStringAsFixed(6)}, '
                          '${selectedLongitude!.toStringAsFixed(6)}',
                          style: const TextStyle(
                            color: Colors.green,
                            fontSize: 12,
                          ),
                        ),
                      ),

                    const SizedBox(height: 12),

                    // DESCRIPTION
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.description),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // AVAILABILITY
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
                      decoration: const InputDecoration(
                        labelText: 'Availability',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.check_circle_outline),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'available',
                          child: Text('Available'),
                        ),
                        DropdownMenuItem(
                          value: 'unavailable',
                          child: Text('Unavailable'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedStatus = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),

              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext, false);
                  },
                  child: const Text('Cancel'),
                ),

                ElevatedButton.icon(
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final type = typeController.text.trim();

                    final hourPrice = double.tryParse(
                      hourPriceController.text.trim(),
                    );

                    final dayPrice = double.tryParse(
                      dayPriceController.text.trim(),
                    );

                    final manufacturingYear =
                        int.tryParse(manufacturingYearController.text.trim());

                    final purchaseYear =
                        int.tryParse(purchaseYearController.text.trim());

                    final needsHourly =
                        selectedRentalType == 'Hourly Only' ||
                        selectedRentalType == 'Both';
                    final needsDaily =
                        selectedRentalType == 'Per Day Only' ||
                        selectedRentalType == 'Both';

                    if (name.isEmpty ||
                        type.isEmpty ||
                        (needsHourly && (hourPrice == null || hourPrice <= 0)) ||
                        (needsDaily && (dayPrice == null || dayPrice <= 0))) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Name, category, hourly price and daily price are required.',
                          ),
                        ),
                      );
                      return;
                    }

                    if ((manufacturingYear != null &&
                            (manufacturingYear < 1900 ||
                                manufacturingYear > DateTime.now().year)) ||
                        (purchaseYear != null &&
                            (purchaseYear < 1900 ||
                                purchaseYear > DateTime.now().year))) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please enter a valid year.'),
                        ),
                      );
                      return;
                    }

                    try {
                      final response = await ApiService.updateEquipment(
                        id,
                        {
                          'name': name,
                          'type': type,
                          'brand': brandController.text.trim(),
                          'model': modelController.text.trim(),
                          'number_plate': numberPlateController.text.trim(),
                          'manufacturing_year': manufacturingYear,
                          'purchase_year': purchaseYear,
                          'equipment_condition': selectedCondition,
                          'usage_duration': usageDurationController.text.trim(),
                          'purpose': purposeController.text.trim(),
                          'price_per_hour': hourPrice ?? 0,
                          'price_per_day': dayPrice ?? 0,
                          'rental_type': selectedRentalType,
                          'location': locationController.text.trim(),
                          'latitude': selectedLatitude,
                          'longitude': selectedLongitude,
                          'description': descriptionController.text.trim(),
                          'status': selectedStatus,
                        },
                        selectedImage,
                      );

                      if (!mounted ||
                          !dialogContext.mounted ||
                          !context.mounted) {
                        return;
                      }

                      Navigator.pop(dialogContext, true);

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            response['message'] ??
                                'Equipment updated successfully.',
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to update equipment: $e'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Update'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    typeController.dispose();
    brandController.dispose();
    modelController.dispose();
    numberPlateController.dispose();
    manufacturingYearController.dispose();
    purchaseYearController.dispose();
    usageDurationController.dispose();
    purposeController.dispose();
    hourPriceController.dispose();
    dayPriceController.dispose();
    locationController.dispose();
    descriptionController.dispose();

    if (result == true && mounted) {
      await refreshData();
    }
  }
  // =========================================================
  // DELETE EQUIPMENT
  // =========================================================

  Future<void> deleteEquipment(Map item) async {
    final id = item['id']?.toString().trim();

    if (id == null || id.isEmpty) return;

    final name = item['name']?.toString() ?? 'this equipment';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Equipment?'),
          content: Text('Are you sure you want to delete "$name"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      await ApiService.deleteEquipment(id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Equipment deleted successfully.'),
        ),
      );

      await refreshData();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete equipment: $e'),
        ),
      );
    }
  }

  // =========================================================
  // EQUIPMENT DETAILS
  // =========================================================

  void showEquipmentDetails(Map item) {
    final ownerName = item['owner_name']?.toString() ?? 'Owner';
    final ownerPhone = item['owner_phone']?.toString() ?? 'Not available';
    final location = item['location']?.toString() ?? 'Not available';
    final hourlyPrice = item['price_per_hour']?.toString() ?? '0';
    final dailyPrice = item['price_per_day']?.toString() ?? '0';
    final rentalType = _rentalType(item['rental_type']);
    final status = item['status']?.toString() ?? 'available';
    final description =
        item['description']?.toString() ?? 'No description available.';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // EQUIPMENT PHOTO
                if (item['image_url'] != null &&
                    item['image_url'].toString().isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.network(
                      ApiService.imageUrl(item['image_url']),
                      width: double.infinity,
                      height: 210,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 210,
                          color: Colors.green.shade50,
                          child: EquipmentVisual(
                            type: item['type']?.toString(),
                            iconSize: 70,
                          ),
                        );
                      },
                    ),
                  )
                else
                  Container(
                    height: 210,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.agriculture,
                      size: 70,
                      color: Colors.green,
                    ),
                  ),

                const SizedBox(height: 18),

                Text(
                  item['name']?.toString() ?? 'Equipment',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  'Category: ${item['type'] ?? 'N/A'}',
                  style: const TextStyle(fontSize: 15),
                ),

                const SizedBox(height: 16),

                // NEW EQUIPMENT INFORMATION

                _detailRow(
                  Icons.business,
                  'Brand',
                  item['brand']?.toString() ?? 'N/A',
                ),

                _detailRow(
                  Icons.settings,
                  'Model',
                  item['model']?.toString() ?? 'N/A',
                ),

                _detailRow(
                  Icons.confirmation_number,
                  'Number Plate',
                  item['number_plate']?.toString() ?? 'N/A',
                ),

                _detailRow(
                  Icons.factory,
                  'Manufacturing Year',
                  item['manufacturing_year']?.toString() ?? 'N/A',
                ),

                _detailRow(
                  Icons.shopping_cart,
                  'Purchase Year',
                  item['purchase_year']?.toString() ?? 'N/A',
                ),

                _detailRow(
                  Icons.verified,
                  'Condition',
                  item['equipment_condition']?.toString() ?? 'N/A',
                ),

                _detailRow(
                  Icons.timer,
                  'Usage Duration',
                  item['usage_duration']?.toString() ?? 'N/A',
                ),

                _detailRow(
                  Icons.work,
                  'Purpose',
                  item['purpose']?.toString() ?? 'N/A',
                ),

                const Divider(height: 25),

                // OWNER INFORMATION

                _detailRow(
                  Icons.person,
                  'Owner',
                  ownerName,
                ),

                _detailRow(
                  Icons.phone,
                  'Phone',
                  ownerPhone,
                ),

                _detailRow(
                  Icons.location_on,
                  'Location',
                  location,
                ),

                // PRICES

                _detailRow(
                  Icons.currency_rupee,
                  'Price per Hour',
                  'Rs. $hourlyPrice / hour',
                ),

                _detailRow(
                  Icons.currency_rupee,
                  'Price per Day',
                  'Rs. $dailyPrice / day',
                ),

                _detailRow(
                  Icons.schedule,
                  'Rental Type',
                  rentalType,
                ),

                // AVAILABILITY

                _detailRow(
                  status == 'available'
                      ? Icons.check_circle
                      : Icons.cancel,
                  'Status',
                  status == 'available'
                      ? 'Available'
                      : 'Unavailable',
                ),

                const SizedBox(height: 10),

                const Text(
                  'Description',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.grey,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 20),

                // EDIT AND DELETE BUTTONS

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          editEquipment(item);
                        },
                        icon: const Icon(Icons.edit),
                        label: const Text('Edit'),
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          deleteEquipment(item);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        icon: const Icon(Icons.delete),
                        label: const Text('Delete'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // DETAIL ROW
  // =========================================================

  Widget _detailRow(
    IconData icon,
    String title,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 21,
            color: Colors.green,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 14,
                ),
                children: [
                  TextSpan(
                    text: '$title: ',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(text: value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  // =========================================================
  // REVIEW SUMMARY
  // =========================================================

  Future<Map<String, dynamic>> loadReviewStats(List items) async {
    int totalReviews = 0;
    double totalRating = 0;

    //final List<Map<String, dynamic>> equipmentRatings = [];

    final futures = items.map((rawItem) async {
      final item = Map<String, dynamic>.from(rawItem as Map);

      final id = (item['id'] ?? item['equipment_id'])?.toString().trim();

      if (id == null || id.isEmpty) return null;

      try {
        final reviews = await ApiService.reviews(id);

        double itemTotal = 0;

        for (final review in reviews) {
          final rating = double.tryParse(
                review['rating']?.toString() ?? '',
              ) ??
              0;

          itemTotal += rating;
        }

        totalReviews += reviews.length;
        totalRating += itemTotal;

        return <String, dynamic>{
          'id': id,
          'name': item['name']?.toString() ?? 'Equipment',
          'count': reviews.length,
          'average': reviews.isEmpty ? 0.0 : itemTotal / reviews.length,
        };
      } catch (_) {
        return <String, dynamic>{
          'id': id,
          'name': item['name']?.toString() ?? 'Equipment',
          'count': 0,
          'average': 0.0,
          'failed': true,
        };
      }
    }).toList();

    final results = await Future.wait(futures);

    final validResults =
        results.whereType<Map<String, dynamic>>().toList();

    return {
      'totalReviews': totalReviews,
      'averageRating':
          totalReviews == 0 ? 0.0 : totalRating / totalReviews,
      'equipmentRatings': validResults,
    };
  }

  Widget _reviewStatCard(
    String title,
    String value,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.shade100),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: Colors.orange.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: Colors.orange.shade800,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.grey),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewSummarySection() {
    return FutureBuilder<List>(
      future: equipment,
      builder: (context, equipmentSnapshot) {
        if (equipmentSnapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (equipmentSnapshot.hasError) {
          return const Text('Unable to load review summary.');
        }

        final items = equipmentSnapshot.data ?? [];

        if (items.isEmpty) {
          return const Text('Add equipment to see reviews.');
        }

        return FutureBuilder<Map<String, dynamic>>(
          future: loadReviewStats(items),
          builder: (context, reviewSnapshot) {
            if (reviewSnapshot.connectionState ==
                ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            if (reviewSnapshot.hasError ||
                !reviewSnapshot.hasData) {
              return const Text('Review summary is unavailable.');
            }

            final stats = reviewSnapshot.data!;

            final totalReviews = stats['totalReviews'] as int;
            final averageRating = stats['averageRating'] as double;

            final ratings =
                stats['equipmentRatings'] as List<Map<String, dynamic>>;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _reviewStatCard(
                        'Total Reviews',
                        '$totalReviews',
                        Icons.rate_review,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: _reviewStatCard(
                        'Average Rating',
                        totalReviews == 0
                            ? '0.0 / 5'
                            : '${averageRating.toStringAsFixed(1)} / 5',
                        Icons.star,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                const Text(
                  'Equipment Ratings',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                ...ratings.map((rating) {
                  final count = rating['count'] as int;
                  final average = rating['average'] as double;
                  final failed = rating['failed'] == true;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFE8F5E9),
                        child: Icon(
                          Icons.agriculture,
                          color: Colors.green,
                        ),
                      ),

                      title: Text(
                        rating['name'].toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      subtitle: Text(
                        failed
                            ? 'Reviews could not be loaded'
                            : count == 0
                                ? 'No reviews yet'
                                : '$count ${count == 1 ? 'review' : 'reviews'}',
                      ),

                      trailing: failed
                          ? const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  count == 0
                                      ? '—'
                                      : average.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }

  // =========================================================
  // STAT CARD
  // =========================================================


  // =========================================================
  // BOOKING REQUEST QUEUE (read-only status overview)
  // =========================================================

  Widget _bookingRequestsSection() {
    return FutureBuilder<List>(
      future: bookings,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Text('Unable to load booking requests: ${snapshot.error}');
        }

        final requests = snapshot.data ?? [];
        if (requests.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text('No booking requests yet.'),
          );
        }

        final pending = requests.where((booking) {
          final status = (booking['status'] ?? 'pending')
              .toString()
              .toLowerCase();
          return status == 'pending';
        }).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Booking Requests',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (pending > 0)
                  Chip(
                    label: Text('$pending Pending'),
                    backgroundColor: Colors.orange.shade100,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ...requests.map((booking) {
              final status =
                  (booking['status'] ?? 'pending').toString();
              final normalized = status.toLowerCase();
              final statusColor = normalized == 'confirmed' ||
                      normalized == 'accepted' ||
                      normalized == 'completed'
                  ? Colors.green
                  : normalized == 'rejected' ||
                          normalized == 'cancelled'
                      ? Colors.red
                      : Colors.orange;

              final equipmentName = booking['equipment_name'] ??
                  booking['name'] ??
                  'Equipment';
              final farmerName = booking['farmer_name'] ??
                  booking['user_name'] ??
                  booking['customer_name'] ??
                  'Farmer';
              final bookingDate = booking['booking_date'] ??
                  booking['start_date'] ??
                  booking['date'] ??
                  'Date not provided';
              final startTime = booking['start_time']?.toString();
              final endTime = booking['end_time']?.toString();
              final rentalType = booking['rental_type']?.toString();
              final totalPrice = booking['total_price'] ??
                  booking['total_amount'] ??
                  booking['amount'];

              final timeLabel = (startTime != null || endTime != null)
                  ? '${startTime ?? '--'} - ${endTime ?? '--'}'
                  : (rentalType == 'Hourly' ? 'Hourly booking' : 'Daily booking');

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              equipmentName.toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('Farmer: $farmerName'),
                      Text('Date: $bookingDate'),
                      Text('Time: $timeLabel'),
                      if (rentalType != null)
                        Text('Rental type: $rentalType'),
                      if (totalPrice != null)
                        Text('Total: Rs. $totalPrice'),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _statCard(
    String title,
    int count,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.green.shade100,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: Colors.green.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: Colors.green.shade700,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.grey,
                  ),
                ),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Owner Dashboard',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Payment Details & QR',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OwnerPaymentDetailsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.qr_code_2),
          ),
          IconButton(
            onPressed: refreshData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: refreshData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Manage Your Equipment',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Add, edit and manage your agricultural equipment.',
              style: TextStyle(color: Colors.grey),
            ),

            const SizedBox(height: 20),

            // STATISTICS

            Row(
              children: [
                Expanded(
                  child: FutureBuilder<List>(
                    future: equipment,
                    builder: (context, snapshot) {
                      final count = snapshot.data?.length ?? 0;

                      return _statCard(
                        'Equipment',
                        count,
                        Icons.agriculture,
                      );
                    },
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: FutureBuilder<List>(
                    future: bookings,
                    builder: (context, snapshot) {
                      final count = snapshot.data?.length ?? 0;

                      return _statCard(
                        'Requests',
                        count,
                        Icons.calendar_month,
                      );
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // REVIEW SUMMARY

            _reviewSummarySection(),

            const SizedBox(height: 20),

            _bookingRequestsSection(),

            const SizedBox(height: 20),

            // ADD EQUIPMENT & PAYMENT SETUP BUTTONS

            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: addEquipment,
                icon: const Icon(Icons.add),
                label: const Text(
                  'ADD EQUIPMENT',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OwnerPaymentDetailsScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_2),
                label: const Text(
                  'MANAGE PAYMENT DETAILS & QR (0% FEE)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'My Equipment',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // EQUIPMENT LIST

            FutureBuilder<List>(
              future: equipment,
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        'Failed to load equipment.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final items = snapshot.data ?? [];

                if (items.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.grey.shade300,
                      ),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.agriculture,
                          size: 50,
                          color: Colors.grey,
                        ),

                        SizedBox(height: 10),

                        Text(
                          'No equipment added yet.',
                          style: TextStyle(fontSize: 16),
                        ),

                        SizedBox(height: 5),

                        Text(
                          'Tap ADD EQUIPMENT to add your first equipment.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }

                return _buildCategoryGroupedEquipment(items);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryGroupedEquipment(List items) {
    final categories = <String, List<Map>>{};
    for (final rawItem in items) {
      final item = Map<String, dynamic>.from(rawItem as Map);
      final category = _categoryName(item['type']);
      categories.putIfAbsent(category, () => []).add(item);
    }

    final orderedCategories = [
      ...equipmentCategories.where(categories.containsKey),
      ...categories.keys.where((category) =>
          !equipmentCategories.contains(category)).toList()..sort(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: orderedCategories.map((category) {
        final categoryItems = categories[category] ?? [];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      category,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('${categoryItems.length} items'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...categoryItems.map((item) {
                    final image = item['image_url'];

                    final status =
                        item['status']?.toString() ?? 'available';

                    final isAvailable = status == 'available';

                    final ownerName =
                        item['owner_name']?.toString() ?? 'Owner';

                    final ownerPhone =
                        item['owner_phone']?.toString() ??
                            'Not available';

                    final hourlyPrice =
                        item['price_per_hour']?.toString() ?? '0';

                    final dailyPrice =
                        item['price_per_day']?.toString() ?? '0';
                    final rentalType = _rentalType(item['rental_type']);

                    return _OwnerEquipmentHoverCard(
                      child: Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          showEquipmentDetails(item);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              // PHOTO

                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 85,
                                  height: 85,
                                  child: image != null &&
                                          image.toString().isNotEmpty
                                      ? Image.network(
                                          ApiService.imageUrl(image),
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) {
                                            return Container(
                                              color: Colors.green.shade50,
                                              child: const Icon(
                                                Icons.agriculture,
                                                size: 40,
                                                color: Colors.green,
                                              ),
                                            );
                                          },
                                        )
                                      : Container(
                                          color: Colors.green.shade50,
                                          child: const Icon(
                                            Icons.agriculture,
                                            size: 40,
                                            color: Colors.green,
                                          ),
                                        ),
                                ),
                              ),

                              const SizedBox(width: 12),

                              // EQUIPMENT INFORMATION

                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item['name']?.toString() ??
                                                'Equipment',
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),

                                        const Icon(
                                          Icons.arrow_forward_ios,
                                          size: 15,
                                          color: Colors.grey,
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 5),

                                    Text(
                                      'Type: ${item['type'] ?? 'N/A'}',
                                    ),

                                    const SizedBox(height: 3),

                                    Text(
                                      'Owner: $ownerName',
                                      style: const TextStyle(
                                        color: Colors.grey,
                                      ),
                                    ),

                                    const SizedBox(height: 3),

                                    Text(
                                      'Phone: $ownerPhone',
                                      style: const TextStyle(
                                        color: Colors.grey,
                                      ),
                                    ),

                                    const SizedBox(height: 3),

                                    Text(
                                      'Location: ${item['location'] ?? 'N/A'}',
                                      style: const TextStyle(
                                        color: Colors.grey,
                                      ),
                                    ),

                                    const SizedBox(height: 4),

                                    if (rentalType != 'Per Day Only')
                                      Text(
                                        'Rs. $hourlyPrice / hour',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),

                                    if (rentalType != 'Hourly Only')
                                      Text(
                                        'Rs. $dailyPrice / day',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),

                                    Text(
                                      'Rental: $rentalType',
                                      style: TextStyle(
                                        color: Colors.green.shade700,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),

                                    const SizedBox(height: 6),

                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isAvailable
                                                ? Colors.green.shade100
                                                : Colors.red.shade100,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            isAvailable
                                                ? 'Available'
                                                : 'Unavailable',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: isAvailable
                                                  ? Colors.green
                                                  : Colors.red,
                                            ),
                                          ),
                                        ),
                                        if (item['listing_status'] != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: item['listing_status'] == 'approved'
                                                  ? Colors.blue.shade50
                                                  : item['listing_status'] == 'rejected'
                                                      ? Colors.red.shade50
                                                      : Colors.orange.shade50,
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              item['listing_status'].toString().toUpperCase(),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: item['listing_status'] == 'approved'
                                                    ? Colors.blue.shade700
                                                    : item['listing_status'] == 'rejected'
                                                        ? Colors.red.shade700
                                                        : Colors.orange.shade800,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    );
                  }),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _OwnerEquipmentHoverCard extends StatefulWidget {
  const _OwnerEquipmentHoverCard({required this.child});

  final Widget child;

  @override
  State<_OwnerEquipmentHoverCard> createState() =>
      _OwnerEquipmentHoverCardState();
}

class _OwnerEquipmentHoverCardState
    extends State<_OwnerEquipmentHoverCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hovering ? -3 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: _hovering
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        child: widget.child,
      ),
    );
  }
}
