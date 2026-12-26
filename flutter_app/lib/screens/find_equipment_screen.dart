import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils/nepal_context.dart';
import '../widgets/equipment_visual.dart';
import 'equipment_details_screen.dart';
import 'equipment_map_screen.dart';

class FindEquipmentScreen extends StatefulWidget {
  final String? initialSearch;

  const FindEquipmentScreen({
    super.key,
    this.initialSearch,
  });

  @override
  State<FindEquipmentScreen> createState() => _FindEquipmentScreenState();
}

class _FindEquipmentScreenState extends State<FindEquipmentScreen> {
  final TextEditingController searchController = TextEditingController();

  String? _selectedType;
  String? _selectedProvince;
  String? _selectedDistrict;
  String? _selectedMunicipality;
  String _availabilityFilter = 'available'; // 'available' | 'all'
  String _sort = 'newest'; // 'newest' | 'price_low' | 'price_high' | 'name'
  double? _minPrice;
  double? _maxPrice;

  List<String> _availableDistricts = [];
  List<String> _availableMunicipalities = [];

  late Future<List> equipment;

  @override
  void initState() {
    super.initState();
    searchController.text = widget.initialSearch ?? '';
    _loadLocations();
    equipment = _fetchEquipment();
  }

  Future<void> _loadLocations() async {
    try {
      final data = await ApiService.equipmentLocations();
      if (!mounted) return;
      setState(() {
        _availableDistricts =
            ((data['districts'] as List?) ?? []).map((e) => e.toString()).toList();
        _availableMunicipalities = ((data['municipalities'] as List?) ?? [])
            .map((e) => e.toString())
            .toList();
      });
    } catch (_) {
      // Non-blocking: user can still type any district/municipality manually.
    }
  }

  Future<List> _fetchEquipment() {
    return ApiService.equipment(
      search: searchController.text.trim(),
      type: _selectedType,
      status: _availabilityFilter == 'available' ? 'true' : null,
      province: _selectedProvince,
      district: _selectedDistrict,
      municipality: _selectedMunicipality,
      minPrice: _minPrice,
      maxPrice: _maxPrice,
      sort: _sort,
    );
  }

  void searchEquipment() {
    setState(() {
      equipment = _fetchEquipment();
    });
  }

  Future<void> refreshEquipment() async {
    final request = _fetchEquipment();
    setState(() {
      equipment = request;
    });
    await request;
  }

  int get _activeFilterCount {
    int count = 0;
    if (_selectedType != null && _selectedType!.isNotEmpty) count++;
    if (_selectedProvince != null && _selectedProvince!.isNotEmpty) count++;
    if (_selectedDistrict != null && _selectedDistrict!.isNotEmpty) count++;
    if (_selectedMunicipality != null && _selectedMunicipality!.isNotEmpty) {
      count++;
    }
    if (_minPrice != null) count++;
    if (_maxPrice != null) count++;
    if (_availabilityFilter != 'available') count++;
    if (_sort != 'newest') count++;
    return count;
  }

  void _clearAllFilters() {
    setState(() {
      searchController.clear();
      _selectedType = null;
      _selectedProvince = null;
      _selectedDistrict = null;
      _selectedMunicipality = null;
      _minPrice = null;
      _maxPrice = null;
      _availabilityFilter = 'available';
      _sort = 'newest';
      equipment = _fetchEquipment();
    });
  }

