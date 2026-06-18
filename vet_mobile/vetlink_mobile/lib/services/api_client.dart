import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/models.dart';

const String defaultApiBase = String.fromEnvironment(
  'API_BASE',
  defaultValue: 'http://localhost:8081/api', // Default android emulator local host
);

class ApiClient {
  ApiClient({required this.baseUrl, this.token, http.Client? httpClient}) : _httpClient = httpClient ?? http.Client();

  final String baseUrl;
  final String? token;
  final http.Client _httpClient;

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  dynamic _decodeBody(http.Response res) {
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  dynamic _unwrapPayload(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      for (final key in ['data', 'result', 'payload', 'content']) {
        final value = decoded[key];
        if (value != null) {
          return value;
        }
      }
    }
    return decoded;
  }

  List<dynamic> _asListPayload(dynamic decoded) {
    final payload = _unwrapPayload(decoded);
    if (payload is List) return payload;
    if (payload is Map<String, dynamic>) {
      for (final key in ['items', 'content', 'results', 'data']) {
        final value = payload[key];
        if (value is List) return value;
      }
    }
    return const [];
  }

  List<dynamic> _handleListResponse(http.Response res) {
    final payload = _handleResponse(res);
    return _asListPayload(payload);
  }

  String _extractErrorMessage(http.Response res) {
    try {
      final decoded = _decodeBody(res);
      if (decoded is Map<String, dynamic>) {
        return (decoded['message'] ?? decoded['error'] ?? res.body).toString();
      }
    } catch (_) {}
    return res.body.isNotEmpty ? res.body : 'Request failed';
  }

  String _friendlyErrorMessage(int statusCode, String rawMessage) {
    final msg = rawMessage.trim();
    final lc = msg.toLowerCase();

    if (statusCode == 401) return 'Login failed. Check your credentials and try again.';
    if (statusCode == 403) return 'You do not have permission to perform this action.';
    if (statusCode == 404) return 'The requested resource was not found.';
    if (statusCode == 409) return 'This action conflicts with existing data.';
    if (statusCode >= 500) return 'Server error. Please try again in a moment.';

    if (lc.contains('timeout') || lc.contains('timed out')) {
      return 'The request timed out. Please check your internet connection and try again.';
    }
    if (lc.contains('socketexception') || lc.contains('failed host lookup') || lc.contains('network')) {
      return 'Unable to connect. Please check your internet connection and try again.';
    }
    if (lc.contains('unauthorized')) {
      return 'Login failed. Check your credentials and try again.';
    }
    if (lc.contains('forbidden')) {
      return 'You do not have permission to perform this action.';
    }

    // Hide technical API prefixes while preserving any meaningful backend message.
    final cleaned = msg
        .replaceAll(RegExp(r'^api error\s*\d+\s*:\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(exception|http exception|socketexception)\b[:\s-]*', caseSensitive: false), '')
        .trim();
    return cleaned.isNotEmpty ? cleaned : 'Something went wrong. Please try again.';
  }

