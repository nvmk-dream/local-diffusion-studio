import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class CloudAspect {
  final String id;
  final String label;
  final String zImageEnum;
  final int width;
  final int height;

  const CloudAspect({
    required this.id,
    required this.label,
    required this.zImageEnum,
    required this.width,
    required this.height,
  });

  static const List<CloudAspect> all = [
    CloudAspect(
      id: '3:4',
      label: '3:4 Portrait (864×1152)',
      zImageEnum: '864x1152 ( 3:4 )',
      width: 864,
      height: 1152,
    ),
    CloudAspect(
      id: '2:3',
      label: '2:3 DSLR (1024×1536)',
      zImageEnum: '1024x1536 ( 2:3 )',
      width: 1024,
      height: 1536,
    ),
    CloudAspect(
      id: '1:1',
      label: '1:1 Square (1024×1024)',
      zImageEnum: '1024x1024 ( 1:1 )',
      width: 1024,
      height: 1024,
    ),
    CloudAspect(
      id: '9:16',
      label: '9:16 Reel (720×1280)',
      zImageEnum: '720x1280 ( 9:16 )',
      width: 720,
      height: 1280,
    ),
    CloudAspect(
      id: '16:9',
      label: '16:9 Cinema (1280×720)',
      zImageEnum: '1280x720 ( 16:9 )',
      width: 1280,
      height: 720,
    ),
  ];

  static CloudAspect byId(String id) {
    return all.firstWhere(
      (a) => a.id == id,
      orElse: () => all.first,
    );
  }
}

class CloudModelSpec {
  final String id;
  final String title;
  final String subtitle;
  final String spaceHost;
  final String endpoint;
  final int defaultSteps;
  final int minSteps;
  final int maxSteps;
  final double guidance;

  const CloudModelSpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.spaceHost,
    required this.endpoint,
    required this.defaultSteps,
    required this.minSteps,
    required this.maxSteps,
    required this.guidance,
  });

  static const zImageTurbo = CloudModelSpec(
    id: 'z_image_turbo',
    title: 'Z-Image Turbo (DSLR Fast)',
    subtitle: 'வேகமானது & தெளிவான DSLR Real Skin (8 steps)',
    spaceHost: 'https://tongyi-mai-z-image-turbo.hf.space',
    endpoint: 'generate',
    defaultSteps: 8,
    minSteps: 4,
    maxSteps: 16,
    guidance: 3.0,
  );

  static const fluxKrea = CloudModelSpec(
    id: 'flux_krea',
    title: 'FLUX.1 Krea (Natural Skin)',
    subtitle: 'இயற்கையான தோல் & முக அமைப்பு',
    spaceHost: 'https://black-forest-labs-flux-1-krea-dev.hf.space',
    endpoint: 'infer',
    defaultSteps: 22,
    minSteps: 8,
    maxSteps: 35,
    guidance: 4.5,
  );

  static const fluxDev = CloudModelSpec(
    id: 'flux_dev',
    title: 'FLUX.1 Dev (Studio Detail)',
    subtitle: 'ஆடை மடிப்புகள் & நுணுக்கமான detail',
    spaceHost: 'https://black-forest-labs-flux-1-dev.hf.space',
    endpoint: 'infer',
    defaultSteps: 22,
    minSteps: 8,
    maxSteps: 35,
    guidance: 3.5,
  );

  static const fluxKontext = CloudModelSpec(
    id: 'flux_kontext',
    title: 'FLUX.1 Kontext (Photo Edit)',
    subtitle: 'Photo-to-Photo & Dress Edit (முகம் மாறாமல்)',
    spaceHost: 'https://black-forest-labs-flux-1-kontext-dev.hf.space',
    endpoint: 'infer',
    defaultSteps: 24,
    minSteps: 10,
    maxSteps: 35,
    guidance: 2.5,
  );

  static const List<CloudModelSpec> textToImageModels = [
    zImageTurbo,
    fluxKrea,
    fluxDev,
  ];

  static CloudModelSpec byId(String id) {
    return textToImageModels.firstWhere(
      (m) => m.id == id,
      orElse: () => zImageTurbo,
    );
  }
}

class CloudGenerationException implements Exception {
  final String message;
  final bool isQuotaError;
  final bool isSafetyError;
  final bool isCancelled;

  CloudGenerationException(
    this.message, {
    this.isQuotaError = false,
    this.isSafetyError = false,
    this.isCancelled = false,
  });

  @override
  String toString() => message;
}

class CloudGpuClient {
  HttpClient? _activeClient;
  bool _cancelled = false;

  void cancelActive() {
    _cancelled = true;
    try {
      _activeClient?.close(force: true);
    } catch (_) {}
    _activeClient = null;
  }

