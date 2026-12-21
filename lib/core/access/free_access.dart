/// The free route to paid features that the Quran Muaalem License (QML 1.0,
/// section 2.3(b)) requires of any app that charges and uses the tajweed
/// model:
///
/// * people in economies the World Bank classes as Low income or
///   Lower-middle income get it automatically, with nothing to ask for, and
/// * anyone, anywhere, who can't afford the fee can say so in the app and get
///   it, with no proof asked.
///
/// Both must be visible before any payment is asked for.
library;

/// ISO 3166-1 alpha-2 codes of Low income and Lower-middle income economies,
/// World Bank classification for fiscal year 2026 (in effect from 1 July
/// 2025). The licence follows the list in effect on the day of use, so check
/// https://datahelpdesk.worldbank.org each July and update this list.
const worldBankLowAndLowerMiddleIncome = <String>{
  // Low income
  'AF', 'BF', 'BI', 'CD', 'CF', 'ER', 'ET', 'GM', 'GW', 'KP', 'LR', 'MG', 'ML',
  'MW', 'MZ', 'NE', 'RW', 'SD', 'SL', 'SO', 'SS', 'SY', 'TD', 'TG', 'UG', 'YE',
  // Lower-middle income
  'AO', 'BD', 'BJ', 'BO', 'BT', 'CG', 'CI', 'CM', 'DJ', 'EG', 'FM', 'GH', 'GN',
  'HN', 'HT', 'IN', 'JO', 'KE', 'KG', 'KH', 'KI', 'KM', 'LA', 'LB', 'LK', 'LS',
  'MA', 'MM', 'MN', 'MR', 'NA', 'NG', 'NI', 'NP', 'PG', 'PH', 'PK', 'PS', 'SB',
  'SN', 'ST', 'SZ', 'TJ', 'TL', 'TN', 'TZ', 'UZ', 'VN', 'VU', 'WS', 'ZM', 'ZW',
};

/// The region part of a locale name such as `ml_IN`, `en-IN` or
/// `ar_AE.UTF-8`, upper-cased; null when there is none.
String? regionOf(String localeName) {
  final base = localeName.split('.').first.split('@').first;
  final parts = base.split(RegExp('[-_]'));
  for (final part in parts.skip(1)) {
    if (RegExp(r'^[A-Za-z]{2}$').hasMatch(part)) return part.toUpperCase();
  }
  return null;
}

enum FreeAccessReason { none, region, declared }

/// Why someone gets paid features free, if they do. [declared] is the
/// person's own statement that they can't afford it.
FreeAccessReason freeAccessFor({required String? region, required bool declared}) {
  if (region != null && worldBankLowAndLowerMiddleIncome.contains(region)) {
    return FreeAccessReason.region;
  }
  return declared ? FreeAccessReason.declared : FreeAccessReason.none;
}
