import '../../domain/entities/profile.dart';

/// Profile data model with JSON serialization.
class ProfileModel {
  const ProfileModel({
    required this.id,
    required this.username,
    required this.createdAt,
  });

  final String id;
  final String username;
  final DateTime createdAt;

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as String,
      username: json['username'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'created_at': createdAt.toIso8601String(),
      };

  Profile toEntity() => Profile(
        id: id,
        username: username,
        createdAt: createdAt,
      );
}
