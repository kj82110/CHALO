class UserModel {
  final int id;
  final String email;
  final String phone;
  final String fullName;
  final String role;
  final bool isActive;
  final bool isVerified;
  final String? bio;
  final String city;
  final String? profilePhotoUrl;
  final int ratingAverage; // in 100x (e.g. 480 = 4.80)
  final int ratingCount;
  final String activeMode; // "passenger" or "driver"
  final String language;
  final String theme;

  UserModel({
    required this.id,
    required this.email,
    required this.phone,
    required this.fullName,
    required this.role,
    this.isActive = true,
    this.isVerified = false,
    this.bio,
    this.city = 'Phagwara',
    this.profilePhotoUrl,
    this.ratingAverage = 500,
    this.ratingCount = 0,
    this.activeMode = 'passenger',
    this.language = 'en',
    this.theme = 'system',
  });

  double get displayRating => (ratingAverage / 100.0);

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] as Map<String, dynamic>?;
    final pref = json['preferences'] as Map<String, dynamic>?;

    return UserModel(
      id: json['id'] ?? 0,
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      fullName: json['full_name'] ?? '',
      role: json['role'] ?? 'passenger',
      isActive: json['is_active'] ?? true,
      isVerified: json['is_verified'] ?? false,
      bio: profile?['bio'],
      city: profile?['city'] ?? 'Phagwara',
      profilePhotoUrl: profile?['profile_photo_url'],
      ratingAverage: profile?['rating_average'] ?? 500,
      ratingCount: profile?['rating_count'] ?? 0,
      activeMode: pref?['active_mode'] ?? (json['role'] == 'driver' ? 'driver' : 'passenger'),
      language: pref?['language'] ?? 'en',
      theme: pref?['theme'] ?? 'system',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'phone': phone,
      'full_name': fullName,
      'role': role,
      'is_active': isActive,
      'is_verified': isVerified,
      'profile': {
        'bio': bio,
        'city': city,
        'profile_photo_url': profilePhotoUrl,
        'rating_average': ratingAverage,
        'rating_count': ratingCount,
      },
      'preferences': {
        'active_mode': activeMode,
        'language': language,
        'theme': theme,
      }
    };
  }
}
