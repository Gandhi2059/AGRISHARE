import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';

class OwnerVerificationScreen extends StatefulWidget {
  const OwnerVerificationScreen({super.key});

  @override
  State<OwnerVerificationScreen> createState() =>
      _OwnerVerificationScreenState();
}

class _OwnerVerificationScreenState extends State<OwnerVerificationScreen> {
  static const int _maxBytes = 10 * 1024 * 1024;

  String _documentType = 'Citizenship';
  XFile? _selectedFile;
  int? _selectedSizeBytes;
  bool _uploading = false;
  late Future<List<dynamic>> _verificationsFuture;

  @override
  void initState() {
    super.initState();
    _verificationsFuture = ApiService.myVerifications();
  }

  Future<void> _setPickedFile(XFile file, int sizeBytes) async {
    if (sizeBytes <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected file is empty.')),
      );
      return;
    }
    if (sizeBytes > _maxBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File must be 10 MB or smaller.')),
      );
      return;
    }
    setState(() {
      _selectedFile = file;
      _selectedSizeBytes = sizeBytes;
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    final size = await picked.length();
    await _setPickedFile(picked, size);
  }

  Future<void> _pickPdfOrDocument() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );
      if (picked == null) return;
      final size = (await picked.length()) ?? 0;
      await _setPickedFile(picked.xFile, size);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select document: $e')),
      );
    }
  }

  Future<void> _submit() async {
    if (_selectedFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a document image or PDF first.')),
      );
      return;
    }

    setState(() => _uploading = true);
    try {
      await ApiService.submitVerificationDocument(
        documentType: _documentType,
        file: _selectedFile!,
      );
      if (!mounted) return;
      setState(() {
        _selectedFile = null;
        _selectedSizeBytes = null;
        _verificationsFuture = ApiService.myVerifications();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document submitted for admin verification.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _formatSize(int? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Owner Verification')),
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
                    'Upload Identity / Ownership Document',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Accepted: JPEG, PNG, or PDF (max 10 MB). Stored privately for you and admins only.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _documentType,
                    decoration: const InputDecoration(labelText: 'Document Type'),
                    items: const [
                      DropdownMenuItem(value: 'Citizenship', child: Text('Citizenship')),
                      DropdownMenuItem(value: 'Driving License', child: Text('Driving License')),
                      DropdownMenuItem(value: 'Equipment Registration', child: Text('Equipment Registration')),
                      DropdownMenuItem(value: 'PAN / Business Certificate', child: Text('PAN / Business Certificate (Optional)')),
                    ],
                    onChanged: _uploading
                        ? null
                        : (v) {
                            if (v != null) setState(() => _documentType = v);
                          },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _uploading ? null : _pickImage,
                          icon: const Icon(Icons.photo),
                          label: const Text('Photo'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _uploading ? null : _pickPdfOrDocument,
                          icon: const Icon(Icons.picture_as_pdf),
                          label: const Text('PDF / File'),
                        ),
                      ),
                    ],
                  ),
                  if (_selectedFile != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _selectedFile!.name.toLowerCase().endsWith('.pdf')
                                ? Icons.picture_as_pdf
                                : Icons.image,
                            color: Colors.green.shade700,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_selectedFile!.name} (${_formatSize(_selectedSizeBytes)})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: _uploading
                                ? null
                                : () => setState(() {
                                      _selectedFile = null;
                                      _selectedSizeBytes = null;
                                    }),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _uploading ? null : _submit,
                    child: Text(_uploading ? 'UPLOADING...' : 'SUBMIT FOR VERIFICATION'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Submission History',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          FutureBuilder<List<dynamic>>(
            future: _verificationsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Error loading submissions: ${snapshot.error}'),
                );
              }
              final items = snapshot.data ?? [];
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('No verification documents submitted yet.'),
                );
              }
              return Column(
                children: items.map((raw) {
                  final v = Map<String, dynamic>.from(raw as Map);
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        v['status'] == 'approved'
                            ? Icons.verified
                            : v['status'] == 'rejected'
                                ? Icons.cancel
                                : Icons.pending,
                        color: v['status'] == 'approved'
                            ? Colors.green
                            : v['status'] == 'rejected'
                                ? Colors.red
                                : Colors.orange,
                      ),
                      title: Text('${v['document_type']} (${v['status']})'),
                      subtitle: v['reviewer_notes'] != null
                          ? Text('Note: ${v['reviewer_notes']}')
                          : null,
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
}
