import 'quran_types.dart';

/// First mushaf page of every surah.
const Map<int, int> SURAH_PAGE_MAP = {
  1: 1, 2: 2, 3: 22, 4: 77, 5: 106, 6: 128, 7: 151, 8: 177, 9: 187,
  10: 208, 11: 221, 12: 235, 13: 250, 14: 255, 15: 262, 16: 267, 17: 282,
  18: 293, 19: 305, 20: 312, 21: 322, 22: 332, 23: 342, 24: 350, 25: 359,
  26: 367, 27: 377, 28: 385, 29: 394, 30: 404, 31: 411, 32: 415, 33: 418,
  34: 428, 35: 434, 36: 440, 37: 446, 38: 453, 39: 458, 40: 467, 41: 477,
  42: 483, 43: 489, 44: 496, 45: 499, 46: 502, 47: 507, 48: 511, 49: 515,
  50: 518, 51: 522, 52: 526, 53: 528, 54: 531, 55: 531, 56: 534, 57: 537,
  58: 540, 59: 543, 60: 545, 61: 548, 62: 549, 63: 551, 64: 552, 65: 554,
  66: 555, 67: 557, 68: 559, 69: 562, 70: 564, 71: 567, 72: 569, 73: 571,
  74: 573, 75: 577, 76: 578, 77: 580, 78: 582, 79: 584, 80: 585, 81: 587,
  82: 588, 83: 589, 84: 591, 85: 592, 86: 593, 87: 594, 88: 594, 89: 595,
  90: 596, 91: 597, 92: 597, 93: 598, 94: 598, 95: 599, 96: 599, 97: 600,
  98: 600, 99: 600, 100: 600, 101: 601, 102: 601, 103: 601, 104: 601,
  105: 601, 106: 602, 107: 602, 108: 602, 109: 603, 110: 603, 111: 603,
  112: 604, 113: 604, 114: 604,
};

/// The surah a page opens with (the last one that starts on or before it).
int surahForPage(int page) {
  var surah = 1;
  for (final entry in SURAH_PAGE_MAP.entries) {
    if (entry.value > page) break;
    surah = entry.key;
    // Several short surahs share a page; name the first of them.
    if (entry.value == page) break;
  }
  return surah;
}

int juzForPage(int page) =>
    JUZ_DATA.lastWhere((j) => page >= j.startPage, orElse: () => JUZ_DATA.first).number;
