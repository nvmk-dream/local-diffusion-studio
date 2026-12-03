import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class PromptChip {
  final String label;
  final String tag;

  const PromptChip(this.label, this.tag);

  Map<String, dynamic> toJson() => {'label': label, 'tag': tag};

  factory PromptChip.fromJson(Map<String, dynamic> json) {
    return PromptChip(
      json['label']?.toString() ?? '',
      json['tag']?.toString() ?? '',
    );
  }
}

class PortraitPreset {
  final String id;
  final String titleTa;
  final String subtitleEn;
  final String prompt;
  final String negativePrompt;
  final int width;
  final int height;
  final String badge;

  const PortraitPreset({
    required this.id,
    required this.titleTa,
    required this.subtitleEn,
    required this.prompt,
    required this.negativePrompt,
    required this.width,
    required this.height,
    required this.badge,
  });
}

class StudioPresets {
  static const List<PromptChip> shotSizes = [
    PromptChip('Extreme Close-Up', 'extreme close-up shot'),
    PromptChip('Close-Up', 'close-up shot'),
    PromptChip('Medium Close-Up', 'medium close-up shot'),
    PromptChip('Medium Shot', 'medium shot, waist up'),
    PromptChip('Medium Wide Shot', 'medium wide shot, knees up, three-quarter body'),
    PromptChip('Wide Shot', 'wide shot, full body from head to toe, distant framing'),
    PromptChip('Extreme Wide', 'extreme wide shot, full figure in wide environment, head to feet visible, distant camera'),
  ];

  static List<String> get shotSizeTags => shotSizes.map((e) => e.tag).toList();

  static const List<PromptChip> cameraAngles = [
    PromptChip('Eye-Level', 'eye-level shot'),
    PromptChip('Low Angle', 'low angle shot, camera looking up'),
    PromptChip('High Angle', 'high angle shot, camera looking down'),
    PromptChip('Three-Quarter', 'three-quarter view'),
    PromptChip('Side Profile', 'side profile view'),
    PromptChip('Over-Shoulder', 'over-the-shoulder shot'),
    PromptChip('35mm Street', 'shot on 35mm lens, environmental framing'),
    PromptChip('24mm Wide', 'shot on 24mm wide-angle lens'),
    PromptChip('50mm DSLR', 'shot on 50mm DSLR f/2.0, natural depth of field'),
  ];

  static const Map<String, List<PromptChip>> quickCategories = {
    'உடல்வாகு': [
      PromptChip('பூசினாற்போல', 'plump'),
      PromptChip('சிறிய உடல்வாகு', 'petite'),
      PromptChip('மெலிந்த உடல்வாகு', 'lean'),
      PromptChip('சராசரி உடல்வாகு', 'average body'),
      PromptChip('வளைவு நெளிவான', 'curvy'),
      PromptChip('கொழுகொழுப்பான', 'chubby'),
      PromptChip('சதைப்பற்றான', 'heavy-set'),
      PromptChip('எடுப்பான உடல்வாகு', 'full-figured'),
    ],
    'இடுப்பு & தோற்றம்': [
      PromptChip('தட்டையான வயிறு', 'flat belly'),
      PromptChip('மெலிந்த இடுப்பு', 'slimmer waist'),
      PromptChip('அகன்ற இடுப்பு', 'wide hips'),
      PromptChip('தடகள உடலமைப்பு', 'athletic build'),
    ],
    'நிலை & முழு உடல்': [
      PromptChip('தலை முதல் கால் வரை', 'head to foot'),
      PromptChip('முழு உடல்', 'full body portrait'),
      PromptChip('நிற்கும் நிலை', 'standing pose'),
      PromptChip('உட்கார்ந்த நிலை', 'sitting pose'),
      PromptChip('தூங்கும் நிலை', 'sleeping pose'),
      PromptChip('வெறும் பாதம்', 'bare feet'),
    ],
    'Lighting & Style': [
      PromptChip('இயற்கை தோல்', 'photorealistic skin, subtle skin pores'),
      PromptChip('இயற்கை வெளிச்சம்', 'natural lighting'),
      PromptChip('Golden Hour', 'warm golden hour sunlight, natural rim light'),
      PromptChip('South Indian Glam', 'photorealistic South Indian woman, silk saree'),
      PromptChip('DSLR 35mm', 'shot on 35mm DSLR, authentic photography'),
      PromptChip('Ultra Sharp RAW', 'RAW photo, ultra detailed textures, realistic hair strands'),
    ],
  };

