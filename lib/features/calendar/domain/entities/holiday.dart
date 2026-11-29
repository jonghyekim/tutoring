/// A public holiday on one calendar day.
class Holiday {
  const Holiday({required this.date, required this.name});

  /// Local midnight of the day; the time part is always zero.
  final DateTime date;

  /// Name in the country's own language ("설날").
  final String name;
}
