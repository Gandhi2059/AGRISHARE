import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

class ApiService {
  // =========================================================
  // SERVER URL
  // =========================================================

  static String get serverUrl => AppConfig.serverUrl;
  static String get baseUrl => AppConfig.baseUrl;

  static bool get isSupabaseReady {
    if (!AppConfig.isSupabaseConfigured) return false;
    try {
      Supabase.instance.client;
      return true;
    } catch (_) {
      return false;
    }
  }

  static SupabaseClient get _supabase {
    if (!isSupabaseReady) {
      throw Exception(
        'Supabase is not configured. Provide SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.',
      );
    }
    return Supabase.instance.client;
  }

  // =========================================================
  // CURRENT USER CACHE (BACKED BY SUPABASE SESSION)
  // =========================================================

  static String? _userId;
  static String? _userName;
  static String? _userEmail;
  static String? _userPhone;
  static String? _userRole;
  static bool _isVerified = false;

  static String? get token =>
      isSupabaseReady ? _supabase.auth.currentSession?.accessToken : null;
  static String? get userId => _userId;
  static String? get name => _userName;
  static String? get email => _userEmail;
  static String? get phone => _userPhone;
  static String? get role => _userRole;
  static bool get isVerified => _isVerified;

  static bool get isLoggedIn =>
      token != null && token!.trim().isNotEmpty && _userId != null;

  static void _cacheProfile(Map<String, dynamic> profile) {
    _userId = profile['id']?.toString();
    _userName = profile['name']?.toString();
    _userEmail = profile['email']?.toString();
    _userPhone = profile['phone']?.toString();
    _userRole = profile['role']?.toString();
    _isVerified = profile['is_verified'] == true;
  }

  static void _clearCache() {
    _userId = null;
    _userName = null;
    _userEmail = null;
    _userPhone = null;
    _userRole = null;
    _isVerified = false;
  }

  // =========================================================
  // SESSION RESTORE & PROFILE FETCH
  // =========================================================

  static Future<bool> restoreSession() async {
    if (!isSupabaseReady) return false;

    final session = _supabase.auth.currentSession;
    final user = _supabase.auth.currentUser;
    if (session == null || user == null) {
      _clearCache();
      return false;
    }

    try {
      final profile = await fetchCurrentProfile();
      if (profile['status'] != 'active') {
        await logout();
        return false;
      }
      return true;
    } catch (_) {
      _clearCache();
      return false;
    }
  }

