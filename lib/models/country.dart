class Country {
  final String code;
  final String name;
  final String flag;
  final String dialCode;
  final List<String> cities;

  const Country({
    required this.code,
    required this.name,
    required this.flag,
    required this.dialCode,
    required this.cities,
  });
}

const List<Country> countries = [
  Country(
    code: 'GA',
    name: 'Gabon',
    flag: '🇬🇦',
    dialCode: '+241',
    cities: ['Libreville', 'Port-Gentil', 'Franceville', 'Oyem', 'Moanda'],
  ),
  Country(
    code: 'SN',
    name: 'Sénégal',
    flag: '🇸🇳',
    dialCode: '+221',
    cities: ['Dakar', 'Thiès', 'Saint-Louis'],
  ),
  Country(
    code: 'CI',
    name: "Côte d'Ivoire",
    flag: '🇨🇮',
    dialCode: '+225',
    cities: ['Abidjan', 'Bouaké', 'Yamoussoukro'],
  ),
  Country(
    code: 'CM',
    name: 'Cameroun',
    flag: '🇨🇲',
    dialCode: '+237',
    cities: ['Douala', 'Yaoundé', 'Garoua'],
  ),
  Country(
    code: 'FR',
    name: 'France',
    flag: '🇫🇷',
    dialCode: '+33',
    cities: ['Paris', 'Lyon', 'Marseille'],
  ),
];