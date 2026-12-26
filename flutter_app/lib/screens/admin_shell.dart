import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../theme/brand.dart';
import '../utils/nepal_context.dart';
import 'login_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  static const int _pageSize = 10;

  int _selectedIndex = 0;
  bool _loading = false;
  String? _error;

  String _searchQuery = '';
  String _filterValue = '';
  int _page = 1;
  final TextEditingController _searchCtrl = TextEditingController();

  Map<String, dynamic> _stats = {};
  List<dynamic> _users = [];
  List<dynamic> _equipment = [];
  List<dynamic> _bookings = [];
  List<dynamic> _payments = [];
  List<dynamic> _reviews = [];
  List<dynamic> _complaints = [];
  List<dynamic> _verifications = [];
  List<dynamic> _auditLogs = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ApiService.adminDashboard(),
        ApiService.adminUsers(),
        ApiService.adminEquipment(),
        ApiService.adminBookings(),
        ApiService.adminPayments(),
        ApiService.adminReviews(),
        ApiService.adminReports(),
        ApiService.adminAuditLogs(),
      ]);

      final reports = results[6] as Map<String, dynamic>;

      if (!mounted) return;
      setState(() {
        _stats = results[0] as Map<String, dynamic>;
        _users = results[1] as List<dynamic>;
        _equipment = results[2] as List<dynamic>;
        _bookings = results[3] as List<dynamic>;
        _payments = results[4] as List<dynamic>;
        _reviews = results[5] as List<dynamic>;
        _complaints = (reports['complaints'] as List?) ?? [];
        _verifications = (reports['verifications'] as List?) ?? [];
        _auditLogs = results[7] as List<dynamic>;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _switchTab(int index) {
    setState(() {
      _selectedIndex = index;
      _searchQuery = '';
      _filterValue = '';
      _page = 1;
      _searchCtrl.clear();
    });
  }

  String _userName(dynamic id) {
    final target = id?.toString() ?? '';
    for (final raw in _users) {
      if (raw is Map && raw['id']?.toString() == target) {
        return raw['name']?.toString() ?? target;
      }
    }
    return target.length > 8 ? '${target.substring(0, 8)}...' : target;
  }

  String _equipmentName(dynamic id) {
    final target = id?.toString() ?? '';
    for (final raw in _equipment) {
      if (raw is Map && raw['id']?.toString() == target) {
        return raw['name']?.toString() ?? target;
      }
    }
    return target.length > 8 ? '${target.substring(0, 8)}...' : target;
  }

  Future<void> _logout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<bool> _confirmAction(String title, String message) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<String?> _promptReason(String title, String hint) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _runAction(Future<dynamic> Function() action, String successMsg) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMsg)),
      );
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _openVerificationDocument(String verificationId) async {
    try {
      final signedUrl = await ApiService.adminVerificationDocumentUrl(verificationId);
      if (signedUrl == null || signedUrl.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Signed document URL unavailable.')),
        );
        return;
      }
      final uri = Uri.parse(signedUrl);
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open document viewer.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load document: $e')),
      );
    }
  }

  List<dynamic> _paginate(List<dynamic> rows) {
    final totalPages = (rows.length / _pageSize).ceil().clamp(1, 999999);
    if (_page > totalPages) _page = totalPages;
    final start = (_page - 1) * _pageSize;
    final end = (start + _pageSize).clamp(0, rows.length);
    return rows.sublist(start, end);
  }

  Widget _buildToolbar({
    required String hint,
    List<String> filterOptions = const [],
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: hint,
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {
                            _searchQuery = '';
                            _page = 1;
                          });
                        },
                      )
                    : null,
              ),
              onChanged: (v) => setState(() {
                _searchQuery = v.trim().toLowerCase();
                _page = 1;
              }),
            ),
          ),
          if (filterOptions.isNotEmpty) ...[
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: _filterValue,
              hint: const Text('All'),
              items: [
                const DropdownMenuItem(value: '', child: Text('All')),
                ...filterOptions.map(
                  (o) => DropdownMenuItem(
                    value: o,
                    child: Text(o.toUpperCase()),
                  ),
                ),
              ],
              onChanged: (v) => setState(() {
                _filterValue = v ?? '';
                _page = 1;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaginationBar(int total) {
    if (total <= _pageSize) return const SizedBox.shrink();
    final totalPages = (total / _pageSize).ceil();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            '$total records • Page $_page / $totalPages',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: _page > 1 ? () => setState(() => _page--) : null,
            child: const Text('Prev'),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: _page < totalPages ? () => setState(() => _page++) : null,
            child: const Text('Next'),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.14),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Platform Statistics',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          _statCard('Farmers', '${_stats['totalFarmers'] ?? 0}', Icons.people, Colors.green),
          _statCard('Equipment Owners', '${_stats['totalOwners'] ?? 0}', Icons.agriculture, Colors.teal),
          _statCard('Pending Listings', '${_stats['pendingEquipment'] ?? 0}', Icons.pending_actions, Colors.orange),
          _statCard('Approved Listings', '${_stats['approvedEquipment'] ?? 0}', Icons.verified, Colors.blue),
          _statCard('Total Bookings', '${_stats['totalBookings'] ?? 0}', Icons.calendar_month, Colors.indigo),
          _statCard('Open Complaints', '${_stats['openComplaints'] ?? 0}', Icons.report_problem, Colors.red),
          _statCard(
            'Direct Owner Payments Verified (0% fee)',
            NepalContext.formatNpr(_stats['totalVerifiedRevenue'] ?? 0, usePrefixRs: false),
            Icons.payments,
            Colors.green.shade800,
          ),
        ],
      ),
    );
  }

  Widget _buildUsersTab() {
    final filtered = _users.where((raw) {
      final u = raw as Map;
      final q = _searchQuery;
      final matchQ = q.isEmpty ||
          '${u['name']} ${u['email']} ${u['phone'] ?? ''}'.toLowerCase().contains(q);
      final matchF = _filterValue.isEmpty ||
          u['role'] == _filterValue ||
          u['status'] == _filterValue;
      return matchQ && matchF;
    }).toList();
    final pageRows = _paginate(filtered);

    return Column(
      children: [
        _buildToolbar(
          hint: 'Search name, email, or phone...',
          filterOptions: const ['farmer', 'owner', 'admin', 'active', 'suspended'],
        ),
        Expanded(
          child: pageRows.isEmpty
              ? const Center(child: Text('No matching users.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: pageRows.length,
                  itemBuilder: (context, index) {
                    final u = Map<String, dynamic>.from(pageRows[index] as Map);
                    final id = u['id']?.toString() ?? '';
                    final status = u['status']?.toString() ?? 'active';
                    final role = u['role']?.toString() ?? 'farmer';
                    final isVerified = u['is_verified'] == true;

                    return Card(
                      child: ListTile(
                        title: Text('${u['name'] ?? 'User'} (${role.toUpperCase()})'),
                        subtitle: Text(
                          '${u['email'] ?? ''}\nStatus: $status • Verified: $isVerified',
                        ),
                        isThreeLine: true,
                        trailing: role == 'admin'
                            ? const Chip(label: Text('ADMIN'))
                            : Wrap(
                                spacing: 4,
                                children: [
                                  if (!isVerified)
                                    IconButton(
                                      tooltip: 'Verify User',
                                      icon: const Icon(Icons.verified_user, color: Colors.green),
                                      onPressed: () async {
                                        final ok = await _confirmAction(
                                          'Verify User',
                                          'Mark ${u['name']} as verified?',
                                        );
                                        if (!ok) return;
                                        await _runAction(
                                          () => ApiService.adminUpdateUserStatus(id, isVerified: true),
                                          'User verified',
                                        );
                                      },
                                    ),
                                  IconButton(
                                    tooltip: status == 'active' ? 'Suspend User' : 'Reactivate User',
                                    icon: Icon(
                                      status == 'active' ? Icons.block : Icons.check_circle,
                                      color: status == 'active' ? Colors.red : Colors.green,
                                    ),
                                    onPressed: () async {
                                      final next = status == 'active' ? 'suspended' : 'active';
                                      final ok = await _confirmAction(
                                        next == 'suspended' ? 'Suspend User' : 'Reactivate User',
                                        'Set ${u['name']} status to $next?',
                                      );
                                      if (!ok) return;
                                      await _runAction(
                                        () => ApiService.adminUpdateUserStatus(id, status: next),
                                        next == 'suspended' ? 'User suspended' : 'User reactivated',
                                      );
                                    },
                                  ),
                                ],
                              ),
                      ),
                    );
                  },
                ),
        ),
        _buildPaginationBar(filtered.length),
      ],
    );
  }

  Widget _buildEquipmentTab() {
    final filtered = _equipment.where((raw) {
      final e = raw as Map;
      final q = _searchQuery;
      final matchQ = q.isEmpty ||
          '${e['name']} ${e['type']} ${e['location'] ?? ''} ${e['district'] ?? ''}'
              .toLowerCase()
              .contains(q);
      final matchF = _filterValue.isEmpty || e['listing_status'] == _filterValue;
      return matchQ && matchF;
    }).toList();
    final pageRows = _paginate(filtered);

    return Column(
      children: [
        _buildToolbar(
          hint: 'Search equipment, type, district...',
          filterOptions: const ['pending', 'approved', 'rejected'],
        ),
        Expanded(
          child: pageRows.isEmpty
              ? const Center(child: Text('No matching equipment listings.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: pageRows.length,
                  itemBuilder: (context, index) {
                    final e = Map<String, dynamic>.from(pageRows[index] as Map);
                    final id = e['id']?.toString() ?? '';
                    final listingStatus = e['listing_status']?.toString() ?? 'pending';

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${e['name'] ?? 'Equipment'} (${e['type'] ?? ''})',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            Text('Location: ${e['location'] ?? 'N/A'} • Status: ${listingStatus.toUpperCase()}'),
                            Text(
                              'Hourly: ${NepalContext.formatNpr(e['price_per_hour'])} • '
                              'Daily: ${NepalContext.formatNpr(e['price_per_day'])}',
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                if (listingStatus != 'approved')
                                  ElevatedButton.icon(
                                    onPressed: () async {
                                      final ok = await _confirmAction(
                                        'Approve Equipment',
                                        'Make "${e['name']}" publicly visible to farmers?',
                                      );
                                      if (!ok) return;
                                      await _runAction(
                                        () => ApiService.adminApproveEquipment(id),
                                        'Equipment approved',
                                      );
                                    },
                                    icon: const Icon(Icons.check),
                                    label: const Text('APPROVE'),
                                  ),
                                const SizedBox(width: 8),
                                if (listingStatus != 'rejected')
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      final reason = await _promptReason(
                                        'Reject Equipment',
                                        'Enter reason for rejection',
                                      );
                                      if (reason != null && reason.isNotEmpty) {
                                        await _runAction(
                                          () => ApiService.adminRejectEquipment(id, reason),
                                          'Equipment rejected',
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.close, color: Colors.red),
                                    label: const Text('REJECT'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        _buildPaginationBar(filtered.length),
      ],
    );
  }

  Widget _buildOperationsTab() {
    final q = _searchQuery;
    final verifications = _verifications.where((raw) {
      final v = raw as Map;
      return q.isEmpty ||
          '${_userName(v['user_id'])} ${v['document_type']} ${v['status']}'
              .toLowerCase()
              .contains(q);
    }).toList();
    final complaints = _complaints.where((raw) {
      final c = raw as Map;
      return q.isEmpty ||
          '${c['subject']} ${c['description']} ${c['status']}'
              .toLowerCase()
              .contains(q);
    }).toList();

    return Column(
      children: [
        _buildToolbar(hint: 'Search verifications, complaints...'),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadAll,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Text(
                  'Verifications (${verifications.length})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (verifications.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('No matching verification submissions.'),
                  ),
                ...verifications.map((raw) {
                  final v = Map<String, dynamic>.from(raw as Map);
                  final id = v['id']?.toString() ?? '';
                  final st = v['status']?.toString() ?? 'pending';
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${v['document_type'] ?? 'Document'} (${st.toUpperCase()})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text('User: ${_userName(v['user_id'])}'),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _openVerificationDocument(id),
                                icon: const Icon(Icons.open_in_new, size: 16),
                                label: const Text('VIEW DOC'),
                              ),
                              if (st == 'pending') ...[
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final ok = await _confirmAction(
                                      'Approve Verification',
                                      'Approve ${v['document_type']} for ${_userName(v['user_id'])}?',
                                    );
                                    if (!ok) return;
                                    await _runAction(
                                      () => ApiService.adminUpdateVerification(id, status: 'approved'),
                                      'Verification approved',
                                    );
                                  },
                                  icon: const Icon(Icons.check, size: 16),
                                  label: const Text('APPROVE'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final reason = await _promptReason(
                                      'Reject Verification',
                                      'Enter rejection reason',
                                    );
                                    if (reason != null) {
                                      await _runAction(
                                        () => ApiService.adminUpdateVerification(
                                          id,
                                          status: 'rejected',
                                          notes: reason,
                                        ),
                                        'Verification rejected',
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.close, color: Colors.red, size: 16),
                                  label: const Text('REJECT'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                Text(
                  'Complaints (${complaints.length})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (complaints.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('No matching complaints.'),
                  ),
                ...complaints.map((raw) {
                  final c = Map<String, dynamic>.from(raw as Map);
                  final id = c['id']?.toString() ?? '';
                  final st = c['status']?.toString() ?? 'open';
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c['subject'] ?? 'Complaint'} (${st.toUpperCase()})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text('${c['description'] ?? ''}'),
                          if (st == 'open' || st == 'in_review') ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                ElevatedButton(
                                  onPressed: () async {
                                    final notes = await _promptReason(
                                      'Resolve Complaint',
                                      'Resolution notes',
                                    );
                                    if (notes != null) {
                                      await _runAction(
                                        () => ApiService.adminUpdateComplaint(
                                          id,
                                          status: 'resolved',
                                          notes: notes,
                                        ),
                                        'Complaint resolved',
                                      );
                                    }
                                  },
                                  child: const Text('RESOLVE'),
                                ),
                                OutlinedButton(
                                  onPressed: () async {
                                    final notes = await _promptReason(
                                      'Dismiss Complaint',
                                      'Reason for dismissing',
                                    );
                                    if (notes != null) {
                                      await _runAction(
                                        () => ApiService.adminUpdateComplaint(
                                          id,
                                          status: 'dismissed',
                                          notes: notes,
                                        ),
                                        'Complaint dismissed',
                                      );
                                    }
                                  },
                                  child: const Text('DISMISS'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                Text(
                  'Bookings (${_bookings.length}) • Payments (${_payments.length})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                ..._payments.take(10).map((raw) {
                  final p = Map<String, dynamic>.from(raw as Map);
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.payments, color: Colors.green),
                      title: Text(
                        '${NepalContext.formatNpr(p['amount'], usePrefixRs: false)} (${p['provider']}) • ${p['status']}',
                      ),
                      subtitle: Text(
                        'Ref: ${p['farmer_reference'] ?? 'N/A'} • Fee: NPR ${p['commission_amount'] ?? 0}',
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                Text(
                  'Reviews (${_reviews.length})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                ..._reviews.map((raw) {
                  final r = Map<String, dynamic>.from(raw as Map);
                  final id = r['id']?.toString() ?? '';
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${r['rating']}')),
                      title: Text(r['comment']?.toString() ?? 'No comment'),
                      subtitle: Text(
                        '${_equipmentName(r['equipment_id'])} • ${_userName(r['farmer_id'])}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          final ok = await _confirmAction(
                            'Delete Review',
                            'Permanently remove this review?',
                          );
                          if (!ok) return;
                          await _runAction(
                            () => ApiService.adminDeleteReview(id),
                            'Review removed',
                          );
                        },
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAuditLogsTab() {
    final filtered = _auditLogs.where((raw) {
      final l = raw as Map;
      return _searchQuery.isEmpty ||
          '${l['action']} ${l['entity_type']}'.toLowerCase().contains(_searchQuery);
    }).toList();
    final pageRows = _paginate(filtered);

    return Column(
      children: [
        _buildToolbar(hint: 'Search audit action or entity...'),
        Expanded(
          child: pageRows.isEmpty
              ? const Center(child: Text('No audit logs found.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: pageRows.length,
                  itemBuilder: (context, index) {
                    final log = Map<String, dynamic>.from(pageRows[index] as Map);
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(log['action']?.toString() ?? 'action'),
                        subtitle: Text(
                          'Entity: ${log['entity_type']}\n${NepalContext.formatKathmanduDateTime(log['created_at'])}',
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
        ),
        _buildPaginationBar(filtered.length),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildOverviewTab(),
      _buildUsersTab(),
      _buildEquipmentTab(),
      _buildOperationsTab(),
      _buildAuditLogsTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('${Brand.appName} Admin'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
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
                        ElevatedButton(onPressed: _loadAll, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _switchTab,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Stats'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Users'),
          NavigationDestination(icon: Icon(Icons.agriculture), label: 'Listings'),
          NavigationDestination(icon: Icon(Icons.gavel), label: 'Review'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Audit'),
        ],
      ),
    );
  }
}
