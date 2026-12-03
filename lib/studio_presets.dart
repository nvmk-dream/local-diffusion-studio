import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class PromptChip {
  final String label;
  final String tag;

  const PromptChip(this.label, this.tag);

  Map<String, dynamic> toJson() => {'label': label, 'tag': tag};

  factory PromptChip.fromJson(Map<String, dynamic> json) => PromptChip(
        json['label']?.toString() ?? '',
        json['tag']?.toString() ?? '',
      );
}

class ExpandedPromptPair {
  final String prompt;
  final String negativePrompt;

  const ExpandedPromptPair({
    required this.prompt,
    required this.negativePrompt,
  });
}

class PortraitPreset {
  final String id;
  final String titleTa;
  final String subtitleEn;
  final String prompt;
  final String negativePrompt;
  final String aspectId;
  final String badge;

  const PortraitPreset({
    required this.id,
    required this.titleTa,
    required this.subtitleEn,
    required this.prompt,
    required this.negativePrompt,
    required this.aspectId,
    required this.badge,
  });
}

class StudioPresets {
  static const List<PromptChip> shotSizes = [
    PromptChip(
      'Close-up',
      'close-up face portrait, shallow depth of field',
    ),
    PromptChip(
      'Medium',
      'medium shot, upper body framed naturally',
    ),
    PromptChip(
      'Wide Full Body',
      'wide shot, full figure in wide environment, head to feet visible, natural proportions',
    ),
  ];

  static List<String> get shotSizeTags => shotSizes.map((e) => e.tag).toList();

  static const List<PromptChip> cameraAngles = [
    PromptChip('Eye-Level', 'eye-level shot'),
    PromptChip('Low Angle', 'low angle shot, camera looking up'),
    PromptChip('High Angle', 'high angle shot, camera looking down'),
    PromptChip('Three-Quarter', 'three-quarter view'),
    PromptChip('Side Profile', 'side profile view'),
    PromptChip('35mm DSLR', 'shot on 35mm DSLR, authentic candid photography'),
    PromptChip('50mm Portrait', 'shot on 50mm f/1.8 lens, natural skin texture, RAW photo'),
  ];

