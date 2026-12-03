import 'package:flutter/material.dart';
import 'hf_downloader.dart';
import 'studio_catalog.dart';
import 'studio_theme.dart';

class StudioDownloadsTab extends StatefulWidget {
  final HfDownloadManager downloader;
  final String? activeModelPath;
  final String? activeTaesdPath;
  final String? activeVaePath;
  final String? activeLoraDirPath;
  final bool isEngineBusy;
  final Future<void> Function(HfModelEntry? entry, String filePath) onLoadModelFile;
  final Future<void> Function(String filePath, ModelAssetKind kind) onLoadAuxFile;
  final Future<void> Function(Map<ModelAssetKind, String> paths, HfModelEntry checkpointEntry)
      onBundleReady;

  const StudioDownloadsTab({
    super.key,
    required this.downloader,
    required this.activeModelPath,
    required this.activeTaesdPath,
    required this.activeVaePath,
    required this.activeLoraDirPath,
    required this.isEngineBusy,
    required this.onLoadModelFile,
    required this.onLoadAuxFile,
    required this.onBundleReady,
  });

  @override
  State<StudioDownloadsTab> createState() => _StudioDownloadsTabState();
}

class _StudioDownloadsTabState extends State<StudioDownloadsTab> {
  final TextEditingController _customUrlController = TextEditingController();
  ModelAssetKind _customKind = ModelAssetKind.checkpoint;

