import 'ffi_bindings.dart';

enum ModelAssetKind {
  checkpoint,
  lora,
  taesd,
  vae,
}

enum ModelFamily {
  sdxl,
  sd15,
  all,
}

class HfModelEntry {
  final String id;
  final String title;
  final String subtitle;
  final String fileName;
  final String downloadUrl;
  final int approxBytes;
  final String sizeLabel;
  final ModelAssetKind kind;
  final ModelFamily family;
  final bool isDistilled;
  final int defaultSteps;
  final double defaultCfg;
  final String defaultSampler;
  final SDType recommendedQuant;
  final String badge;
  final String? loraTriggerTag;

  const HfModelEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.fileName,
    required this.downloadUrl,
    required this.approxBytes,
    required this.sizeLabel,
    required this.kind,
    required this.family,
    this.isDistilled = false,
    this.defaultSteps = 20,
    this.defaultCfg = 5.0,
    this.defaultSampler = 'dpm++2m',
    this.recommendedQuant = SDType.SD_TYPE_Q4_0,
    this.badge = '',
    this.loraTriggerTag,
  });
}

class DetectedModelMeta {
  final bool isDistilled;
  final bool isSdxl;
  final int recommendedSteps;
  final double recommendedCfg;
  final String recommendedSampler;
  final SDType recommendedQuant;

  const DetectedModelMeta({
    required this.isDistilled,
    required this.isSdxl,
    required this.recommendedSteps,
    required this.recommendedCfg,
    required this.recommendedSampler,
    required this.recommendedQuant,
  });
}

