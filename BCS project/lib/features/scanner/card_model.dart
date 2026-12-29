class CardPerson {
  final String name;
  final String phone;
  final String designation;

  const CardPerson({
    this.name = '',
    this.phone = '',
    this.designation = '',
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
  });
}