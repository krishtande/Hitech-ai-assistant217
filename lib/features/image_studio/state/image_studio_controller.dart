import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/image_studio/services/image_filter_service.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';

class GeneratedImageItem {
  final String id;
  final String prompt;
  final AiImageStyle style;
  final AiAspectRatio aspectRatio;
  final Uint8List bytes;
  final String provider;
  final String model;
  final bool isMock;
  final DateTime createdAt;

  const GeneratedImageItem({
    required this.id,
    required this.prompt,
    required this.style,
    required this.aspectRatio,
    required this.bytes,
    this.provider = 'gemini',
    this.model = 'imagen-3.0',
    this.isMock = false,
    required this.createdAt,
  });
}

class ImageEditStep {
  final String id;
  final String instruction;
  final String finalInstruction;
  final Uint8List inputBytes;
  final Uint8List outputBytes;
  final String provider;
  final String model;
  final bool isMock;
  final int latencyMs;
  final DateTime timestamp;

  const ImageEditStep({
    required this.id,
    required this.instruction,
    required this.finalInstruction,
    required this.inputBytes,
    required this.outputBytes,
    required this.provider,
    required this.model,
    required this.isMock,
    required this.latencyMs,
    required this.timestamp,
  });
}

class ImageStudioState {
  final int activeTab; // 0=Studio / Generator & Editor, 1=Enhancer, 2=Filters & Canvas

  // ─── Studio / Generator State ───
  final String prompt;
  final AiImageStyle selectedStyle;
  final AiAspectRatio selectedAspectRatio;
  final bool magicPrompt;
  final int variants;
  final bool isGenerating;
  final bool isEditing;
  final String? generationError;
  final Uint8List? lastGeneratedBytes;
  final Uint8List? originalBeforeBytes;
  final String? lastGeneratedUrl;
  final List<Uint8List> variantsList;
  final int selectedVariantIndex;

  // ─── Telemetry & Debug ───
  final String activeProvider;
  final String activeModel;
  final int activeSeed;
  final String finalPrompt;
  final String negativePrompt;
  final bool isMock;
  final int latencyMs;
  final int? quotaRemaining;
  final bool showDebugPanel;

  // ─── Interactive Tool Modes ───
  final bool showBeforeAfter;
  final bool showInpaintingEditor;
  final Uint8List? activeInpaintingMask;

  // ─── Edit History & Iterative Mode ───
  final Uint8List? sourceReferenceImageBytes;
  final String detectedIntent; // 'GENERATE_NEW' | 'EDIT_UPLOADED' | 'CONTINUE_EDIT'
  final List<ImageEditStep> editSteps;
  final List<GeneratedImageItem> history;

  // ─── Enhancer State ───
  final Uint8List? enhancerImageBytes;
  final int enhancementMode; // 0=Clarity/De-blur, 1=HDR, 2=Color, 3=Denoise
  final double enhancementIntensity; // 0.0 to 1.0
  final double splitSliderPosition; // 0.0 to 1.0

  // ─── Canvas / Filter Editor State ───
  final Uint8List? editorImageBytes;
  final StudioImageFilter editorFilter;
  final double brightness;
  final double contrast;
  final double saturation;
  final double warmth;
  final double clarity;
  final int rotationTurns;
  final bool flipHorizontal;
  final bool flipVertical;
  final bool isDrawingActive;
  final List<DrawingStroke> strokes;
  final Color activeBrushColor;
  final double activeBrushWidth;
  final double vignetteIntensity;
  final String overlayText;
  final Color overlayTextColor;
  final double overlayTextSize;
  final String overlayTextPosition;
  final bool showWatermark;
  final String activeAspectRatio;

