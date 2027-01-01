class CardPerson {
  final String name;
  final String phone;
  final String designation;
  final String email;

  const CardPerson({
    this.name = '',
    this.phone = '',
    this.designation = '',
    this.email = '',
  });
}

class CardModel {
  final String name;
  final String company;
  final String designation;
  final String phone;
  final String email;
  final String website;
  final String address;
  final String rawText;
  final List<CardPerson> people;
  final List<String> emailOptions;
  final List<String> phoneOptions;
  final String alternatePhone;
  final String landline;

  const CardModel({
    this.name = '',
    this.company = '',
    this.designation = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.rawText = '',
    this.people = const [],
    this.emailOptions = const [],
    this.phoneOptions = const [],
    this.alternatePhone = '',
    this.landline = '',
  });
}