  @override
  void dispose() {
    _customUrlController.dispose();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _startBundle({
    required String title,
    required List<HfModelEntry> entries,
    required HfModelEntry checkpoint,
  }) async {
    final result = await widget.downloader.downloadBundle(
      bundleLabel: title,
      entries: entries,
    );
    if (result != null && result.containsKey(ModelAssetKind.checkpoint)) {
      await widget.onBundleReady(result, checkpoint);
    }
  }

  Future<void> _startCustomDownload() async {
    final raw = _customUrlController.text.trim();
    if (raw.isEmpty || !raw.startsWith('http')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Valid https:// HuggingFace URL உள்ளிடவும்')),
      );
      return;
    }
    final uri = Uri.tryParse(raw);
    String fileName = uri?.pathSegments.isNotEmpty == true
        ? uri!.pathSegments.last
        : 'custom_model.safetensors';
    if (fileName.contains('?')) {
      fileName = fileName.split('?').first;
    }
    if (!fileName.contains('.')) {
      fileName = '$fileName.safetensors';
    }
    final path = await widget.downloader.downloadFile(
      id: 'custom_${fileName.hashCode}',
      url: raw,
      fileName: fileName,
      kind: _customKind,
    );
    if (path != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Downloaded: $fileName')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.downloader,
      builder: (context, _) {
        final dl = widget.downloader;
        final sdxlLightning = StudioCatalog.checkpoints[0];
        final chilloutMix = StudioCatalog.checkpoints[2];
        final sdxlIndianLora = StudioCatalog.loras[0];
        final sd15IndianLora = StudioCatalog.loras[1];
        final taesdxl = StudioCatalog.taesds[0];
        final taesd15 = StudioCatalog.taesds[1];

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
          children: [
            // 1-Tap Honor X9c Bundles
            GlassCard(
              borderColor: StudioColors.violetAccent.withOpacity(0.55),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome,
                          color: StudioColors.cyanAccent, size: 18),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '1-Tap Honor X9c Auto Setup',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: StudioColors.emeraldOk.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(
                              color: StudioColors.emeraldOk.withOpacity(0.5)),
                        ),
                        child: const Text(
                          '12GB RAM Tuned',
                          style: TextStyle(
                              fontSize: 10.5,
                              color: StudioColors.emeraldOk,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Checkpoint + Indian Portrait LoRA + Fast TAESD மூன்றையும் ஒரே tap-ல் download செய்து auto-load செய்யும்.',
                    style: TextStyle(
                        fontSize: 12.5, color: StudioColors.textSecondary),
                  ),
                  if (dl.isBundleRunning || dl.bundleStatus.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: StudioColors.cyanAccent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: StudioColors.cyanAccent.withOpacity(0.4)),
                      ),
                      child: Row(
                        children: [
                          if (dl.isBundleRunning)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: StudioColors.cyanAccent,
                              ),
                            ),
                          if (dl.isBundleRunning) const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              dl.bundleStatus,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: StudioColors.violetAccent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: (dl.isBundleRunning || widget.isEngineBusy)
                          ? null
                          : () => _startBundle(
                                title: 'Indian RealVisXL V5.0 Lightning',
                                entries: [
                                  sdxlLightning,
                                  sdxlIndianLora,
                                  taesdxl,
                                ],
                                checkpoint: sdxlLightning,
                              ),
                      icon: const Icon(Icons.download, size: 17),
                      label: const Text(
                        'RealVisXL V5.0 Lightning + Indian LoRA (~3.25 GB)',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StudioColors.cyanAccent,
                        side: BorderSide(
                            color: StudioColors.cyanAccent.withOpacity(0.55)),
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: (dl.isBundleRunning || widget.isEngineBusy)
                          ? null
                          : () => _startBundle(
                                title: 'ChilloutMix SD 1.5 + Indian LoRA',
                                entries: [
                                  chilloutMix,
                                  sd15IndianLora,
                                  taesd15,
                                ],
                                checkpoint: chilloutMix,
                              ),
                      icon: const Icon(Icons.bolt, size: 16),
                      label: const Text(
                        'ChilloutMix SD1.5 + Indian LoRA Fast (~2.14 GB)',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Storage & Permission Info Card
            GlassCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.folder_open,
                          size: 16, color: StudioColors.cyanAccent),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Model Storage Folder',
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh local scan',
                        onPressed: () => dl.scanLocalModels(),
                        icon: const Icon(Icons.refresh,
                            size: 16, color: StudioColors.cyanAccent),
                      ),
                    ],
                  ),
                  Text(
                    dl.baseModelsDir.isEmpty
                        ? 'Resolving storage...'
                        : dl.baseModelsDir,
                    style: const TextStyle(
                        fontSize: 11.5, color: StudioColors.textMuted),
                  ),
                  if (!dl.hasAllFilesAccess) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '/sdcard/Download-ல் உள்ள பழைய models-ஐ scan செய்ய All Files Access கொடுக்கலாம் (optional).',
                            style: TextStyle(
                                fontSize: 11.5,
                                color: StudioColors.textSecondary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => dl.requestAllFilesPermission(),
                          child: const Text('Grant Access'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),
            _sectionHeader('Base Models (Checkpoints)', Icons.memory),
            const SizedBox(height: 8),
            ...StudioCatalog.checkpoints.map(_buildEntryCard),

            const SizedBox(height: 14),
            _sectionHeader('Indian Portrait LoRAs', Icons.face_retouching_natural),
            const SizedBox(height: 8),
            ...StudioCatalog.loras.map(_buildEntryCard),

            const SizedBox(height: 14),
            _sectionHeader(
                'TAESD Fast Decoders (Preview Speed)', Icons.bolt),
            const SizedBox(height: 8),
            ...StudioCatalog.taesds.map(_buildEntryCard),

            const SizedBox(height: 14),
            _sectionHeader(
                'Full VAEs (Maximum Sharpness & Eyes)', Icons.visibility),
            const SizedBox(height: 8),
            ...StudioCatalog.vaes.map(_buildEntryCard),

            const SizedBox(height: 14),
            // Custom HuggingFace URL Downloader
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.link,
                          size: 16, color: StudioColors.cyanAccent),
                      SizedBox(width: 8),
                      Text(
                        'Custom HuggingFace URL Download',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _customUrlController,
                    style: const TextStyle(fontSize: 12.5, color: Colors.white),
                    decoration: glassInputDecoration(
                      label: 'Direct .gguf or .safetensors URL',
                      hint: 'https://huggingface.co/.../resolve/main/model.gguf',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ModelAssetKind.values.map((kind) {
                      final label = switch (kind) {
                        ModelAssetKind.checkpoint => 'Checkpoint',
                        ModelAssetKind.lora => 'LoRA',
                        ModelAssetKind.taesd => 'TAESD',
                        ModelAssetKind.vae => 'VAE',
                      };
                      return GlassPill(
                        label: label,
                        selected: _customKind == kind,
                        onTap: () => setState(() => _customKind = kind),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: StudioColors.cyanAccent,
                        foregroundColor: const Color(0xFF022C36),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _startCustomDownload,
                      icon: const Icon(Icons.cloud_download, size: 16),
                      label: const Text(
                        'Download Custom File',
                        style: TextStyle(fontWeight: FontWeight.bold),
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

  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: StudioColors.cyanAccent),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildEntryCard(HfModelEntry entry) {
    final dl = widget.downloader;
    final task = dl.taskFor(entry.id);
    final downloadedPath = dl.findDownloadedPath(entry.fileName, entry.kind);
    final isDownloading = task?.status == DownloadStatus.downloading;
    final isLoaded = (downloadedPath != null) &&
        ((entry.kind == ModelAssetKind.checkpoint &&
                widget.activeModelPath == downloadedPath) ||
            (entry.kind == ModelAssetKind.taesd &&
                widget.activeTaesdPath == downloadedPath) ||
            (entry.kind == ModelAssetKind.vae &&
                widget.activeVaePath == downloadedPath));

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        borderColor: isLoaded
            ? StudioColors.emeraldOk.withOpacity(0.65)
            : downloadedPath != null
                ? StudioColors.cyanAccent.withOpacity(0.35)
                : StudioColors.glassBorder,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        entry.subtitle,
                        style: const TextStyle(
                            fontSize: 11.8, color: StudioColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (entry.badge.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: StudioColors.violetAccent.withOpacity(0.22),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(
                              color:
                                  StudioColors.violetAccent.withOpacity(0.5)),
                        ),
                        child: Text(
                          entry.badge,
                          style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      entry.sizeLabel,
                      style: const TextStyle(
                          fontSize: 11.5,
                          color: StudioColors.cyanAccent,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
            if (isDownloading && task != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: task.progress > 0 ? task.progress : null,
                  minHeight: 7,
                  backgroundColor: Colors.white.withOpacity(0.1),
                  color: StudioColors.cyanAccent,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_formatBytes(task.downloadedBytes)} / ${_formatBytes(task.totalBytes)} (${(task.progress * 100).toStringAsFixed(0)}%)',
                    style: const TextStyle(
                        fontSize: 11.5, color: StudioColors.textSecondary),
                  ),
                  Text(
                    task.speedLabel,
                    style: const TextStyle(
                        fontSize: 11.5,
                        color: StudioColors.emeraldOk,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
            if (task?.status == DownloadStatus.error &&
                task?.errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                task!.errorMessage!,
                style: const TextStyle(
                    fontSize: 11.5, color: StudioColors.roseError),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                if (downloadedPath == null && !isDownloading)
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: StudioColors.violetAccent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(42),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => dl.downloadEntry(entry),
                      icon: const Icon(Icons.download, size: 15),
                      label: Text(
                        task?.status == DownloadStatus.cancelled ||
                                task?.status == DownloadStatus.error
                            ? 'Resume Download'
                            : 'Download',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                if (isDownloading)
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StudioColors.roseError,
                        side: BorderSide(
                            color: StudioColors.roseError.withOpacity(0.6)),
                        minimumSize: const Size.fromHeight(42),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => dl.cancelDownload(entry.id),
                      icon: const Icon(Icons.close, size: 15),
                      label: const Text('Pause / Cancel',
                          style: TextStyle(fontSize: 12.5)),
                    ),
                  ),
                if (downloadedPath != null) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isLoaded
                            ? StudioColors.emeraldOk
                            : StudioColors.cyanAccent,
                        foregroundColor: const Color(0xFF041C24),
                        minimumSize: const Size.fromHeight(42),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: widget.isEngineBusy
                          ? null
                          : () async {
                              if (entry.kind == ModelAssetKind.checkpoint) {
                                await widget.onLoadModelFile(
                                    entry, downloadedPath);
                              } else {
                                await widget.onLoadAuxFile(
                                    downloadedPath, entry.kind);
                              }
                            },
                      icon: Icon(
                        isLoaded ? Icons.check_circle : Icons.play_arrow,
                        size: 15,
                      ),
                      label: Text(
                        isLoaded
                            ? 'Active Loaded'
                            : (entry.kind == ModelAssetKind.lora
                                ? 'Enable LoRA Folder'
                                : 'Load in Studio'),
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Delete file',
                    style: IconButton.styleFrom(
                      backgroundColor: StudioColors.roseError.withOpacity(0.15),
                    ),
                    onPressed: isDownloading
                        ? null
                        : () => dl.deleteLocalFile(downloadedPath),
                    icon: const Icon(Icons.delete_outline,
                        size: 16, color: StudioColors.roseError),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