  const ImageStudioState({
    this.activeTab = 0,
    this.prompt = '',
    this.selectedStyle = AiImageStyle.photorealistic,
    this.selectedAspectRatio = AiAspectRatio.square,
    this.magicPrompt = true,
    this.variants = 1,
    this.isGenerating = false,
    this.isEditing = false,
    this.generationError,
    this.lastGeneratedBytes,
    this.originalBeforeBytes,
    this.lastGeneratedUrl,
    this.variantsList = const [],
    this.selectedVariantIndex = 0,
    this.activeProvider = 'pollinations',
    this.activeModel = 'flux',
    this.activeSeed = 0,
    this.finalPrompt = '',
    this.negativePrompt = '',
    this.isMock = false,
    this.latencyMs = 0,
    this.quotaRemaining,
    this.showDebugPanel = false,
    this.showBeforeAfter = false,
    this.showInpaintingEditor = false,
    this.activeInpaintingMask,
    this.sourceReferenceImageBytes,
    this.detectedIntent = 'GENERATE_NEW',
    this.editSteps = const [],
    this.history = const [],
    this.enhancerImageBytes,
    this.enhancementMode = 0,
    this.enhancementIntensity = 0.85,
    this.splitSliderPosition = 0.50,
    this.editorImageBytes,
    this.editorFilter = StudioImageFilter.none,
    this.brightness = 0.0,
    this.contrast = 0.0,
    this.saturation = 1.0,
    this.warmth = 0.0,
    this.clarity = 0.0,
    this.rotationTurns = 0,
    this.flipHorizontal = false,
    this.flipVertical = false,
    this.isDrawingActive = false,
    this.strokes = const [],
    this.activeBrushColor = AppColors.champagneGold,
    this.activeBrushWidth = 4.0,
    this.vignetteIntensity = 0.0,
    this.overlayText = '',
    this.overlayTextColor = AppColors.champagneGold,
    this.overlayTextSize = 22.0,
    this.overlayTextPosition = 'bottomCenter',
    this.showWatermark = false,
    this.activeAspectRatio = 'Original',
  });