  static Future<Map<String, dynamic>> fetchCurrentProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw Exception('Authentication required');
    }

    final response = await _supabase
        .from('profiles')
        .select('id, name, email, phone, role, status, is_verified')
        .eq('id', user.id)
        .single();

    final profile = Map<String, dynamic>.from(response);
    _cacheProfile(profile);
    return profile;
  }

  static Future<Map<String, dynamic>> updateCurrentProfile({
    String? name,
    String? phone,
  }) async {
    final result = await _put('/auth/me', {
      if (name != null) 'name': name.trim(),
      if (phone != null) 'phone': phone.trim(),
    });
    final updated = Map<String, dynamic>.from(
      (result is Map && result['user'] is Map) ? result['user'] as Map : {},
    );
    if (updated.isNotEmpty) {
      _cacheProfile(updated);
    }
    return updated;
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  static Future<void> logout() async {
    if (isSupabaseReady) {
      try {
        await _supabase.auth.signOut();
      } catch (_) {}
    }
    _clearCache();
  }

  // =========================================================
  // HEADERS & HTTP HELPERS
  // =========================================================

  static Map<String, String> get _headers {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    final accessToken = token;
    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }

    return headers;
  }

  static Uri _uri(String path) => Uri.parse('$baseUrl$path');

  static dynamic _decodeResponse(http.Response response) {
    final String body = response.body.trim();
    dynamic decoded;

    if (body.isEmpty) {
      decoded = null;
    } else {
      try {
        decoded = jsonDecode(body);
      } catch (_) {
        decoded = body;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    String message = 'Something went wrong';
    if (decoded is Map<String, dynamic>) {
      if (decoded['error'] != null) {
        message = decoded['error'].toString();
      } else if (decoded['message'] != null) {
        message = decoded['message'].toString();
      }
    } else if (decoded is String && decoded.isNotEmpty) {
      message = decoded;
    }

    throw Exception(message);
  }

  static Future<dynamic> _get(String path) async {
    try {
      final response = await http
          .get(_uri(path), headers: _headers)
          .timeout(const Duration(seconds: 20));
      return _decodeResponse(response);
    } on TimeoutException {
      throw Exception('Server request timed out.');
    } on http.ClientException {
      throw Exception(
        'Unable to connect to server. Check your internet/Wi-Fi connection.',
      );
    }
  }

  static Future<dynamic> _post(
    String path,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http
          .post(
            _uri(path),
            headers: _headers,
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 20));
      return _decodeResponse(response);
    } on TimeoutException {
      throw Exception('Server request timed out.');
    } on http.ClientException {
      throw Exception(
        'Unable to connect to server. Check your internet/Wi-Fi connection.',
      );
    }
  }

  static Future<dynamic> _put(
    String path,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http
          .put(
            _uri(path),
            headers: _headers,
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 20));
      return _decodeResponse(response);
    } on TimeoutException {
      throw Exception('Server request timed out.');
    } on http.ClientException {
      throw Exception(
        'Unable to connect to server. Check your internet/Wi-Fi connection.',
      );
    }
  }

  static Future<dynamic> _delete(String path) async {
    try {
      final response = await http
          .delete(_uri(path), headers: _headers)
          .timeout(const Duration(seconds: 20));
      return _decodeResponse(response);
    } on TimeoutException {
      throw Exception('Server request timed out.');
    } on http.ClientException {
      throw Exception(
        'Unable to connect to server. Check your internet/Wi-Fi connection.',
      );
    }
  }

  // =========================================================
  // AUTHENTICATION (SUPABASE AUTH)
  // =========================================================

  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String role,
    required String phone,
  }) async {
    final cleanRole = role.trim().toLowerCase();
    if (cleanRole != 'farmer' && cleanRole != 'owner') {
      throw Exception('Role must be farmer or owner');
    }

    try {
      final response = await _supabase.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {
          'name': name.trim(),
          'full_name': name.trim(),
          'phone': phone.trim(),
          'role': cleanRole,
        },
      );

      if (response.session != null && response.user != null) {
        final profile = await fetchCurrentProfile();
        return {
          'message': 'User registered successfully',
          'requiresEmailVerification': false,
          'user': profile,
        };
      }

      return {
        'message': 'User registered successfully',
        'requiresEmailVerification': true,
      };
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      if (response.session == null || response.user == null) {
        throw Exception('Invalid email or password');
      }

      final profile = await fetchCurrentProfile();

      if (profile['status'] != 'active') {
        await logout();
        throw Exception(
          'Account is ${profile['status']}. Please contact support.',
        );
      }

      return {
        'message': 'Login successful',
        'token': response.session!.accessToken,
        'user': profile,
      };
    } on AuthException catch (e) {
      throw Exception(e.message);
    } on PostgrestException catch (e) {
      throw Exception(e.message);
    }
  }

  // =========================================================
  // EQUIPMENT LIST & DETAILS
  // =========================================================

  static List<dynamic> _extractList(dynamic result, String key) {
    if (result is List) return result;
    if (result is Map<String, dynamic>) {
      if (result[key] is List) return List<dynamic>.from(result[key]);
      if (result['data'] is List) return List<dynamic>.from(result['data']);
      if (result['rows'] is List) return List<dynamic>.from(result['rows']);
    }
    return [];
  }

  static Future<List<dynamic>> equipment({
    String? search,
    String? type,
    String? status,
    String? province,
    String? district,
    String? municipality,
    double? minPrice,
    double? maxPrice,
    String? sort,
  }) async {
    final queryParams = <String, String>{};

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (type != null &&
        type.trim().isNotEmpty &&
        type.toLowerCase() != 'all') {
      queryParams['type'] = type.trim();
    }
    if (status != null &&
        status.trim().isNotEmpty &&
        status.toLowerCase() != 'all') {
      queryParams['status'] = status.trim();
    }
    if (province != null && province.trim().isNotEmpty) {
      queryParams['province'] = province.trim();
    }
    if (district != null && district.trim().isNotEmpty) {
      queryParams['district'] = district.trim();
    }
    if (municipality != null && municipality.trim().isNotEmpty) {
      queryParams['municipality'] = municipality.trim();
    }
    if (minPrice != null && minPrice >= 0) {
      queryParams['min_price'] = minPrice.toString();
    }
    if (maxPrice != null && maxPrice >= 0) {
      queryParams['max_price'] = maxPrice.toString();
    }
    if (sort != null && sort.trim().isNotEmpty) {
      queryParams['sort'] = sort.trim();
    }

    Uri uri = _uri('/equipment');
    if (queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }

    try {
      final response = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
      final result = _decodeResponse(response);
      return _extractList(result, 'equipment');
    } on TimeoutException {
      throw Exception('Server request timed out.');
    } on http.ClientException {
      throw Exception(
        'Unable to connect to server. Check your internet/Wi-Fi connection.',
      );
    }
  }

  static Future<dynamic> equipmentById(String id) async {
    return _get('/equipment/$id');
  }

  static Future<Map<String, dynamic>> equipmentLocations() async {
    final result = await _get('/equipment/locations');
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<dynamic> addEquipmentImage(
    String equipmentId,
    XFile image,
  ) async {
    final bytes = await image.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('Image must be 5 MB or smaller');
    }
    final storagePath = await _uploadImageToStorage(image, folderId: equipmentId);
    return _post('/equipment/$equipmentId/images', {'image_path': storagePath});
  }

  static Future<dynamic> deleteEquipmentImage(
    String equipmentId,
    String imageId,
  ) async {
    return _delete('/equipment/$equipmentId/images/$imageId');
  }

  // =========================================================
  // SUPABASE STORAGE IMAGE URL & UPLOAD
  // =========================================================

  static String imageUrl(String? image) {
    if (image == null || image.trim().isEmpty) {
      return '';
    }

    final cleaned = image.trim();
    if (cleaned.startsWith('http://') || cleaned.startsWith('https://')) {
      return cleaned;
    }

    if (isSupabaseReady) {
      final normalizedPath =
          cleaned.startsWith('/') ? cleaned.substring(1) : cleaned;
      return _supabase.storage
          .from('equipment-images')
          .getPublicUrl(normalizedPath);
    }

    if (cleaned.startsWith('/')) {
      return '$serverUrl$cleaned';
    }
    return '$serverUrl/$cleaned';
  }

  static Future<String> _uploadImageToStorage(
    XFile image, {
    required String folderId,
  }) async {
    final ownerUuid = _userId ?? _supabase.auth.currentUser?.id;
    if (ownerUuid == null) {
      throw Exception('Authentication required to upload images');
    }

    final bytes = await image.readAsBytes();
    final filename = 'photo-${DateTime.now().microsecondsSinceEpoch}.jpg';
    final storagePath = '$ownerUuid/$folderId/$filename';

    await _supabase.storage.from('equipment-images').uploadBinary(
          storagePath,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );

    return storagePath;
  }

  // =========================================================
  // OWNER EQUIPMENT CRUD
  // =========================================================

  static Future<List<dynamic>> ownerEquipment() async {
    final result = await _get('/equipment/owner/mine');
    return _extractList(result, 'equipment');
  }

  static Future<dynamic> addEquipment(
    Map<String, dynamic> data,
    XFile? image,
  ) async {
    final payload = Map<String, dynamic>.from(data);
    if (image != null) {
      final storagePath = await _uploadImageToStorage(
        image,
        folderId: 'draft-${DateTime.now().millisecondsSinceEpoch}',
      );
      payload['image_path'] = storagePath;
    }

    return _post('/equipment', payload);
  }

  static Future<dynamic> updateEquipment(
    String id,
    Map<String, dynamic> data,
    XFile? image,
  ) async {
    final payload = Map<String, dynamic>.from(data);
    if (image != null) {
      final storagePath = await _uploadImageToStorage(image, folderId: id);
      payload['image_path'] = storagePath;
    }

    return _put('/equipment/$id', payload);
  }

  static Future<dynamic> deleteEquipment(String id) async {
    return _delete('/equipment/$id');
  }

  // =========================================================
  // BOOKINGS (UUIDs + HOURLY/DAILY INTERVALS)
  // =========================================================

  static Future<dynamic> book(
    String equipmentId,
    String startAt,
    String endAt, {
    String rentalType = 'daily',
  }) async {
    return _post(
      '/bookings',
      {
        'equipment_id': equipmentId,
        'start_at': startAt,
        'end_at': endAt,
        'rental_type': rentalType,
      },
    );
  }

  static Future<dynamic> createBooking(
    String equipmentId, {
    required String startAt,
    required String endAt,
    String rentalType = 'daily',
  }) async {
    return book(
      equipmentId,
      startAt,
      endAt,
      rentalType: rentalType,
    );
  }

  static Future<List<dynamic>> myBookings() async {
    final result = await _get('/bookings/my');
    return _extractList(result, 'bookings');
  }

  static Future<List<dynamic>> ownerBookings() async {
    final result = await _get('/bookings/owner');
    return _extractList(result, 'bookings');
  }

  static Future<dynamic> status(
    String bookingId,
    String bookingStatus, {
    String? cancellationReason,
  }) async {
    return _put(
      '/bookings/$bookingId/status',
      {
        'status': bookingStatus,
        if (cancellationReason != null && cancellationReason.trim().isNotEmpty)
          'cancellation_reason': cancellationReason.trim(),
      },
    );
  }

  static Future<dynamic> cancelBooking(
    String bookingId, {
    String? reason,
  }) async {
    return status(bookingId, 'cancelled', cancellationReason: reason);
  }

  static Future<dynamic> confirmBooking(String bookingId) async {
    return status(bookingId, 'confirmed');
  }

  static Future<dynamic> completeBooking(String bookingId) async {
    return status(bookingId, 'completed');
  }

  // =========================================================
  // FARMER FARM LOCATION SHARING (CONSENT-BASED, NO BACKGROUND TRACKING)
  // =========================================================

  static Future<Map<String, dynamic>?> getBookingLocation(
    String bookingId,
  ) async {
    final result = await _get('/bookings/$bookingId/location');
    if (result is Map && result['location'] is Map) {
      return Map<String, dynamic>.from(result['location'] as Map);
    }
    return null;
  }

  static Future<Map<String, dynamic>> saveBookingLocation(
    String bookingId,
    Map<String, dynamic> payload,
  ) async {
    final result = await _put('/bookings/$bookingId/location', payload);
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<dynamic> deleteBookingLocation(String bookingId) async {
    return _delete('/bookings/$bookingId/location');
  }

  // =========================================================
  // DIRECT OWNER QR PAYMENTS (0% COMMISSION)
  // =========================================================

  static Future<Map<String, dynamic>> getOwnerPaymentDetails() async {
    final result = await _get('/payments/owner-details');
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<Map<String, dynamic>> saveOwnerPaymentDetails(
    Map<String, dynamic> data,
  ) async {
    final result = await _put('/payments/owner-details', data);
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<Map<String, dynamic>> getBookingPaymentQr(
    String bookingId,
  ) async {
    final result = await _get('/payments/booking/$bookingId/qr');
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<Map<String, dynamic>> submitBookingPayment(
    String bookingId, {
    String? paymentMethod,
    String? reference,
  }) async {
    final result = await _post(
      '/payments/booking/$bookingId/submit',
      {
        if (paymentMethod != null && paymentMethod.trim().isNotEmpty)
          'payment_method': paymentMethod.trim(),
        if (reference != null && reference.trim().isNotEmpty)
          'farmer_reference': reference.trim(),
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<Map<String, dynamic>> confirmOwnerPayment(
    String paymentId, {
    String action = 'confirm',
    String? reason,
  }) async {
    final result = await _put(
      '/payments/$paymentId/confirm',
      {
        'action': action,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<List<dynamic>> myPayments() async {
    final result = await _get('/payments/my');
    return _extractList(result, 'payments');
  }

  // =========================================================
  // NOTIFICATIONS (EXPRESS + SUPABASE REALTIME STREAM)
  // =========================================================

  static Stream<List<Map<String, dynamic>>>? notificationsStream() {
    final uid = _userId;
    if (!isSupabaseReady || uid == null) return null;

    return _supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('created_at', ascending: false);
  }

  static Future<List<dynamic>> notifications() async {
    final result = await _get('/notifications');
    return _extractList(result, 'notifications');
  }

  static Future<List<dynamic>> unreadNotifications() async {
    final result = await _get('/notifications/unread');
    return _extractList(result, 'notifications');
  }

  static Future<dynamic> markNotificationRead(String notificationId) async {
    return _put('/notifications/$notificationId/read', {});
  }

  static Future<dynamic> markAllNotificationsRead() async {
    return _put('/notifications/read-all', {});
  }

  static Future<void> resetPassword(String email) async {
    try {
      await _supabase.auth.resetPasswordForEmail(email.trim().toLowerCase());
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  // =========================================================
  // REVIEWS
  // =========================================================

  static Future<List<dynamic>> reviews(String equipmentId) async {
    final result = await _get('/reviews/equipment/$equipmentId');
    return _extractList(result, 'reviews');
  }

  static Future<dynamic> addReview({
    required String bookingId,
    required String equipmentId,
    required int rating,
    required String comment,
  }) async {
    return _post(
      '/reviews',
      {
        'booking_id': bookingId,
        'equipment_id': equipmentId,
        'rating': rating,
        'comment': comment,
      },
    );
  }

  // =========================================================
  // EQUIPMENT AVAILABILITY & BLACKOUT WINDOWS
  // =========================================================

  static Future<Map<String, dynamic>> getEquipmentAvailability(
    String equipmentId,
  ) async {
    final result = await _get('/equipment/$equipmentId/availability');
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<dynamic> addEquipmentBlackout(
    String equipmentId, {
    required String startAt,
    required String endAt,
    String? reason,
  }) async {
    return _post('/equipment/$equipmentId/availability', {
      'start_at': startAt,
      'end_at': endAt,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
  }

  static Future<dynamic> deleteEquipmentBlackout(
    String equipmentId,
    String blackoutId,
  ) async {
    return _delete('/equipment/$equipmentId/availability/$blackoutId');
  }

  // =========================================================
  // COMPLAINTS
  // =========================================================

  static Future<dynamic> submitComplaint({
    required String subject,
    required String description,
    String? bookingId,
    String? equipmentId,
    String? reportedUserId,
  }) async {
    return _post('/complaints', {
      'subject': subject.trim(),
      'description': description.trim(),
      if (bookingId != null && bookingId.isNotEmpty) 'booking_id': bookingId,
      if (equipmentId != null && equipmentId.isNotEmpty)
        'equipment_id': equipmentId,
      if (reportedUserId != null && reportedUserId.isNotEmpty)
        'reported_user_id': reportedUserId,
    });
  }

  static Future<List<dynamic>> myComplaints() async {
    final result = await _get('/complaints/my');
    return _extractList(result, 'complaints');
  }

  // =========================================================
  // OWNER VERIFICATION DOCUMENTS (PRIVATE BUCKET)
  // =========================================================

  static Future<List<dynamic>> myVerifications() async {
    final result = await _get('/verifications/my');
    return _extractList(result, 'verifications');
  }

  static Future<dynamic> submitVerificationDocument({
    required String documentType,
    required XFile file,
  }) async {
    final uid = _userId ?? _supabase.auth.currentUser?.id;
    if (uid == null) {
      throw Exception('Authentication required');
    }

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw Exception('Selected file is empty');
    }
    if (bytes.length > 10 * 1024 * 1024) {
      throw Exception('Verification document must be 10 MB or smaller');
    }

    final lowerName = file.name.toLowerCase();
    final isPdf = lowerName.endsWith('.pdf');
    final isPng = lowerName.endsWith('.png');
    final isWebp = lowerName.endsWith('.webp');
    final isJpg = lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg');

    if (!isPdf && !isPng && !isWebp && !isJpg) {
      throw Exception('Only JPEG, PNG, WebP, or PDF documents are supported');
    }

    // Validate magic bytes client-side before uploading to private Storage bucket.
    final bool validSig = isPdf
        ? bytes.length >= 5 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46 &&
            bytes[4] == 0x2d
        : isPng
            ? bytes.length >= 8 &&
                bytes[0] == 0x89 &&
                bytes[1] == 0x50 &&
                bytes[2] == 0x4e &&
                bytes[3] == 0x47
            : isWebp
                ? bytes.length >= 12 &&
                    bytes[0] == 0x52 &&
                    bytes[1] == 0x49 &&
                    bytes[2] == 0x46 &&
                    bytes[3] == 0x46
                : bytes.length >= 3 &&
                    bytes[0] == 0xff &&
                    bytes[1] == 0xd8 &&
                    bytes[2] == 0xff;

    if (!validSig) {
      throw Exception('Invalid file content. Please select a valid image or PDF.');
    }

    final ext = isPdf ? '.pdf' : (isPng ? '.png' : (isWebp ? '.webp' : '.jpg'));
    final contentType = isPdf
        ? 'application/pdf'
        : (isPng ? 'image/png' : (isWebp ? 'image/webp' : 'image/jpeg'));
    final storagePath = '$uid/verify-${DateTime.now().microsecondsSinceEpoch}$ext';

    await _supabase.storage.from('verification-documents').uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    return _post('/verifications', {
      'document_type': documentType.trim(),
      'document_path': storagePath,
    });
  }

  // =========================================================
  // MAINTENANCE RECORDS
  // =========================================================

  static Future<List<dynamic>> getEquipmentMaintenance(
    String equipmentId,
  ) async {
    final result = await _get('/maintenance/equipment/$equipmentId');
    return _extractList(result, 'records');
  }

  static Future<dynamic> addMaintenanceRecord({
    required String equipmentId,
    required String description,
    required String maintenanceDate,
    String? nextServiceDate,
    double? cost,
  }) async {
    return _post('/maintenance', {
      'equipment_id': equipmentId,
      'description': description.trim(),
      'maintenance_date': maintenanceDate,
      if (nextServiceDate != null && nextServiceDate.isNotEmpty)
        'next_service_date': nextServiceDate,
      if (cost != null) 'cost': cost,
    });
  }

  static Future<dynamic> deleteMaintenanceRecord(String id) async {
    return _delete('/maintenance/$id');
  }

  // =========================================================
  // ADMIN APIS
  // =========================================================

  static Future<Map<String, dynamic>> adminDashboard() async {
    final result = await _get('/admin/dashboard');
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<List<dynamic>> adminUsers() async {
    final result = await _get('/admin/users');
    return _extractList(result, 'users');
  }

  static Future<dynamic> adminUpdateUserStatus(
    String userId, {
    String? status,
    bool? isVerified,
  }) async {
    return _put('/admin/users/$userId/status', {
      if (status != null) 'status': status,
      if (isVerified != null) 'is_verified': isVerified,
    });
  }

  static Future<List<dynamic>> adminEquipment() async {
    final result = await _get('/admin/equipment');
    return _extractList(result, 'equipment');
  }

  static Future<dynamic> adminApproveEquipment(String equipmentId) async {
    return _put('/admin/equipment/$equipmentId/approve', {});
  }

  static Future<dynamic> adminRejectEquipment(
    String equipmentId,
    String reason,
  ) async {
    return _put('/admin/equipment/$equipmentId/reject', {'reason': reason});
  }

  static Future<List<dynamic>> adminBookings() async {
    final result = await _get('/admin/bookings');
    return _extractList(result, 'bookings');
  }

  static Future<List<dynamic>> adminPayments() async {
    final result = await _get('/admin/payments');
    return _extractList(result, 'payments');
  }

  static Future<List<dynamic>> adminReviews() async {
    final result = await _get('/admin/reviews');
    return _extractList(result, 'reviews');
  }

  static Future<dynamic> adminDeleteReview(String reviewId) async {
    return _delete('/admin/reviews/$reviewId');
  }

  static Future<Map<String, dynamic>> adminReports() async {
    final result = await _get('/admin/reports');
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<dynamic> adminUpdateComplaint(
    String complaintId, {
    required String status,
    String? notes,
  }) async {
    return _put('/admin/reports/$complaintId/status', {
      'status': status,
      if (notes != null && notes.trim().isNotEmpty) 'resolution_notes': notes.trim(),
    });
  }

  static Future<dynamic> adminUpdateVerification(
    String verificationId, {
    required String status,
    String? notes,
  }) async {
    return _put('/admin/verifications/$verificationId', {
      'status': status,
      if (notes != null && notes.trim().isNotEmpty) 'reviewer_notes': notes.trim(),
    });
  }

  static Future<String?> adminVerificationDocumentUrl(
    String verificationId,
  ) async {
    final result = await _get('/admin/verifications/$verificationId/document-url');
    if (result is Map && result['url'] != null) {
      return result['url'].toString();
    }
    return null;
  }

  static Future<List<dynamic>> adminAuditLogs() async {
    final result = await _get('/admin/audit-logs');
    return _extractList(result, 'logs');
  }
}