  static const List<PromptChip> defaultNegativeChips = [
    PromptChip('No Blur', 'blurry, out of focus'),
    PromptChip('Fix Hands', 'deformed hands, extra fingers'),
    PromptChip('Natural Skin', 'plastic skin, airbrushed'),
    PromptChip('Clean Proportions', 'bad anatomy, distorted body'),
    PromptChip('No Watermark', 'watermark, text'),
    PromptChip('No Cropped Feet', 'cut off feet, cropped legs'),
  ];

  static const List<PortraitPreset> indianPortraitPresets = [
    PortraitPreset(
      id: 'indian_bedroom_calm',
      titleTa: 'இயற்கை படுக்கையறை',
      subtitleEn: 'Calm Natural Morning Light',
      prompt:
          'medium close-up shot, eye-level shot, realistic 26 year old South Indian woman resting peacefully on soft cotton bedding, warm morning window light, photorealistic skin, subtle skin pores, loose dark wavy hair, natural candid expression, shot on 50mm DSLR f/2.0, RAW photo',
      negativePrompt: 'plastic skin, blurry, deformed hands, bad anatomy, watermark',
      width: 512,
      height: 768,
      badge: 'Realism',
    ),
    PortraitPreset(
      id: 'south_indian_silk_saree',
      titleTa: 'பட்டுப் புடவை அழகு',
      subtitleEn: 'South Indian Silk Saree Golden Hour',
      prompt:
          'medium wide shot, eye-level shot, photorealistic South Indian woman wearing traditional Kanjeevaram silk saree with subtle gold zari border and jasmine flowers in hair, warm golden hour courtyard sunlight, photorealistic skin, subtle skin pores, natural smile, shot on 35mm DSLR, RAW photo',
      negativePrompt: 'plastic skin, blurry, deformed hands, bad anatomy, watermark',
      width: 512,
      height: 768,
      badge: 'Cultural',
    ),
    PortraitPreset(
      id: 'morning_window_coffee',
      titleTa: 'காலை ஜன்னல் வெளிச்சம்',
      subtitleEn: 'Window Light 50mm Portrait',
      prompt:
          'medium shot, waist up, three-quarter view, realistic Indian woman sitting near wooden balcony window with soft morning rim light, casual linen kurta, candid serene look, authentic skin texture, detailed eyes, shot on 50mm DSLR f/2.0, natural depth of field',
      negativePrompt: 'plastic skin, blurry, deformed hands, bad anatomy, watermark',
      width: 512,
      height: 768,
      badge: '50mm f/2.0',
    ),
    PortraitPreset(
      id: 'candid_street_35mm',
      titleTa: 'தெரு 35mm போர்ட்ரெய்ட்',
      subtitleEn: 'Candid Street 35mm Full Framing',
      prompt:
          'wide shot, full body from head to toe, distant framing, realistic Indian woman walking gracefully on a sunlit heritage street, casual cotton dress, natural motion, crisp urban background, shot on 35mm lens, environmental framing, authentic photography, RAW photo',
      negativePrompt: 'close-up, cut off feet, blurry, deformed hands, bad anatomy',
      width: 512,
      height: 768,
      badge: 'Wide Guard',
    ),
  ];

  static bool hasWideFraming(String prompt) {
    final lower = prompt.toLowerCase();
    const wideTokens = [
      'medium wide shot',
      'wide shot',
      'extreme wide shot',
      'full body',
      'head to foot',
      'head to toe',
      'head to feet',
      'distant framing',
      'distant camera',
    ];
    return wideTokens.any(lower.contains);
  }