  HttpClient _newClient() {
    _cancelled = false;
    try {
      _activeClient?.close(force: true);
    } catch (_) {}
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30)
      ..idleTimeout = const Duration(seconds: 240);
    _activeClient = client;
    return client;
  }

  Future<Uint8List> generate({
    required String prompt,
    required String negativePrompt,
    required CloudModelSpec model,
    required CloudAspect aspect,
    required int steps,
    required int seed,
    String? inputImagePath,
    String? hfToken,
    required void Function(String status) onStatus,
  }) async {
    final client = _newClient();
    final cleanToken = hfToken?.trim() ?? '';
    final effectiveSeed = seed < 0 ? 42 : seed;
    final randomizeSeed = seed < 0;

    final hasInput =
        inputImagePath != null &&
        inputImagePath.trim().isNotEmpty &&
        File(inputImagePath).existsSync();

    try {
      if (hasInput) {
        return await _runSingleSpace(
          client: client,
          spec: CloudModelSpec.fluxKontext,
          prompt: prompt,
          negativePrompt: negativePrompt,
          aspect: aspect,
          steps: steps,
          seed: effectiveSeed,
          randomizeSeed: randomizeSeed,
          inputImagePath: inputImagePath,
          hfToken: cleanToken,
          onStatus: onStatus,
        );
      }

      try {
        return await _runSingleSpace(
          client: client,
          spec: model,
          prompt: prompt,
          negativePrompt: negativePrompt,
          aspect: aspect,
          steps: steps,
          seed: effectiveSeed,
          randomizeSeed: randomizeSeed,
          inputImagePath: null,
          hfToken: cleanToken,
          onStatus: onStatus,
        );
      } on CloudGenerationException catch (e) {
        if (e.isCancelled || e.isQuotaError || e.isSafetyError) {
          rethrow;
        }
        // Fallback smoothly from primary Space to FLUX.1 Krea on transient error
        final fallback = model.id == CloudModelSpec.fluxKrea.id
            ? CloudModelSpec.zImageTurbo
            : CloudModelSpec.fluxKrea;
        onStatus(
          'முதல் Cloud Server பிஸி — ${fallback.title} வழியாக முயற்சிக்கிறது...',
        );
        return await _runSingleSpace(
          client: client,
          spec: fallback,
          prompt: prompt,
          negativePrompt: negativePrompt,
          aspect: aspect,
          steps: fallback.defaultSteps,
          seed: effectiveSeed,
          randomizeSeed: randomizeSeed,
          inputImagePath: null,
          hfToken: cleanToken,
          onStatus: onStatus,
        );
      }
    } finally {
      try {
        client.close(force: false);
      } catch (_) {}
      if (identical(_activeClient, client)) {
        _activeClient = null;
      }
    }
  }

  Future<Uint8List> _runSingleSpace({
    required HttpClient client,
    required CloudModelSpec spec,
    required String prompt,
    required String negativePrompt,
    required CloudAspect aspect,
    required int steps,
    required int seed,
    required bool randomizeSeed,
    required String? inputImagePath,
    required String hfToken,
    required void Function(String status) onStatus,
  }) async {
    if (_cancelled) {
      throw CloudGenerationException('நிறுத்தப்பட்டது', isCancelled: true);
    }

    String combinedPrompt = prompt.trim();
    if (negativePrompt.trim().isNotEmpty &&
        negativePrompt.toLowerCase().contains('cropped mini saree')) {
      combinedPrompt =
          '$combinedPrompt, naturally pulled-up cloth folds tucked tightly at waist, not a cut short hem';
    }

    String? uploadedPath;
    if (inputImagePath != null) {
      onStatus('Photo Cloud-க்கு அனுப்பப்படுகிறது...');
      uploadedPath = await _uploadInputFile(
        client: client,
        spaceHost: spec.spaceHost,
        filePath: inputImagePath,
        hfToken: hfToken,
      );
    }

    if (_cancelled) {
      throw CloudGenerationException('நிறுத்தப்பட்டது', isCancelled: true);
    }

    final clampedSteps = steps.clamp(spec.minSteps, spec.maxSteps);
    final List<dynamic> payloadData;
    if (spec.id == CloudModelSpec.fluxKontext.id) {
      payloadData = [
        {
          'path': uploadedPath,
          'meta': {'_type': 'gradio.FileData'},
        },
        combinedPrompt,
        seed,
        randomizeSeed,
        spec.guidance,
        clampedSteps,
      ];
    } else if (spec.id == CloudModelSpec.zImageTurbo.id) {
      payloadData = [
        combinedPrompt,
        aspect.zImageEnum,
        seed,
        clampedSteps,
        spec.guidance,
        randomizeSeed,
        [],
      ];
    } else {
      payloadData = [
        combinedPrompt,
        seed,
        randomizeSeed,
        aspect.width,
        aspect.height,
        spec.guidance,
        clampedSteps,
      ];
    }

    onStatus('${spec.title} Cloud Queue-இல் இணைகிறது...');
    final eventId = await _submitJob(
      client: client,
      spaceHost: spec.spaceHost,
      endpoint: spec.endpoint,
      data: payloadData,
      hfToken: hfToken,
    );

    if (_cancelled) {
      throw CloudGenerationException('நிறுத்தப்பட்டது', isCancelled: true);
    }

    onStatus('Cloud GPU-இல் Photo உருவாகிறது...');
    final mediaUrl = await _streamJobResult(
      client: client,
      spaceHost: spec.spaceHost,
      endpoint: spec.endpoint,
      eventId: eventId,
      hfToken: hfToken,
      onStatus: onStatus,
    );

    if (_cancelled) {
      throw CloudGenerationException('நிறுத்தப்பட்டது', isCancelled: true);
    }

    onStatus('HD Photo பதிவிறக்கம் ஆகிறது...');
    return await _downloadBytes(
      client: client,
      url: mediaUrl,
      hfToken: hfToken,
    );
  }

  Future<String> _uploadInputFile({
    required HttpClient client,
    required String spaceHost,
    required String filePath,
    required String hfToken,
  }) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    final filename = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : 'input.jpg';
    final boundary = '----LDSBoundary${DateTime.now().millisecondsSinceEpoch}';

    final uri = Uri.parse('$spaceHost/gradio_api/upload');
    final req = await client.postUrl(uri);
    if (hfToken.isNotEmpty) {
      req.headers.set('Authorization', 'Bearer $hfToken');
    }
    req.headers.set(
      'Content-Type',
      'multipart/form-data; boundary=$boundary',
    );

    final ext = filename.toLowerCase();
    final contentType = ext.endsWith('.png')
        ? 'image/png'
        : ext.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    final header = utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="files"; filename="$filename"\r\n'
      'Content-Type: $contentType\r\n\r\n',
    );
    final footer = utf8.encode('\r\n--$boundary--\r\n');
    req.contentLength = header.length + bytes.length + footer.length;
    req.add(header);
    req.add(bytes);
    req.add(footer);

    final resp = await req.close().timeout(const Duration(seconds: 60));
    final body = await resp.transform(utf8.decoder).join();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw _classifyHttpError(resp.statusCode, body);
    }
    final decoded = jsonDecode(body);
    if (decoded is List && decoded.isNotEmpty) {
      return decoded.first.toString();
    }
    throw CloudGenerationException('Input photo upload தோல்வி: $body');
  }

  Future<String> _submitJob({
    required HttpClient client,
    required String spaceHost,
    required String endpoint,
    required List<dynamic> data,
    required String hfToken,
  }) async {
    final uri = Uri.parse('$spaceHost/gradio_api/call/$endpoint');
    final req = await client.postUrl(uri);
    req.headers.set('Content-Type', 'application/json');
    if (hfToken.isNotEmpty) {
      req.headers.set('Authorization', 'Bearer $hfToken');
    }
    req.write(jsonEncode({'data': data}));

    final resp = await req.close().timeout(const Duration(seconds: 40));
    final body = await resp.transform(utf8.decoder).join();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw _classifyHttpError(resp.statusCode, body);
    }
    final decoded = jsonDecode(body);
    if (decoded is Map && decoded['event_id'] != null) {
      return decoded['event_id'].toString();
    }
    throw CloudGenerationException('Cloud Server event_id கிடைக்கவில்லை');
  }

  Future<String> _streamJobResult({
    required HttpClient client,
    required String spaceHost,
    required String endpoint,
    required String eventId,
    required String hfToken,
    required void Function(String status) onStatus,
  }) async {
    final uri = Uri.parse('$spaceHost/gradio_api/call/$endpoint/$eventId');
    final req = await client.getUrl(uri);
    req.headers.set('Accept', 'text/event-stream');
    if (hfToken.isNotEmpty) {
      req.headers.set('Authorization', 'Bearer $hfToken');
    }

    final resp = await req.close().timeout(const Duration(seconds: 210));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final body = await resp.transform(utf8.decoder).join();
      throw _classifyHttpError(resp.statusCode, body);
    }

    String currentEvent = '';
    final lines = resp.transform(utf8.decoder).transform(const LineSplitter());
    await for (final line in lines) {
      if (_cancelled) {
        throw CloudGenerationException('நிறுத்தப்பட்டது', isCancelled: true);
      }
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
        if (currentEvent == 'generating') {
          onStatus('AI Photo உருவாக்கப்படுகிறது...');
        } else if (currentEvent == 'heartbeat') {
          onStatus('Cloud GPU வரிசையில் காத்திருக்கிறது...');
        }
      } else if (line.startsWith('data:')) {
        final rawData = line.substring(5).trim();
        if (currentEvent == 'error') {
          throw _classifyErrorText(rawData);
        }
        if (currentEvent == 'complete') {
          final parsed = jsonDecode(rawData);
          final resolved = _extractMediaUrl(parsed, spaceHost);
          if (resolved != null && resolved.isNotEmpty) {
            return resolved;
          }
          throw CloudGenerationException(
            'Cloud output image link கிடைக்கவில்லை: $rawData',
          );
        }
      }
    }

    throw CloudGenerationException(
      'Cloud Server இணைப்பு முன்கூட்டியே துண்டிக்கப்பட்டது. மீண்டும் முயற்சிக்கவும்.',
    );
  }

  String? _extractMediaUrl(dynamic node, String spaceHost) {
    if (node is Map) {
      if (node.containsKey('image')) {
        final nested = _extractMediaUrl(node['image'], spaceHost);
        if (nested != null) return nested;
      }
      final url = node['url']?.toString();
      if (url != null && url.startsWith('http')) {
        return url;
      }
      final path = node['path']?.toString();
      if (path != null && path.isNotEmpty) {
        return '$spaceHost/gradio_api/file=$path';
      }
      for (final value in node.values) {
        final nested = _extractMediaUrl(value, spaceHost);
        if (nested != null) return nested;
      }
    } else if (node is List) {
      for (final item in node) {
        final nested = _extractMediaUrl(item, spaceHost);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  Future<Uint8List> _downloadBytes({
    required HttpClient client,
    required String url,
    required String hfToken,
  }) async {
    final req = await client.getUrl(Uri.parse(url));
    if (hfToken.isNotEmpty) {
      req.headers.set('Authorization', 'Bearer $hfToken');
    }
    final resp = await req.close().timeout(const Duration(seconds: 60));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw CloudGenerationException('Image download error (${resp.statusCode})');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in resp) {
      if (_cancelled) {
        throw CloudGenerationException('நிறுத்தப்பட்டது', isCancelled: true);
      }
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    if (bytes.isEmpty) {
      throw CloudGenerationException('Image bytes காலியாக உள்ளது.');
    }
    return bytes;
  }

  CloudGenerationException _classifyHttpError(int statusCode, String body) {
    if (statusCode == 401 || statusCode == 403) {
      return CloudGenerationException(
        'HuggingFace Token தவறானது அல்லது அனுமதி இல்லை ($statusCode). Settings-இல் சரிபார்க்கவும்.',
      );
    }
    if (statusCode == 429) {
      return CloudGenerationException(
        'இன்றைய இலவச ZeroGPU quota முடிந்தது (429). Settings-இல் இலவச HuggingFace Token சேர்த்தால் மீண்டும் உடனே இயங்கும்.',
        isQuotaError: true,
      );
    }
    return _classifyErrorText(body);
  }

  CloudGenerationException _classifyErrorText(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('quota') ||
        lower.contains('exceeded') ||
        lower.contains('limit') ||
        lower.contains('sign in') ||
        lower.contains('pro')) {
      return CloudGenerationException(
        'இலவச Cloud GPU quota நிறைவடைந்துள்ளது. Settings-இல் உங்கள் இலவச HuggingFace Token (hf_...) கொடுத்தால் தடையின்றி பயன்படுத்தலாம்.',
        isQuotaError: true,
      );
    }
    if (lower.contains('nsfw') ||
        lower.contains('safety') ||
        lower.contains('moderation') ||
        lower.contains('blocked')) {
      return CloudGenerationException(
        'Cloud Server safety filter தடுத்துள்ளது. Prompt வார்த்தைகளை சிறிது மாற்றி முயற்சிக்கவும்.',
        isSafetyError: true,
      );
    }
    if (raw == 'null' || raw.trim().isEmpty) {
      return CloudGenerationException(
        'Cloud GPU-இல் தற்காலிக பிழை. மீண்டும் Generate தட்டவும்.',
      );
    }
    return CloudGenerationException('Cloud பிழை: $raw');
  }

  static Future<String> verifyHfToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty) {
      throw Exception('Token காலியாக உள்ளது');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(
        Uri.parse('https://huggingface.co/api/whoami-v2'),
      );
      req.headers.set('Authorization', 'Bearer $clean');
      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      if (resp.statusCode == 200) {
        final map = jsonDecode(body) as Map;
        final name = map['name']?.toString() ?? map['fullname']?.toString() ?? 'Verified';
        return name;
      }
      throw Exception('Token செல்லாது (HTTP ${resp.statusCode})');
    } finally {
      client.close(force: true);
    }
  }
}
