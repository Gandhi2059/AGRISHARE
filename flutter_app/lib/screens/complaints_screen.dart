import 'package:flutter/material.dart';

import '../services/api_service.dart';

class ComplaintsScreen extends StatefulWidget {
  final String? bookingId;
  final String? equipmentId;

  const ComplaintsScreen({
    super.key,
    this.bookingId,
    this.equipmentId,
  });

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  final subjectController = TextEditingController();
  final descriptionController = TextEditingController();
  late Future<List<dynamic>> _complaintsFuture;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _complaintsFuture = ApiService.myComplaints();
  }

  Future<void> _submit() async {
    final subject = subjectController.text.trim();
    final desc = descriptionController.text.trim();

    if (subject.length < 3 || desc.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a subject (3+ chars) and description (10+ chars).'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ApiService.submitComplaint(
        subject: subject,
        description: desc,
        bookingId: widget.bookingId,
        equipmentId: widget.equipmentId,
      );
      if (!mounted) return;
      subjectController.clear();
      descriptionController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complaint submitted successfully.')),
      );
      setState(() {
        _complaintsFuture = ApiService.myComplaints();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complaints & Support')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Submit a Complaint',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: subjectController,
                    decoration: const InputDecoration(labelText: 'Subject'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descriptionController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Describe the issue',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(_submitting ? 'SUBMITTING...' : 'SUBMIT COMPLAINT'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'My Complaints',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          FutureBuilder<List<dynamic>>(
            future: _complaintsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final items = snapshot.data ?? [];
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No complaints submitted yet.'),
                );
              }
              return Column(
                children: items.map((raw) {
                  final c = Map<String, dynamic>.from(raw as Map);
                  return Card(
                    child: ListTile(
                      title: Text(c['subject']?.toString() ?? ''),
                      subtitle: Text(
                        '${c['description'] ?? ''}\nStatus: ${c['status'] ?? 'open'}'
                        '${c['resolution_notes'] != null ? '\nResolution: ${c['resolution_notes']}' : ''}',
                      ),
                      isThreeLine: true,
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    subjectController.dispose();
    descriptionController.dispose();
    super.dispose();
  }
}