  static List<String> splitTags(String text) {
    return text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static bool isChipActive(String text, String tag) {
    final targetParts = splitTags(tag);
    if (targetParts.isEmpty) return false;
    final activeSet = splitTags(text).map((e) => e.toLowerCase()).toSet();
    return targetParts.every((t) => activeSet.contains(t.toLowerCase()));
  }

  static String toggleTag(String existing, String tag) {
    final targetParts = splitTags(tag);
    if (targetParts.isEmpty) return existing;
    final parts = splitTags(existing);
    final activeSet = parts.map((e) => e.toLowerCase()).toSet();
    final allPresent = targetParts.every((t) => activeSet.contains(t.toLowerCase()));

    if (allPresent) {
      final removeSet = targetParts.map((e) => e.toLowerCase()).toSet();
      parts.removeWhere((p) => removeSet.contains(p.toLowerCase()));
    } else {
      for (final tp in targetParts) {
        if (!parts.any((p) => p.toLowerCase() == tp.toLowerCase())) {
          parts.add(tp);
        }
      }
    }
    return parts.join(', ');
  }

  static String toggleExclusiveGroupTag(
    String existing,
    List<String> groupFullTags,
    String selectedFullTag,
  ) {
    final alreadyActive = isChipActive(existing, selectedFullTag);
    final groupSubTokens = groupFullTags
        .expand(splitTags)
        .map((e) => e.toLowerCase())
        .toSet();
    final parts = splitTags(existing)
        .where((p) => !groupSubTokens.contains(p.toLowerCase()))
        .toList();
    if (!alreadyActive) {
      for (final tp in splitTags(selectedFullTag)) {
        if (!parts.any((p) => p.toLowerCase() == tp.toLowerCase())) {
          parts.add(tp);
        }
      }
    }
    return parts.join(', ');
  }

  static String limitSdxlNegativeTags(String neg, {int maxTags = 6}) {
    final parts = splitTags(neg);
    if (parts.length <= maxTags) return parts.join(', ');
    return parts.take(maxTags).join(', ');
  }

  static String toggleLoraTag(String existing, String loraName,
      {double weight = 0.65}) {
    final cleanName = loraName.trim();
    final pattern = RegExp(
      '<lora:${RegExp.escape(cleanName)}:[^>]+>',
      caseSensitive: false,
    );
    if (pattern.hasMatch(existing)) {
      final stripped = existing
          .replaceAll(pattern, '')
          .replaceAll(RegExp(r'\s*,\s*,+'), ',')
          .trim();
      return stripped.replaceAll(RegExp(r'^,\s*|\s*,$'), '');
    } else {
      final tag = '<lora:$cleanName:${weight.toStringAsFixed(2)}>';
      if (existing.trim().isEmpty) return tag;
      return '${existing.trim()}, $tag';
    }
  }

  static bool hasLoraTag(String prompt, String loraName) {
    final pattern = RegExp(
      '<lora:${RegExp.escape(loraName.trim())}:[^>]+>',
      caseSensitive: false,
    );
    return pattern.hasMatch(prompt);
  }

  static int estimateClipTokens(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return 0;
    final regex = RegExp(r"[A-Za-z0-9']+|[.,!?;:\-()/\[\]<>:]|[^\sA-Za-z0-9']+");
    int total = 0;
    for (final m in regex.allMatches(clean)) {
      final w = m.group(0) ?? '';
      if (w.length == 1) {
        total += 1;
      } else {
        total += w.length <= 7 ? 1 : ((w.length + 4) ~/ 5);
      }
    }
    return total;
  }
}

class StudioPrefsData {
  List<PromptChip> customPromptChips;
  List<PromptChip> customNegativeChips;
  String lastBackend;
  int cpuThreads;
  String? lastModelPath;
  String? lastTaesdPath;
  String? lastVaePath;
  String? lastLoraDirPath;
  List<String> galleryImagePaths;

