// A recognisable landmark for each supported country, rather than a random image search.
const countryLandmarks = <String, String>{
  'Bangladesh': 'Lalbagh Fort',
  'Australia': 'Sydney Opera House',
  'Canada': 'CN Tower',
  'China': 'Great Wall of China',
  'Egypt': 'Giza pyramid complex',
  'France': 'Eiffel Tower',
  'Germany': 'Brandenburg Gate',
  'Greece': 'Parthenon',
  'India': 'Taj Mahal',
  'Indonesia': 'Borobudur',
  'Italy': 'Colosseum',
  'Japan': 'Mount Fuji',
  'Malaysia': 'Petronas Towers',
  'Mexico': 'Chichen Itza',
  'Myanmar': 'Shwedagon Pagoda',
  'Morocco': 'Hassan II Mosque',
  'Portugal': 'Belém Tower',
  'Singapore': 'Merlion',
  'South Korea': 'Gyeongbokgung',
  'Spain': 'Sagrada Família',
  'Thailand': 'Wat Arun',
  'Türkiye': 'Cappadocia',
  'United Arab Emirates': 'Burj Khalifa',
  'United Kingdom': 'Big Ben',
  'United States': 'Grand Canyon',
  'Vietnam': 'Ha Long Bay',
  'Argentina': 'Perito Moreno Glacier',
  'Austria': 'Schönbrunn Palace',
  'Brazil': 'Christ the Redeemer (statue)',
  'Cambodia': 'Angkor Wat',
  'Czechia': 'Charles Bridge',
  'Ireland': 'Cliffs of Moher',
  'Nepal': 'Boudhanath',
  'Netherlands': 'Kinderdijk',
  'New Zealand': 'Milford Sound',
  'Norway': 'Geirangerfjord',
  'Peru': 'Machu Picchu',
  'Philippines': 'Chocolate Hills',
  'Qatar': 'Museum of Islamic Art, Doha',
  'South Africa': 'Table Mountain',
  'Sri Lanka': 'Sigiriya',
  'Sweden': 'Stockholm Palace',
  'Switzerland': 'Matterhorn',
  'Taiwan': 'Taipei 101',
  'Jordan': 'Petra',
};

// Exact country/city matches avoid showing a different country while a user types.
String sceneryCountry(String query, String selectedCountry,
    Iterable<String> countries, Iterable<Map<String, dynamic>> cities) {
  final value = query.trim().toLowerCase();
  if (value.isEmpty) return selectedCountry;
  const aliases = {
    'usa': 'United States',
    'us': 'United States',
    'uk': 'United Kingdom',
    'uae': 'United Arab Emirates',
    'turkey': 'Türkiye',
    'korea': 'South Korea',
    'czech republic': 'Czechia'
  };
  if (aliases.containsKey(value)) return aliases[value]!;
  for (final country in countries) {
    if (country.toLowerCase() == value) return country;
  }
  final matches = cities
      .where((city) =>
          city['name'].toString().toLowerCase() == value ||
          (city['alternateName'] ?? '').toString().toLowerCase() == value)
      .map((city) => city['country'].toString())
      .toSet();
  return matches.length == 1 ? matches.single : selectedCountry;
}