  dynamic _handleResponse(http.Response res, {bool unwrap = true}) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = _decodeBody(res);
      return unwrap ? _unwrapPayload(decoded) : decoded;
    }
    final rawError = _extractErrorMessage(res);
    throw Exception(_friendlyErrorMessage(res.statusCode, rawError));
  }

  // ============ AUTHENTICATION ============

  Future<Map<String, dynamic>> login(String email, String password, String role) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim(), 'password': password, 'role': role}),
    );
    return _handleResponse(res);
  }

  Future<Map<String, dynamic>> sendOtp(String phoneNumber) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/auth/otp/send'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phoneNumber': phoneNumber.trim()}),
    );
    return _handleResponse(res);
  }

  Future<Map<String, dynamic>> verifyOtp(String phoneNumber, String otp) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/auth/otp/verify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phoneNumber': phoneNumber.trim(), 'otp': otp.trim()}),
    );
    return _handleResponse(res);
  }

  Future<Map<String, dynamic>> signup(
    String name,
    String email,
    String password,
    String role, {
    int? locationId,
    String? sector,
    String? district,
    String? phone,
    String? specialization,
    String? licenseNumber,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'role': role,
      'locationId': locationId,
      if (sector != null && sector.trim().isNotEmpty) 'sector': sector.trim(),
      if (district != null && district.trim().isNotEmpty) 'district': district.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (specialization != null && specialization.trim().isNotEmpty) 'specialization': specialization.trim(),
      if (licenseNumber != null && licenseNumber.trim().isNotEmpty) 'licenseNumber': licenseNumber.trim(),
    };

    final res = await _httpClient.post(
      Uri.parse('$baseUrl/auth/signup'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    return _handleResponse(res);
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/auth/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim()}),
    );
    return _handleResponse(res);
  }

  // ============ USER/FARMER MANAGEMENT ============
  Future<UserDTO> getUserById(int id) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/users/$id'), headers: _headers());
    return UserDTO.fromJson(_handleResponse(res));
  }

  Future<List<UserDTO>> getUsersByRole(String role) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/users/role/${Uri.encodeComponent(role.trim())}'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => UserDTO.fromJson(e)).toList();
  }

  Future<List<UserDTO>> getFarmersInVetSector(int vetId) async {
    final vet = await getUserById(vetId);
    final allFarmers = await getUsersByRole('farmer');
    final vetLocationId = vet.locationId;
    if (vetLocationId == null) {
      return allFarmers;
    }
    return allFarmers.where((f) => f.locationId == vetLocationId).toList();
  }

  Future<UserDTO> updateOwnProfile(int id, Map<String, dynamic> data) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/users/$id/profile'),
      headers: _headers(),
      body: jsonEncode(data),
    );
    return UserDTO.fromJson(_handleResponse(res));
  }

  Future<String> changePassword(int id, String currentPassword, String newPassword) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/users/$id/change-password'),
      headers: _headers(),
      body: jsonEncode({'currentPassword': currentPassword, 'newPassword': newPassword}),
    );
    final payload = _handleResponse(res, unwrap: false);
    return payload?.toString() ?? 'Password changed';
  }

  Future<List<UserDTO>> getActiveUsers() async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/users/active'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => UserDTO.fromJson(e)).toList();
  }

  // ============ CASE MANAGEMENT ============
  Future<CaseDTO> createCase(CaseDTO data) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/cases'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return CaseDTO.fromJson(_handleResponse(res));
  }

  Future<List<CaseDTO>> getCasesByFarmer(int farmerId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases/farmer/$farmerId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CaseDTO.fromJson(e)).toList();
  }

  Future<List<CaseDTO>> getCasesByVet(int vetId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases/veterinarian/$vetId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CaseDTO.fromJson(e)).toList();
  }

  /// Cases in the same sector/location as the veterinarian (matches web `getCasesByVeterinarianLocation`).
  Future<List<CaseDTO>> getCasesByVeterinarianLocation(int vetId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases/veterinarian/$vetId/sector'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CaseDTO.fromJson(e)).toList();
  }

  /// Assigned + same-sector cases, de-duplicated by id (matches web vet dashboard data load).
  Future<List<CaseDTO>> getCasesForVeterinarianDashboard(int vetId) async {
    final assigned = await getCasesByVet(vetId);
    List<CaseDTO> sector = <CaseDTO>[];
    try {
      sector = await getCasesByVeterinarianLocation(vetId);
    } catch (_) {
      sector = <CaseDTO>[];
    }
    final seen = <int>{};
    final out = <CaseDTO>[];
    for (final c in <CaseDTO>[...assigned, ...sector]) {
      final id = c.id;
      if (id == null) continue;
      if (seen.add(id)) {
        out.add(c);
      }
    }
    return out;
  }
  
  Future<List<CaseDTO>> getCasesByCAHW(int cahwId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases/cahw/$cahwId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CaseDTO.fromJson(e)).toList();
  }

  Future<List<CaseDTO>> getCasesByCAHWLocation(int cahwId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases/cahw/$cahwId/sector'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CaseDTO.fromJson(e)).toList();
  }

  Future<List<CaseDTO>> getAllCases() async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CaseDTO.fromJson(e)).toList();
  }

  Future<CaseDTO> getCaseById(int caseId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases/$caseId'), headers: _headers());
    return CaseDTO.fromJson(_handleResponse(res));
  }

  Future<CaseDTO> updateCase(int caseId, CaseDTO caseData) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/cases/$caseId'),
      headers: _headers(),
      body: jsonEncode(caseData.toJson()),
    );
    return CaseDTO.fromJson(_handleResponse(res));
  }

  Future<String> deleteCase(int caseId) async {
    final res = await _httpClient.delete(
      Uri.parse('$baseUrl/cases/$caseId'),
      headers: _headers(),
    );
    final payload = _handleResponse(res);
    return payload?.toString() ?? 'Case deleted.';
  }

  Future<CaseDTO> markCaseAsReceived(int caseId, {int? userId}) async {
    final query = userId == null ? '' : '?userId=$userId';
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/cases/$caseId/mark-received$query'),
      headers: _headers(),
    );
    return CaseDTO.fromJson(_handleResponse(res));
  }

  Future<CaseDTO> markCaseAsCompleted(int caseId, CaseDTO caseData) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/cases/$caseId/mark-completed'),
      headers: _headers(),
      body: jsonEncode(caseData.toJson()),
    );
    return CaseDTO.fromJson(_handleResponse(res));
  }

  Future<CaseDTO> escalateCase(int caseId, String escalationReason) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/cases/$caseId/escalate'),
      headers: _headers(),
      body: jsonEncode({'escalationReason': escalationReason}),
    );
    return CaseDTO.fromJson(_handleResponse(res));
  }

  // ============ ANIMAL MANAGEMENT ============
  Future<AnimalDTO> createAnimal(AnimalDTO data) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/animals'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return AnimalDTO.fromJson(_handleResponse(res));
  }

  Future<List<AnimalDTO>> getAnimalsByFarmer(int farmerId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/animals/farmer/$farmerId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => AnimalDTO.fromJson(e)).toList();
  }

  Future<AnimalDTO> getAnimalById(int animalId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/animals/$animalId'), headers: _headers());
    return AnimalDTO.fromJson(_handleResponse(res));
  }

  Future<AnimalDTO> updateAnimal(int animalId, AnimalDTO animalData) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/animals/$animalId'),
      headers: _headers(),
      body: jsonEncode(animalData.toJson()),
    );
    return AnimalDTO.fromJson(_handleResponse(res));
  }

  Future<String> deleteAnimal(int animalId) async {
    final res = await _httpClient.delete(
      Uri.parse('$baseUrl/animals/$animalId'),
      headers: _headers(),
    );
    final payload = _handleResponse(res);
    return payload?.toString() ?? 'Animal deleted.';
  }

  // ============ HEALTH RECORDS ============
  Future<List<HealthRecordDTO>> getHealthRecordsByAnimal(int animalId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/health-records/animal/$animalId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => HealthRecordDTO.fromJson(e)).toList();
  }

  Future<HealthRecordDTO> createHealthRecord(HealthRecordDTO data) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/health-records'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return HealthRecordDTO.fromJson(_handleResponse(res));
  }

  Future<HealthRecordDTO> updateHealthRecord(int id, HealthRecordDTO data) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/health-records/$id'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return HealthRecordDTO.fromJson(_handleResponse(res));
  }

  Future<String> deleteHealthRecord(int id) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/health-records/$id'), headers: _headers());
    final payload = _handleResponse(res);
    return payload?.toString() ?? 'Health record deleted';
  }

  Future<String> logTreatment({
    required int animalId,
    required int cahwId,
    required String diagnosis,
    required String drugBatchNumber,
    required double dosage,
  }) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/treatments'),
      headers: _headers(),
      body: jsonEncode({
        'animalId': animalId,
        'cahwId': cahwId,
        'diagnosis': diagnosis,
        'drugBatchNumber': drugBatchNumber,
        'dosage': dosage,
      }),
    );
    final payload = _handleResponse(res);
    return payload?.toString() ?? 'Treatment logged successfully.';
  }

  // ============ TREATMENT PLANS ============
  // Note: Following standard REST mapping from apiService.ts structure
  Future<TreatmentPlanDTO> createTreatmentPlan(TreatmentPlanDTO data) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/treatment-plans'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return TreatmentPlanDTO.fromJson(_handleResponse(res));
  }
  
  Future<List<TreatmentPlanDTO>> getTreatmentPlansByVet(int vetId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/treatment-plans/veterinarian/$vetId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => TreatmentPlanDTO.fromJson(e)).toList();
  }

  Future<TreatmentPlanDTO> updateTreatmentPlan(int id, TreatmentPlanDTO data) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/treatment-plans/$id'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return TreatmentPlanDTO.fromJson(_handleResponse(res));
  }

  Future<String> deleteTreatmentPlan(int id) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/treatment-plans/$id'), headers: _headers());
    final payload = _handleResponse(res);
    return payload?.toString() ?? 'Treatment plan deleted';
  }

  // ============ VISITS ============
  Future<VisitDTO> createVisit(VisitDTO data) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/visits'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return VisitDTO.fromJson(_handleResponse(res));
  }

  Future<List<VisitDTO>> getVisitsByVeterinarian(int vetId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/visits/veterinarian/$vetId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => VisitDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<VisitDTO>> getVisitsByFarmer(int farmerId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/visits/farmer/$farmerId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => VisitDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<void> completeVisit(int id) async {
    final res = await _httpClient.put(Uri.parse('$baseUrl/visits/$id/complete'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  Future<void> cancelVisit(int id) async {
    final res = await _httpClient.put(Uri.parse('$baseUrl/visits/$id/cancel'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  Future<void> deleteVisit(int id) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/visits/$id'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  // ============ TRAININGS ============
  Future<List<TrainingDTO>> getPublishedTrainings() async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/trainings/published'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => TrainingDTO.fromJson(e)).toList();
  }

  Future<List<TrainingDTO>> getTrainingsByInstructor(int instructorId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/trainings/instructor/$instructorId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => TrainingDTO.fromJson(e)).toList();
  }

  Future<TrainingDTO> createTraining(TrainingDTO data) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/trainings'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return TrainingDTO.fromJson(_handleResponse(res));
  }

  Future<Map<String, dynamic>> enrollInTraining(int userId, int trainingId) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/user-trainings/$userId/enroll/$trainingId'),
      headers: _headers(),
    );
    return _handleResponse(res);
  }

  Future<List<UserTrainingDTO>> getUserTrainings(int userId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/user-trainings/$userId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => UserTrainingDTO.fromJson(e)).toList();
  }

  Future<Map<String, dynamic>> getEnrollmentById(int enrollmentId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/user-trainings/enrollment/$enrollmentId'), headers: _headers());
    final payload = _handleResponse(res);
    return payload is Map<String, dynamic> ? payload : <String, dynamic>{};
  }

  Future<List<UserTrainingDTO>> getUserTrainingsByStatus(int userId, String status) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/user-trainings/$userId/status/$status'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => UserTrainingDTO.fromJson(e)).toList();
  }

  Future<UserTrainingDTO> updateTrainingProgress(int enrollmentId, double progressPercentage) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/user-trainings/$enrollmentId/progress?progressPercentage=$progressPercentage'),
      headers: _headers(),
    );
    return UserTrainingDTO.fromJson(_handleResponse(res));
  }

  Future<UserTrainingDTO> completeTraining(int enrollmentId, int score) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/user-trainings/$enrollmentId/complete?score=$score'),
      headers: _headers(),
    );
    return UserTrainingDTO.fromJson(_handleResponse(res));
  }

  Future<Map<String, dynamic>> resetEnrollment(int enrollmentId) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/user-trainings/$enrollmentId/reset'),
      headers: _headers(),
    );
    final payload = _handleResponse(res);
    return payload is Map<String, dynamic> ? payload : <String, dynamic>{};
  }

  // ============ LESSONS ============
  Future<TrainingDTO> updateTraining(int id, TrainingDTO data) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/trainings/$id'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    return TrainingDTO.fromJson(_handleResponse(res));
  }

  Future<String> deleteTraining(int id) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/trainings/$id'), headers: _headers());
    final payload = _handleResponse(res, unwrap: false);
    return payload?.toString() ?? 'Training deleted';
  }

  Future<List<UserTrainingDTO>> getTrainingEnrollments(int trainingId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/trainings/$trainingId/enrollments'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => UserTrainingDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<LessonDTO> createLesson(int trainingId, Map<String, dynamic> lesson) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/trainings/$trainingId/lessons'),
      headers: _headers(),
      body: jsonEncode(lesson),
    );
    return LessonDTO.fromJson(_handleResponse(res));
  }

  Future<LessonDTO> updateLesson(int lessonId, Map<String, dynamic> lesson) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/lessons/$lessonId'),
      headers: _headers(),
      body: jsonEncode(lesson),
    );
    return LessonDTO.fromJson(_handleResponse(res));
  }

  Future<void> deleteLesson(int lessonId) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/lessons/$lessonId'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  Future<String> uploadLessonVideo(int lessonId, File file) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/lessons/$lessonId/video'));
    if (token != null && token!.isNotEmpty) req.headers['Authorization'] = 'Bearer $token';
    req.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    final payload = _handleResponse(res);
    if (payload is Map && payload['filename'] != null) return payload['filename'].toString();
    return payload?.toString() ?? '';
  }

  Future<String> uploadLessonDocument(int lessonId, File file) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/lessons/$lessonId/document'));
    if (token != null && token!.isNotEmpty) req.headers['Authorization'] = 'Bearer $token';
    req.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    final payload = _handleResponse(res);
    if (payload is Map && payload['filename'] != null) return payload['filename'].toString();
    return payload?.toString() ?? '';
  }

  Future<void> createQuiz(int lessonId, Map<String, dynamic> quiz) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/lessons/$lessonId/quiz'),
      headers: _headers(),
      body: jsonEncode(quiz),
    );
    _handleResponse(res, unwrap: false);
  }

  Future<void> updateVideoProgress(int enrollmentId, int lessonId, int watchedSeconds) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/enrollments/$enrollmentId/lessons/$lessonId/video-progress'),
      headers: _headers(),
      body: jsonEncode({'watchedSeconds': watchedSeconds}),
    );
    _handleResponse(res, unwrap: false);
  }

  Future<List<LessonDTO>> getCourseLessons(int trainingId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/trainings/$trainingId/lessons'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => LessonDTO.fromJson(e)).toList();
  }

  Future<List<LessonDTO>> getEnrollmentLessons(int enrollmentId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/enrollments/$enrollmentId/lessons'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => LessonDTO.fromJson(e)).toList();
  }

  Future<LessonDTO> getLesson(int lessonId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/lessons/$lessonId'), headers: _headers());
    return LessonDTO.fromJson(_handleResponse(res));
  }

  Future<Map<String, dynamic>> completeLesson({
    required int enrollmentId,
    required int lessonId,
    int? stoppedAt,
  }) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/enrollments/$enrollmentId/lessons/$lessonId/complete'),
      headers: _headers(),
      body: jsonEncode(stoppedAt == null ? const <String, dynamic>{} : <String, dynamic>{'stoppedAt': stoppedAt}),
    );
    final payload = _handleResponse(res);
    return payload is Map<String, dynamic> ? payload : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> checkEnrollmentCompletion(int enrollmentId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/enrollments/$enrollmentId/check-completion'), headers: _headers());
    final payload = _handleResponse(res);
    return payload is Map<String, dynamic> ? payload : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> markLessonResourcesComplete({
    required int enrollmentId,
    required int lessonId,
  }) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/enrollments/$enrollmentId/lessons/$lessonId/resources-complete'),
      headers: _headers(),
    );
    final payload = _handleResponse(res);
    return payload is Map<String, dynamic> ? payload : <String, dynamic>{};
  }

  // ============ MESSAGES ============
  Future<List<MessageDTO>> getInboxMessages(int userId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/messages/inbox/$userId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => MessageDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<MessageDTO>> getUnreadMessages(int userId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/messages/unread/$userId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => MessageDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<MessageDTO>> getConversation(int userId1, int userId2) async {
    final q = 'userId1=$userId1&userId2=$userId2';
    final res = await _httpClient.get(Uri.parse('$baseUrl/messages/conversation?$q'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => MessageDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<MessageDTO> markMessageAsRead(int messageId) async {
    final res = await _httpClient.put(Uri.parse('$baseUrl/messages/$messageId/read'), headers: _headers());
    final raw = _handleResponse(res);
    if (raw is! Map) throw Exception('Invalid message response');
    return MessageDTO.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<MessageDTO> sendMessage(MessageDTO data) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/messages'),
      headers: _headers(),
      body: jsonEncode(data.toJson()),
    );
    final raw = _handleResponse(res);
    if (raw is Map) {
      return MessageDTO.fromJson(Map<String, dynamic>.from(raw));
    }
    // Some backend responses can be empty/primitive while still persisting the message.
    return MessageDTO(
      senderId: data.senderId,
      receiverId: data.receiverId,
      content: data.content,
      isRead: false,
      timestamp: DateTime.now().toIso8601String(),
    );
  }

  Future<MessageDTO> updateMessage(int messageId, String content) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/messages/$messageId'),
      headers: _headers(),
      body: jsonEncode({'content': content}),
    );
    final raw = _handleResponse(res);
    if (raw is! Map) throw Exception('Invalid message response');
    return MessageDTO.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<void> deleteMessage(int messageId) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/messages/$messageId'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  // ============ NOTIFICATIONS ============
  Future<List<NotificationDTO>> getNotificationsByUser(int userId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/notifications/user/$userId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => NotificationDTO.fromJson(e)).toList();
  }

  Future<void> markNotificationAsRead(int notificationId) async {
    final res = await _httpClient.put(Uri.parse('$baseUrl/notifications/$notificationId/read'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  Future<void> markAllNotificationsAsRead(int userId) async {
    final res = await _httpClient.put(Uri.parse('$baseUrl/notifications/user/$userId/read-all'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  Future<void> deleteNotification(int notificationId) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/notifications/$notificationId'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  Future<void> deleteAllNotifications(int userId) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/notifications/user/$userId/delete-all'), headers: _headers());
    _handleResponse(res, unwrap: false);
  }

  // ============ CASE MEDIA ============
  Future<List<CaseMediaDTO>> getCaseMedia(int caseId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/cases/$caseId/media'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CaseMediaDTO.fromJson(e)).toList();
  }

  Future<CaseMediaDTO> uploadCaseMedia({
    required int caseId,
    required File file,
    int? userId,
    String? description,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/cases/$caseId/media/upload'));
    if (token != null && token!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    req.files.add(await http.MultipartFile.fromPath('file', file.path));
    if (userId != null) req.fields['userId'] = userId.toString();
    if (description?.trim().isNotEmpty ?? false) req.fields['description'] = description!.trim();
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    return CaseMediaDTO.fromJson(_handleResponse(res));
  }

  // ============ CALLS (caller is taken from JWT — same as web) ============
  Future<CallDTO> initiateCall({
    required int recipientId,
    required String callType,
  }) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/calls/initiate'),
      headers: _headers(),
      body: jsonEncode({
        'recipientId': recipientId,
        'callType': callType,
      }),
    );
    final raw = _handleResponse(res);
    if (raw is! Map) throw Exception('Invalid call response');
    return CallDTO.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<CallDTO> acceptCall(int callId) async {
    final res = await _httpClient.post(Uri.parse('$baseUrl/calls/$callId/accept'), headers: _headers());
    final raw = _handleResponse(res);
    if (raw is! Map) throw Exception('Invalid call response');
    return CallDTO.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<CallDTO> declineCall(int callId, {String? reason}) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/calls/$callId/decline'),
      headers: _headers(),
      body: jsonEncode(reason == null || reason.isEmpty ? <String, dynamic>{} : <String, dynamic>{'reason': reason}),
    );
    final raw = _handleResponse(res);
    if (raw is! Map) throw Exception('Invalid call response');
    return CallDTO.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<CallDTO> endCall(int callId) async {
    final res = await _httpClient.post(Uri.parse('$baseUrl/calls/$callId/end'), headers: _headers());
    final raw = _handleResponse(res);
    if (raw is! Map) throw Exception('Invalid call response');
    return CallDTO.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<List<CallDTO>> getIncomingCalls() async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/calls/incoming'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CallDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Call log between the authenticated user and [partnerUserId].
  Future<List<CallDTO>> getCallHistoryWithPartner(int partnerUserId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/calls/history/$partnerUserId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CallDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  // ============ QUIZ & CERTIFICATIONS ============
  Future<QuizDTO> getQuizByLesson(int lessonId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/lessons/$lessonId/quiz'), headers: _headers());
    return QuizDTO.fromJson(_handleResponse(res));
  }

  Future<Map<String, dynamic>> submitQuiz({
    required int lessonId,
    required int quizId,
    required List<int> answers,
    int? enrollmentId,
  }) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/lessons/$lessonId/quiz/submit'),
      headers: _headers(),
      body: jsonEncode({
        'quizId': quizId,
        'answers': answers,
        ...(enrollmentId == null ? const <String, dynamic>{} : <String, dynamic>{'enrollmentId': enrollmentId}),
      }),
    );
    return _handleResponse(res);
  }

  Future<List<CertificationDTO>> getCertificationsByUser(int userId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/certifications/user/$userId'), headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => CertificationDTO.fromJson(e)).toList();
  }

  // ============ ADVISORIES ============
  Future<List<AdvisoryDTO>> getAdvisories({String? category}) async {
    final uri = (category != null && category.trim().isNotEmpty)
        ? Uri.parse('$baseUrl/advisories').replace(queryParameters: {'category': category.trim()})
        : Uri.parse('$baseUrl/advisories');
    final res = await _httpClient.get(uri, headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => AdvisoryDTO.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<AdvisoryDTO> createAdvisory(AdvisoryDTO advisory) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/advisories'),
      headers: _headers(),
      body: jsonEncode(advisory.toJson()),
    );
    return AdvisoryDTO.fromJson(_handleResponse(res));
  }

  Future<AdvisoryDTO> updateAdvisory(int id, AdvisoryDTO advisory) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/advisories/$id'),
      headers: _headers(),
      body: jsonEncode(advisory.toJson()),
    );
    return AdvisoryDTO.fromJson(_handleResponse(res));
  }

  Future<String> deleteAdvisory(int id) async {
    final res = await _httpClient.delete(Uri.parse('$baseUrl/advisories/$id'), headers: _headers());
    final payload = _handleResponse(res);
    return payload?.toString() ?? 'Advisory deleted';
  }

  // ============ MARKETPLACE ============
  Future<List<MarketListingDTO>> getMarketListings({
    String? status,
    String? type,
    String? q,
    int? sellerId,
  }) async {
    final params = <String, String>{};
    if (status != null && status.trim().isNotEmpty) params['status'] = status.trim();
    if (type != null && type.trim().isNotEmpty) params['type'] = type.trim();
    if (q != null && q.trim().isNotEmpty) params['q'] = q.trim();
    if (sellerId != null) params['sellerId'] = '$sellerId';
    final uri = Uri.parse('$baseUrl/market-listings').replace(queryParameters: params.isEmpty ? null : params);
    final res = await _httpClient.get(uri, headers: _headers());
    final list = _handleListResponse(res);
    return list.map((e) => MarketListingDTO.fromJson(e)).toList();
  }

  Future<MarketListingDTO> createMarketListing(MarketListingDTO listing) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/market-listings'),
      headers: _headers(),
      body: jsonEncode(listing.toJson()),
    );
    return MarketListingDTO.fromJson(_handleResponse(res));
  }

  Future<MarketListingDTO> updateMarketListing(int id, Map<String, dynamic> listing) async {
    final res = await _httpClient.put(
      Uri.parse('$baseUrl/market-listings/$id'),
      headers: _headers(),
      body: jsonEncode(listing),
    );
    return MarketListingDTO.fromJson(_handleResponse(res));
  }

  Future<void> deleteMarketListing(int id) async {
    final res = await _httpClient.delete(
      Uri.parse('$baseUrl/market-listings/$id'),
      headers: _headers(),
    );
    _handleResponse(res, unwrap: false);
  }

  Future<String> uploadMarketImage(File file) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/uploads/marketplace-image'));
    if (token != null && token!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    req.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    final payload = _handleResponse(res);
    if (payload is Map && payload['imageUrl'] != null) return payload['imageUrl'].toString();
    return payload?.toString() ?? '';
  }

  // ============ LOCATIONS ============
  Future<List<LocationNodeDTO>> getProvinces() async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/locations/provinces'));
    final list = _handleListResponse(res);
    return list.map((e) => LocationNodeDTO.fromJson(e)).toList();
  }

  Future<List<LocationNodeDTO>> getDistrictsByProvince(int provinceId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/locations/districts/province/$provinceId'));
    final list = _handleListResponse(res);
    return list.map((e) => LocationNodeDTO.fromJson(e)).toList();
  }

  Future<List<LocationNodeDTO>> getSectorsByDistrict(int districtId) async {
    final res = await _httpClient.get(Uri.parse('$baseUrl/locations/sectors/district/$districtId'));
    final list = _handleListResponse(res);
    return list.map((e) => LocationNodeDTO.fromJson(e)).toList();
  }

  // ============ FEED ADVISORY ============
  Future<Map<String, dynamic>> calculateRation({
    required String animalType,
    required double weight,
    required double productivity,
  }) async {
    final res = await _httpClient.post(
      Uri.parse('$baseUrl/feed-advisory/calculate'),
      headers: _headers(),
      body: jsonEncode({
        'animalType': animalType,
        'weight': weight,
        'productivity': productivity,
      }),
    );
    final payload = _handleResponse(res);
    if (payload is Map<String, dynamic>) return payload;
    return <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getForageCatalog({String? type}) async {
    final suffix = (type == null || type.trim().isEmpty) ? '' : '?type=${Uri.encodeQueryComponent(type.trim())}';
    final res = await _httpClient.get(Uri.parse('$baseUrl/feed-advisory/forage-catalog$suffix'));
    final list = _handleListResponse(res);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
