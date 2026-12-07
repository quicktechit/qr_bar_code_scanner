import 'package:material_ui/material_ui.dart';

@immutable
class AppUser {
  const AppUser({required this.id, required this.email, required this.name});

  final String id;
  final String email;
  final String name;

  String get displayName => name.trim().isEmpty ? email.split('@').first : name;

  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'name': name};

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        email: j['email'] as String,
        name: (j['name'] as String?) ?? '',
      );
}