  ImageStudioState copyWith({
    int? activeTab,
    String? prompt,
    AiImageStyle? selectedStyle,
    AiAspectRatio? selectedAspectRatio,
    bool? magicPrompt,
    int? variants,
    bool? isGenerating,
    bool? isEditing,
    String? generationError,
    Uint8List? lastGeneratedBytes,
    Uint8List? originalBeforeBytes,
    String? lastGeneratedUrl,
    List<Uint8List>? variantsList,
    int? selectedVariantIndex,
    String? activeProvider,
    String? activeModel,
    int? activeSeed,
    String? finalPrompt,
    String? negativePrompt,
    bool? isMock,
    int? latencyMs,
    int? quotaRemaining,
    bool? showDebugPanel,
    bool? showBeforeAfter,
    bool? showInpaintingEditor,
    Uint8List? activeInpaintingMask,
    Uint8List? sourceReferenceImageBytes,
    String? detectedIntent,
    List<ImageEditStep>? editSteps,
    List<GeneratedImageItem>? history,
    Uint8List? enhancerImageBytes,
    int? enhancementMode,
    double? enhancementIntensity,
    double? splitSliderPosition,
    Uint8List? editorImageBytes,
    StudioImageFilter? editorFilter,
    double? brightness,
    double? contrast,
    double? saturation,
    double? warmth,
    double? clarity,
    int? rotationTurns,
    bool? flipHorizontal,
    bool? flipVertical,
    bool? isDrawingActive,
    List<DrawingStroke>? strokes,
    Color? activeBrushColor,
    double? activeBrushWidth,
    double? vignetteIntensity,
    String? overlayText,
    Color? overlayTextColor,
    double? overlayTextSize,
    String? overlayTextPosition,
    bool? showWatermark,
    String? activeAspectRatio,
    bool clearCanvas = false,
    bool clearSource = false,
    bool clearInpainting = false,
  }) {
    return ImageStudioState(
      activeTab: activeTab ?? this.activeTab,
      prompt: prompt ?? this.prompt,
      selectedStyle: selectedStyle ?? this.selectedStyle,
      selectedAspectRatio: selectedAspectRatio ?? this.selectedAspectRatio,
      magicPrompt: magicPrompt ?? this.magicPrompt,
      variants: variants ?? this.variants,
      isGenerating: isGenerating ?? this.isGenerating,
      isEditing: isEditing ?? this.isEditing,
      generationError: generationError,
      lastGeneratedBytes: clearCanvas ? null : (lastGeneratedBytes ?? this.lastGeneratedBytes),
      originalBeforeBytes: clearCanvas ? null : (originalBeforeBytes ?? this.originalBeforeBytes),
      lastGeneratedUrl: clearCanvas ? null : (lastGeneratedUrl ?? this.lastGeneratedUrl),
      variantsList: clearCanvas ? const [] : (variantsList ?? this.variantsList),
      selectedVariantIndex: selectedVariantIndex ?? this.selectedVariantIndex,
      activeProvider: activeProvider ?? this.activeProvider,
      activeModel: activeModel ?? this.activeModel,
      activeSeed: activeSeed ?? this.activeSeed,
      finalPrompt: finalPrompt ?? this.finalPrompt,
      negativePrompt: negativePrompt ?? this.negativePrompt,
      isMock: clearCanvas ? false : (isMock ?? this.isMock),
      latencyMs: latencyMs ?? this.latencyMs,
      quotaRemaining: quotaRemaining ?? this.quotaRemaining,
      showDebugPanel: showDebugPanel ?? this.showDebugPanel,
      showBeforeAfter: clearCanvas ? false : (showBeforeAfter ?? this.showBeforeAfter),
      showInpaintingEditor: clearCanvas ? false : (showInpaintingEditor ?? this.showInpaintingEditor),
      activeInpaintingMask: (clearCanvas || clearInpainting) ? null : (activeInpaintingMask ?? this.activeInpaintingMask),
      sourceReferenceImageBytes: (clearCanvas || clearSource) ? null : (sourceReferenceImageBytes ?? this.sourceReferenceImageBytes),
      detectedIntent: clearCanvas ? 'GENERATE_NEW' : (detectedIntent ?? this.detectedIntent),
      editSteps: editSteps ?? this.editSteps,
      history: history ?? this.history,
      enhancerImageBytes: enhancerImageBytes ?? this.enhancerImageBytes,
      enhancementMode: enhancementMode ?? this.enhancementMode,
      enhancementIntensity: enhancementIntensity ?? this.enhancementIntensity,
      splitSliderPosition: splitSliderPosition ?? this.splitSliderPosition,
      editorImageBytes: editorImageBytes ?? this.editorImageBytes,
      editorFilter: editorFilter ?? this.editorFilter,
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      warmth: warmth ?? this.warmth,
      clarity: clarity ?? this.clarity,
      rotationTurns: rotationTurns ?? this.rotationTurns,
      flipHorizontal: flipHorizontal ?? this.flipHorizontal,
      flipVertical: flipVertical ?? this.flipVertical,
      isDrawingActive: isDrawingActive ?? this.isDrawingActive,
      strokes: strokes ?? this.strokes,
      activeBrushColor: activeBrushColor ?? this.activeBrushColor,
      activeBrushWidth: activeBrushWidth ?? this.activeBrushWidth,
      vignetteIntensity: vignetteIntensity ?? this.vignetteIntensity,
      overlayText: overlayText ?? this.overlayText,
      overlayTextColor: overlayTextColor ?? this.overlayTextColor,
      overlayTextSize: overlayTextSize ?? this.overlayTextSize,
      overlayTextPosition: overlayTextPosition ?? this.overlayTextPosition,
      showWatermark: showWatermark ?? this.showWatermark,
      activeAspectRatio: activeAspectRatio ?? this.activeAspectRatio,
    );
  }
}

class ImageStudioNotifier extends StateNotifier<ImageStudioState> {
  final Ref? _ref;

  ImageStudioNotifier([this._ref]) : super(const ImageStudioState());

  void setTab(int index) => state = state.copyWith(activeTab: index);
  void setActiveTab(int index) => setTab(index);

  // ─── Studio Controls ───
  void setPrompt(String p) {
    state = state.copyWith(prompt: p);
    _autoUpdateIntent(p);
  }

