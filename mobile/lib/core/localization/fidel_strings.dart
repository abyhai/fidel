class FidelStrings {
  const FidelStrings(this.amharic);
  final bool amharic;
  String get home => amharic ? 'መነሻ' : 'Home';
  String get learn => amharic ? 'ፊደል' : 'Learn';
  String get play => amharic ? 'ጨዋታ' : 'Play';
  String get read => amharic ? 'ንባብ' : 'Read';
  String get welcome => amharic ? 'እንኳን ደህና መጣህ!' : 'Welcome, explorer!';
  String get explore => amharic ? 'ፊደል እንማር' : 'Explore Fidel';
  String get close => amharic ? 'ዝጋ' : 'Close';
  String get pending => amharic ? 'በቅርቡ' : 'Coming soon';
}