  static const Map<String, List<PromptChip>> quickCategories = {
    'உடை மடிப்பு': [
      PromptChip(
        'புடவை முட்டி வரை சொருகி',
        'full-length cotton saree pulled upward from the ankle hem to knee level and tucked tightly into the waist in thick twisted horizontal bunched folds and gathered cloth rolls at hip and waist, natural diagonal cloth drape tension above knees, bare lower legs below knees, not a cut short skirt',
      ),
      PromptChip(
        'நைட்டி முட்டி வரை சொருகி',
        'full-length cotton nighty gown pulled upward to knee height and tucked tightly into the waist with thick bunched wrinkled fabric folds overhanging the waist, natural sagging cloth tension above knees, bare calves below knees',
      ),
      PromptChip(
        'பாவாடை முட்டி வரை சொருகி',
        'long traditional pavadai skirt hitched up to knee level and bunched into thick pleated folds tucked into waist, natural gathered cloth folds above knees, bare lower legs',
      ),
      PromptChip(
        'Casual / Unpleated இடுப்பு சொருகி',
        'casual unpleated saree wrapped tightly and tucked firmly into waist in thick bunched gathered fabric creases around hips',
      ),
      PromptChip(
        'புடவை நேர்த்தியான மடிப்பு',
        'traditional full floor-length saree draped modestly down to ankles, crisp vertical center pleats, neatly pinned pallu and smooth unbroken hemline',
      ),
      PromptChip(
        'பட்டுப் புடவை',
        'rich Kanjeevaram silk saree with gold zari border, realistic heavy silk sheen and folded pleats',
      ),
      PromptChip(
        'லூஸ் நைட்டி',
        'casual South Indian printed cotton house nighty flowing naturally in soft loose cotton folds',
      ),
    ],
    'உடல்வாகு': [
      PromptChip('பூசினாற்போல', 'plump'),
      PromptChip('குள்ளமான / சிறிய உடல்வாகு', 'petite'),
      PromptChip('இறுக்கமான மெலிந்த உடல்வாகு', 'lean'),
      PromptChip('தசைப்பிடிப்பான உடல்வாகு', 'muscular'),
      PromptChip('சராசரி உடல்வாகு', 'average body'),
      PromptChip('வளைவு நெளிவான உடல்வாகு', 'curvy'),
      PromptChip('கொழுகொழுப்பான உடல்வாகு', 'chubby'),
      PromptChip('சதைப்பற்றான உடல்வாகு', 'heavy-set'),
      PromptChip('பெரிய / பருமனான உடல்வாகு', 'plus-size'),
      PromptChip('எடுப்பான உடல்வாகு', 'full-figured'),
      PromptChip('அகன்ற தோள்பட்டை', 'broad shoulders'),
    ],
    'வயிறு & தொடை': [
      PromptChip('தட்டையான வயிறு', 'flat belly'),
      PromptChip('இடுப்பு மடிப்பு', 'muffin top'),
      PromptChip('அடிவயிற்றுத் தொப்பை', 'lower belly'),
      PromptChip('பருமனான தொடை', 'thick thighs'),
      PromptChip('கனமான தொடை', 'heavy thighs'),
      PromptChip('அகன்ற இடுப்பு', 'wide hips'),
      PromptChip('பெரிய பின்பகுதி', 'big butt'),
      PromptChip('மெலிந்த இடுப்பு', 'slimmer waist'),
      PromptChip('மெலிந்த தொடை', 'slender thighs'),
    ],
    'நிலை & முழு உடல்': [
      PromptChip('தலை முதல் கால் வரை', 'head to foot'),
      PromptChip('முழு உடல்', 'full body portrait'),
      PromptChip('நிற்கும் நிலை', 'standing pose'),
      PromptChip('உட்கார்ந்த நிலை', 'sitting pose'),
      PromptChip('கால் விரித்து உட்கார்ந்து', 'sitting legs apart'),
      PromptChip('மடக்கிய முழங்கால்', 'bent knees'),
      PromptChip('படுக்கையில் படுத்து', 'lying on bed'),
      PromptChip('தூங்கும் நிலை', 'sleeping pose'),
      PromptChip('கால் விரித்த நிலை', 'legs spread wide'),
      PromptChip('திறந்த கால்கள்', 'open legs'),
      PromptChip('மண்டியிட்ட நிலை', 'kneeling pose'),
      PromptChip('வெறும் பாதம்', 'bare feet'),
      PromptChip('நடக்கும் நிலை', 'walking pose, natural stride'),
    ],
    'மார்பகம்': [
      PromptChip('பெரிய மார்பகம்', 'large breasts'),
      PromptChip('மிகப் பெரிய மார்பகம்', 'huge breasts'),
      PromptChip('நடுத்தர மார்பகம்', 'medium breasts'),
      PromptChip('சிறிய மார்பகம்', 'small breasts'),
      PromptChip('உறுதியான மார்பகம்', 'perky breasts'),
      PromptChip('இயற்கை தொங்கும் மார்பகம்', 'natural sagging breasts'),
      PromptChip('கனமான மார்பகம்', 'heavy breasts'),
      PromptChip('உப்பிய காம்பு', 'puffy nipples'),
      PromptChip('விறைத்த காம்பு', 'erect nipples'),
      PromptChip('சிறிய காம்பு', 'small nipples'),
      PromptChip('பெரிய கருவளையம்', 'large areola'),
      PromptChip('கருமையான கருவளையம்', 'dark areola'),
      PromptChip('இளஞ்சிவப்பு காம்பு', 'pink nipples'),
      PromptChip('உள்ளடங்கிய காம்பு', 'inverted nipples'),
    ],
    'NSFW': [
      PromptChip('உடை இல்லாமல்', 'nude'),
      PromptChip('நிர்வாணம்', 'naked'),
      PromptChip('தணிக்கை இல்லை', 'uncensored'),
      PromptChip('இயற்கை தோல்', 'photorealistic skin, subtle skin pores'),
      PromptChip('இயற்கை வெளிச்சம்', 'natural lighting'),
      PromptChip('துல்லிய உடல் அமைப்பு', 'anatomically detailed'),
    ],
    'ஆண்': [
      PromptChip('தசைப்பிடிப்பான ஆண்', 'muscular man'),
      PromptChip('பெரிய ஆணுறுப்பு', 'big cock'),
      PromptChip('தடித்த தண்டு', 'thick shaft'),
      PromptChip('விறைத்த நிலை', 'erect penis'),
      PromptChip('நரம்பு தெரியும்', 'veiny'),
      PromptChip('அகன்ற தோள்பட்டை', 'broad shoulders'),
    ],
    'முடி': [
      PromptChip('இயற்கை அந்தரங்க முடி', 'natural pubic hair'),
      PromptChip('அடர்த்தியான அந்தரங்க முடி', 'thick pubic hair'),
      PromptChip('சீரமைக்கப்பட்ட முடி', 'trimmed pubic hair'),
      PromptChip('முடி நிறைந்த பிறப்புறுப்பு', 'hairy pussy'),
      PromptChip('இயற்கை உடல் முடி', 'natural body hair'),
      PromptChip('அக்குள் முடி', 'armpit hair'),
      PromptChip('மார்பு முடி', 'chest hair'),
    ],
    'Lighting & Style': [
      PromptChip('இயற்கை தோல்', 'photorealistic skin, subtle natural pores, zero airbrush'),
      PromptChip('இயற்கை வெளிச்சம்', 'soft natural daylight, candid home environment'),
      PromptChip('Golden Hour', 'warm golden hour sunlight, soft natural rim light'),
      PromptChip('Ultra Sharp DSLR', 'shot on 50mm DSLR, RAW photograph, ultra sharp fabric weave'),
    ],
  };