  void setStyle(AiImageStyle s) => state = state.copyWith(selectedStyle: s);
  void setAspectRatio(AiAspectRatio r) => state = state.copyWith(selectedAspectRatio: r);
  void setMagicPrompt(bool val) => state = state.copyWith(magicPrompt: val);
  void setVariants(int v) => state = state.copyWith(variants: v.clamp(1, 4));
  void toggleDebugPanel() => state = state.copyWith(showDebugPanel: !state.showDebugPanel);
  void toggleBeforeAfter() => state = state.copyWith(showBeforeAfter: !state.showBeforeAfter);
  void toggleInpainting() => state = state.copyWith(showInpaintingEditor: !state.showInpaintingEditor);
  void setInpaintingMask(Uint8List? mask) => state = state.copyWith(activeInpaintingMask: mask);

  void selectVariant(int index) {
    if (index >= 0 && index < state.variantsList.length) {
      final selectedBytes = state.variantsList[index];
      state = state.copyWith(
        selectedVariantIndex: index,
        lastGeneratedBytes: selectedBytes,
      );
    }
  }

  void resetCanvas() {
    state = state.copyWith(
      clearCanvas: true,
      clearSource: true,
      clearInpainting: true,
      prompt: '',
      detectedIntent: 'GENERATE_NEW',
      isMock: false,
      generationError: null,
      showBeforeAfter: false,
      showInpaintingEditor: false,
      finalPrompt: '',
      negativePrompt: '',
    );
  }

  void setSourceReferenceImage(Uint8List? bytes) {
    state = state.copyWith(
      sourceReferenceImageBytes: bytes,
      originalBeforeBytes: bytes,
      detectedIntent: bytes != null ? 'EDIT_UPLOADED' : 'GENERATE_NEW',
    );
  }

  void clearSourceImage() {
    state = state.copyWith(
      clearSource: true,
      clearInpainting: true,
      detectedIntent: 'GENERATE_NEW',
      showBeforeAfter: false,
    );
  }

  void _autoUpdateIntent(String prompt) {
    final lower = prompt.toLowerCase().trim();

    // Check if user explicitly wants a fresh image
    if (lower.contains('new image') ||
        lower.contains('start over') ||
        lower.contains('fresh image') ||
        lower.contains('naya') ||
        lower.contains('nai image') ||
        lower.contains('reset')) {
      if (state.detectedIntent != 'GENERATE_NEW') {
        state = state.copyWith(detectedIntent: 'GENERATE_NEW');
      }
      return;
    }

    // Check for explicit editing action keywords
    final editKeywords = [
      'edit', 'change', 'replace', 'remove', 'add to', 'turn into', 'convert',
      'make background', 'modify', 'filter', 'inpaint', 'retouch', 'enhance',
      'badlo', 'hatao', 'jodo', 'rang badlo', 'subah', 'raat', 'night mode',
      'sunset', 'vintage', 'sepia', 'b&w', 'black and white'
    ];
    final hasEditKeyword = editKeywords.any((kw) => lower.contains(kw));

    if (state.activeInpaintingMask != null || (state.sourceReferenceImageBytes != null && hasEditKeyword)) {
      if (state.detectedIntent != 'EDIT_UPLOADED') {
        state = state.copyWith(detectedIntent: 'EDIT_UPLOADED');
      }
    } else if (hasEditKeyword && state.lastGeneratedBytes != null) {
      if (state.detectedIntent != 'CONTINUE_EDIT') {
        state = state.copyWith(detectedIntent: 'CONTINUE_EDIT');
      }
    } else {
      // By default, generating a new visual from prompt
      if (state.detectedIntent != 'GENERATE_NEW') {
        state = state.copyWith(detectedIntent: 'GENERATE_NEW');
      }
    }
  }

  // ─── Generation & Edit Dispatcher ───
  Future<void> submitAction() async {
    final prompt = state.prompt.trim();
    if (prompt.isEmpty || state.isGenerating || state.isEditing) return;

    // Check if target is an image edit
    final isEditMode = (state.detectedIntent == 'CONTINUE_EDIT' || state.detectedIntent == 'EDIT_UPLOADED') &&
        (state.sourceReferenceImageBytes != null || state.lastGeneratedBytes != null);

    if (isEditMode) {
      await editCurrentImage();
    } else {
      await generateImage();
    }
  }

  bool get _isOffline {
    if (_ref == null) return false;
    try {
      return _ref.read(connectivityProvider).isOffline;
    } catch (_) {
      return false;
    }
  }

