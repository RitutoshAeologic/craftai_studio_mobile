/// Supported UI languages for the onboarding language picker.
enum AppLanguage {
  hindi('hi', 'हिंदी'),
  english('en', 'English'),
  punjabi('pa', 'Punjabi'),
  urdu('ur', 'Urdu');

  const AppLanguage(this.code, this.label);

  /// ISO 639-1 code.
  final String code;

  /// Display label shown on the language picker.
  final String label;
}

/// Content preference options shown on the religion picker.
enum AppReligion {
  hindu('Hindu', 'hindu'),
  islam('Islam', 'islam'),
  christian('Christian', 'christian'),
  jain('Jain', 'jain'),
  buddhist('Buddhist', 'buddhist'),
  sikh('Sikh', 'sikh'),
  all('All', 'all');

  const AppReligion(this.label, this.icon);

  final String label;

  /// SVG icon asset basename under `assets/images/religion/<icon>.svg`.
  final String icon;

  /// The six individual religions, excluding [all].
  static List<AppReligion> get each =>
      values.where((r) => r != all).toList(growable: false);
}