  Future<void> _openFilterSheet() async {
    String? type = _selectedType;
    String? province = _selectedProvince;
    String avail = _availabilityFilter;
    String sort = _sort;
    final districtCtrl = TextEditingController(text: _selectedDistrict ?? '');
    final municipalityCtrl =
        TextEditingController(text: _selectedMunicipality ?? '');
    final minCtrl = TextEditingController(
      text: _minPrice != null ? _minPrice!.toStringAsFixed(0) : '',
    );
    final maxCtrl = TextEditingController(
      text: _maxPrice != null ? _maxPrice!.toStringAsFixed(0) : '',
    );

    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            18 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Filter Equipment',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setSheet(() {
                          type = null;
                          province = null;
                          districtCtrl.clear();
                          municipalityCtrl.clear();
                          minCtrl.clear();
                          maxCtrl.clear();
                          avail = 'available';
                          sort = 'newest';
                        });
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: type ?? '',
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All Categories')),
                    ...NepalContext.equipmentCategories.map(
                      (c) => DropdownMenuItem(value: c, child: Text(c)),
                    ),
                  ],
                  onChanged: (v) => setSheet(() => type = (v == null || v.isEmpty) ? null : v),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: province ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Province (Nepal)',
                  ),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All 7 Provinces')),
                    ...NepalContext.provinces.map(
                      (p) => DropdownMenuItem(value: p, child: Text(p)),
                    ),
                  ],
                  onChanged: (v) => setSheet(
                    () => province = (v == null || v.isEmpty) ? null : v,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: districtCtrl,
                  decoration: InputDecoration(
                    labelText: 'District',
                    hintText: _availableDistricts.isNotEmpty
                        ? 'e.g. ${_availableDistricts.take(3).join(', ')}'
                        : 'e.g. Rupandehi, Chitwan, Kaski',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: municipalityCtrl,
                  decoration: InputDecoration(
                    labelText: 'Municipality / Rural Municipality',
                    hintText: _availableMunicipalities.isNotEmpty
                        ? 'e.g. ${_availableMunicipalities.take(2).join(', ')}'
                        : 'e.g. Butwal, Pokhara',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: minCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Min Price (NPR)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: maxCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Max Price (NPR)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: avail,
                  decoration: const InputDecoration(labelText: 'Availability'),
                  items: const [
                    DropdownMenuItem(value: 'available', child: Text('Available Only')),
                    DropdownMenuItem(value: 'all', child: Text('All Listings')),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheet(() => avail = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: sort,
                  decoration: const InputDecoration(labelText: 'Sort By'),
                  items: const [
                    DropdownMenuItem(value: 'newest', child: Text('Relevance / Newest')),
                    DropdownMenuItem(value: 'price_low', child: Text('Price: Low to High')),
                    DropdownMenuItem(value: 'price_high', child: Text('Price: High to Low')),
                    DropdownMenuItem(value: 'name', child: Text('Name (A–Z)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheet(() => sort = v);
                  },
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.check),
                  label: const Text('APPLY FILTERS'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (applied == true && mounted) {
      setState(() {
        _selectedType = type;
        _selectedProvince = province;
        _selectedDistrict =
            districtCtrl.text.trim().isEmpty ? null : districtCtrl.text.trim();
        _selectedMunicipality = municipalityCtrl.text.trim().isEmpty
            ? null
            : municipalityCtrl.text.trim();
        _minPrice = double.tryParse(minCtrl.text.trim());
        _maxPrice = double.tryParse(maxCtrl.text.trim());
        _availabilityFilter = avail;
        _sort = sort;
        equipment = _fetchEquipment();
      });
    }

    districtCtrl.dispose();
    municipalityCtrl.dispose();
    minCtrl.dispose();
    maxCtrl.dispose();
  }

  String priceText(Map item) {
    final rentalType =
        (item['rental_type'] ?? 'both').toString().toLowerCase().trim();
    final showHourly =
        rentalType == 'hourly' || rentalType == 'hourly only' || rentalType == 'both';
    final showDaily =
        rentalType == 'daily' || rentalType == 'per day only' || rentalType == 'both';

    final hour = item['price_per_hour'];
    final day = item['price_per_day'];
    final parts = <String>[];

    if (showHourly && hour != null && hour.toString() != '0') {
      parts.add('${NepalContext.formatNpr(hour)} / hour');
    }
    if (showDaily && day != null && day.toString() != '0') {
      parts.add('${NepalContext.formatNpr(day)} / day');
    }

    return parts.isEmpty ? 'Price not available' : parts.join('\n');
  }

  Widget equipmentImage(Map item) {
    final image = item['image_url']?.toString();
    final type = item['type']?.toString();
    final icon = equipmentIcon(type);

    return Container(
      width: 108,
      height: 108,
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: image != null && image.trim().isNotEmpty
          ? Image.network(
              ApiService.imageUrl(image),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Icon(icon, size: 42, color: Colors.green.shade700),
              ),
            )
          : Center(
              child: Icon(icon, size: 42, color: Colors.green.shade700),
            ),
    );
  }

  Widget _buildActiveChips() {
    final chips = <Widget>[];
    if (_selectedType != null) {
      chips.add(InputChip(
        label: Text(_selectedType!),
        onDeleted: () {
          setState(() => _selectedType = null);
          searchEquipment();
        },
      ));
    }
    if (_selectedProvince != null) {
      chips.add(InputChip(
        label: Text('Province: $_selectedProvince'),
        onDeleted: () {
          setState(() => _selectedProvince = null);
          searchEquipment();
        },
      ));
    }
    if (_selectedDistrict != null) {
      chips.add(InputChip(
        label: Text('District: $_selectedDistrict'),
        onDeleted: () {
          setState(() => _selectedDistrict = null);
          searchEquipment();
        },
      ));
    }
    if (_selectedMunicipality != null) {
      chips.add(InputChip(
        label: Text(_selectedMunicipality!),
        onDeleted: () {
          setState(() => _selectedMunicipality = null);
          searchEquipment();
        },
      ));
    }
    if (_minPrice != null || _maxPrice != null) {
      chips.add(InputChip(
        label: Text(
          'NPR ${_minPrice?.toStringAsFixed(0) ?? '0'}–${_maxPrice?.toStringAsFixed(0) ?? '∞'}',
        ),
        onDeleted: () {
          setState(() {
            _minPrice = null;
            _maxPrice = null;
          });
          searchEquipment();
        },
      ));
    }
    if (_sort != 'newest') {
      chips.add(InputChip(
        label: Text('Sort: ${_sort.replaceAll('_', ' ')}'),
        onDeleted: () {
          setState(() => _sort = 'newest');
          searchEquipment();
        },
      ));
    }
    if (chips.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...chips.map((c) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: c,
                )),
            TextButton(
              onPressed: _clearAllFilters,
              child: const Text('Clear all'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filterCount = _activeFilterCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Find Equipment',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Open Map View',
            icon: const Icon(Icons.map_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const EquipmentMapScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search Tractor, Tiller, Pump...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onSubmitted: (_) => searchEquipment(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Filters',
                  onPressed: _openFilterSheet,
                  icon: Badge(
                    isLabelVisible: filterCount > 0,
                    label: Text('$filterCount'),
                    child: const Icon(Icons.tune),
                  ),
                ),
                const SizedBox(width: 6),
                ElevatedButton(
                  onPressed: searchEquipment,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 15,
                    ),
                  ),
                  child: const Icon(Icons.search),
                ),
              ],
            ),
            _buildActiveChips(),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List>(
                future: equipment,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 80),
                        const Icon(Icons.error_outline, size: 55, color: Colors.red),
                        const SizedBox(height: 12),
                        const Center(
                          child: Text(
                            'Failed to load equipment',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              '${snapshot.error}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        Center(
                          child: ElevatedButton(
                            onPressed: searchEquipment,
                            child: const Text('Try Again'),
                          ),
                        ),
                      ],
                    );
                  }

                  final items = snapshot.data ?? [];
                  if (items.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 100),
                        const Icon(
                          Icons.agriculture_outlined,
                          size: 60,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 12),
                        const Center(
                          child: Text(
                            'No matching equipment found.',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (filterCount > 0 || searchController.text.isNotEmpty)
                          Center(
                            child: TextButton(
                              onPressed: _clearAllFilters,
                              child: const Text('Clear all filters'),
                            ),
                          ),
                      ],
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: refreshEquipment,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = Map<String, dynamic>.from(items[index]);
                        final name = item['name']?.toString() ?? 'Equipment';
                        final type = item['type']?.toString() ?? 'N/A';
                        final owner = item['owner_name']?.toString() ?? 'Owner';
                        final location =
                            item['location']?.toString() ??
                            item['district']?.toString() ??
                            'Nepal';
                        final availability =
                            item['status']?.toString() ?? 'available';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 14),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      EquipmentDetailsScreen(equipment: item),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  equipmentImage(item),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text('Type: $type'),
                                        Text(
                                          'Owner: $owner',
                                          style: TextStyle(color: Colors.grey.shade600),
                                        ),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.location_on,
                                              size: 16,
                                              color: Colors.grey.shade600,
                                            ),
                                            const SizedBox(width: 3),
                                            Expanded(child: Text(location)),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          priceText(item),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: availability
                                                    .toLowerCase()
                                                    .contains('unavailable')
                                                ? Colors.orange.shade100
                                                : Colors.green.shade100,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            availability.toUpperCase(),
                                            style: TextStyle(
                                              color: availability
                                                      .toLowerCase()
                                                      .contains('unavailable')
                                                  ? Colors.orange.shade800
                                                  : Colors.green.shade700,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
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
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
}
