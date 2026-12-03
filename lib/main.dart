import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud_gpu_client.dart';
import 'studio_presets.dart';
import 'studio_prompt_card.dart';
import 'studio_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Local Diffusion Studio',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: buildStudioDarkTheme(),
      darkTheme: buildStudioDarkTheme(),
      themeMode: ThemeMode.dark,
      home: const StableDiffusionApp(),
    );
  }
}

/// Preserved for backwards-compatibility with legacy sub-pages in repo.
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
        final dots = '.' * dotCount;
        return Text('${widget.loadingText}$dots', style: widget.style);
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
  final CloudGpuClient _cloudClient = CloudGpuClient();
  final ImagePicker _picker = ImagePicker();

  final TextEditingController _promptController = TextEditingController();
  final TextEditingController _negativeController = TextEditingController();
  final TextEditingController _hfTokenController = TextEditingController();
  final TextEditingController _seedController = TextEditingController(text: '-1');

  int _tabIndex = 0; // 0 = Studio, 1 = Settings
  StudioPrefsData _prefs = StudioPrefsData();

  String? _inputImagePath;
  Uint8List? _outputBytes;
  String? _outputSavedPath;
  String? _errorMessage;
  String _statusMessage = 'தயார் (Cloud Photorealistic DSLR Ready)';

  bool _isGenerating = false;
  int _elapsedSeconds = 0;
  Timer? _elapsedTimer;

  bool _verifyingToken = false;
  String? _tokenVerifyResult;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _cloudClient.cancelActive();
    _promptController.dispose();
    _negativeController.dispose();
    _hfTokenController.dispose();
    _seedController.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final loaded = await StudioPrefsStore.load();
    if (!mounted) return;
    setState(() {
      _prefs = loaded;
      if (loaded.lastPrompt.trim().isNotEmpty) {
        _promptController.text = loaded.lastPrompt;
      } else {
        _promptController.text = StudioPresets.indianPortraitPresets.first.prompt;
      }
      _negativeController.text = loaded.lastNegative;
      _hfTokenController.text = loaded.hfToken;
      _seedController.text = loaded.seed.toString();
    });
  }

  Future<void> _savePrefs() async {
    _prefs.lastPrompt = _promptController.text;
    _prefs.lastNegative = _negativeController.text;
    _prefs.hfToken = _hfTokenController.text.trim();
    _prefs.seed = int.tryParse(_seedController.text.trim()) ?? -1;
    await StudioPrefsStore.save(_prefs);
  }

  void _showSnack(String msg, {bool isError = false}) {
    final messenger = MyApp.messengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError ? StudioColors.roseError : const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _pickInputImage() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 92,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _inputImagePath = picked.path;
        _errorMessage = null;
        _statusMessage = 'Photo தேர்ந்தெடுக்கப்பட்டது — Edit Mode தயார்';
      });
    } catch (e) {
      _showSnack('Photo எடுக்க முடியவில்லை: $e', isError: true);
    }
  }

  void _clearInputImage() {
    setState(() {
      _inputImagePath = null;
      _statusMessage = 'Create Mode (புதிய Photo உருவாக்கத் தயார்)';
    });
  }

  void _applyPreset(PortraitPreset preset) {
    setState(() {
      _promptController.text = preset.prompt;
      _negativeController.text = preset.negativePrompt;
      _prefs.aspectId = preset.aspectId;
      _errorMessage = null;
    });
    _savePrefs();
    _showSnack('${preset.titleTa} Preset சேர்க்கப்பட்டது');
  }

  Future<void> _generate() async {
    final rawPrompt = _promptController.text.trim();
    if (rawPrompt.isEmpty) {
      _showSnack('முதலில் Positive Prompt எழுதுங்கள் அல்லது Quick Chip தட்டுங்கள்.',
          isError: true);
      return;
    }

    FocusScope.of(context).unfocus();
    await _savePrefs();

    final isEditMode = _inputImagePath != null &&
        _inputImagePath!.trim().isNotEmpty &&
        File(_inputImagePath!).existsSync();

    final expanded = StudioPresets.expandDressStylePhysics(
      rawPrompt,
      _negativeController.text.trim(),
      isEditMode: isEditMode,
    );

    final model = CloudModelSpec.byId(_prefs.cloudModelId);
    final aspect = CloudAspect.byId(_prefs.aspectId);
    final seed = int.tryParse(_seedController.text.trim()) ?? -1;

    setState(() {
      _isGenerating = true;
      _elapsedSeconds = 0;
      _errorMessage = null;
      _statusMessage = isEditMode
          ? 'Photo Edit தொடங்குகிறது (FLUX.1 Kontext)...'
          : '${model.title} தொடங்குகிறது...';
    });

    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsedSeconds += 1);
    });

    try {
      final bytes = await _cloudClient.generate(
        prompt: expanded.prompt,
        negativePrompt: expanded.negativePrompt,
        model: model,
        aspect: aspect,
        steps: _prefs.steps,
        seed: seed,
        inputImagePath: _inputImagePath,
        hfToken: _prefs.hfToken,
        onStatus: (st) {
          if (!mounted) return;
          setState(() => _statusMessage = st);
        },
      );

      final savedPath = await StudioPrefsStore.saveGeneratedImageFile(bytes);
      final updatedGallery = [
        savedPath,
        ..._prefs.galleryImagePaths.where((p) => p != savedPath),
      ].take(16).toList();
      _prefs.galleryImagePaths = updatedGallery;
      await StudioPrefsStore.save(_prefs);

      if (!mounted) return;
      setState(() {
        _outputBytes = bytes;
        _outputSavedPath = savedPath;
        _statusMessage = 'வெற்றி! (${_elapsedSeconds}s-இல் உருவானது)';
        _errorMessage = null;
      });
    } on CloudGenerationException catch (e) {
      if (!mounted) return;
      if (e.isCancelled) {
        setState(() {
          _statusMessage = 'நிறுத்தப்பட்டது';
          _errorMessage = null;
        });
      } else {
        setState(() {
          _errorMessage = e.message;
          _statusMessage = 'பிழை ஏற்பட்டது';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'இணையம் அல்லது Cloud Server பிழை: $e. இணைய இணைப்பை சரிபார்த்து மீண்டும் முயற்சிக்கவும்.';
        _statusMessage = 'இணைப்பு தோல்வி';
      });
    } finally {
      _elapsedTimer?.cancel();
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  void _stopGeneration() {
    _cloudClient.cancelActive();
    _elapsedTimer?.cancel();
    setState(() {
      _isGenerating = false;
      _statusMessage = 'நிறுத்தப்பட்டது';
    });
  }

  Future<void> _saveToDeviceGallery() async {
    final bytes = _outputBytes;
    if (bytes == null) return;
    try {
      await Gal.putImageBytes(bytes, album: 'LocalDiffusionStudio');
      _showSnack('Phone Gallery-இல் சேமிக்கப்பட்டது!');
    } catch (e) {
      _showSnack('Gallery Save பிழை: $e', isError: true);
    }
  }

  void _useOutputAsInput() {
    final p = _outputSavedPath;
    if (p == null || !File(p).existsSync()) {
      _showSnack('Output file கிடைக்கவில்லை', isError: true);
      return;
    }
    setState(() {
      _inputImagePath = p;
      _statusMessage = 'Output இப்போது Input Photo-ஆக அமைக்கப்பட்டது';
    });
    _showSnack('Output photo Input-க்கு மாற்றப்பட்டது — இனி Edit செய்யலாம்!');
  }

  void _openFullscreenViewer() {
    final bytes = _outputBytes;
    if (bytes == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.7,
                maxScale: 5.0,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: StudioColors.emeraldOk,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: _saveToDeviceGallery,
                      icon: const Icon(Icons.download_done, size: 18),
                      label: const Text('Save Gallery'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _verifyToken() async {
    final token = _hfTokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _tokenVerifyResult = 'Token எதுவும் இல்லை (Anonymous இலவசம்).');
      return;
    }
    setState(() {
      _verifyingToken = true;
      _tokenVerifyResult = null;
    });
    try {
      final user = await CloudGpuClient.verifyHfToken(token);
      _prefs.hfToken = token;
      await StudioPrefsStore.save(_prefs);
      if (!mounted) return;
      setState(() {
        _tokenVerifyResult = 'Verified: $user ✓';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _tokenVerifyResult = 'பிழை: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _verifyingToken = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEditMode = _inputImagePath != null &&
        _inputImagePath!.trim().isNotEmpty &&
        File(_inputImagePath!).existsSync();

    return Scaffold(
      body: FeatherGlassBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Clean Top Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 14, 8),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            StudioColors.violetAccent,
                            StudioColors.cyanAccent,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.auto_awesome,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Local Diffusion Studio',
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            isEditMode
                                ? 'Photo Edit Mode • FLUX.1 Kontext Cloud'
                                : 'DSLR Photo Creator • Free Cloud GPU',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: StudioColors.cyanAccent,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Settings',
                      onPressed: () {
                        setState(() => _tabIndex = _tabIndex == 0 ? 1 : 0);
                      },
                      icon: Icon(
                        _tabIndex == 1 ? Icons.close : Icons.tune_rounded,
                        color: _tabIndex == 1
                            ? StudioColors.cyanAccent
                            : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              // Main Content Area
              Expanded(
                child: _tabIndex == 0
                    ? _buildStudioTab(isEditMode)
                    : _buildSettingsTab(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: StudioColors.glassBarBg,
          border: Border(
            top: BorderSide(color: StudioColors.glassBorder),
          ),
        ),
        child: NavigationBar(
          height: 62,
          backgroundColor: Colors.transparent,
          indicatorColor: StudioColors.violetAccent.withOpacity(0.28),
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.photo_camera_outlined),
              selectedIcon: Icon(Icons.photo_camera, color: Colors.white),
              label: 'Studio',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings, color: Colors.white),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudioTab(bool isEditMode) {
    final activeModel = CloudModelSpec.byId(_prefs.cloudModelId);
    final activeAspect = CloudAspect.byId(_prefs.aspectId);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // PART 1: Small Input Image Strip
              _buildInputImageCard(isEditMode),
              const SizedBox(height: 12),

              // Quick Starter Presets Strip (1-tap Photorealistic examples)
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: StudioPresets.indianPortraitPresets.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (ctx, idx) {
                    final preset = StudioPresets.indianPortraitPresets[idx];
                    return GlassPill(
                      label: preset.titleTa,
                      icon: Icons.bolt,
                      selected: false,
                      accent: StudioColors.violetAccent,
                      onTap: () => _applyPreset(preset),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // PART 2: Positive & Negative Prompt + Quick Chips
              StudioPromptCard(
                promptController: _promptController,
                negativeController: _negativeController,
                customPromptChips: _prefs.customPromptChips,
                customNegativeChips: _prefs.customNegativeChips,
                isEditMode: isEditMode,
                onPromptChanged: () {
                  setState(() {});
                  _savePrefs();
                },
                onNegativeChanged: (_) {
                  setState(() {});
                  _savePrefs();
                },
                onAddCustomPromptChip: (chip) {
                  setState(() {
                    _prefs.customPromptChips = [
                      ..._prefs.customPromptChips,
                      chip,
                    ];
                  });
                  _savePrefs();
                },
                onDeleteCustomPromptChip: (chip) {
                  setState(() {
                    _prefs.customPromptChips = _prefs.customPromptChips
                        .where((c) => c.tag != chip.tag)
                        .toList();
                  });
                  _savePrefs();
                },
                onAddCustomNegativeChip: (chip) {
                  setState(() {
                    _prefs.customNegativeChips = [
                      ..._prefs.customNegativeChips,
                      chip,
                    ];
                  });
                  _savePrefs();
                },
                onDeleteCustomNegativeChip: (chip) {
                  setState(() {
                    _prefs.customNegativeChips = _prefs.customNegativeChips
                        .where((c) => c.tag != chip.tag)
                        .toList();
                  });
                  _savePrefs();
                },
              ),
              const SizedBox(height: 12),

              // Primary Generate / Stop Action Row
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isGenerating
                              ? StudioColors.roseError
                              : StudioColors.violetAccent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        onPressed:
                            _isGenerating ? _stopGeneration : _generate,
                        icon: Icon(
                          _isGenerating
                              ? Icons.stop_circle_outlined
                              : (isEditMode
                                  ? Icons.auto_fix_high
                                  : Icons.camera_alt_rounded),
                        ),
                        label: Text(
                          _isGenerating
                              ? 'Stop (${_elapsedSeconds}s)'
                              : (isEditMode
                                  ? 'Edit Photo (Cloud GPU)'
                                  : 'Create Photo (DSLR Cloud)'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  '${isEditMode ? "FLUX.1 Kontext Edit" : activeModel.title} • ${activeAspect.id} • ${_prefs.steps} steps',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: StudioColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // PART 3: Output Area (Preview, Status, Error, Gallery Save)
              _buildOutputCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputImageCard(bool isEditMode) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderColor: isEditMode
          ? StudioColors.cyanAccent.withOpacity(0.6)
          : StudioColors.glassBorder,
      child: Row(
        children: [
          GestureDetector(
            onTap: _pickInputImage,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: StudioColors.glassInputBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isEditMode
                      ? StudioColors.cyanAccent
                      : Colors.white.withOpacity(0.18),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: isEditMode
                  ? Image.file(
                      File(_inputImagePath!),
                      fit: BoxFit.cover,
                    )
                  : const Icon(
                      Icons.add_photo_alternate_outlined,
                      color: StudioColors.cyanAccent,
                      size: 26,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: _pickInputImage,
              borderRadius: BorderRadius.circular(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEditMode
                        ? '1. Input Photo (Edit Mode ON)'
                        : '1. Input Image (Optional)',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isEditMode
                        ? 'இந்த Photo-வின் முகம் மாறாமல் உடை / தோற்றம் Edit ஆகும்.'
                        : 'Photo கொடுத்தால் Edit ஆகும்; இல்லையெனில் புதிய DSLR Photo உருவாகும்.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: StudioColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isEditMode)
            IconButton(
              tooltip: 'Remove Input Photo',
              onPressed: _clearInputImage,
              icon: const Icon(Icons.close, color: StudioColors.roseError),
            )
          else
            TextButton(
              onPressed: _pickInputImage,
              child: const Text('Pick'),
            ),
        ],
      ),
    );
  }

  Widget _buildOutputCard() {
    final recentPaths = _prefs.galleryImagePaths
        .where((p) => File(p).existsSync())
        .toList();

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.photo_library_outlined,
                size: 17,
                color: StudioColors.emeraldOk,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  '3. Output Preview',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              if (_isGenerating)
                LoadingDotsAnimation(
                  loadingText: '${_elapsedSeconds}s',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: StudioColors.cyanAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Status Pill
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _errorMessage != null
                  ? StudioColors.roseError.withOpacity(0.14)
                  : Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _errorMessage != null
                    ? StudioColors.roseError.withOpacity(0.55)
                    : Colors.white.withOpacity(0.1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusMessage,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _errorMessage != null
                        ? StudioColors.roseError
                        : StudioColors.textSecondary,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                    ),
                  ),
                  if (_errorMessage!.toLowerCase().contains('quota') ||
                      _errorMessage!.contains('Token')) ...[
                    const SizedBox(height: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: StudioColors.cyanAccent,
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => setState(() => _tabIndex = 1),
                      icon: const Icon(Icons.key, size: 15),
                      label: const Text('Settings-இல் HF Token சேர்க்க'),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_isGenerating)
            Container(
              height: 260,
              decoration: BoxDecoration(
                color: StudioColors.glassInputBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(
                      color: StudioColors.cyanAccent,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _statusMessage,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: StudioColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (_outputBytes != null) ...[
            GestureDetector(
              onTap: _openFullscreenViewer,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Image.memory(
                      _outputBytes!,
                      width: double.infinity,
                      fit: BoxFit.contain,
                    ),
                    Container(
                      margin: const EdgeInsets.all(8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.zoom_out_map, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Zoom',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: StudioColors.emeraldOk,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _saveToDeviceGallery,
                    icon: const Icon(Icons.save_alt, size: 18),
                    label: const Text(
                      'Save Gallery',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: StudioColors.cyanAccent,
                      side: BorderSide(
                        color: StudioColors.cyanAccent.withOpacity(0.6),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _useOutputAsInput,
                    icon: const Icon(Icons.edit, size: 17),
                    label: const Text('Use as Input'),
                  ),
                ),
              ],
            ),
          ] else
            Container(
              height: 170,
              decoration: BoxDecoration(
                color: StudioColors.glassInputBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.image_outlined,
                      size: 38,
                      color: StudioColors.textMuted,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'உருவாக்கிய Photo இங்கே தோன்றும்',
                      style: TextStyle(
                        color: StudioColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (recentPaths.isNotEmpty) ...[
            const Divider(height: 22, color: Colors.white12),
            const Text(
              'Recent Saved Photos (Tap to view)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StudioColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 70,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentPaths.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final path = recentPaths[i];
                  final isCurrent = path == _outputSavedPath;
                  return GestureDetector(
                    onTap: () async {
                      final bytes = await File(path).readAsBytes();
                      if (!mounted) return;
                      setState(() {
                        _outputBytes = bytes;
                        _outputSavedPath = path;
                        _statusMessage = 'Recent Photo திறக்கப்பட்டது';
                      });
                    },
                    child: Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isCurrent
                              ? StudioColors.cyanAccent
                              : Colors.white24,
                          width: isCurrent ? 2 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.file(File(path), fit: BoxFit.cover),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  // PART 4: Clean Settings (No OpenCL, No Threads, No TAESD, No VAE)
  Widget _buildSettingsTab() {
    final activeModel = CloudModelSpec.byId(_prefs.cloudModelId);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Aspect Ratio
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '4. Aspect Ratio (Photo அளவு)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: CloudAspect.all.map((a) {
                        final sel = _prefs.aspectId == a.id;
                        return GlassPill(
                          label: a.label,
                          selected: sel,
                          accent: StudioColors.cyanAccent,
                          onTap: () {
                            setState(() => _prefs.aspectId = a.id);
                            _savePrefs();
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Cloud Model Selector
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cloud Photorealistic Engine',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Input Photo கொடுத்தால் தானாக FLUX.1 Kontext Edit பயன்படும். புதிய Photo-க்கு கீழே உள்ள Engine-ஐத் தேர்ந்தெடுக்கலாம்.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: StudioColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...CloudModelSpec.textToImageModels.map((m) {
                      final selected = _prefs.cloudModelId == m.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _prefs.cloudModelId = m.id;
                              _prefs.steps = m.defaultSteps;
                            });
                            _savePrefs();
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: selected
                                  ? StudioColors.violetAccent.withOpacity(0.2)
                                  : Colors.white.withOpacity(0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? StudioColors.violetAccent
                                    : Colors.white.withOpacity(0.14),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  selected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  color: selected
                                      ? StudioColors.cyanAccent
                                      : StudioColors.textMuted,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        m.subtitle,
                                        style: const TextStyle(
                                          color: StudioColors.textSecondary,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Steps & Seed
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Quality Steps',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          '${_prefs.steps.clamp(activeModel.minSteps, activeModel.maxSteps)} steps',
                          style: const TextStyle(
                            color: StudioColors.cyanAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _prefs.steps
                          .clamp(activeModel.minSteps, activeModel.maxSteps)
                          .toDouble(),
                      min: activeModel.minSteps.toDouble(),
                      max: activeModel.maxSteps.toDouble(),
                      divisions: activeModel.maxSteps - activeModel.minSteps,
                      activeColor: StudioColors.cyanAccent,
                      onChanged: (v) {
                        setState(() => _prefs.steps = v.round());
                        _savePrefs();
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _seedController,
                            keyboardType: const TextInputType.numberWithOptions(
                              signed: true,
                            ),
                            onChanged: (_) => _savePrefs(),
                            style: const TextStyle(color: Colors.white),
                            decoration: glassInputDecoration(
                              label: 'Seed (-1 = Random ஒவ்வொரு முறையும் புதியது)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Reset to Random (-1)',
                          onPressed: () {
                            _seedController.text = '-1';
                            _savePrefs();
                          },
                          icon: const Icon(
                            Icons.casino_outlined,
                            color: StudioColors.cyanAccent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // HuggingFace Token (Optional)
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HuggingFace Token (Optional Free Quota Boost)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Token இல்லாமலும் இலவசமாக இயங்கும். இலவச daily quota முடிந்தால் மட்டும் உங்கள் free HuggingFace (hf_...) token இங்கே ஒட்டவும்.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: StudioColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _hfTokenController,
                      obscureText: true,
                      onChanged: (_) => _savePrefs(),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: glassInputDecoration(
                        label: 'hf_xxxxxxxxxxxxxxxxx (Optional)',
                        suffixIcon: _hfTokenController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _hfTokenController.clear();
                                  _tokenVerifyResult = null;
                                  _savePrefs();
                                  setState(() {});
                                },
                                icon: const Icon(
                                  Icons.close,
                                  size: 16,
                                  color: StudioColors.textMuted,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: StudioColors.cyanAccent,
                            foregroundColor: Colors.black,
                          ),
                          onPressed: _verifyingToken ? null : _verifyToken,
                          icon: _verifyingToken
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                )
                              : const Icon(Icons.verified_user_outlined, size: 16),
                          label: const Text('Verify Token'),
                        ),
                        const SizedBox(width: 10),
                        TextButton.icon(
                          onPressed: () async {
                            final uri = Uri.parse(
                              'https://huggingface.co/settings/tokens',
                            );
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.open_in_new, size: 15),
                          label: const Text('Get Free Token'),
                        ),
                      ],
                    ),
                    if (_tokenVerifyResult != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _tokenVerifyResult!,
                        style: TextStyle(
                          fontSize: 12,
                          color: _tokenVerifyResult!.contains('Verified')
                              ? StudioColors.emeraldOk
                              : StudioColors.amberWarn,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