class StudioCatalog {
  static const List<HfModelEntry> checkpoints = [
    HfModelEntry(
      id: 'realvis_v5_lightning_q4ks',
      title: 'RealVisXL V5.0 Lightning (GGUF)',
      subtitle: 'Honor X9c 12GB Best • 4–8 steps distilled • CFG 1.0 locked, No Negative needed',
      fileName: 'realvisxl-v5.0-lightning-Q4_K_S.gguf',
      downloadUrl:
          'https://huggingface.co/off-grid-ai/realvisxl-v5.0-lightning-GGUF/resolve/main/realvisxl-v5.0-lightning-Q4_K_S.gguf?download=true',
      approxBytes: 2797755008,
      sizeLabel: '2.60 GB',
      kind: ModelAssetKind.checkpoint,
      family: ModelFamily.sdxl,
      isDistilled: true,
      defaultSteps: 6,
      defaultCfg: 1.0,
      defaultSampler: 'euler',
      recommendedQuant: SDType.SD_TYPE_Q4_0,
      badge: 'Honor X9c Best',
    ),
    HfModelEntry(
      id: 'realvis_v5_q4ks',
      title: 'RealVisXL V5.0 Standard (GGUF)',
      subtitle: 'Studio SDXL realism • 18–25 steps • Short negative (≤6 tags)',
      fileName: 'realvisxl-v5.0-Q4_K_S.gguf',
      downloadUrl:
          'https://huggingface.co/off-grid-ai/realvisxl-v5.0-GGUF/resolve/main/realvisxl-v5.0-Q4_K_S.gguf?download=true',
      approxBytes: 2797755008,
      sizeLabel: '2.60 GB',
      kind: ModelAssetKind.checkpoint,
      family: ModelFamily.sdxl,
      isDistilled: false,
      defaultSteps: 20,
      defaultCfg: 5.0,
      defaultSampler: 'dpm++2m',
      recommendedQuant: SDType.SD_TYPE_Q4_0,
      badge: 'SDXL Studio',
    ),
    HfModelEntry(
      id: 'chilloutmix_sd15',
      title: 'ChilloutMix NiPruned (SD 1.5)',
      subtitle: 'Fastest South-Asian/Indian skin tone model • Great at 512×768 on phone',
      fileName: 'chilloutmix_NiPrunedFp16Fix.safetensors',
      downloadUrl:
          'https://huggingface.co/digiplay/chilloutmix_NiPrunedFp16Fix/resolve/main/chilloutmix_NiPrunedFp16Fix.safetensors?download=true',
      approxBytes: 2132626071,
      sizeLabel: '1.99 GB',
      kind: ModelAssetKind.checkpoint,
      family: ModelFamily.sd15,
      isDistilled: false,
      defaultSteps: 18,
      defaultCfg: 6.5,
      defaultSampler: 'dpm++2m',
      recommendedQuant: SDType.SD_TYPE_Q4_0,
      badge: 'Fast Asian/Indian',
    ),
    HfModelEntry(
      id: 'realistic_vision_v51',
      title: 'Realistic Vision V5.1 (SD 1.5)',
      subtitle: 'Crisp DSLR skin pores & natural lighting • Very fast on CPU/OpenCL',
      fileName: 'Realistic_Vision_V5.1_fp16-no-ema.safetensors',
      downloadUrl:
          'https://huggingface.co/SG161222/Realistic_Vision_V5.1_noVAE/resolve/main/Realistic_Vision_V5.1_fp16-no-ema.safetensors?download=true',
      approxBytes: 2132625856,
      sizeLabel: '1.99 GB',
      kind: ModelAssetKind.checkpoint,
      family: ModelFamily.sd15,
      isDistilled: false,
      defaultSteps: 20,
      defaultCfg: 6.0,
      defaultSampler: 'dpm++2m',
      recommendedQuant: SDType.SD_TYPE_Q4_0,
      badge: 'DSLR SD 1.5',
    ),
    HfModelEntry(
      id: 'realvis_v5_fp16',
      title: 'RealVisXL V5.0 FP16 (Full Unquantized)',
      subtitle: 'Max raw weights (heavy RAM ~7GB • use Q4_0 load quant for 12GB phone)',
      fileName: 'RealVisXL_V5.0_fp16.safetensors',
      downloadUrl:
          'https://huggingface.co/SG161222/RealVisXL_V5.0/resolve/main/RealVisXL_V5.0_fp16.safetensors?download=true',
      approxBytes: 6938065488,
      sizeLabel: '6.46 GB',
      kind: ModelAssetKind.checkpoint,
      family: ModelFamily.sdxl,
      isDistilled: false,
      defaultSteps: 20,
      defaultCfg: 5.0,
      defaultSampler: 'dpm++2m',
      recommendedQuant: SDType.SD_TYPE_Q4_0,
      badge: 'Heavy FP16',
    ),
  ];

  static const List<HfModelEntry> loras = [
    HfModelEntry(
      id: 'lora_sdxl_indian',
      title: 'SDXL Indian Woman Portrait LoRA',
      subtitle: 'Authentic South-Asian facial features & natural skin tone for RealVisXL',
      fileName: 'SDXL-nidani-indian-woman.safetensors',
      downloadUrl:
          'https://huggingface.co/nirbhayfaaya/Lora-Pretrained/resolve/main/SDXL-nidani-indian-woman.safetensors?download=true',
      approxBytes: 681233236,
      sizeLabel: '650 MB',
      kind: ModelAssetKind.lora,
      family: ModelFamily.sdxl,
      badge: 'Indian Face SDXL',
      loraTriggerTag: '<lora:SDXL-nidani-indian-woman:0.65>',
    ),
    HfModelEntry(
      id: 'lora_sd15_indian',
      title: 'SD 1.5 Indian Woman Portrait LoRA',
      subtitle: 'Indian portrait detail enhancer for ChilloutMix / Realistic Vision V5.1',
      fileName: 'sd15-idnain-indian-woman.safetensors',
      downloadUrl:
          'https://huggingface.co/nirbhayfaaya/Lora-Pretrained/resolve/main/sd15-idnain-indian-woman.safetensors?download=true',
      approxBytes: 151000000,
      sizeLabel: '~144 MB',
      kind: ModelAssetKind.lora,
      family: ModelFamily.sd15,
      badge: 'Indian Face SD1.5',
      loraTriggerTag: '<lora:sd15-idnain-indian-woman:0.65>',
    ),
  ];