  Future<void> generateImage() async {
    final prompt = state.prompt.trim();
    if (prompt.isEmpty || state.isGenerating) return;

    if (_isOffline) {
      state = state.copyWith(
        isGenerating: false,
        generationError:
            'Offline Mode: AI Image Generation internet maangta hai. Internet connect hone par dubara try karein.',
      );
      return;
    }

    state = state.copyWith(
      isGenerating: true,
      generationError: null,
      showBeforeAfter: false,
      showInpaintingEditor: false,
      isMock: false,
    );

    try {
      final results = await ImageGeneratorService.generateVariants(
        prompt: prompt,
        style: state.selectedStyle,
        aspectRatio: state.selectedAspectRatio,
        variants: state.variants,
      );

      if (results.isEmpty) throw Exception('No image returned by provider');

      final first = results.first;
      final byteList = results.map((r) => r.bytes).toList();

      final newItem = GeneratedImageItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        prompt: prompt,
        style: state.selectedStyle,
        aspectRatio: state.selectedAspectRatio,
        bytes: first.bytes,
        provider: first.provider,
        model: first.model,
        isMock: first.isMock,
        createdAt: DateTime.now(),
      );

      state = state.copyWith(
        isGenerating: false,
        lastGeneratedBytes: first.bytes,
        originalBeforeBytes: first.bytes,
        variantsList: byteList,
        selectedVariantIndex: 0,
        activeProvider: first.provider,
        activeModel: first.model,
        activeSeed: first.seed,
        finalPrompt: first.finalPrompt,
        negativePrompt: first.negativePrompt,
        isMock: first.isMock,
        latencyMs: first.latencyMs,
        quotaRemaining: first.quotaRemaining,
        history: [newItem, ...state.history],
      );
    } catch (e) {
      state = state.copyWith(
        isGenerating: false,
        generationError: 'Could not generate image: ${e.toString()}',
      );
    }
  }

  Future<void> editCurrentImage() async {
    final instruction = state.prompt.trim();
    final targetBytes = state.sourceReferenceImageBytes ?? state.lastGeneratedBytes;
    if (instruction.isEmpty || targetBytes == null || state.isEditing) return;

    if (_isOffline) {
      state = state.copyWith(
        isEditing: false,
        generationError:
            'Offline Mode: Creative AI Image Editing ke liye internet zaroori hai. Online aane par retry karein.',
      );
      return;
    }

    state = state.copyWith(isEditing: true, generationError: null);

    try {
      final res = await ImageGeneratorService.editImage(
        imageBytes: targetBytes,
        instruction: instruction,
        maskBytes: state.activeInpaintingMask,
      );

      final step = ImageEditStep(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        instruction: instruction,
        finalInstruction: res.finalInstruction,
        inputBytes: targetBytes,
        outputBytes: res.image,
        provider: res.provider,
        model: res.model,
        isMock: res.isMock,
        latencyMs: res.latencyMs,
        timestamp: DateTime.now(),
      );

      state = state.copyWith(
        isEditing: false,
        originalBeforeBytes: targetBytes,
        lastGeneratedBytes: res.image,
        activeProvider: res.provider,
        activeModel: res.model,
        finalPrompt: res.finalInstruction,
        isMock: res.isMock,
        latencyMs: res.latencyMs,
        editSteps: [...state.editSteps, step],
        showBeforeAfter: true,
        showInpaintingEditor: false,
        activeInpaintingMask: null,
      );
    } catch (e) {
      state = state.copyWith(
        isEditing: false,
        generationError: 'Image edit failed: ${e.toString()}',
      );
    }
  }

  Future<void> describeActiveImage() async {
    final targetBytes = state.sourceReferenceImageBytes ?? state.lastGeneratedBytes;
    if (targetBytes == null) return;

    if (_isOffline) {
      state = state.copyWith(
        generationError:
            'Offline Mode: Image analysis ke liye internet zaroori hai. Online aane par retry karein.',
      );
      return;
    }

    try {
      final res = await ImageGeneratorService.describeImage(imageBytes: targetBytes);
      state = state.copyWith(prompt: res.prompt);
    } catch (e) {
      debugPrint('[ImageStudioNotifier] Describe failed: $e');
    }
  }

  // ─── Enhancer Actions ───
  void setEnhancerImage(Uint8List bytes) {
    state = state.copyWith(
      enhancerImageBytes: bytes,
      activeTab: 1,
    );
  }

  void setEnhancementMode(int mode) => state = state.copyWith(enhancementMode: mode);
  void setEnhancementIntensity(double val) => state = state.copyWith(enhancementIntensity: val.clamp(0.0, 1.0));
  void setSplitSliderPosition(double pos) => state = state.copyWith(splitSliderPosition: pos.clamp(0.0, 1.0));

  // ─── Editor Actions ───
  void setEditorImage(Uint8List bytes) {
    state = state.copyWith(
      editorImageBytes: bytes,
      activeTab: 2,
      strokes: [],
      rotationTurns: 0,
      flipHorizontal: false,
      flipVertical: false,
    );
  }

  void setFilter(StudioImageFilter f) => state = state.copyWith(editorFilter: f);
  void setBrightness(double b) => state = state.copyWith(brightness: b);
  void setContrast(double c) => state = state.copyWith(contrast: c);
  void setSaturation(double s) => state = state.copyWith(saturation: s);
  void setWarmth(double w) => state = state.copyWith(warmth: w);
  void setClarity(double cl) => state = state.copyWith(clarity: cl);

  void rotateClockwise() {
    state = state.copyWith(rotationTurns: (state.rotationTurns + 1) % 4);
  }

  void rotateCounterClockwise() {
    state = state.copyWith(rotationTurns: (state.rotationTurns + 3) % 4);
  }

  void toggleFlipHorizontal() {
    state = state.copyWith(flipHorizontal: !state.flipHorizontal);
  }

  void toggleFlipVertical() {
    state = state.copyWith(flipVertical: !state.flipVertical);
  }

  void resetEditorAdjustments() {
    state = state.copyWith(
      editorFilter: StudioImageFilter.none,
      brightness: 0.0,
      contrast: 0.0,
      saturation: 1.0,
      warmth: 0.0,
      clarity: 0.0,
      rotationTurns: 0,
      flipHorizontal: false,
      flipVertical: false,
      strokes: [],
      vignetteIntensity: 0.0,
      overlayText: '',
      showWatermark: false,
      activeAspectRatio: 'Original',
    );
  }

  void setVignette(double v) => state = state.copyWith(vignetteIntensity: v.clamp(0.0, 1.0));
  void setOverlayText(String t) => state = state.copyWith(overlayText: t);
  void setOverlayTextColor(Color c) => state = state.copyWith(overlayTextColor: c);
  void setOverlayTextSize(double s) => state = state.copyWith(overlayTextSize: s);
  void setOverlayTextPosition(String pos) => state = state.copyWith(overlayTextPosition: pos);
  void toggleWatermark() => state = state.copyWith(showWatermark: !state.showWatermark);
  void setActiveAspectRatio(String r) => state = state.copyWith(activeAspectRatio: r);

  void toggleDrawingMode() {
    state = state.copyWith(isDrawingActive: !state.isDrawingActive);
  }

  void setBrushColor(Color c) => state = state.copyWith(activeBrushColor: c);
  void setBrushWidth(double w) => state = state.copyWith(activeBrushWidth: w);

  void addDrawingStroke(DrawingStroke stroke) {
    state = state.copyWith(strokes: [...state.strokes, stroke]);
  }

  void undoStroke() {
    if (state.strokes.isNotEmpty) {
      state = state.copyWith(strokes: state.strokes.sublist(0, state.strokes.length - 1));
    }
  }

  void clearStrokes() {
    state = state.copyWith(strokes: []);
  }

  void transferToEditor(Uint8List bytes) {
    setEditorImage(bytes);
  }

  void transferToEnhancer(Uint8List bytes) {
    setEnhancerImage(bytes);
  }
}

final imageStudioControllerProvider =
    StateNotifierProvider<ImageStudioNotifier, ImageStudioState>((ref) {
  return ImageStudioNotifier(ref);
});