  static const List<PromptChip> defaultNegativeChips = [
    PromptChip('Anti-Cut Skirt', 'cropped mini saree, tailored short hem, cut-off skirt seam, stiff straight hem'),
    PromptChip('No Blur', 'blurry, out of focus'),
    PromptChip('Fix Hands', 'deformed hands, extra fingers'),
    PromptChip('Natural Skin', 'plastic skin, airbrushed, waxy'),
    PromptChip('Clean Proportions', 'bad anatomy, distorted body'),
    PromptChip('No Watermark', 'watermark, text, logo'),
  ];

  static const List<PortraitPreset> indianPortraitPresets = [
    PortraitPreset(
      id: 'indian_saree_tucked',
      titleTa: 'புடவை முட்டி சொருகி',
      subtitleEn: 'Natural Bunched Waist-Tuck',
      prompt:
          'full body portrait, realistic 28 year old South Indian woman at home courtyard wearing cotton saree pulled upward to knee height and tucked tightly into her waist in thick bunched horizontal twisted cloth folds, natural diagonal cloth drape above knees, bare calves and bare feet, warm daylight, photorealistic skin, shot on 35mm DSLR, RAW photo',
      negativePrompt:
          'cropped mini saree, tailored short hem, cut-off skirt seam, stiff straight hem, plastic skin, blurry',
      aspectId: '3:4',
      badge: 'Natural Fold',
    ),
    PortraitPreset(
      id: 'indian_silk_saree',
      titleTa: 'பட்டுப் புடவை',
      subtitleEn: 'Modest Pleated Silk Saree',
      prompt:
          'full body portrait, eye-level shot, realistic South Indian woman wearing traditional rich silk saree draped modestly down to ankles with crisp vertical center pleats and neatly pinned pallu, warm courtyard light, photorealistic skin with subtle pores, shot on 50mm DSLR, RAW photo',
      negativePrompt: 'plastic skin, blurry, deformed hands, bad anatomy, watermark',
      aspectId: '3:4',
      badge: 'Pleated',
    ),
    PortraitPreset(
      id: 'indian_nighty_home',
      titleTa: 'வீட்டு நைட்டி',
      subtitleEn: 'Natural Cotton Home Look',
      prompt:
          'medium wide portrait, realistic South Indian housewife in printed cotton nighty in a warm sunlit Indian home veranda, candid relaxed posture, authentic skin texture, natural hair, 35mm DSLR photography, RAW photo',
      negativePrompt: 'plastic skin, airbrushed, deformed hands, blurry, watermark',
      aspectId: '3:4',
      badge: 'DSLR Home',
    ),
  ];

