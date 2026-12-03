import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'ffi_bindings.dart';
import 'hf_downloader.dart';
import 'img2img_page.dart';
import 'inpainting_page.dart';
import 'outpainting_page.dart';
import 'photomaker_page.dart';
import 'scribble2img_page.dart';
import 'stable_diffusion_processor.dart';
import 'studio_catalog.dart';
import 'studio_downloads_tab.dart';
import 'studio_presets.dart';
import 'studio_prompt_card.dart';
import 'studio_theme.dart';
import 'upscaler_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FFIBindings.initializeBindings('CPU');
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final darkShad = ShadThemeData(
      brightness: Brightness.dark,
      colorScheme: const ShadSlateColorScheme.dark(),
    );
    return ShadApp(
      title: 'Local Diffusion Studio',
      theme: darkShad,
      darkTheme: darkShad,
      home: const StableDiffusionApp(),
    );
  }
}

/// Preserved for backwards-compatibility with Img2Img / Inpaint / Outpaint / Upscaler / Scribble / Photomaker sub-pages.
class LoadingDotsAnimation extends StatefulWidget {
  final String loadingText;
  final TextStyle? style;
  final Duration duration;

  const LoadingDotsAnimation({
    super.key,
    required this.loadingText,
    this.style,
    this.duration = const Duration(milliseconds: 1200),
  });

  @override
  State<LoadingDotsAnimation> createState() => _LoadingDotsAnimationState();
}

class _LoadingDotsAnimationState extends State<LoadingDotsAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final dotCount = (_controller.value * 3).floor() + 1;
        return Text(
          '${widget.loadingText}${'.' * dotCount}',
          style: widget.style,
        );
      },
    );
  }
}

class StableDiffusionApp extends StatefulWidget {
  const StableDiffusionApp({super.key});

  @override
  State<StableDiffusionApp> createState() => _StableDiffusionAppState();
}

class _StableDiffusionAppState extends State<StableDiffusionApp> {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final HfDownloadManager _downloader = HfDownloadManager();
  StudioPrefsData _prefs = StudioPrefsData();

  int _selectedTab = 0; // 0 = Studio, 1 = Downloads, 2 = Tools & Gallery

  StableDiffusionProcessor? _processor;
  Image? _generatedImage;
  String? _latestGeneratedFilePath;

  bool _isModelLoading = false;
  bool _isGenerating = false;
  bool _retriedWithoutTaesd = false;
  int _cpuThreads = 4; // Performance big-core count (avoid 16-thread ggml spinlock)
  Timer? _genElapsedTimer;
  int _genElapsedSec = 0;
  int _currentStep = 0;
  int _totalSteps = 0;

  String _selectedBackend = 'CPU';
  final List<String> _backends = const ['CPU', 'OpenCL', 'Vulkan'];

  String? _activeModelPath;
  String? _taesdPath;
  String? _vaePath;
  String? _loraDirPath;
  List<String> _loraNames = [];

  SDType _selectedQuant = SDType.SD_TYPE_Q4_0;
  final Schedule _selectedSchedule = Schedule.DEFAULT;
  bool _useFlashAttention = false; // Safe OFF default for CPU SDXL GGUF
  bool _useVAETiling = true; // Honor X9c 12GB safe default
  bool _useTAESD = false; // Built-in VAE safe default unless Full TAE present
  bool _useVAE = false;
  bool _lowRamStageFree = true; // Free CLIP/UNet between stages (prevents SDXL OOM Force Stop)
  String? _lastCrashTrace;
  DateTime _lastLogUiTick = DateTime.fromMillisecondsSinceEpoch(0);

  bool _isDistilledModel = false;
  bool _isSdxlModel = true;

  // Generation parameters
  final TextEditingController _promptController = TextEditingController();
  final TextEditingController _negativeController = TextEditingController();
  final TextEditingController _seedController = TextEditingController(text: '-1');

  String _samplingMethod = 'euler';
  double _cfg = 1.0;
  int _steps = 6;
  int _width = 512;
  int _height = 768;
  final double _clipSkip = 0;

  double _progress = 0.0;
  String _status = 'Ready — Download or Load a Model to begin';
  String _ramUsage = '';
  String _loadingError = '';
  List<String> _generationLogs = [];

  final List<String> _samplingMethods = const [
    'euler_a',
    'euler',
    'heun',
    'dpm2',
    'dpm++2s_a',
    'dpm++2m',
    'dpm++2mv2',
    'ipndm',
    'ipndm_v',
    'lcm',
    'ddim_trailing',
    'tcd',
  ];

  @override
  void initState() {
    super.initState();
    _bootstrapStudio();
  }

