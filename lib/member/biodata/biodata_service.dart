import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/api_config.dart';
import '../../services/member_api.dart';
import '../../services/storage_service.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';

/// The three looks of the biodata PDF.
enum BiodataTemplate {
  classic('Classic'),
  elegant('Elegant'),
  simple('Simple');

  final String label;
  const BiodataTemplate(this.label);
}

/// A made PDF: its bytes and the name it is saved and shared under.
class Biodata {
  final Uint8List bytes;
  final String fileName;
  const Biodata(this.bytes, this.fileName);
}

/// Makes the member's own biodata as a PDF, in the app, from the profile they filled in.
class BiodataService {
  BiodataService._();
  static final BiodataService instance = BiodataService._();

  static const _templateKey = 'biodata_template';

  // ---------- The chosen template, kept on the phone ----------

  Future<BiodataTemplate> savedTemplate() async {
    String? name;
    try {
      name = (await SharedPreferences.getInstance()).getString(_templateKey);
    } catch (_) {
      // Classic when the phone's settings cannot be read
    }
    return BiodataTemplate.values.firstWhere((t) => t.name == name, orElse: () => BiodataTemplate.classic);
  }

  Future<void> saveTemplate(BiodataTemplate template) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_templateKey, template.name);
    } catch (_) {
      // Only a preference: the PDF is still made with the chosen template
    }
  }

  // ---------- Profile ----------

  /// The member's own profile with labels, as the profile page shows it.
  Future<Map<String, dynamic>> loadProfile(String memberId) =>
      MemberApi.instance.profileDetail(memberId, preview: true);

  /// "<First>_<Last>_<ProfileID>.pdf"
  String fileName(Map<String, dynamic> profile) {
    final misc = _section(profile, 'miscellaneous');
    final name = _str(_section(profile, 'contact')['name']) ?? _str(misc['displayName']) ?? 'Biodata';
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final first = parts.isEmpty ? 'Biodata' : parts.first;
    final last = parts.length > 1 ? parts.last : '';
    final id = _profileId(profile);
    final clean = [first, last, id].where((p) => p.isNotEmpty).map((p) => p.replaceAll(RegExp(r'[^A-Za-z0-9\-]'), ''));
    return '${clean.where((p) => p.isNotEmpty).join('_')}.pdf';
  }

  /// The main photo, or null when there is none.
  ({String clientId, String imageId})? mainPhoto(Map<String, dynamic> profile) {
    final misc = _section(profile, 'miscellaneous');
    final pics = (misc['profilePic'] as List?)?.whereType<Map>().toList() ?? const [];
    if (pics.isEmpty) return null;
    final main = pics.firstWhere((p) => p['primary'] == true, orElse: () => pics.first);
    final clientId = _str(misc['clientID']);
    final imageId = _str(main['id']);
    if (clientId == null || imageId == null) return null;
    return (clientId: clientId, imageId: imageId);
  }

  // ---------- Making the PDF ----------

  /// [photo] is fetched from the server when not given.
  Future<Biodata> build(Map<String, dynamic> profile, BiodataTemplate template, {Uint8List? photo}) async {
    final fonts = await _Fonts.load();
    photo ??= await _photoBytes(profile);
    try {
      return Biodata(await _make(profile, template, fonts, photo), fileName(profile));
    } catch (_) {
      // A picture the PDF library cannot read: the biodata is made without it.
      if (photo == null) rethrow;
      return Biodata(await _make(profile, template, fonts, null), fileName(profile));
    }
  }

  Future<Uint8List> _make(Map<String, dynamic> profile, BiodataTemplate template, _Fonts fonts, Uint8List? photo) {
    final doc = pw.Document(title: 'Biodata', author: 'Abhyasi Matrimony', creator: 'Abhyasi Matrimony');
    final sections = _sections(profile);
    final name =
        _str(_section(profile, 'contact')['name']) ?? _str(_section(profile, 'miscellaneous')['displayName']) ?? '';
    final look = _Look.of(template, fonts);

    doc.addPage(pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 40),
        theme: pw.ThemeData.withFont(base: look.body, bold: look.bodyBold),
        buildBackground: (context) => look.background(context),
      ),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Made with Abhyasi Matrimony  ·  ${context.pageNumber}/${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8, color: look.muted)),
      ),
      build: (context) => [
        look.header(name, _profileId(profile), photo),
        pw.SizedBox(height: 14),
        for (final s in sections) ...look.section(s),
      ],
    ));
    return doc.save();
  }

  /// Saves the PDF in the app's documents folder.
  Future<File> save(Biodata biodata) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${biodata.fileName}');
    await file.writeAsBytes(biodata.bytes, flush: true);
    return file;
  }

  /// Saves the PDF and opens the phone's share sheet.
  Future<void> share(Biodata biodata) async {
    final file = await save(biodata);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf', name: biodata.fileName)],
      subject: 'My biodata',
      text: 'My biodata from Abhyasi Matrimony',
    ));
  }

  /// The last PDF saved on this phone, if there is one.
  Future<File?> savedFile(String fileName) async {
    final file = File('${(await getApplicationDocumentsDirectory()).path}/$fileName');
    return await file.exists() ? file : null;
  }

  Future<Uint8List?> _photoBytes(Map<String, dynamic> profile) async {
    final photo = mainPhoto(profile);
    if (photo == null) return null;
    try {
      final token = await StorageService().getToken();
      final response = await http.get(
        Uri.parse(ApiConfig.buildImageUrl(photo.clientId, photo.imageId, width: 480)),
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) return null;
      return response.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  // ---------- What goes in ----------

  List<_Section> _sections(Map<String, dynamic> p) {
    final basic = _section(p, 'basic');
    final critical = _section(p, 'critical');
    final about = _section(p, 'about');
    final edu = _section(p, 'education');
    final career = _section(p, 'career');
    final family = _section(p, 'family');
    final contact = _section(p, 'contact');
    final kundali = _section(p, 'kundali');
    final misc = _section(p, 'miscellaneous');

    final dob = _str(critical['dob']);
    final age = _age(dob);
    final place =
        _join([basic['city'] ?? misc['city'], basic['state'] ?? misc['state'], basic['country'] ?? misc['country']]);

    final sections = [
      _Section('Personal Details', [
        ('Date of Birth', dob == null ? null : (age == null ? dob : '$dob ($age years)')),
        ('Height', basic['height']),
        ('Marital Status', critical['maritalStatus']),
        ('Religion', basic['religion'] ?? misc['religion']),
        ('Caste', basic['cast']),
        ('Mother Tongue', basic['motherTongue'] ?? misc['motherTongue']),
        ('Lives in', place),
        ('Residential Status', basic['residentialStatus'] ?? misc['residentialStatus']),
        ('Body Type', about['bodyType']),
        ('Profile Managed by', about['managedBy']),
      ]),
      _Section('Education & Career', [
        ('Highest Qualification', edu['qualification']),
        ('Other Degree', edu['otherUGDegree']),
        ('School', edu['school']),
        ('About Education', edu['aboutEducation']),
        ('Employed in', career['employed_in']),
        ('Occupation', career['occupation']),
        ('Organisation', career['organisationName']),
        ('Annual Income', career['income']),
        ('Settling Abroad', career['interestedInSettlingAbroad']),
        ('About Career', career['aboutMyCareer']),
      ]),
      _Section('Family Details', [
        ("Father's Occupation", family['fatherOccupation']),
        ("Mother's Occupation", family['motherOccupation']),
        ('Brothers', _siblings(family['brothers'], family['marriedBrothers'])),
        ('Sisters', _siblings(family['sisters'], family['marriedSisters'])),
        ('Family Type', family['familyType']),
        ('Family Status', family['familyStatus']),
        ('Family Values', family['familyValues']),
        ('Family Income', family['familyIncome']),
        ('Family Based out of', family['familyBasedOutOf']),
        ('Gothra', family['gothra']),
        ('Living with Parents', family['livingWithParents']),
        ('About Family', family['aboutMyFamily']),
      ]),
      _Section('Horoscope', [
        ('Date of Birth', dob),
        ('Time of Birth', kundali['tob']),
        ('Place of Birth', _join([kundali['city'], kundali['state'], kundali['country']])),
        ('Manglik', kundali['manglik']),
        ('Rashi', kundali['rashi']),
        ('Nakshatra', kundali['nakshatra']),
        ('Horoscope', kundali['horoscope']),
      ]),
      _Section('Contact Details', [
        ('Mobile', contact['phoneNumber']),
        ('Email', contact['email']),
      ]),
      _Section('About Me', [('', about['description'])], paragraph: true),
    ];
    return sections.where((s) => s.rows.isNotEmpty).toList();
  }

  String _profileId(Map<String, dynamic> p) {
    final hearts = _str(_section(p, 'miscellaneous')['heartsId']);
    return hearts == null ? '' : 'ABH-$hearts';
  }

  static Map<String, dynamic> _section(Map<String, dynamic> p, String key) =>
      (p[key] as Map?)?.cast<String, dynamic>() ?? const {};

  static int? _age(String? dob) {
    final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(dob ?? '');
    if (m == null) return null;
    final born = DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
    final now = DateTime.now();
    var age = now.year - born.year;
    if (now.month < born.month || (now.month == born.month && now.day < born.day)) age--;
    return age > 0 && age < 120 ? age : null;
  }

  static String? _siblings(dynamic count, dynamic married) {
    final n = _str(count);
    if (n == null) return null;
    final m = _str(married);
    if (n == '0') return 'None';
    if (m == null || m == '0') return n;
    return '$n ($m married)';
  }

  static String? _join(List<dynamic> parts) {
    final list = parts.map(_str).whereType<String>().toList();
    return list.isEmpty ? null : list.toSet().join(', ');
  }
}

/// A value as text, or null when it is empty or not filled in.
String? _str(dynamic v) {
  if (v == null) return null;
  if (v is List) return _str(v.map(_str).whereType<String>().join(', '));
  final s = v.toString().trim();
  const empty = {'', 'na', 'n/a', 'null', '-', 'not specified', 'not filled in', 'select'};
  if (empty.contains(s.toLowerCase())) return null;
  // Show money with the rupee sign
  return s.replaceAllMapped(RegExp(r'\bRs\.?\s*'), (_) => '₹ ');
}

class _Section {
  final String title;
  final List<(String, String)> rows;
  final bool paragraph;

  _Section(this.title, List<(String, dynamic)> raw, {this.paragraph = false})
      : rows = [
          for (final (label, value) in raw)
            if (_str(value) case final String text) (label, text),
        ];
}

class _Fonts {
  final pw.Font sans;
  final pw.Font sansBold;
  final pw.Font serif;
  final pw.Font serifBold;
  _Fonts(this.sans, this.sansBold, this.serif, this.serifBold);

  static _Fonts? _cached;

  static Future<_Fonts> load() async {
    Future<pw.Font> font(String name) async => pw.Font.ttf(await rootBundle.load('assets/fonts/pdf/$name.ttf'));
    return _cached ??= _Fonts(
      await font('NotoSans-Regular'),
      await font('NotoSans-Bold'),
      await font('NotoSerif-Regular'),
      await font('NotoSerif-Bold'),
    );
  }
}

PdfColor _pdf(int argb) => PdfColor.fromInt(argb);

/// The colours, fonts and pieces of one template.
class _Look {
  final BiodataTemplate template;
  final _Fonts f;
  final PdfColor accent;
  final PdfColor ink;
  final PdfColor muted;
  final PdfColor line;
  final pw.Font body;
  final pw.Font bodyBold;
  final pw.Font titleFont;

  _Look._(this.template, this.f,
      {required this.accent,
      required this.ink,
      required this.muted,
      required this.line,
      required this.body,
      required this.bodyBold,
      required this.titleFont});

  static final _brand = _pdf(AppColors.primary.toARGB32());
  static final _gold = _pdf(Js.gold.toARGB32());
  static final _goldDeep = PdfColor.fromHex('#8A6414');
  static final _cream = PdfColor.fromHex('#FFF8E8');

  factory _Look.of(BiodataTemplate t, _Fonts f) => switch (t) {
        BiodataTemplate.classic => _Look._(t, f,
            accent: _goldDeep,
            ink: PdfColor.fromHex('#3B2A12'),
            muted: PdfColor.fromHex('#7A6A50'),
            line: _gold,
            body: f.serif,
            bodyBold: f.serifBold,
            titleFont: f.serifBold),
        BiodataTemplate.elegant => _Look._(t, f,
            accent: _brand,
            ink: _pdf(Js.ink.toARGB32()),
            muted: _pdf(Js.muted.toARGB32()),
            line: _pdf(Js.line.toARGB32()),
            body: f.sans,
            bodyBold: f.sansBold,
            titleFont: f.serifBold),
        BiodataTemplate.simple => _Look._(t, f,
            accent: PdfColors.black,
            ink: PdfColors.black,
            muted: PdfColors.grey700,
            line: PdfColors.grey500,
            body: f.sans,
            bodyBold: f.sansBold,
            titleFont: f.sansBold),
      };

  static const _bandHeight = 150.0;

  pw.Widget background(pw.Context context) {
    final size = context.page.pageFormat;
    switch (template) {
      case BiodataTemplate.classic:
        return pw.FullPage(
          ignoreMargins: true,
          child: pw.Container(
            color: _cream,
            padding: const pw.EdgeInsets.all(14),
            child: pw.Container(
              decoration: pw.BoxDecoration(border: pw.Border.all(color: _gold, width: 2.4)),
              padding: const pw.EdgeInsets.all(4),
              child: pw.Container(decoration: pw.BoxDecoration(border: pw.Border.all(color: _gold, width: 0.8))),
            ),
          ),
        );
      case BiodataTemplate.elegant:
        if (context.pageNumber != 1) return pw.SizedBox();
        return pw.FullPage(
          ignoreMargins: true,
          child: pw.Align(
            alignment: pw.Alignment.topCenter,
            child: pw.Container(width: size.width, height: _bandHeight, color: accent),
          ),
        );
      case BiodataTemplate.simple:
        return pw.SizedBox();
    }
  }

  pw.Widget header(String name, String profileId, Uint8List? photo) {
    final onBand = template == BiodataTemplate.elegant;
    final nameStyle = pw.TextStyle(font: titleFont, fontSize: 24, color: onBand ? PdfColors.white : ink);
    final idStyle = pw.TextStyle(font: body, fontSize: 10.5, color: onBand ? PdfColors.white : muted);

    pw.Widget? picture;
    if (photo != null) {
      final image = pw.Image(pw.MemoryImage(photo), fit: pw.BoxFit.cover);
      picture = switch (template) {
        BiodataTemplate.elegant => pw.Container(
            width: 104,
            height: 104,
            decoration:
                pw.BoxDecoration(shape: pw.BoxShape.circle, border: pw.Border.all(color: PdfColors.white, width: 3)),
            child: pw.ClipOval(child: image),
          ),
        BiodataTemplate.classic => pw.Container(
            width: 104,
            height: 128,
            padding: const pw.EdgeInsets.all(3),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: _gold, width: 1.4)),
            child: image,
          ),
        BiodataTemplate.simple => pw.Container(
            width: 96,
            height: 118,
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey600, width: 0.8)),
            child: image,
          ),
      };
    }

    final title = pw.Column(
      crossAxisAlignment:
          template == BiodataTemplate.classic ? pw.CrossAxisAlignment.center : pw.CrossAxisAlignment.start,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(template == BiodataTemplate.classic ? 'BIODATA' : 'Biodata',
            style: pw.TextStyle(
                font: bodyBold, fontSize: 10, letterSpacing: 2.4, color: onBand ? PdfColors.white : accent)),
        pw.SizedBox(height: 6),
        pw.Text(name, style: nameStyle),
        if (profileId.isNotEmpty) ...[pw.SizedBox(height: 4), pw.Text('Profile ID: $profileId', style: idStyle)],
      ],
    );

    if (template == BiodataTemplate.classic) {
      return pw.Column(children: [
        if (picture != null) ...[picture, pw.SizedBox(height: 10)],
        title,
        pw.SizedBox(height: 10),
        _ornament(),
      ]);
    }
    return pw.Container(
      height: onBand ? _bandHeight - 36 : null,
      padding: onBand ? null : const pw.EdgeInsets.only(bottom: 12),
      decoration: onBand ? null : pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: ink, width: 1.2))),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [pw.Expanded(child: title), if (picture != null) picture],
      ),
    );
  }

  pw.Widget _ornament() => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
        pw.Container(width: 70, height: 0.8, color: _gold),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8),
          child: pw.Transform.rotateBox(angle: 0.785, child: pw.Container(width: 6, height: 6, color: _gold)),
        ),
        pw.Container(width: 70, height: 0.8, color: _gold),
      ]);

  List<pw.Widget> section(_Section s) {
    final titleStyle = pw.TextStyle(font: titleFont, fontSize: 13.5, color: accent);
    final heading = switch (template) {
      BiodataTemplate.classic => pw.Column(children: [
          pw.Text(s.title, style: titleStyle),
          pw.SizedBox(height: 3),
          pw.Container(width: 40, height: 1, color: _gold),
        ]),
      BiodataTemplate.elegant => pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.only(bottom: 4),
          decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: accent, width: 1))),
          child: pw.Text(s.title.toUpperCase(), style: titleStyle.copyWith(fontSize: 11.5, letterSpacing: 1.2)),
        ),
      BiodataTemplate.simple => pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 6),
          color: PdfColors.grey200,
          child: pw.Text(s.title, style: titleStyle.copyWith(fontSize: 12)),
        ),
    };
    final labelStyle = pw.TextStyle(font: body, fontSize: 10.5, color: muted);
    final valueStyle = pw.TextStyle(font: bodyBold, fontSize: 10.5, color: ink);

    return [
      pw.SizedBox(height: 14),
      heading,
      pw.SizedBox(height: 8),
      if (s.paragraph)
        pw.Text(s.rows.first.$2, style: pw.TextStyle(font: body, fontSize: 10.5, color: ink, lineSpacing: 2))
      else
        for (final (label, value) in s.rows)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(width: 150, child: pw.Text(label, style: labelStyle)),
              pw.Text(':  ', style: labelStyle),
              pw.Expanded(child: pw.Text(value, style: valueStyle)),
            ]),
          ),
    ];
  }
}
