// Global Domain Models for VetLink Mobile

/// Backend / `jsonDecode` often yields [double] for numeric fields. Never cast raw JSON to [int].
int? parseJsonInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

int parseJsonIntReq(dynamic value, [int fallback = 0]) => parseJsonInt(value) ?? fallback;

double? parseJsonDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

double parseJsonDoubleReq(dynamic value, [double fallback = 0]) => parseJsonDouble(value) ?? fallback;

/// Formats a numeric severity for display, dropping a trailing ".0" (e.g. 5.0 -> "5", 7.5 -> "7.5").
String formatSeverity(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toString();

class UserDTO {
  final int? id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final int? locationId;
  final String? createdAt;

  UserDTO({this.id, required this.name, required this.email, required this.role, this.phone, this.locationId, this.createdAt});

  factory UserDTO.fromJson(Map<String, dynamic> json) => UserDTO(
        id: parseJsonInt(json['id']),
        name: json['name'] ?? '',
        email: json['email'] ?? '',
        role: json['role'] ?? '',
        phone: json['phone']?.toString(),
        locationId: parseJsonInt(json['locationId']),
        createdAt: json['createdAt']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'name': name,
        'email': email,
        'role': role,
        if (phone != null) 'phone': phone,
        if (locationId != null) 'locationId': locationId,
      };
}

class CaseDTO {
  final int? id;
  final int farmerId;
  final int? locationId;
  final String? locationName;
  final String? farmerName;
  final int animalId;
  final String? animalName;
  final String? animalType;
  final int? cahwId;
  final int? veterinarianId;
  final String title;
  final String description;
  final String caseType;
  final double severity;
  final String? status;
  final String? diagnosis;
  final String? treatment;
  final String? resolution;
  final String? createdAt;
  final String? updatedAt;

  CaseDTO({
    this.id, required this.farmerId, this.locationId, this.locationName, this.farmerName,
    required this.animalId, this.animalName, this.animalType, this.cahwId, this.veterinarianId,
    required this.title, required this.description, required this.caseType, required this.severity,
    this.status, this.diagnosis, this.treatment, this.resolution, this.createdAt, this.updatedAt,
  });

  /// Severity formatted for display (drops trailing ".0").
  String get severityDisplay => formatSeverity(severity);

  factory CaseDTO.fromJson(Map<String, dynamic> json) => CaseDTO(
        id: parseJsonInt(json['id']),
        farmerId: parseJsonIntReq(json['farmerId']),
        locationId: parseJsonInt(json['locationId']),
        locationName: json['locationName']?.toString(),
        farmerName: json['farmerName']?.toString(),
        animalId: parseJsonIntReq(json['animalId']),
        animalName: json['animalName']?.toString(),
        animalType: json['animalType']?.toString(),
        cahwId: parseJsonInt(json['cahwId']),
        veterinarianId: parseJsonInt(json['veterinarianId']),
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        caseType: json['caseType']?.toString() ?? '',
        severity: parseJsonDoubleReq(json['severity'], 1),
        status: json['status']?.toString(),
        diagnosis: json['diagnosis']?.toString(),
        treatment: json['treatment']?.toString(),
        resolution: json['resolution']?.toString(),
        createdAt: json['createdAt']?.toString(),
        updatedAt: json['updatedAt']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'farmerId': farmerId,
        if (locationId != null) 'locationId': locationId,
        'animalId': animalId,
        if (cahwId != null) 'cahwId': cahwId,
        if (veterinarianId != null) 'veterinarianId': veterinarianId,
        'title': title,
        'description': description,
        'caseType': caseType,
        'severity': severity,
        if (status != null) 'status': status,
        if (diagnosis != null) 'diagnosis': diagnosis,
        if (treatment != null) 'treatment': treatment,
        if (resolution != null) 'resolution': resolution,
      };
}

class AnimalDTO {
  final int? id;
  final String name;
  final String type;
  final String breed;
  final int age;
  final String gender;
  final int farmerId;
  final String healthStatus;
  final double? weight;
  final String? specificAttributes;

  AnimalDTO({
    this.id,
    required this.name,
    required this.type,
    required this.breed,
    required this.age,
    required this.gender,
    required this.farmerId,
    required this.healthStatus,
    this.weight,
    this.specificAttributes,
  });

  factory AnimalDTO.fromJson(Map<String, dynamic> json) => AnimalDTO(
        id: parseJsonInt(json['id']),
        name: json['name']?.toString() ?? '',
        type: json['type']?.toString() ?? '',
        breed: json['breed']?.toString() ?? '',
        age: parseJsonIntReq(json['age']),
        gender: json['gender']?.toString() ?? '',
        farmerId: parseJsonIntReq(json['farmerId']),
        healthStatus: json['healthStatus']?.toString() ?? '',
        weight: json['weight'] == null ? null : (json['weight'] is num ? (json['weight'] as num).toDouble() : double.tryParse(json['weight'].toString())),
        specificAttributes: json['specificAttributes']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type,
        'breed': breed,
        'age': age,
        'gender': gender,
        'farmerId': farmerId,
        'healthStatus': healthStatus,
        if (weight != null) 'weight': weight,
        if (specificAttributes != null && specificAttributes!.trim().isNotEmpty) 'specificAttributes': specificAttributes,
      };
}

class TreatmentPlanDTO {
  final int? id;
  final int? caseId;
  final int veterinarianId;
  final String treatment;
  final String notes;
  final int duration;
  final int compliance;
  final String status;
  final String? activityType;
  final String? startDate;
  final String? endDate;
  final String? createdAt;

  TreatmentPlanDTO({
    this.id,
    this.caseId,
    required this.veterinarianId,
    required this.treatment,
    required this.notes,
    required this.duration,
    required this.compliance,
    required this.status,
    this.activityType,
    this.startDate,
    this.endDate,
    this.createdAt,
  });

  factory TreatmentPlanDTO.fromJson(Map<String, dynamic> json) => TreatmentPlanDTO(
        id: parseJsonInt(json['id']),
        caseId: parseJsonInt(json['caseId']),
        veterinarianId: parseJsonIntReq(json['veterinarianId']),
        treatment: json['treatment']?.toString() ?? '',
        notes: json['notes']?.toString() ?? '',
        duration: parseJsonIntReq(json['duration']),
        compliance: parseJsonIntReq(json['compliance']),
        status: json['status']?.toString() ?? '',
        activityType: json['activityType']?.toString(),
        startDate: json['startDate']?.toString(),
        endDate: json['endDate']?.toString(),
        createdAt: json['createdAt']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        if (caseId != null) 'caseId': caseId,
        'veterinarianId': veterinarianId,
        'treatment': treatment,
        'notes': notes,
        'duration': duration,
        'compliance': compliance,
        'status': status,
        if (activityType != null) 'activityType': activityType,
        if (startDate != null) 'startDate': startDate,
        if (endDate != null) 'endDate': endDate,
      };
}

class VisitDTO {
  final int? id;
  final int? caseId;
  final int veterinarianId;
  final int farmerId;
  final int? animalId;
  final String scheduledDate;
  final String? purpose;
  final String? notes;
  final String? status;
  final String? location;
  final String? farmerName;
  final String? veterinarianName;
  final String? animalName;

  VisitDTO({
    this.id,
    this.caseId,
    required this.veterinarianId,
    required this.farmerId,
    this.animalId,
    required this.scheduledDate,
    this.purpose,
    this.notes,
    this.status,
    this.location,
    this.farmerName,
    this.veterinarianName,
    this.animalName,
  });

  factory VisitDTO.fromJson(Map<String, dynamic> json) => VisitDTO(
        id: parseJsonInt(json['id']),
        caseId: parseJsonInt(json['caseId']),
        veterinarianId: parseJsonIntReq(json['veterinarianId']),
        farmerId: parseJsonIntReq(json['farmerId']),
        animalId: parseJsonInt(json['animalId']),
        scheduledDate: json['scheduledDate']?.toString() ?? '',
        purpose: json['purpose']?.toString(),
        notes: json['notes']?.toString(),
        status: json['status']?.toString(),
        location: json['location']?.toString(),
        farmerName: json['farmerName']?.toString(),
        veterinarianName: json['veterinarianName']?.toString(),
        animalName: json['animalName']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        if (caseId != null) 'caseId': caseId,
        'veterinarianId': veterinarianId,
        'farmerId': farmerId,
        if (animalId != null) 'animalId': animalId,
        'scheduledDate': scheduledDate,
        if (purpose != null) 'purpose': purpose,
        if (notes != null) 'notes': notes,
        if (status != null) 'status': status,
        if (location != null) 'location': location,
      };
}

class HealthRecordDTO {
  final int? id;
  final int animalId;
  final String? animalName;
  final String recordType;
  final String description;
  final String diagnosis;
  final String treatment;
  final double? weight;
  final String? notes;
  final String? createdAt;

  HealthRecordDTO({
    this.id,
    required this.animalId,
    this.animalName,
    required this.recordType,
    required this.description,
    required this.diagnosis,
    required this.treatment,
    this.weight,
    this.notes,
    this.createdAt,
  });

  factory HealthRecordDTO.fromJson(Map<String, dynamic> json) => HealthRecordDTO(
        id: parseJsonInt(json['id']),
        animalId: parseJsonIntReq(json['animalId']),
        animalName: json['animalName']?.toString(),
        recordType: json['recordType']?.toString() ?? json['type']?.toString() ?? '',
        description: json['details']?.toString() ?? json['description']?.toString() ?? '',
        diagnosis: json['diagnosis']?.toString() ?? '',
        treatment: json['treatment']?.toString() ?? '',
        weight: parseJsonDouble(json['weight']),
        notes: json['notes']?.toString(),
        createdAt: json['createdAt']?.toString() ?? json['recordDate']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'animalId': animalId,
        'recordType': recordType,
        'details': description,
        'diagnosis': diagnosis,
        'treatment': treatment,
        if (weight != null) 'weight': weight,
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes,
      };
}

class TrainingDTO {
  final int? id;
  final String title;
  final String description;
  final String category;
  final String? imageUrl;
  final int? instructorId;
  final String? instructorName;
  final String status;
  final String? createdAt;

  TrainingDTO({this.id, required this.title, required this.description, required this.category, this.imageUrl, this.instructorId, this.instructorName, required this.status, this.createdAt});

  factory TrainingDTO.fromJson(Map<String, dynamic> json) => TrainingDTO(
        id: parseJsonInt(json['id']),
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        category: json['category']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString(),
        instructorId: parseJsonInt(json['instructorId']),
        instructorName: json['instructorName']?.toString(),
        status: json['status']?.toString() ?? 'Draft',
        createdAt: json['createdAt']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'title': title,
        'description': description,
        'category': category,
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (instructorId != null) 'instructorId': instructorId,
        'status': status,
      };
}

class LessonDTO {
  final int? id;
  final int? lessonId;
  final int? trainingId;
  final String title;
  final String description;
  final String? videoUrl;
  final String? documentUrl;
  final String? externalLink;
  final String? transcript;
  final String? duration;
  final int? sequenceOrder;
  final bool completed;
  final bool resourcesCompleted;
  final bool quizPassed;
  final bool videoWatched;
  final bool hasQuiz;
  final int? quizId;
  final bool hasMandatoryResources;
  final bool availableToComplete;
  final int? orderIndex;

  LessonDTO({
    this.id,
    this.lessonId,
    this.trainingId,
    required this.title,
    required this.description,
    this.videoUrl,
    this.documentUrl,
    this.externalLink,
    this.transcript,
    this.duration,
    this.sequenceOrder,
    this.completed = false,
    this.resourcesCompleted = false,
    this.quizPassed = false,
    this.videoWatched = false,
    this.hasQuiz = false,
    this.quizId,
    this.hasMandatoryResources = false,
    this.availableToComplete = false,
    this.orderIndex,
  });

  factory LessonDTO.fromJson(Map<String, dynamic> json) => LessonDTO(
        id: parseJsonInt(json['id']),
        lessonId: parseJsonInt(json['lessonId']),
        trainingId: parseJsonInt(json['trainingId']),
        title: (json['title'] ?? json['lessonTitle'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        videoUrl: json['videoUrl']?.toString() ?? json['video']?.toString() ?? json['url']?.toString(),
        documentUrl: json['documentUrl']?.toString(),
        externalLink: json['externalLink']?.toString(),
        transcript: json['transcript']?.toString(),
        duration: json['duration']?.toString(),
        sequenceOrder: parseJsonInt(json['sequenceOrder']),
        completed: json['completed'] == true || json['completed'] == 1,
        resourcesCompleted: json['resourcesCompleted'] == true || json['resourcesCompleted'] == 1,
        quizPassed: json['quizPassed'] == true || json['quizPassed'] == 1,
        videoWatched: json['videoWatched'] == true || json['videoWatched'] == 1,
        hasQuiz: json['hasQuiz'] == true || json['hasQuiz'] == 1,
        quizId: parseJsonInt(json['quizId']),
        hasMandatoryResources: json['hasMandatoryResources'] == true || json['hasMandatoryResources'] == 1,
        availableToComplete: json['availableToComplete'] == true || json['availableToComplete'] == 1,
        orderIndex: parseJsonInt(json['orderIndex'] ?? json['order'] ?? json['position']),
      );
}

class MessageDTO {
  final int? id;
  final int senderId;
  final String? senderName;
  final int receiverId;
  final String? receiverName;
  final String content;
  final String? timestamp;
  final bool isRead;

  MessageDTO({this.id, required this.senderId, this.senderName, required this.receiverId, this.receiverName, required this.content, this.timestamp, this.isRead = false});

  /// Other party in a thread when [myUserId] is one of the participants.
  int partnerId(int myUserId) => senderId == myUserId ? receiverId : senderId;

  factory MessageDTO.fromJson(Map<String, dynamic> json) {
    final created = json['createdAt'];
    String? ts;
    if (created is String) {
      ts = created;
    } else if (created is List && created.length >= 6) {
      int cInt(dynamic e) => e is num ? e.toInt() : int.tryParse(e.toString()) ?? 0;
      final y = cInt(created[0]);
      final mo = cInt(created[1]) - 1;
      final d = cInt(created[2]);
      final h = created.length > 3 ? cInt(created[3]) : 0;
      final mi = created.length > 4 ? cInt(created[4]) : 0;
      final s = created.length > 5 ? cInt(created[5]) : 0;
      ts = DateTime(y, mo, d, h, mi, s).toIso8601String();
    }

    return MessageDTO(
      id: parseJsonInt(json['id']),
      senderId: parseJsonIntReq(json['senderId']),
      senderName: json['senderName']?.toString(),
      receiverId: parseJsonIntReq(json['receiverId'] ?? json['recipientId']),
      receiverName: json['receiverName']?.toString(),
      content: json['content']?.toString() ?? '',
      timestamp: ts ?? json['timestamp']?.toString(),
      isRead: json['isRead'] == true || json['isRead'] == 1,
    );
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'senderId': senderId,
        'recipientId': receiverId,
        'content': content,
        'isRead': isRead,
      };
}

class NotificationDTO {
  final int? id;
  final int userId;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final String? createdAt;

  NotificationDTO({this.id, required this.userId, required this.title, required this.message, required this.type, this.isRead = false, this.createdAt});

  factory NotificationDTO.fromJson(Map<String, dynamic> json) => NotificationDTO(
        id: parseJsonInt(json['id']),
        userId: parseJsonIntReq(json['userId']),
        title: json['title']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        type: json['type']?.toString() ?? 'info',
        isRead: json['isRead'] == true || json['isRead'] == 1,
        createdAt: json['createdAt']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'userId': userId,
        'title': title,
        'message': message,
        'type': type,
        'isRead': isRead,
      };
}

class MarketListingDTO {
  final int? id;
  final String title;
  final String description;
  final double price;
  final double? unitPrice;
  final int? quantityAvailable;
  final String category;
  final String? location;
  final String? imageUrl;
  final int sellerId;
  final String? sellerName;
  final String? sellerPhone;
  final String? sellerEmail;
  final String? status;

  MarketListingDTO({
    this.id,
    required this.title,
    required this.description,
    required this.price,
    this.unitPrice,
    this.quantityAvailable,
    required this.category,
    this.location,
    this.imageUrl,
    required this.sellerId,
    this.sellerName,
    this.sellerPhone,
    this.sellerEmail,
    this.status,
  });

  factory MarketListingDTO.fromJson(Map<String, dynamic> json) => MarketListingDTO(
        id: parseJsonInt(json['id']),
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        price: parseJsonDoubleReq(json['price']),
        unitPrice: parseJsonDouble(json['unitPrice']),
        quantityAvailable: parseJsonInt(json['quantityAvailable']),
        category: (json['type'] ?? json['category'] ?? '').toString(),
        location: json['location']?.toString(),
        imageUrl: json['imageUrl']?.toString(),
        sellerId: parseJsonIntReq(json['sellerId']),
        sellerName: json['sellerName']?.toString(),
        sellerPhone: json['sellerPhone']?.toString(),
        sellerEmail: json['sellerEmail']?.toString(),
        status: json['status']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'title': title,
        'description': description,
        'price': price,
        if (unitPrice != null) 'unitPrice': unitPrice,
        if (quantityAvailable != null) 'quantityAvailable': quantityAvailable,
        'type': category,
        if (location != null && location!.trim().isNotEmpty) 'location': location,
        if (imageUrl != null) 'imageUrl': imageUrl,
        'sellerId': sellerId,
        if (status != null) 'status': status,
      };
}

class CaseMediaDTO {
  final int? id;
  final int caseId;
  final String fileUrl;
  final String? description;
  final int? uploadedBy;

  CaseMediaDTO({
    this.id,
    required this.caseId,
    required this.fileUrl,
    this.description,
    this.uploadedBy,
  });

  factory CaseMediaDTO.fromJson(Map<String, dynamic> json) => CaseMediaDTO(
        id: parseJsonInt(json['id']),
        caseId: parseJsonIntReq(json['caseId']),
        fileUrl: (json['fileUrl'] ?? json['url'] ?? '').toString(),
        description: json['description']?.toString(),
        uploadedBy: parseJsonInt(json['uploadedBy']),
      );
}

class CallDTO {
  final int? id;
  final int callerId;
  final int recipientId;
  final String? callerName;
  final String? recipientName;
  final String callType;
  final String status;

  CallDTO({
    this.id,
    required this.callerId,
    required this.recipientId,
    this.callerName,
    this.recipientName,
    required this.callType,
    required this.status,
  });

  factory CallDTO.fromJson(Map<String, dynamic> json) => CallDTO(
        id: parseJsonInt(json['id']),
        callerId: parseJsonIntReq(json['callerId']),
        recipientId: parseJsonIntReq(json['recipientId']),
        callerName: json['callerName']?.toString(),
        recipientName: json['recipientName']?.toString(),
        callType: (json['callType'] ?? 'voice').toString(),
        status: (json['status'] ?? 'initiated').toString(),
      );
}

class QuizQuestionDTO {
  final String question;
  final List<String> options;
  final int correctAnswerIndex;

  QuizQuestionDTO({
    required this.question,
    required this.options,
    required this.correctAnswerIndex,
  });

  factory QuizQuestionDTO.fromJson(Map<String, dynamic> json) => QuizQuestionDTO(
        question: (json['question'] ?? '').toString(),
        options: (json['options'] as List? ?? []).map((e) => e.toString()).toList(),
        correctAnswerIndex: parseJsonIntReq(json['correctAnswerIndex']),
      );
}

class QuizDTO {
  final int? id;
  final String title;
  final List<QuizQuestionDTO> questions;

  QuizDTO({
    this.id,
    required this.title,
    required this.questions,
  });

  factory QuizDTO.fromJson(Map<String, dynamic> json) => QuizDTO(
        id: parseJsonInt(json['id']),
        title: (json['title'] ?? 'Quiz').toString(),
        questions: (json['questions'] as List? ?? [])
            .map((e) => QuizQuestionDTO.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class CertificationDTO {
  final int? id;
  final int userId;
  final String title;
  final String status;
  final String? issuedBy;
  final String? description;
  final String? issuedDate;
  final String? expiryDate;
  final String? certificateUrl;

  CertificationDTO({
    this.id,
    required this.userId,
    required this.title,
    required this.status,
    this.issuedBy,
    this.description,
    this.issuedDate,
    this.expiryDate,
    this.certificateUrl,
  });

  factory CertificationDTO.fromJson(Map<String, dynamic> json) => CertificationDTO(
        id: parseJsonInt(json['id']),
        userId: parseJsonIntReq(json['userId']),
        title: (json['title'] ?? json['name'] ?? 'Certification').toString(),
        status: (json['status'] ?? (json['isActive'] == true ? 'ACTIVE' : 'ACTIVE')).toString(),
        issuedBy: json['issuedBy']?.toString(),
        description: json['description']?.toString(),
        issuedDate: json['issuedDate']?.toString(),
        expiryDate: json['expiryDate']?.toString(),
        certificateUrl: json['certificateUrl']?.toString(),
      );
}

class AdvisoryDTO {
  final int? id;
  final String category;
  final String title;
  final String? content;
  final String? symptoms;
  final String? treatment;
  final String? prevention;
  final String? location;
  final int? createdById;
  final String? createdByName;
  final bool? active;
  final String? createdAt;
  final String? updatedAt;

  AdvisoryDTO({
    this.id,
    required this.category,
    required this.title,
    this.content,
    this.symptoms,
    this.treatment,
    this.prevention,
    this.location,
    this.createdById,
    this.createdByName,
    this.active,
    this.createdAt,
    this.updatedAt,
  });

  factory AdvisoryDTO.fromJson(Map<String, dynamic> json) => AdvisoryDTO(
        id: parseJsonInt(json['id']),
        category: (json['category'] ?? 'TREATMENT').toString(),
        title: json['title']?.toString() ?? '',
        content: json['content']?.toString(),
        symptoms: json['symptoms']?.toString(),
        treatment: json['treatment']?.toString(),
        prevention: json['prevention']?.toString(),
        location: json['location']?.toString(),
        createdById: parseJsonInt(json['createdById']),
        createdByName: json['createdByName']?.toString(),
        active: json['active'] == null ? null : (json['active'] == true || json['active'] == 1),
        createdAt: json['createdAt']?.toString(),
        updatedAt: json['updatedAt']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'category': category,
        'title': title,
        if (content != null && content!.trim().isNotEmpty) 'content': content,
        if (symptoms != null && symptoms!.trim().isNotEmpty) 'symptoms': symptoms,
        if (treatment != null && treatment!.trim().isNotEmpty) 'treatment': treatment,
        if (prevention != null && prevention!.trim().isNotEmpty) 'prevention': prevention,
        if (location != null && location!.trim().isNotEmpty) 'location': location,
        if (createdById != null) 'createdById': createdById,
      };
}

class LocationNodeDTO {
  final int id;
  final String name;
  final String? displayName;

  LocationNodeDTO({
    required this.id,
    required this.name,
    this.displayName,
  });

  factory LocationNodeDTO.fromJson(Map<String, dynamic> json) => LocationNodeDTO(
        id: parseJsonIntReq(json['id']),
        name: (json['name'] ?? '').toString(),
        displayName: json['displayName']?.toString(),
      );

  String get label => (displayName != null && displayName!.isNotEmpty) ? displayName! : name;
}

class UserTrainingDTO {
  final int? id;
  final int userId;
  final int trainingId;
  final String? trainingTitle;
  final String status;
  final double progressPercentage;
  final int? score;

  UserTrainingDTO({
    this.id,
    required this.userId,
    required this.trainingId,
    this.trainingTitle,
    required this.status,
    required this.progressPercentage,
    this.score,
  });

  factory UserTrainingDTO.fromJson(Map<String, dynamic> json) => UserTrainingDTO(
        id: parseJsonInt(json['id']),
        userId: parseJsonIntReq(json['userId']),
        trainingId: parseJsonIntReq(json['trainingId']),
        trainingTitle: json['trainingTitle']?.toString() ?? json['title']?.toString(),
        status: (json['status'] ?? 'ENROLLED').toString(),
        progressPercentage: double.tryParse((json['progressPercentage'] ?? json['progress'] ?? 0).toString()) ?? 0,
        score: parseJsonInt(json['score']),
      );
}