  /// Translates Tamil/English clothing drape & waist-tuck instructions into
  /// physical cloth folding details so AI never renders a cut-short knee skirt.
  static ExpandedPromptPair expandDressStylePhysics(
    String rawPrompt,
    String rawNegative, {
    required bool isEditMode,
  }) {
    String prompt = rawPrompt.trim();
    String negative = rawNegative.trim();
    final lower = prompt.toLowerCase();

    final hasSaree = lower.contains('saree') ||
        lower.contains('sari') ||
        prompt.contains('புடவை') ||
        prompt.contains('சேலை');
    final hasNighty = lower.contains('nighty') ||
        lower.contains('nightgown') ||
        prompt.contains('நைட்டி');
    final hasPavadai = lower.contains('pavadai') ||
        lower.contains('skirt') ||
        prompt.contains('பாவாடை');

    final hasTuckOrLift = prompt.contains('முட்டி') ||
        prompt.contains('சொருகி') ||
        prompt.contains('சொருக') ||
        prompt.contains('ஏற்றி') ||
        lower.contains('tucked') ||
        lower.contains('tuck') ||
        lower.contains('pulled up') ||
        lower.contains('hitched up') ||
        lower.contains('knee') ||
        lower.contains('unpleated') ||
        lower.contains('rolled into waist');

    final hasFormalPleat = prompt.contains('நாகரிகமான') ||
        prompt.contains('முறையாக') ||
        prompt.contains('நேர்த்தியான மடிப்பு') ||
        (lower.contains('pleated') && !lower.contains('unpleated'));

    final additions = <String>[];
    final negAdditions = <String>[];

    if (hasTuckOrLift) {
      if (hasNighty) {
        additions.add(
          'full-length nighty fabric lifted upward to knee level and tucked thickly into the waist in dense gathered horizontal cloth creases and overhanging fabric fold, natural stretched drape above knees, bare calves below knees',
        );
      } else if (hasPavadai) {
        additions.add(
          'long pavadai skirt hem hitched upward to knee level and gathered thickly tucked into waist with crinkled bunched pleats, natural drape tension across thighs, bare lower legs below knees',
        );
      } else {
        additions.add(
          'full-length saree cloth pulled upward from the ankle hem to knee level and tightly gathered and tucked into the waistband in thick twisted horizontal bunched fabric rolls around waist and hip, diagonal folded fabric creases above knees, realistic bare calves below knees, heavy authentic saree cloth tension (never a cropped short skirt)',
        );
      }
      negAdditions.addAll([
        'cropped mini saree',
        'tailored short hem',
        'cut-off skirt seam',
        'stiff straight hem',
        'short mini skirt',
      ]);
    } else if (hasFormalPleat && hasSaree) {
      additions.add(
        'traditional full floor-length saree draped modestly to ankles, neat crisp vertical center pleats, smoothly pinned pallu and unbroken bottom border hem',
      );
    }

    if (additions.isNotEmpty) {
      final alreadyHasPhysics =
          lower.contains('twisted horizontal bunched') ||
              lower.contains('thick bunched wrinkled fabric folds') ||
              lower.contains('crisp vertical center pleats');
      if (!alreadyHasPhysics) {
        prompt = '$prompt, ${additions.join(', ')}';
      }
    }

    if (negAdditions.isNotEmpty) {
      final existingLower = negative.toLowerCase();
      final missing = negAdditions
          .where((t) => !existingLower.contains(t.toLowerCase()))
          .toList();
      if (missing.isNotEmpty) {
        negative = negative.isEmpty
            ? missing.join(', ')
            : '$negative, ${missing.join(', ')}';
      }
    }

    if (isEditMode &&
        !lower.contains('keep the exact face') &&
        !lower.contains('preserving the exact face')) {
      prompt =
          'Edit ONLY the requested outfit/pose details while keeping the exact same person face, skin tone, lighting, and background unchanged: $prompt';
    }

    return ExpandedPromptPair(
      prompt: prompt,
      negativePrompt: negative,
    );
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
}

class StudioPrefsData {
  List<PromptChip> customPromptChips;
  List<PromptChip> customNegativeChips;
  String cloudModelId;
  String aspectId;
  int steps;
  int seed;
  String hfToken;
  String lastPrompt;
  String lastNegative;
  List<String> galleryImagePaths;

  StudioPrefsData({
    this.customPromptChips = const [],
    this.customNegativeChips = const [],
    this.cloudModelId = 'z_image_turbo',
    this.aspectId = '3:4',
    this.steps = 8,
    this.seed = -1,
    this.hfToken = '',
    this.lastPrompt = '',
    this.lastNegative =
        'cropped mini saree, tailored short hem, plastic skin, blurry, deformed hands, bad anatomy',
    this.galleryImagePaths = const [],
  });

  Map<String, dynamic> toJson() => {
        'customPromptChips': customPromptChips.map((e) => e.toJson()).toList(),
        'customNegativeChips':
            customNegativeChips.map((e) => e.toJson()).toList(),
        'cloudModelId': cloudModelId,
        'aspectId': aspectId,
        'steps': steps,
        'seed': seed,
        'hfToken': hfToken,
        'lastPrompt': lastPrompt,
        'lastNegative': lastNegative,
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
      cloudModelId: json['cloudModelId']?.toString() ?? 'z_image_turbo',
      aspectId: json['aspectId']?.toString() ?? '3:4',
      steps: ((json['steps'] as num?)?.toInt() ?? 8).clamp(4, 35),
      seed: (json['seed'] as num?)?.toInt() ?? -1,
      hfToken: json['hfToken']?.toString() ?? '',
      lastPrompt: json['lastPrompt']?.toString() ?? '',
      lastNegative: json['lastNegative']?.toString() ??
          'cropped mini saree, tailored short hem, plastic skin, blurry, deformed hands, bad anatomy',
      galleryImagePaths: (json['galleryImagePaths'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class StudioPrefsStore {
  static Future<File> _prefsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/studio_prefs_cloud.json');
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

  static Future<String> saveGeneratedImageFile(List<int> bytes) async {
    final dir = await getApplicationDocumentsDirectory();
    final outDir = Directory('${dir.path}/LocalDiffusion/Gallery');
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${outDir.path}/studio_$ts.png');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
