class ContactModel {
  final int? id;
  final String userId;
  final String deviceContactId;
  final String name;
  final String company;
  final String designation;
  final String phone;
  final String email;
  final String website;
  final String address;
  final String category;
  final String notes;
  final bool isFavourite;
  final String connectionStatus;
  final String createdAt;
  final String updatedAt;

  const ContactModel({
    this.id,
    required this.userId,
    this.deviceContactId = '',
    required this.name,
    this.company = '',
    this.designation = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.category = 'Other',
    this.notes = '',
    this.isFavourite = false,
    this.connectionStatus = 'saved',
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'userId': userId,
      'deviceContactId': deviceContactId,
      'name': name,
      'company': company,
      'designation': designation,
      'phone': phone,
      'email': email,
      'website': website,
      'address': address,
      'category': category,
      'notes': notes,
      'isFavourite': isFavourite ? 1 : 0,
      'connectionStatus': connectionStatus,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory ContactModel.fromMap(Map<String, dynamic> map) {
    return ContactModel(
      id: map['id'] as int?,
      userId: map['userId'] as String,
      deviceContactId: map['deviceContactId'] ?? '',
      name: map['name'] ?? '',
      company: map['company'] ?? '',
      designation: map['designation'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
      website: map['website'] ?? '',
      address: map['address'] ?? '',
      category: map['category'] ?? 'Other',
      notes: map['notes'] ?? '',
      isFavourite: map['isFavourite'] == 1,
      connectionStatus: map['connectionStatus'] ?? 'saved',
      createdAt: map['createdAt'] as String,
      updatedAt: map['updatedAt'] as String,
    );
  }

  ContactModel copyWith({
    int? id,
    String? deviceContactId,
    String? name,
    String? company,
    String? designation,
    String? phone,
    String? email,
    String? website,
    String? address,
    String? category,
    String? notes,
    bool? isFavourite,
    String? connectionStatus,
    String? updatedAt,
  }) {
    return ContactModel(
      id: id ?? this.id,
      userId: userId,
      deviceContactId: deviceContactId ?? this.deviceContactId,
      name: name ?? this.name,
      company: company ?? this.company,
      designation: designation ?? this.designation,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      address: address ?? this.address,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      isFavourite: isFavourite ?? this.isFavourite,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
