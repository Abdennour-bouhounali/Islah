import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? tsToDate(Object? v) => v is Timestamp ? v.toDate() : null;
Timestamp? dateToTs(DateTime? d) => d == null ? null : Timestamp.fromDate(d);

enum UserRole { admin, agent }

/// `users/{uid}`. Login email is `<username>@islah.local` (see [usernameToEmail]).
class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.username,
    required this.phone,
    required this.role,
    this.active = true,
    this.deleted = false,
    this.lang = 'ar',
    this.createdAt,
    this.createdBy,
  });

  final String uid;
  final String displayName;
  final String username;
  final String phone;
  final UserRole role;
  final bool active;
  final bool deleted;
  final String lang; // 'ar' | 'fr'
  final DateTime? createdAt;
  final String? createdBy;

  bool get isAdmin => role == UserRole.admin;

  factory AppUser.fromMap(String uid, Map<String, dynamic> m) => AppUser(
        uid: uid,
        displayName: m['displayName'] as String? ?? '',
        username: m['username'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        role: m['role'] == 'admin' ? UserRole.admin : UserRole.agent,
        active: m['active'] as bool? ?? false,
        deleted: m['deleted'] as bool? ?? false,
        lang: m['lang'] as String? ?? 'ar',
        createdAt: tsToDate(m['createdAt']),
        createdBy: m['createdBy'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'username': username,
        'phone': phone,
        'role': role.name,
        'active': active,
        'deleted': deleted,
        'lang': lang,
        'createdAt': dateToTs(createdAt),
        'createdBy': createdBy,
      };
}

String usernameToEmail(String username) => '${username.trim().toLowerCase()}@islah.local';

/// Who performs a write. Copied into every log line.
class Actor {
  const Actor({required this.uid, required this.name, required this.role});
  final String uid;
  final String name;
  final UserRole role;

  factory Actor.of(AppUser u) => Actor(uid: u.uid, name: u.displayName, role: u.role);
  Map<String, dynamic> toMap() => {'uid': uid, 'name': name, 'role': role.name};
  factory Actor.fromMap(Map<String, dynamic> m) => Actor(
        uid: m['uid'] as String? ?? '',
        name: m['name'] as String? ?? '',
        role: m['role'] == 'admin' ? UserRole.admin : UserRole.agent,
      );
}

/// Copy of the customer stored inside receptions and tickets (state at reception time).
class CustomerSnap {
  const CustomerSnap({
    required this.id,
    required this.name,
    required this.phone,
    required this.hasWhatsapp,
    required this.wilaya,
    required this.commune,
  });

  final String id;
  final String name;
  final String phone; // normalised: 10 digits, e.g. "0558471266"
  final bool hasWhatsapp;
  final int wilaya; // 16 | 35
  final String commune; // French name from the fixed list

  factory CustomerSnap.fromMap(Map<String, dynamic> m) => CustomerSnap(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        hasWhatsapp: m['hasWhatsapp'] as bool? ?? false,
        wilaya: (m['wilaya'] as num?)?.toInt() ?? 16,
        commune: m['commune'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'hasWhatsapp': hasWhatsapp,
        'wilaya': wilaya,
        'commune': commune,
      };
}

/// `customers/{id}`. Phone uniqueness is enforced by `customerPhones/{phone}`.
class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.hasWhatsapp,
    required this.wilaya,
    required this.commune,
    this.receptionCount = 0,
    this.lastVisitAt,
  });

  final String id;
  final String name;
  final String phone;
  final bool hasWhatsapp;
  final int wilaya;
  final String commune;
  final int receptionCount;
  final DateTime? lastVisitAt;

  CustomerSnap get snap => CustomerSnap(
      id: id, name: name, phone: phone, hasWhatsapp: hasWhatsapp, wilaya: wilaya, commune: commune);

  factory Customer.fromMap(String id, Map<String, dynamic> m) => Customer(
        id: id,
        name: m['name'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        hasWhatsapp: m['hasWhatsapp'] as bool? ?? false,
        wilaya: (m['wilaya'] as num?)?.toInt() ?? 16,
        commune: m['commune'] as String? ?? '',
        receptionCount: (m['receptionCount'] as num?)?.toInt() ?? 0,
        lastVisitAt: tsToDate(m['lastVisitAt']),
      );
}

/// New customer typed in the reception form.
class CustomerInput {
  const CustomerInput({
    required this.name,
    required this.phone,
    required this.hasWhatsapp,
    required this.wilaya,
    required this.commune,
  });
  final String name;
  final String phone;
  final bool hasWhatsapp;
  final int wilaya;
  final String commune;
}

/// `soficlefAgents/{id}`, also embedded in shipments and returns.
class SoficlefAgent {
  const SoficlefAgent({required this.id, required this.firstName, required this.lastName, required this.phone});
  final String id;
  final String firstName;
  final String lastName;
  final String phone;

  String get fullName => '$firstName $lastName'.trim();

  factory SoficlefAgent.fromMap(Map<String, dynamic> m, {String? id}) => SoficlefAgent(
        id: id ?? m['id'] as String? ?? '',
        firstName: m['firstName'] as String? ?? '',
        lastName: m['lastName'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {'id': id, 'firstName': firstName, 'lastName': lastName, 'phone': phone};
}
