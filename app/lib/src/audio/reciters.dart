/// A reciter whose ayah-by-ayah recitation the app plays.
///
/// Nothing is hosted by Muslimn: audio streams from, or is downloaded straight from, EveryAyah
/// (everyayah.com) onto the person's own device, and the reciter and source are credited in the
/// player. See docs/audio.md.
class Reciter {
  const Reciter({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.folder,
    this.riwaya = Riwaya.hafs,
    this.style = 'murattal',
  });

  /// Stable id kept in settings.
  final String id;
  final String nameEn;
  final String nameAr;

  /// The folder under `https://everyayah.com/data/`.
  final String folder;
  final Riwaya riwaya;

  /// `murattal` (steady), `mujawwad` (melodic) or `muallim` (teaching).
  final String style;

  /// The mp3 of ayah [number] of [surah], one file per ayah: `001001.mp3`.
  Uri url(int surah, int number) => Uri.https(
    'everyayah.com',
    '/data/$folder/${_pad(surah)}${_pad(number)}.mp3',
  );

  static String _pad(int n) => n.toString().padLeft(3, '0');
}

enum Riwaya { hafs, warsh }

/// The credit shown wherever audio plays.
const audioSourceCredit = 'EveryAyah.com';

/// The bundled catalog: the reciters people ask for most, plus the Warsh recitations EveryAyah
/// carries. Order is the picker's order.
const reciters = <Reciter>[
  Reciter(id: 'alafasy', nameEn: 'Mishary Alafasy', nameAr: 'مشاري العفاسي', folder: 'Alafasy_128kbps'),
  Reciter(id: 'husary', nameEn: 'Mahmoud Al-Husary', nameAr: 'محمود خليل الحصري', folder: 'Husary_128kbps'),
  Reciter(id: 'husary-mujawwad', nameEn: 'Al-Husary (Mujawwad)', nameAr: 'الحصري (مجوّد)', folder: 'Husary_128kbps_Mujawwad', style: 'mujawwad'),
  Reciter(id: 'husary-muallim', nameEn: 'Al-Husary (Muallim)', nameAr: 'الحصري (معلّم)', folder: 'Husary_Muallim_128kbps', style: 'muallim'),
  Reciter(id: 'abdulbasit', nameEn: 'Abdul Basit (Murattal)', nameAr: 'عبد الباسط عبد الصمد (مرتّل)', folder: 'Abdul_Basit_Murattal_192kbps'),
  Reciter(id: 'abdulbasit-mujawwad', nameEn: 'Abdul Basit (Mujawwad)', nameAr: 'عبد الباسط عبد الصمد (مجوّد)', folder: 'Abdul_Basit_Mujawwad_128kbps', style: 'mujawwad'),
  Reciter(id: 'sudais', nameEn: 'Abdurrahman As-Sudais', nameAr: 'عبد الرحمن السديس', folder: 'Abdurrahmaan_As-Sudais_192kbps'),
  Reciter(id: 'shuraym', nameEn: 'Saud Ash-Shuraym', nameAr: 'سعود الشريم', folder: 'Saood_ash-Shuraym_128kbps'),
  Reciter(id: 'maher', nameEn: 'Maher Al-Muaiqly', nameAr: 'ماهر المعيقلي', folder: 'MaherAlMuaiqly128kbps'),
  Reciter(id: 'hudhaify', nameEn: 'Ali Al-Hudhaify', nameAr: 'علي الحذيفي', folder: 'Hudhaify_128kbps'),
  Reciter(id: 'rifai', nameEn: 'Hani Ar-Rifai', nameAr: 'هاني الرفاعي', folder: 'Hani_Rifai_192kbps'),
  Reciter(id: 'dussary', nameEn: 'Yasser Ad-Dussary', nameAr: 'ياسر الدوسري', folder: 'Yasser_Ad-Dussary_128kbps'),
  Reciter(id: 'basfar', nameEn: 'Abdullah Basfar', nameAr: 'عبد الله بصفر', folder: 'Abdullah_Basfar_192kbps'),
  Reciter(id: 'qasim', nameEn: 'Muhsin Al-Qasim', nameAr: 'محسن القاسم', folder: 'Muhsin_Al_Qasim_192kbps'),
  Reciter(id: 'bukhatir', nameEn: 'Salah Bukhatir', nameAr: 'صلاح بو خاطر', folder: 'Salaah_AbdulRahman_Bukhatir_128kbps'),
  Reciter(id: 'warsh-dosary', nameEn: 'Ibrahim Al-Dosary (Warsh)', nameAr: 'إبراهيم الدوسري (ورش)', folder: 'warsh/warsh_ibrahim_aldosary_128kbps', riwaya: Riwaya.warsh),
  Reciter(id: 'warsh-jazaery', nameEn: 'Yassin Al-Jazaery (Warsh)', nameAr: 'ياسين الجزائري (ورش)', folder: 'warsh/warsh_yassin_al_jazaery_64kbps', riwaya: Riwaya.warsh),
  Reciter(id: 'warsh-abdulbasit', nameEn: 'Abdul Basit (Warsh)', nameAr: 'عبد الباسط (ورش)', folder: 'warsh/warsh_Abdul_Basit_128kbps', riwaya: Riwaya.warsh),
];

/// The reciter with [id], or the first one.
Reciter reciterById(String? id) =>
    reciters.firstWhere((r) => r.id == id, orElse: () => reciters.first);
