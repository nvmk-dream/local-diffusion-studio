import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'studio_catalog.dart';

enum DownloadStatus {
  idle,
  downloading,
  completed,
  error,
  cancelled,
}

class DownloadTaskProgress {
  final String id;
  final String fileName;
  final ModelAssetKind kind;
  final DownloadStatus status;
  final int downloadedBytes;
  final int totalBytes;
  final double speedBytesPerSec;
  final String? savedPath;
  final String? errorMessage;

  const DownloadTaskProgress({
    required this.id,
    required this.fileName,
    required this.kind,
    required this.status,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.speedBytesPerSec = 0,
    this.savedPath,
    this.errorMessage,
  });

  double get progress =>
      totalBytes > 0 ? (downloadedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;

  String get speedLabel {
    if (speedBytesPerSec <= 0) return '';
    final mb = speedBytesPerSec / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB/s';
  }
}

class LocalModelFile {
  final String path;
  final String name;
  final int sizeBytes;
  final ModelAssetKind kind;

  const LocalModelFile({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.kind,
  });

  String get sizeLabel {
    if (sizeBytes >= 1024 * 1024 * 1024) {
      return '${(sizeBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class HfDownloadManager extends ChangeNotifier {
  final Map<String, DownloadTaskProgress> _tasks = {};
  final Map<String, HttpClient> _activeClients = {};
  final Set<String> _cancelledIds = {};

  String? _baseModelsDir;
  bool _hasAllFilesAccess = false;
  bool _isBundleRunning = false;
  String _bundleStatus = '';

  List<LocalModelFile> _localCheckpoints = [];
  List<LocalModelFile> _localLoras = [];
  List<LocalModelFile> _localTaesds = [];
  List<LocalModelFile> _localVaes = [];

  String get baseModelsDir => _baseModelsDir ?? '';
  bool get hasAllFilesAccess => _hasAllFilesAccess;
  bool get isBundleRunning => _isBundleRunning;
  String get bundleStatus => _bundleStatus;

  List<LocalModelFile> get localCheckpoints => _localCheckpoints;
  List<LocalModelFile> get localLoras => _localLoras;
  List<LocalModelFile> get localTaesds => _localTaesds;
  List<LocalModelFile> get localVaes => _localVaes;

  DownloadTaskProgress? taskFor(String id) => _tasks[id];

  String? findDownloadedPath(String fileName, ModelAssetKind kind) {
    final targetLower = fileName.toLowerCase();
    final list = switch (kind) {
      ModelAssetKind.checkpoint => _localCheckpoints,
      ModelAssetKind.lora => _localLoras,
      ModelAssetKind.taesd => _localTaesds,
      ModelAssetKind.vae => _localVaes,
    };
    for (final f in list) {
      if (f.name.toLowerCase() == targetLower) return f.path;
    }
    return null;
  }

  Future<void> initAndScan() async {
    await resolveBaseModelsDir();
    await scanLocalModels();
  }

  Future<String> resolveBaseModelsDir() async {
    bool granted = false;
    try {
      granted = await Permission.manageExternalStorage.isGranted;
    } catch (_) {
      granted = false;
    }
    _hasAllFilesAccess = granted;

    if (granted) {
      try {
        final pubDir = Directory('/storage/emulated/0/Local Diffusion/Models');
        if (!await pubDir.exists()) {
          await pubDir.create(recursive: true);
        }
        _baseModelsDir = pubDir.path;
        await _ensureSubDirs(pubDir.path);
        return pubDir.path;
      } catch (_) {}
    }

    final appDir = await getApplicationDocumentsDirectory();
    final privateDir = Directory('${appDir.path}/LocalDiffusion/Models');
    if (!await privateDir.exists()) {
      await privateDir.create(recursive: true);
    }
    _baseModelsDir = privateDir.path;
    await _ensureSubDirs(privateDir.path);
    return privateDir.path;
  }

  Future<void> _ensureSubDirs(String root) async {
    for (final sub in const ['Checkpoints', 'Loras', 'TAESD', 'VAE']) {
      final d = Directory('$root/$sub');
      if (!await d.exists()) {
        await d.create(recursive: true);
      }
    }
  }

  Future<String> dirForKind(ModelAssetKind kind) async {
    final base = _baseModelsDir ?? await resolveBaseModelsDir();
    final sub = switch (kind) {
      ModelAssetKind.checkpoint => 'Checkpoints',
      ModelAssetKind.lora => 'Loras',
      ModelAssetKind.taesd => 'TAESD',
      ModelAssetKind.vae => 'VAE',
    };
    final d = Directory('$base/$sub');
    if (!await d.exists()) {
      await d.create(recursive: true);
    }
    return d.path;
  }

  Future<void> requestAllFilesPermission() async {
    try {
      await Permission.manageExternalStorage.request();
    } catch (_) {}
    await initAndScan();
    notifyListeners();
  }

  Future<void> scanLocalModels() async {
    final checkpoints = <LocalModelFile>[];
    final loras = <LocalModelFile>[];
    final taesds = <LocalModelFile>[];
    final vaes = <LocalModelFile>[];

    final seenPaths = <String>{};

    Future<void> scanDir(String dirPath, ModelAssetKind? forcedKind) async {
      final d = Directory(dirPath);
      if (!await d.exists()) return;
      try {
        await for (final entity in d.list(followLinks: false)) {
          if (entity is! File) continue;
          final p = entity.path;
          if (seenPaths.contains(p)) continue;
          final lower = p.toLowerCase();
          if (lower.endsWith('.part')) continue;
          if (lower.endsWith('taesdxl_decoder.safetensors') || lower.endsWith('taesd_decoder.safetensors')) continue;
          final validExt = lower.endsWith('.safetensors') ||
              lower.endsWith('.gguf') ||
              lower.endsWith('.ckpt') ||
              lower.endsWith('.pt') ||
              lower.endsWith('.bin');
          if (!validExt) continue;

          final size = await entity.length();
          if (size < 1024 * 512) continue;

          seenPaths.add(p);
          final name = p.split('/').last;
          final inferred = forcedKind ?? _inferKindFromName(name, size);
          final item = LocalModelFile(
            path: p,
            name: name,
            sizeBytes: size,
            kind: inferred,
          );
          switch (inferred) {
            case ModelAssetKind.checkpoint:
              checkpoints.add(item);
              break;
            case ModelAssetKind.lora:
              loras.add(item);
              break;
            case ModelAssetKind.taesd:
              taesds.add(item);
              break;
            case ModelAssetKind.vae:
              vaes.add(item);
              break;
          }
        }
      } catch (_) {}
    }

    final appDir = await getApplicationDocumentsDirectory();
    final candidateRoots = <String>[
      '${appDir.path}/LocalDiffusion/Models',
      '/storage/emulated/0/Local Diffusion/Models',
    ];

    for (final root in candidateRoots) {
      await scanDir('$root/Checkpoints', ModelAssetKind.checkpoint);
      await scanDir('$root/Loras', ModelAssetKind.lora);
      await scanDir('$root/TAESD', ModelAssetKind.taesd);
      await scanDir('$root/VAE', ModelAssetKind.vae);
      await scanDir(root, null);
    }

    if (_hasAllFilesAccess) {
      await scanDir('/storage/emulated/0/Download', null);
    }

    _localCheckpoints = checkpoints;
    _localLoras = loras;
    _localTaesds = taesds;
    _localVaes = vaes;
    notifyListeners();
  }

  ModelAssetKind _inferKindFromName(String name, int sizeBytes) {
    final lower = name.toLowerCase();
    if (lower.contains('taesd') || lower.contains('tae_')) {
      return ModelAssetKind.taesd;
    }
    if (lower.contains('vae')) {
      return ModelAssetKind.vae;
    }
    if (lower.contains('lora') || sizeBytes < 850 * 1024 * 1024) {
      if (lower.endsWith('.gguf')) return ModelAssetKind.checkpoint;
      return ModelAssetKind.lora;
    }
    return ModelAssetKind.checkpoint;
  }

  Future<String?> downloadEntry(HfModelEntry entry) {
    return downloadFile(
      id: entry.id,
      url: entry.downloadUrl,
      fileName: entry.fileName,
      kind: entry.kind,
      fallbackTotalBytes: entry.approxBytes,
    );
  }

  Future<String?> downloadFile({
    required String id,
    required String url,
    required String fileName,
    required ModelAssetKind kind,
    int fallbackTotalBytes = 0,
  }) async {
    final existing = findDownloadedPath(fileName, kind);
    if (existing != null) {
      _tasks[id] = DownloadTaskProgress(
        id: id,
        fileName: fileName,
        kind: kind,
        status: DownloadStatus.completed,
        downloadedBytes: await File(existing).length(),
        totalBytes: await File(existing).length(),
        savedPath: existing,
      );
      notifyListeners();
      return existing;
    }

    if (_activeClients.containsKey(id)) {
      return null;
    }

    if (!_isBundleRunning && _bundleStatus.isNotEmpty) {
      _bundleStatus = '';
    }
    _cancelledIds.remove(id);
    final dirPath = await dirForKind(kind);
    final targetFile = File('$dirPath/$fileName');
    final partFile = File('$dirPath/$fileName.part');

    int existingPartBytes = 0;
    if (await partFile.exists()) {
      existingPartBytes = await partFile.length();
    }

    _tasks[id] = DownloadTaskProgress(
      id: id,
      fileName: fileName,
      kind: kind,
      status: DownloadStatus.downloading,
      downloadedBytes: existingPartBytes,
      totalBytes: fallbackTotalBytes,
    );
    notifyListeners();

    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 25);
    _activeClients[id] = client;

    IOSink? sink;
    try {
      Uri currentUri = Uri.parse(url);
      HttpClientResponse? response;
      int redirects = 0;

      while (redirects < 10) {
        final req = await client.getUrl(currentUri);
        req.followRedirects = false;
        req.headers.set(HttpHeaders.userAgentHeader, 'LocalDiffusionStudio/1.0');
        if (existingPartBytes > 0) {
          req.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingPartBytes-');
        }
        final res = await req.close();
        if (res.statusCode == 301 ||
            res.statusCode == 302 ||
            res.statusCode == 303 ||
            res.statusCode == 307 ||
            res.statusCode == 308) {
          final loc = res.headers.value(HttpHeaders.locationHeader);
          await res.drain<void>();
          if (loc == null || loc.isEmpty) {
            throw HttpException('Redirect location missing', uri: currentUri);
          }
          currentUri = currentUri.resolve(loc);
          redirects++;
          continue;
        }
        response = res;
        break;
      }

      if (response == null) {
        throw const HttpException('Too many HTTP redirects');
      }

      if (response.statusCode == 416 && existingPartBytes > 0) {
        // Already downloaded completely in .part
        await response.drain<void>();
        await partFile.rename(targetFile.path);
        final finalSize = await targetFile.length();
        _tasks[id] = DownloadTaskProgress(
          id: id,
          fileName: fileName,
          kind: kind,
          status: DownloadStatus.completed,
          downloadedBytes: finalSize,
          totalBytes: finalSize,
          savedPath: targetFile.path,
        );
        await scanLocalModels();
        return targetFile.path;
      }

      if (response.statusCode != 200 && response.statusCode != 206) {
        await response.drain<void>();
        throw HttpException(
          'HTTP ${response.statusCode} while downloading $fileName',
          uri: currentUri,
        );
      }

      final isPartial = response.statusCode == 206;
      if (!isPartial && existingPartBytes > 0) {
        existingPartBytes = 0;
        if (await partFile.exists()) {
          await partFile.delete();
        }
      }

      int totalBytes = fallbackTotalBytes;
      final contentLength = response.contentLength;
      if (contentLength > 0) {
        totalBytes = isPartial ? existingPartBytes + contentLength : contentLength;
      }

      sink = partFile.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );

      int downloaded = existingPartBytes;
      int bytesInWindow = 0;
      var lastTick = DateTime.now();

      await for (final chunk in response) {
        if (_cancelledIds.contains(id)) {
          throw const _CancelledException();
        }
        sink.add(chunk);
        downloaded += chunk.length;
        bytesInWindow += chunk.length;

        final now = DateTime.now();
        final ms = now.difference(lastTick).inMilliseconds;
        if (ms >= 180) {
          final speed = bytesInWindow / (ms / 1000.0);
          _tasks[id] = DownloadTaskProgress(
            id: id,
            fileName: fileName,
            kind: kind,
            status: DownloadStatus.downloading,
            downloadedBytes: downloaded,
            totalBytes: totalBytes,
            speedBytesPerSec: speed,
          );
          notifyListeners();
          lastTick = now;
          bytesInWindow = 0;
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetFile.path);

      final finalLen = await targetFile.length();
      _tasks[id] = DownloadTaskProgress(
        id: id,
        fileName: fileName,
        kind: kind,
        status: DownloadStatus.completed,
        downloadedBytes: finalLen,
        totalBytes: finalLen,
        savedPath: targetFile.path,
      );
      await scanLocalModels();
      return targetFile.path;
    } on _CancelledException {
      _tasks[id] = DownloadTaskProgress(
        id: id,
        fileName: fileName,
        kind: kind,
        status: DownloadStatus.cancelled,
        downloadedBytes: await partFile.exists() ? await partFile.length() : 0,
        totalBytes: fallbackTotalBytes,
      );
      notifyListeners();
      return null;
    } catch (e) {
      if (!_cancelledIds.contains(id)) {
        _tasks[id] = DownloadTaskProgress(
          id: id,
          fileName: fileName,
          kind: kind,
          status: DownloadStatus.error,
          downloadedBytes: await partFile.exists() ? await partFile.length() : 0,
          totalBytes: fallbackTotalBytes,
          errorMessage: e.toString(),
        );
        notifyListeners();
      }
      return null;
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      _activeClients.remove(id)?.close(force: true);
    }
  }

  void cancelDownload(String id) {
    _cancelledIds.add(id);
    final client = _activeClients.remove(id);
    client?.close(force: true);
    final prev = _tasks[id];
    if (prev != null) {
      _tasks[id] = DownloadTaskProgress(
        id: prev.id,
        fileName: prev.fileName,
        kind: prev.kind,
        status: DownloadStatus.cancelled,
        downloadedBytes: prev.downloadedBytes,
        totalBytes: prev.totalBytes,
      );
      notifyListeners();
    }
  }

  Future<void> deleteLocalFile(String filePath) async {
    try {
      final f = File(filePath);
      if (await f.exists()) {
        await f.delete();
      }
      final part = File('$filePath.part');
      if (await part.exists()) {
        await part.delete();
      }
    } catch (_) {}
    await scanLocalModels();
  }

  Future<Map<ModelAssetKind, String>?> downloadBundle({
    required String bundleLabel,
    required List<HfModelEntry> entries,
  }) async {
    if (_isBundleRunning) return null;
    _isBundleRunning = true;
    _bundleStatus = 'Preparing $bundleLabel...';
    notifyListeners();

    final results = <ModelAssetKind, String>{};
    try {
      for (int i = 0; i < entries.length; i++) {
        final e = entries[i];
        _bundleStatus = '(${i + 1}/${entries.length}) Downloading ${e.title}...';
        notifyListeners();
        final path = await downloadEntry(e);
        if (path == null) {
          _bundleStatus = 'Paused / Failed at ${e.title}';
          notifyListeners();
          return null;
        }
        results[e.kind] = path;
      }
      _bundleStatus = '$bundleLabel Ready!';
      notifyListeners();
      return results;
    } finally {
      _isBundleRunning = false;
      notifyListeners();
    }
  }
}

class _CancelledException implements Exception {
  const _CancelledException();
}
