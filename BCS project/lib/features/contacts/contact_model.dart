class ContactModel {
  final int? id;
  final String userId;
  final String deviceContactId;
  final String secondaryDeviceContactId;
  final String name;
  final String company;
  final String designation;
  final String phone;
  final String alternatePhone;
  final String landline;
  final String secondaryName;
  final String secondaryDesignation;
  final String secondaryPhone;
  final int priorityPerson;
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
    this.secondaryDeviceContactId = '',
    required this.name,
    this.company = '',
    this.designation = '',
    this.phone = '',
    this.alternatePhone = '',
    this.landline = '',
    this.secondaryName = '',
    this.secondaryDesignation = '',
    this.secondaryPhone = '',
    this.priorityPerson = 1,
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

  bool get hasSecondaryPerson => secondaryName.trim().isNotEmpty;

  String get priorityName =>
      priorityPerson == 2 && hasSecondaryPerson ? secondaryName : name;

  String get priorityDesignation => priorityPerson == 2 && hasSecondaryPerson
      ? secondaryDesignation
      : designation;

  String get priorityPhone =>
      priorityPerson == 2 && hasSecondaryPerson ? secondaryPhone : phone;

  ContactModel get priorityContact {
    if (priorityPerson != 2 || !hasSecondaryPerson) return this;
    return copyWith(
      name: secondaryName,
      designation: secondaryDesignation,
      phone: secondaryPhone,
      alternatePhone: '',
      landline: '',
      deviceContactId: secondaryDeviceContactId,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'userId': userId,
      'deviceContactId': deviceContactId,
      'secondaryDeviceContactId': secondaryDeviceContactId,
      'name': name,
      'company': company,
      'designation': designation,
      'phone': phone,
      'alternatePhone': alternatePhone,
      'landline': landline,
      'secondaryName': secondaryName,
      'secondaryDesignation': secondaryDesignation,
      'secondaryPhone': secondaryPhone,
      'priorityPerson': priorityPerson,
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
      deviceContactId: map['deviceContactId']?.toString() ?? '',
      secondaryDeviceContactId:
          map['secondaryDeviceContactId']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      company: map['company']?.toString() ?? '',
      designation: map['designation']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      alternatePhone: map['alternatePhone']?.toString() ?? '',
      landline: map['landline']?.toString() ?? '',
      secondaryName: map['secondaryName']?.toString() ?? '',
      secondaryDesignation: map['secondaryDesignation']?.toString() ?? '',
      secondaryPhone: map['secondaryPhone']?.toString() ?? '',
      priorityPerson: (map['priorityPerson'] as int?) ?? 1,
      email: map['email']?.toString() ?? '',
      website: map['website']?.toString() ?? '',
      address: map['address']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Other',
      notes: map['notes']?.toString() ?? '',
      isFavourite: map['isFavourite'] == 1,
      connectionStatus: map['connectionStatus']?.toString() ?? 'saved',
      createdAt: map['createdAt']?.toString() ?? '',
      updatedAt: map['updatedAt']?.toString() ?? '',
    );
  }

  ContactModel copyWith({
    int? id,
    String? deviceContactId,
    String? secondaryDeviceContactId,
    String? name,
    String? company,
    String? designation,
    String? phone,
    String? alternatePhone,
    String? landline,
    String? secondaryName,
    String? secondaryDesignation,
    String? secondaryPhone,
    int? priorityPerson,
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
      secondaryDeviceContactId:
          secondaryDeviceContactId ?? this.secondaryDeviceContactId,
      name: name ?? this.name,
      company: company ?? this.company,
      designation: designation ?? this.designation,
      phone: phone ?? this.phone,
      alternatePhone: alternatePhone ?? this.alternatePhone,
      landline: landline ?? this.landline,
      secondaryName: secondaryName ?? this.secondaryName,
      secondaryDesignation: secondaryDesignation ?? this.secondaryDesignation,
      secondaryPhone: secondaryPhone ?? this.secondaryPhone,
      priorityPerson: priorityPerson ?? this.priorityPerson,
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