  void _showNotice(String message) {
    final messenger = _messengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: StudioColors.obsidianSurface,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _bootstrapStudio() async {
    final prevCrash = await StudioCrashTrace.readPreviousCrash();
    await _downloader.initAndScan();
    final loadedPrefs = await StudioPrefsStore.load();

    // Default starter portrait prompt if empty
    if (_promptController.text.isEmpty) {
      final starter = StudioPresets.indianPortraitPresets.first;
      _promptController.text = starter.prompt;
      _negativeController.text = '';
      _width = starter.width;
      _height = starter.height;
    }

    // Apply saved backend safely
    var backend = loadedPrefs.lastBackend;
    if (!_backends.contains(backend)) backend = 'CPU';
    if (backend != FFIBindings.getCurrentBackend()) {
      FFIBindings.initializeBindings(backend);
    }

    if (!mounted) return;
    setState(() {
      _prefs = loadedPrefs;
      _selectedBackend = backend;
      _cpuThreads = loadedPrefs.cpuThreads;
      _useFlashAttention = false;
      _lastCrashTrace = prevCrash;
      if (prevCrash != null) {
        _status = 'Previous Force Stop detected at: $prevCrash';
      }
      _syncLorasFromDownloader();
    });

    _autoDetectAuxFiles();
  }

  void _syncLorasFromDownloader() {
    final loras = _downloader.localLoras;
    if (loras.isEmpty) {
      _loraDirPath = null;
      _loraNames = [];
      return;
    }
    // Prefer dedicated Loras/ directory so checkpoints in parent folders aren't scanned as LoRAs
    final dedicated = loras
        .where((e) => e.path.contains('/Loras/'))
        .toList();
    final chosen = dedicated.isNotEmpty ? dedicated : loras;
    final dirPath =
        chosen.first.path.substring(0, chosen.first.path.lastIndexOf('/'));
    _loraDirPath = dirPath;
    _loraNames = chosen
        .where((e) =>
            e.path.substring(0, e.path.lastIndexOf('/')) == dirPath)
        .map((e) => e.name.split('.').first)
        .toSet()
        .toList();
  }

  void _autoDetectAuxFiles() {
    if (_downloader.localTaesds.isNotEmpty) {
      final preferred = _isSdxlModel
          ? _downloader.findDownloadedPath(
              'taesdxl_full.safetensors', ModelAssetKind.taesd)
          : _downloader.findDownloadedPath(
              'taesd_full.safetensors', ModelAssetKind.taesd);
      _taesdPath = preferred;
      if (preferred != null && _vaePath == null) {
        _useTAESD = true;
      }
    } else {
      _taesdPath = null;
      _useTAESD = false;
    }
    if (_downloader.localVaes.isNotEmpty) {
      final preferred = _isSdxlModel
          ? _downloader.findDownloadedPath('sdxl_vae.safetensors', ModelAssetKind.vae)
          : _downloader.findDownloadedPath(
              'vae-ft-mse-840000-ema-pruned.safetensors', ModelAssetKind.vae);
      _vaePath = preferred ?? _downloader.localVaes.first.path;
    }
  }

  @override
  void dispose() {
    _genElapsedTimer?.cancel();
    _processor?.dispose();
    _promptController.dispose();
    _negativeController.dispose();
    _seedController.dispose();
    _downloader.dispose();
    super.dispose();
  }

  Future<void> _switchBackend(String newBackend) async {
    if (newBackend == _selectedBackend) return;
    if (_isModelLoading || _isGenerating) return;

    final hadModel = _processor != null;
    if (_processor != null) {
      await _processor!.disposeAsync();
      _processor = null;
    }

    FFIBindings.initializeBindings(newBackend);
    setState(() {
      _selectedBackend = newBackend;
      if (newBackend != 'CPU') {
        _useFlashAttention = false;
      }
      _ramUsage = '';
      _status = hadModel
          ? 'Backend switched to $newBackend — reloading model...'
          : 'Backend set to $newBackend';
    });
    _prefs.lastBackend = newBackend;
    await StudioPrefsStore.save(_prefs);

    if (hadModel && _activeModelPath != null) {
      await _initializeModel(_activeModelPath!);
    }
  }

  Future<void> _loadModelWithPreset(HfModelEntry? entry, String filePath) async {
    final meta = StudioCatalog.detectModelMetadata(filePath);
    final isDistilled = entry?.isDistilled ?? meta.isDistilled;
    final isSdxl =
        entry != null ? entry.family == ModelFamily.sdxl : meta.isSdxl;

    setState(() {
      _isDistilledModel = isDistilled;
      _isSdxlModel = isSdxl;
      _steps = entry?.defaultSteps ?? meta.recommendedSteps;
      _cfg = entry?.defaultCfg ?? meta.recommendedCfg;
      _samplingMethod = entry?.defaultSampler ?? meta.recommendedSampler;
      _selectedQuant = filePath.toLowerCase().endsWith('.gguf')
          ? SDType.NONE
          : SDType.SD_TYPE_Q4_0;

      if (isDistilled) {
        _cfg = 1.0;
        _negativeController.clear();
      } else if (isSdxl) {
        if (_negativeController.text.trim().isEmpty) {
          _negativeController.text =
              'plastic skin, blurry, deformed hands, bad anatomy, watermark';
        } else {
          _negativeController.text = StudioPresets.limitSdxlNegativeTags(
            _negativeController.text,
            maxTags: 6,
          );
        }
      }

      _syncLorasFromDownloader();
      _autoDetectAuxFiles();

      // Only auto-wire lightweight SD 1.5 LoRA; skip heavy 650MB SDXL LoRA on GGUF to prevent OOM Force Stop
      final isGguf = filePath.toLowerCase().endsWith('.gguf');
      if (!isSdxl && !isGguf && _loraNames.contains('sd15-idnain-indian-woman') &&
          !StudioPresets.hasLoraTag(_promptController.text, 'sd15-idnain-indian-woman')) {
        _promptController.text = StudioPresets.toggleLoraTag(
          _promptController.text,
          'sd15-idnain-indian-woman',
        );
      }

      _retriedWithoutTaesd = false;
      _selectedTab = 0; // Jump to Studio tab
    });

    await _initializeModel(filePath);
  }

  Future<void> _initializeModel(String modelPath) async {
    unawaited(StudioCrashTrace.writePhase(
        'LOAD_CTX model=${modelPath.split('/').last} backend=$_selectedBackend threads=$_cpuThreads taesd=$_useTAESD vae=$_useVAE lowRam=$_lowRamStageFree'));
    setState(() {
      _activeModelPath = modelPath;
      _lastCrashTrace = null;
      _isModelLoading = true;
      _loadingError = '';
      _generationLogs = [];
      _status = 'Loading ${modelPath.split('/').last} into RAM...';
    });

    if (_processor != null) {
      await _processor!.disposeAsync();
      _processor = null;
    }

    _prefs.lastModelPath = modelPath;
    _prefs.lastTaesdPath = _taesdPath;
    _prefs.lastVaePath = _vaePath;
    _prefs.lastLoraDirPath = _loraDirPath;
    await StudioPrefsStore.save(_prefs);

    final effectiveFlashAttn =
        _selectedBackend == 'CPU' ? _useFlashAttention : false;
    final effectiveTaesd = _useTAESD ? _taesdPath : null;
    final effectiveVae = (_useVAE && !_useTAESD) ? _vaePath : null;

    _processor = StableDiffusionProcessor(
      modelPath: modelPath,
      useFlashAttention: effectiveFlashAttn,
      modelType: _selectedQuant,
      schedule: _selectedSchedule,
      loraPath: _loraDirPath,
      taesdPath: effectiveTaesd,
      useTinyAutoencoder: _useTAESD && effectiveTaesd != null,
      vaePath: effectiveVae,
      clipSkip: _clipSkip.toInt(),
      vaeTiling: _useVAETiling,
      isDiffusionModelType: false,
      nThreads: _cpuThreads,
      freeParamsImmediately: _lowRamStageFree,
      onPhaseTrace: (phase) {
        unawaited(StudioCrashTrace.writePhase('NATIVE: $phase'));
      },
      onModelLoaded: () {
        unawaited(StudioCrashTrace.markClean());
        if (!mounted) return;
        setState(() {
          _isModelLoading = false;
          _loadingError = '';
          _status =
              'Model Ready ($_selectedBackend • ${modelPath.split('/').last})';
        });
      },
      onLog: (log) {
        if (log.message.contains('total params memory size')) {
          final match = RegExp(r'total params memory size = ([\d.]+)MB')
              .firstMatch(log.message);
          if (match != null && mounted) {
            setState(() => _ramUsage = '${match.group(1)} MB RAM');
          }
        }
        if (log.level == -1 && log.message.startsWith('Error (')) {
          final m =
              RegExp(r'Error \((.*?)\): (.*)').firstMatch(log.message);
          if (m != null && mounted) {
            final errType = m.group(1) ?? 'engineError';
            final errMsg = m.group(2) ?? 'Native engine error';

            // Auto-recover if TAESD file caused load failure
            if (errType == 'taesdError' &&
                _useTAESD &&
                !_retriedWithoutTaesd) {
              _retriedWithoutTaesd = true;
              setState(() {
                _useTAESD = false;
                _isModelLoading = false;
                _loadingError = '';
                _status =
                    'TAESD incompatible — retrying automatically with Built-in VAE...';
              });
              _showNotice('TAESD skipped — Built-in VAE உடன் load ஆகிறது');
              unawaited(_initializeModel(modelPath));
              return;
            }

            unawaited(StudioCrashTrace.markClean());
            _stopElapsedTimer();
            setState(() {
              _isModelLoading = false;
              _isGenerating = false;
              _loadingError = errMsg;
              _status = 'Engine Error: $errMsg';
            });
          }
        } else {
          developer.log(log.message);
          _generationLogs.add(log.message.trim());
          if (_generationLogs.length > 250) {
            _generationLogs.removeAt(0);
          }
          final now = DateTime.now();
          if (mounted &&
              (_generationLogs.length == 1 ||
                  (_isModelLoading &&
                      now.difference(_lastLogUiTick).inMilliseconds >= 400))) {
            _lastLogUiTick = now;
            setState(() {});
          }
        }
      },
      onProgress: (p) {
        if (p.step == 0 || p.step == 1 || p.step == p.totalSteps) {
          unawaited(StudioCrashTrace.writePhase(
              'PROGRESS step=${p.step}/${p.totalSteps} elapsed=${_genElapsedSec}s'));
        }
        if (!mounted) return;
        setState(() {
          _progress = p.progress;
          _currentStep = p.step;
          _totalSteps = p.totalSteps;
          _status =
              'Generating ${(p.progress * 100).toInt()}% • Step ${p.step}/${p.totalSteps} • ${_formatElapsed(_genElapsedSec)} elapsed';
        });
      },
    );

    _processor!.logListStream.listen((logs) {
      if (!mounted) return;
      setState(() => _generationLogs = logs);
    });

    _processor!.generationResultStream.listen((result) async {
      final ui.Image image = result['image'];
      final String? genTime = result['generationTime'];
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final pngBytes = bytes.buffer.asUint8List();

      String? savedLocalPath;
      try {
        savedLocalPath = await StudioPrefsStore.saveGeneratedPreviewFile(pngBytes);
        _prefs.galleryImagePaths = [
          savedLocalPath,
          ..._prefs.galleryImagePaths.take(29),
        ];
        await StudioPrefsStore.save(_prefs);
      } catch (_) {}

      unawaited(StudioCrashTrace.markClean());
      _stopElapsedTimer();
      if (_lowRamStageFree && _processor != null) {
        await _processor!.disposeAsync();
        _processor = null;
      }
      if (mounted) {
        setState(() {
          _isGenerating = false;
          _progress = 1.0;
          _generatedImage = Image.memory(pngBytes);
          _latestGeneratedFilePath = savedLocalPath;
          _status = genTime != null
              ? 'Completed in $genTime (Saved to Gallery)'
              : 'Generation complete (Saved to Gallery)';
        });
      }

      // Also save to Android Photos Gallery via Gal
      await _processor?.saveGeneratedImage(
        image,
        _promptController.text,
        _width,
        _height,
        _resolveSampleMethod(_samplingMethod),
      );
    });
  }

  SampleMethod _resolveSampleMethod(String methodStr) {
    final lower = methodStr.toLowerCase();
    for (final m in SampleMethod.values) {
      if (m.displayName.toLowerCase() == lower) return m;
    }
    if (lower == 'dpm++2m') return SampleMethod.DPMPP2M;
    if (lower == 'dpm++2s_a') return SampleMethod.DPMPP2S_A;
    if (lower == 'dpm++2mv2') return SampleMethod.DPMPP2Mv2;
    return SampleMethod.EULER;
  }

  String _formatElapsed(int totalSec) {
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  void _startElapsedTimer() {
    _genElapsedTimer?.cancel();
    _genElapsedSec = 0;
    _currentStep = 0;
    _totalSteps = _steps;
    _genElapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isGenerating) return;
      setState(() {
        _genElapsedSec++;
        final elapsed = _formatElapsed(_genElapsedSec);
        if (_currentStep == 0) {
          _status = _genElapsedSec >= 120
              ? 'Generating 0% • Step 0/$_totalSteps • $elapsed (Heavy SDXL pass — tap Stop to switch Lightning/SD1.5)'
              : 'Generating 0% • Step 0/$_totalSteps • $elapsed elapsed';
        } else {
          _status =
              'Generating ${(_progress * 100).toInt()}% • Step $_currentStep/$_totalSteps • $elapsed elapsed';
        }
      });
    });
  }

  void _stopElapsedTimer() {
    _genElapsedTimer?.cancel();
    _genElapsedTimer = null;
  }

  Future<void> _cancelGeneration() async {
    unawaited(StudioCrashTrace.markClean());
    _stopElapsedTimer();
    setState(() {
      _isGenerating = false;
      _progress = 0.0;
      _currentStep = 0;
      _status = 'Stopping engine & freeing RAM...';
    });
    if (_processor != null) {
      await _processor!.disposeAsync(forceKill: true);
      _processor = null;
    }
    if (!mounted) return;
    setState(() {
      _ramUsage = '';
      _status = 'Stopped. Tap Generate Photo to reload model or adjust Steps/Model.';
    });
    _showNotice('Generation நிறுத்தப்பட்டது (RAM விடுவிக்கப்பட்டது).');
  }

  Future<void> _generate() async {
    if (_isModelLoading || _isGenerating) return;

    if (_processor == null) {
      await _downloader.scanLocalModels();
      String? autoPath;
      if (_prefs.lastModelPath != null &&
          File(_prefs.lastModelPath!).existsSync()) {
        autoPath = _prefs.lastModelPath;
      } else if (_downloader.localCheckpoints.isNotEmpty) {
        autoPath = _downloader.localCheckpoints.first.path;
      }

      if (autoPath != null) {
        _showNotice(
            'Loading ${autoPath.split('/').last}... Ready ஆனதும் Generate தட்டவும்.');
        await _loadModelWithPreset(null, autoPath);
        return;
      }

      setState(() => _selectedTab = 1);
      _showNotice('முதலில் Downloads tab-ல் ஒரு Model download செய்யவும்.');
      return;
    }

    final effectiveNeg = _isDistilledModel
        ? ''
        : (_isSdxlModel
            ? StudioPresets.limitSdxlNegativeTags(_negativeController.text,
                maxTags: 6)
            : _negativeController.text.trim());
    final effectiveCfg = _isDistilledModel ? 1.0 : _cfg;

    unawaited(StudioCrashTrace.writePhase(
        'TXT2IMG_START model=${(_activeModelPath ?? "").split('/').last} res=${_width}x$_height steps=$_steps cfg=$effectiveCfg threads=$_cpuThreads lowRam=$_lowRamStageFree hasLora=${_promptController.text.contains("<lora:")}'));
    _startElapsedTimer();
    setState(() {
      _isGenerating = true;
      _lastCrashTrace = null;
      _progress = 0.0;
      _loadingError = '';
      _generationLogs = [];
      _status = 'Encoding prompt & preparing Step 1/$_steps • 00:00 elapsed';
    });

    await _processor!.generateImage(
      prompt: _promptController.text.trim(),
      negativePrompt: effectiveNeg,
      cfgScale: effectiveCfg,
      sampleSteps: _steps,
      width: _width,
      height: _height,
      seed: int.tryParse(_seedController.text.trim()) ?? -1,
      sampleMethod: _resolveSampleMethod(_samplingMethod).index,
      clipSkip: _clipSkip.toInt(),
    );
  }

  Future<void> _pickLocalCheckpoint() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = res?.files.single.path;
    if (path == null) return;
    await _loadModelWithPreset(null, path);
  }

  void _applyPortraitPreset(PortraitPreset preset) {
    setState(() {
      var nextPrompt = preset.prompt;
      final activeIsGguf =
          (_activeModelPath ?? '').toLowerCase().endsWith('.gguf');
      if (!(_isSdxlModel && activeIsGguf)) {
        for (final lora in _loraNames) {
          final shouldAttach =
              (_isSdxlModel && lora.toLowerCase().contains('sdxl')) ||
                  (!_isSdxlModel && lora.toLowerCase().contains('sd15'));
          if (shouldAttach && !StudioPresets.hasLoraTag(nextPrompt, lora)) {
            nextPrompt = '$nextPrompt, <lora:$lora:0.65>';
          }
        }
      }
      _promptController.text = nextPrompt;
      if (!_isDistilledModel) {
        _negativeController.text = _isSdxlModel
            ? StudioPresets.limitSdxlNegativeTags(preset.negativePrompt,
                maxTags: 6)
            : preset.negativePrompt;
      } else {
        _negativeController.clear();
      }
      _width = preset.width;
      _height = preset.height;
    });
  }

  void _showLogsDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StudioColors.obsidianSurface,
        title: const Text('Engine Logs', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: SingleChildScrollView(
            child: SelectableText(
              _generationLogs.isEmpty
                  ? 'No logs captured yet.'
                  : _generationLogs.join('\n'),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                color: StudioColors.textSecondary,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openToolPage(Widget page) {
    if (_processor != null) {
      _processor!.dispose();
      _processor = null;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildStudioDarkTheme(),
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: Scaffold(
          backgroundColor: StudioColors.obsidianBg,
          extendBody: true,
          appBar: AppBar(
            backgroundColor: StudioColors.glassBarBg,
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Local Diffusion Studio',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
                Text(
                  _activeModelPath == null
                      ? 'Offline SDXL & SD1.5 • Honor X9c 12GB'
                      : '$_selectedBackend • ${_activeModelPath!.split('/').last}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, color: StudioColors.cyanAccent),
                ),
              ],
            ),
            actions: [
              if (_ramUsage.isNotEmpty)
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: StudioColors.emeraldOk.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(
                          color: StudioColors.emeraldOk.withOpacity(0.5)),
                    ),
                    child: Text(
                      _ramUsage,
                      style: const TextStyle(
                          fontSize: 10.5,
                          color: StudioColors.emeraldOk,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
          body: FeatherGlassBackground(
            child: SafeArea(
              child: IndexedStack(
                index: _selectedTab,
                children: [
                  _buildStudioTab(),
                  StudioDownloadsTab(
                    downloader: _downloader,
                    activeModelPath: _activeModelPath,
                    activeTaesdPath: _taesdPath,
                    activeVaePath: _vaePath,
                    activeLoraDirPath: _loraDirPath,
                    isEngineBusy: _isModelLoading || _isGenerating,
                    onNotify: _showNotice,
                    onLoadModelFile: _loadModelWithPreset,
                    onLoadAuxFile: (filePath, kind) async {
                      setState(() {
                        _syncLorasFromDownloader();
                        if (kind == ModelAssetKind.taesd) {
                          _taesdPath = filePath;
                          _useTAESD = true;
                          _useVAE = false;
                        } else if (kind == ModelAssetKind.vae) {
                          _vaePath = filePath;
                          _useVAE = true;
                          _useTAESD = false;
                        }
                      });
                      if (_activeModelPath != null) {
                        await _initializeModel(_activeModelPath!);
                      } else {
                        _showNotice(
                            'Selected ${filePath.split('/').last}. Now load a Checkpoint.');
                      }
                    },
                    onBundleReady: (paths, checkpointEntry) async {
                      final ckptPath = paths[ModelAssetKind.checkpoint]!;
                      setState(() {
                        _syncLorasFromDownloader();
                        if (paths.containsKey(ModelAssetKind.taesd)) {
                          _taesdPath = paths[ModelAssetKind.taesd];
                          _useTAESD = true;
                          _useVAE = false;
                        }
                      });
                      await _loadModelWithPreset(checkpointEntry, ckptPath);
                    },
                  ),
                  _buildToolsAndGalleryTab(),
                ],
              ),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: StudioColors.glassBarBg,
            indicatorColor: StudioColors.violetAccent.withOpacity(0.32),
            selectedIndex: _selectedTab,
            onDestinationSelected: (idx) => setState(() => _selectedTab = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon:
                    Icon(Icons.auto_awesome, color: StudioColors.cyanAccent),
                label: 'Studio',
              ),
              NavigationDestination(
                icon: Icon(Icons.cloud_download_outlined),
                selectedIcon:
                    Icon(Icons.cloud_download, color: StudioColors.cyanAccent),
                label: 'Downloads',
              ),
              NavigationDestination(
                icon: Icon(Icons.photo_library_outlined),
                selectedIcon:
                    Icon(Icons.photo_library, color: StudioColors.cyanAccent),
                label: 'Gallery & Tools',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBanner({bool compact = false}) {
    final isPreparingFirstStep = _isGenerating && _progress <= 0.001;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _isModelLoading || _isGenerating
                  ? Icons.sync
                  : _loadingError.isNotEmpty
                      ? Icons.error_outline
                      : _processor != null
                          ? Icons.check_circle
                          : Icons.info_outline,
              size: compact ? 16 : 18,
              color: _loadingError.isNotEmpty
                  ? StudioColors.roseError
                  : _processor != null
                      ? StudioColors.emeraldOk
                      : StudioColors.cyanAccent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _isModelLoading
                  ? LoadingDotsAnimation(
                      loadingText: 'Loading model into RAM',
                      style: TextStyle(
                        fontSize: compact ? 12 : 13,
                        color: StudioColors.amberWarn,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : Text(
                      _status,
                      maxLines: compact ? 2 : 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 11.8 : 12.5,
                        fontWeight: FontWeight.w600,
                        color: _loadingError.isNotEmpty
                            ? StudioColors.roseError
                            : Colors.white,
                      ),
                    ),
            ),
            if (_isGenerating)
              TextButton(
                onPressed: _cancelGeneration,
                style: TextButton.styleFrom(
                  foregroundColor: StudioColors.roseError,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                child: const Text('Stop',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            if (_generationLogs.isNotEmpty)
              TextButton(
                onPressed: _showLogsDialog,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                child: const Text('Logs', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
        if (_isModelLoading || _isGenerating) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_isModelLoading || isPreparingFirstStep) ? null : _progress,
              minHeight: 7,
              backgroundColor: Colors.white.withOpacity(0.1),
              color: StudioColors.cyanAccent,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStudioTab() {
    return AnimatedBuilder(
      animation: _downloader,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
          children: [
            // 1. Engine Status & Output Preview Card
            GlassCard(
              borderColor: _loadingError.isNotEmpty
                  ? StudioColors.roseError.withOpacity(0.6)
                  : _processor != null
                      ? StudioColors.emeraldOk.withOpacity(0.45)
                      : StudioColors.glassBorder,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusBanner(),
                  if ((_processor == null || _loadingError.isNotEmpty) &&
                      !_isModelLoading) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: StudioColors.violetAccent,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(42),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              if (_downloader.localCheckpoints.isNotEmpty) {
                                final first = _downloader.localCheckpoints.first;
                                _loadModelWithPreset(null, first.path);
                              } else {
                                setState(() => _selectedTab = 1);
                              }
                            },
                            icon: Icon(
                              _downloader.localCheckpoints.isNotEmpty
                                  ? Icons.play_arrow
                                  : Icons.cloud_download,
                              size: 16,
                            ),
                            label: Text(
                              _downloader.localCheckpoints.isNotEmpty
                                  ? 'Load ${_downloader.localCheckpoints.first.name}'
                                  : '1-Tap Auto Download Model',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: StudioColors.cyanAccent,
                            side: BorderSide(
                                color: StudioColors.cyanAccent.withOpacity(0.5)),
                            minimumSize: const Size(0, 42),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _pickLocalCheckpoint,
                          icon: const Icon(Icons.folder_open, size: 15),
                          label: const Text('Pick File',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                  if (_generatedImage != null) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: _latestGeneratedFilePath == null
                          ? null
                          : () {
                              final f = File(_latestGeneratedFilePath!);
                              if (!f.existsSync()) return;
                              showDialog<void>(
                                context: context,
                                builder: (dCtx) => Dialog(
                                  backgroundColor: Colors.black,
                                  child: InteractiveViewer(
                                      child: Image.file(f)),
                                ),
                              );
                            },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: AspectRatio(
                          aspectRatio: _width / _height,
                          child: InteractiveViewer(
                            minScale: 1.0,
                            maxScale: 4.0,
                            child: SizedBox.expand(
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: _generatedImage!,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Saved automatically to Android Gallery (Tap to fullscreen)',
                      style: TextStyle(
                          fontSize: 11, color: StudioColors.emeraldOk),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 2. Backend & Honor X9c Auto-Tune Strip
            GlassCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hardware Backend & Honor X9c Guard',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: StudioColors.cyanAccent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _backends.map((b) {
                        final label = switch (b) {
                          'CPU' => 'CPU (Recommended)',
                          'OpenCL' => 'OpenCL (Adreno Q4_0)',
                          _ => 'Vulkan (Exp)',
                        };
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GlassPill(
                            label: label,
                            selected: _selectedBackend == b,
                            accent: StudioColors.emeraldOk,
                            onTap: () => _switchBackend(b),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      GlassPill(
                        label: _useTAESD
                            ? 'Decode: Full TAESD'
                            : (_useVAE
                                ? 'Decode: Full HQ VAE'
                                : 'Decode: Built-in VAE'),
                        selected: true,
                        accent: _useVAE
                            ? StudioColors.violetAccent
                            : StudioColors.cyanAccent,
                        onTap: () async {
                          if (_isModelLoading || _isGenerating) return;
                          setState(() {
                            if (!_useTAESD && !_useVAE) {
                              if (_vaePath != null) {
                                _useVAE = true;
                              } else if (_taesdPath != null) {
                                _useTAESD = true;
                              }
                            } else if (_useVAE) {
                              _useVAE = false;
                              if (_taesdPath != null) _useTAESD = true;
                            } else {
                              _useTAESD = false;
                              _useVAE = false;
                            }
                          });
                          if (_activeModelPath != null) {
                            await _initializeModel(_activeModelPath!);
                          }
                        },
                      ),
                      GlassPill(
                        label: 'VAE Tiling: ${_useVAETiling ? "ON" : "OFF"}',
                        selected: _useVAETiling,
                        accent: StudioColors.emeraldOk,
                        onTap: () async {
                          if (_isModelLoading || _isGenerating) return;
                          setState(() => _useVAETiling = !_useVAETiling);
                          if (_activeModelPath != null) {
                            await _initializeModel(_activeModelPath!);
                          }
                        },
                      ),
                      GlassPill(
                        label: _selectedBackend == 'CPU'
                            ? 'Flash Attn: ${_useFlashAttention ? "ON" : "OFF"}'
                            : 'Flash Attn: OFF (CPU Only)',
                        selected:
                            _selectedBackend == 'CPU' && _useFlashAttention,
                        accent: StudioColors.amberWarn,
                        onTap: () async {
                          if (_isModelLoading || _isGenerating) return;
                          if (_selectedBackend != 'CPU') {
                            _showNotice(
                                'Flash Attention CPU backend-ல் மட்டுமே வேலை செய்யும்.');
                            return;
                          }
                          setState(() =>
                              _useFlashAttention = !_useFlashAttention);
                          if (_activeModelPath != null) {
                            await _initializeModel(_activeModelPath!);
                          }
                        },
                      ),
                      if (_selectedBackend == 'CPU')
                        GlassPill(
                          label: 'Threads: $_cpuThreads (Big-Cores)',
                          selected: _cpuThreads <= 6,
                          accent: StudioColors.cyanAccent,
                          onTap: () async {
                            if (_isModelLoading || _isGenerating) return;
                            final next = switch (_cpuThreads) {
                              4 => 6,
                              6 => 8,
                              8 => 2,
                              _ => 4,
                            };
                            setState(() => _cpuThreads = next);
                            _prefs.cpuThreads = next;
                            await StudioPrefsStore.save(_prefs);
                            if (_activeModelPath != null) {
                              await _initializeModel(_activeModelPath!);
                            }
                          },
                        ),
                      GlassPill(
                        label:
                            'Low-RAM Stage Free: ${_lowRamStageFree ? "ON" : "OFF"}',
                        selected: _lowRamStageFree,
                        accent: StudioColors.emeraldOk,
                        onTap: () async {
                          if (_isModelLoading || _isGenerating) return;
                          setState(() => _lowRamStageFree = !_lowRamStageFree);
                          if (_activeModelPath != null) {
                            await _initializeModel(_activeModelPath!);
                          }
                        },
                      ),
                    ],
                  ),
                  if (_lastCrashTrace != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: StudioColors.roseError.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: StudioColors.roseError.withOpacity(0.45)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              size: 16, color: StudioColors.roseError),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Last Crash Trace: $_lastCrashTrace',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              StudioCrashTrace.markClean();
                              setState(() => _lastCrashTrace = null);
                            },
                            child: const Text('Clear',
                                style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 3. 4 Indian Photorealistic Portrait Presets
            GlassCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Indian Photorealistic Portrait Presets',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: StudioColors.cyanAccent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: StudioPresets.indianPortraitPresets.map((preset) {
                        return GestureDetector(
                          onTap: () => _applyPortraitPreset(preset),
                          child: Container(
                            width: 175,
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: StudioColors.violetAccent
                                      .withOpacity(0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preset.titleTa,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  preset.subtitleEn,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: StudioColors.textSecondary),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  preset.badge,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: StudioColors.cyanAccent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 4. Feather Glass Prompt Card
            StudioPromptCard(
              promptController: _promptController,
              negativeController: _negativeController,
              isDistilledModel: _isDistilledModel,
              isSdxlModel: _isSdxlModel,
              availableLoraNames: _loraNames,
              customPromptChips: _prefs.customPromptChips,
              customNegativeChips: _prefs.customNegativeChips,
              onPromptChanged: () => setState(() {}),
              onNegativeChanged: (_) => setState(() {}),
              onAddCustomPromptChip: (chip) {
                setState(() {
                  _prefs.customPromptChips = [
                    chip,
                    ..._prefs.customPromptChips
                  ];
                });
                StudioPrefsStore.save(_prefs);
              },
              onDeleteCustomPromptChip: (chip) {
                setState(() {
                  _prefs.customPromptChips = _prefs.customPromptChips
                      .where((c) => c.tag != chip.tag)
                      .toList();
                });
                StudioPrefsStore.save(_prefs);
              },
              onAddCustomNegativeChip: (chip) {
                setState(() {
                  _prefs.customNegativeChips = [
                    chip,
                    ..._prefs.customNegativeChips
                  ];
                });
                StudioPrefsStore.save(_prefs);
              },
              onDeleteCustomNegativeChip: (chip) {
                setState(() {
                  _prefs.customNegativeChips = _prefs.customNegativeChips
                      .where((c) => c.tag != chip.tag)
                      .toList();
                });
                StudioPrefsStore.save(_prefs);
              },
              onToggleLora: (loraName) {
                setState(() {
                  _promptController.text = StudioPresets.toggleLoraTag(
                    _promptController.text,
                    loraName,
                  );
                });
              },
            ),

            const SizedBox(height: 12),

            // 5. Resolution, Steps, CFG & Generate Controls
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Aspect Ratio & Quality Settings',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: StudioColors.cyanAccent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _resPill('3:4 Fast (512×768)', 512, 768),
                        _resPill('1:1 Fast (512×512)', 512, 512),
                        _resPill('3:4 SDXL (768×1024)', 768, 1024),
                        _resPill('1:1 SDXL (1024×1024)', 1024, 1024),
                        _resPill('9:16 Tall (576×1024)', 576, 1024),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Steps: $_steps',
                          style: const TextStyle(
                              fontSize: 12.5, color: Colors.white)),
                      Text(
                        _isDistilledModel
                            ? 'CFG: 1.0 (Distilled Locked)'
                            : 'CFG: ${_cfg.toStringAsFixed(1)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _isDistilledModel
                              ? StudioColors.amberWarn
                              : Colors.white,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _steps.toDouble(),
                    min: 4,
                    max: 35,
                    divisions: 31,
                    activeColor: StudioColors.cyanAccent,
                    onChanged: (v) => setState(() => _steps = v.round()),
                  ),
                  if (!_isDistilledModel)
                    Slider(
                      value: _cfg.clamp(1.0, 12.0),
                      min: 1.0,
                      max: 12.0,
                      divisions: 22,
                      activeColor: StudioColors.violetAccent,
                      onChanged: (v) => setState(() => _cfg = v),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _samplingMethods.contains(_samplingMethod)
                              ? _samplingMethod
                              : 'euler',
                          dropdownColor: StudioColors.obsidianSurface,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                          decoration: glassInputDecoration(label: 'Sampler'),
                          items: _samplingMethods
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(m),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _samplingMethod = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _seedController,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                          decoration: glassInputDecoration(
                            label: 'Seed (-1 random)',
                            suffixIcon: IconButton(
                              onPressed: () => _seedController.text = '-1',
                              icon: const Icon(Icons.casino,
                                  size: 16, color: StudioColors.cyanAccent),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_isSdxlModel &&
                      !_isDistilledModel &&
                      _steps > 10 &&
                      _selectedBackend == 'CPU') ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: StudioColors.amberWarn.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: StudioColors.amberWarn.withOpacity(0.4)),
                      ),
                      child: const Text(
                        'CPU Speed Tip: Standard SDXL at 20 steps runs 40 heavy passes (~15–30 min). For ~2 min photos, use RealVisXL Lightning (6 steps) or SD 1.5.',
                        style: TextStyle(
                            fontSize: 11, color: StudioColors.amberWarn),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _buildStatusBanner(compact: true),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: StudioColors.violetAccent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed:
                          (_isModelLoading || _isGenerating) ? null : _generate,
                      icon: Icon(
                        _isGenerating
                            ? Icons.hourglass_top
                            : Icons.auto_awesome,
                        size: 18,
                      ),
                      label: Text(
                        _isModelLoading
                            ? 'Loading Model...'
                            : _isGenerating
                                ? (_progress <= 0.001
                                    ? 'Preparing Step 1...'
                                    : 'Generating... (${(_progress * 100).toInt()}%)')
                                : 'Generate Photo',
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _resPill(String label, int w, int h) {
    final active = _width == w && _height == h;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GlassPill(
        label: label,
        selected: active,
        accent: StudioColors.cyanAccent,
        onTap: () => setState(() {
          _width = w;
          _height = h;
        }),
      ),
    );
  }

  Widget _buildToolsAndGalleryTab() {
    final galleryPaths = _prefs.galleryImagePaths
        .where((p) => File(p).existsSync())
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Creative Studio Tools',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _toolButton('Img2Img', Icons.image,
                      () => _openToolPage(const Img2ImgPage())),
                  _toolButton('Inpainting', Icons.brush,
                      () => _openToolPage(const InpaintingPage())),
                  _toolButton('Outpainting', Icons.open_in_full,
                      () => _openToolPage(const OutpaintingPage())),
                  _toolButton('Upscaler', Icons.hd,
                      () => _openToolPage(const UpscalerPage())),
                  _toolButton('PhotoMaker', Icons.face,
                      () => _openToolPage(const PhotomakerPage())),
                  _toolButton('Scribble2Img', Icons.draw,
                      () => _openToolPage(const ScribblePage())),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Studio Gallery',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    '${galleryPaths.length} images',
                    style: const TextStyle(
                        fontSize: 11.5, color: StudioColors.cyanAccent),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (galleryPaths.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text(
                      'No generated images yet. Generate in Studio tab!',
                      style: TextStyle(
                          fontSize: 12.5, color: StudioColors.textMuted),
                    ),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: galleryPaths.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (ctx, i) {
                    final file = File(galleryPaths[i]);
                    return GestureDetector(
                      onTap: () {
                        showDialog<void>(
                          context: context,
                          builder: (dCtx) => Dialog(
                            backgroundColor: Colors.black,
                            child: InteractiveViewer(
                              child: Image.file(file),
                            ),
                          ),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(file, fit: BoxFit.cover),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _toolButton(String label, IconData icon, VoidCallback onTap) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: StudioColors.cyanAccent.withOpacity(0.45)),
        backgroundColor: Colors.white.withOpacity(0.05),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: StudioColors.cyanAccent),
      label: Text(label, style: const TextStyle(fontSize: 12.5)),
    );
  }
}