  StudioPrefsData({
    this.customPromptChips = const [],
    this.customNegativeChips = const [],
    this.lastBackend = 'CPU',
    this.cpuThreads = 4,
    this.lastModelPath,
    this.lastTaesdPath,
    this.lastVaePath,
    this.lastLoraDirPath,
    this.galleryImagePaths = const [],
  });

  Map<String, dynamic> toJson() => {
        'customPromptChips': customPromptChips.map((e) => e.toJson()).toList(),
        'customNegativeChips':
            customNegativeChips.map((e) => e.toJson()).toList(),
        'lastBackend': lastBackend,
        'cpuThreads': cpuThreads,
        'lastModelPath': lastModelPath,
        'lastTaesdPath': lastTaesdPath,
        'lastVaePath': lastVaePath,
        'lastLoraDirPath': lastLoraDirPath,
        'galleryImagePaths': galleryImagePaths,
      };

  factory StudioPrefsData.fromJson(Map<String, dynamic> json) {
    return StudioPrefsData(
      customPromptChips: (json['customPromptChips'] as List<dynamic>? ?? [])
          .map((e) => PromptChip.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      customNegativeChips:
          (json['customNegativeChips'] as List<dynamic>? ?? [])
              .map((e) =>
                  PromptChip.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
      lastBackend: json['lastBackend']?.toString() ?? 'CPU',
      cpuThreads: ((json['cpuThreads'] as num?)?.toInt() ?? 4).clamp(2, 8),
      lastModelPath: json['lastModelPath']?.toString(),
      lastTaesdPath: json['lastTaesdPath']?.toString(),
      lastVaePath: json['lastVaePath']?.toString(),
      lastLoraDirPath: json['lastLoraDirPath']?.toString(),
      galleryImagePaths: (json['galleryImagePaths'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class StudioPrefsStore {
  static Future<File> _prefsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/studio_prefs.json');
  }

  static Future<StudioPrefsData> load() async {
    try {
      final f = await _prefsFile();
      if (!await f.exists()) return StudioPrefsData();
      final raw = await f.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StudioPrefsData.fromJson(decoded);
      }
      if (decoded is Map) {
        return StudioPrefsData.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return StudioPrefsData();
  }

  static Future<void> save(StudioPrefsData data) async {
    try {
      final f = await _prefsFile();
      await f.writeAsString(jsonEncode(data.toJson()));
    } catch (_) {}
  }

  static Future<String> saveGeneratedPreviewFile(List<int> pngBytes) async {
    final dir = await getApplicationDocumentsDirectory();
    final outDir = Directory('${dir.path}/LocalDiffusion/Gallery');
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${outDir.path}/studio_$ts.png');
    await file.writeAsBytes(pngBytes, flush: true);
    return file.path;
  }
}


class StudioCrashTrace {
  static File? _cachedFile;

  static Future<File> _traceFile() async {
    if (_cachedFile != null) return _cachedFile!;
    final dir = await getApplicationDocumentsDirectory();
    _cachedFile = File('${dir.path}/last_crash_trace.txt');
    return _cachedFile!;
  }

  static Future<String?> readPreviousCrash() async {
    try {
      final f = await _traceFile();
      if (!await f.exists()) return null;
      final txt = (await f.readAsString()).trim();
      if (txt.isEmpty || txt.startsWith('CLEAN')) return null;
      return txt;
    } catch (_) {
      return null;
    }
  }

  static Future<void> writePhase(String phase) async {
    try {
      final f = await _traceFile();
      final ts = DateTime.now().toIso8601String();
      await f.writeAsString('$ts | $phase', flush: true);
    } catch (_) {}
  }

  static Future<void> markClean() async {
    try {
      final f = await _traceFile();
      await f.writeAsString('CLEAN', flush: true);
    } catch (_) {}
  }
}