  static const List<HfModelEntry> taesds = [
    HfModelEntry(
      id: 'taesdxl',
      title: 'TAESDXL Fast Decoder (SDXL)',
      subtitle: 'Decodes SDXL images in ~1 sec & saves RAM (slight softness vs Full VAE)',
      fileName: 'taesdxl_full.safetensors',
      downloadUrl:
          'https://huggingface.co/madebyollin/taesdxl/resolve/main/diffusion_pytorch_model.safetensors?download=true',
      approxBytes: 9793292,
      sizeLabel: '9.3 MB',
      kind: ModelAssetKind.taesd,
      family: ModelFamily.sdxl,
      badge: 'Fast Preview',
    ),
    HfModelEntry(
      id: 'taesd_sd15',
      title: 'TAESD Fast Decoder (SD 1.5)',
      subtitle: 'Decodes SD 1.5 images rapidly with minimal RAM overhead',
      fileName: 'taesd_full.safetensors',
      downloadUrl:
          'https://huggingface.co/madebyollin/taesd/resolve/main/diffusion_pytorch_model.safetensors?download=true',
      approxBytes: 9793292,
      sizeLabel: '9.3 MB',
      kind: ModelAssetKind.taesd,
      family: ModelFamily.sd15,
      badge: 'Fast Preview',
    ),
  ];

  static const List<HfModelEntry> vaes = [
    HfModelEntry(
      id: 'vae_sdxl_fp16',
      title: 'SDXL VAE FP16-Fix (Crisp Final HQ)',
      subtitle: 'Fixes NaN/black image blocks & gives razor-sharp eyes/skin pores',
      fileName: 'sdxl_vae.safetensors',
      downloadUrl:
          'https://huggingface.co/madebyollin/sdxl-vae-fp16-fix/resolve/main/sdxl_vae.safetensors?download=true',
      approxBytes: 334600000,
      sizeLabel: '319 MB',
      kind: ModelAssetKind.vae,
      family: ModelFamily.sdxl,
      badge: 'HQ Fix',
    ),
    HfModelEntry(
      id: 'vae_sd15_mse',
      title: 'SD 1.5 VAE FT-MSE (Crisp Portrait)',
      subtitle: 'Removes hazy/washed look & improves hands/eyes for SD 1.5',
      fileName: 'vae-ft-mse-840000-ema-pruned.safetensors',
      downloadUrl:
          'https://huggingface.co/stabilityai/sd-vae-ft-mse-original/resolve/main/vae-ft-mse-840000-ema-pruned.safetensors?download=true',
      approxBytes: 334600000,
      sizeLabel: '319 MB',
      kind: ModelAssetKind.vae,
      family: ModelFamily.sd15,
      badge: 'HQ SD 1.5',
    ),
  ];

  static List<HfModelEntry> get allEntries =>
      [...checkpoints, ...loras, ...taesds, ...vaes];

  static DetectedModelMeta detectModelMetadata(String filePath) {
    final name = filePath.split('/').last.toLowerCase();
    final isDistilled = name.contains('lightning') ||
        name.contains('turbo') ||
        name.contains('dmd2') ||
        name.contains('lcm') ||
        name.contains('hyper');
    final isSdxl = name.contains('xl') ||
        name.contains('realvis') ||
        name.contains('juggernaut') ||
        name.contains('pony') ||
        name.contains('sdxl');

    return DetectedModelMeta(
      isDistilled: isDistilled,
      isSdxl: isSdxl,
      recommendedSteps: isDistilled ? 6 : 20,
      recommendedCfg: isDistilled ? 1.0 : (isSdxl ? 5.0 : 6.5),
      recommendedSampler: isDistilled ? 'euler' : 'dpm++2m',
      recommendedQuant:
          name.endsWith('.gguf') ? SDType.NONE : SDType.SD_TYPE_Q4_0,
    );
  }
}
