class EmergencyContactModel {
  final int id;
  final String name;
  final String phone;
  final String relationshipType;

  EmergencyContactModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.relationshipType,
  });

  factory EmergencyContactModel.fromJson(Map<String, dynamic> json) {
    return EmergencyContactModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      relationshipType: json['relationship_type'] ?? 'Family',
    );
  }
}

class SosEventModel {
  final int id;
  final double latitude;
  final double longitude;
  final String? address;
  final int? batteryPercentage;
  final String status; // "triggered", "resolved", "false_alarm"
  final DateTime createdAt;

  SosEventModel({
    required this.id,
    required this.latitude,
    required this.longitude,
    this.address,
    this.batteryPercentage,
    required this.status,
    required this.createdAt,
  });

  factory SosEventModel.fromJson(Map<String, dynamic> json) {
    return SosEventModel(
      id: json['id'] ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      address: json['address'],
      batteryPercentage: json['battery_percentage'],
      status: json['status'] ?? 'triggered',
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    );
  }
}
