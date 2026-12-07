import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/image_studio/services/image_filter_service.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/services/image_history_storage.dart';
import 'package:hitech/features/image_studio/services/image_studio_api_client.dart';
import 'package:hitech/features/image_studio/state/image_studio_models.dart';

export 'package:hitech/features/image_studio/state/image_studio_models.dart';

const Object _kUnset = Object();

class ImageStudioState {
  final int activeTab; // 0=AI Generator, 1=Clear & Enhance, 2=Creative Editor

  // ─── Studio / Generator State ───
  final String prompt;
  final String enhancedPromptPreview;
  final String enhancedNegativePrompt;
  final String? enhancedDetectedLanguage;
  final bool isEnhancingPrompt;

  final AiImageStyle selectedStyle;
  final AiAspectRatio selectedAspectRatio;
  final int? customSeed;
  final bool magicPrompt;
  final int variants;

  final bool isGenerating;
  final bool isEditing;
  final ImageGenerationStage generationStage;
  final String progressProvider;
  final String progressModel;

  final String? generationError;
  final ImageStudioError? structuredError;

  final Uint8List? lastGeneratedBytes;
  final Uint8List? originalBeforeBytes;
  final String? lastGeneratedUrl;
  final List<Uint8List> variantsList;
  final int selectedVariantIndex;

  // ─── Telemetry & Attribution ───
  final String activeProvider;
  final String activeModel;
  final int activeSeed;
  final String finalPrompt;
  final String negativePrompt;
  final bool cachedResult;
  final bool isMock;
  final int latencyMs;
  final int? quotaRemaining;
  final bool showDebugPanel;

  // ─── Interactive Tool Modes ───
  final bool showBeforeAfter;
  final bool showInpaintingEditor;
  final Uint8List? activeInpaintingMask;
  final bool isEditComposerActive;

  // ─── Edit History & Local Gallery ───
  final Uint8List? sourceReferenceImageBytes;
  final String detectedIntent; // 'GENERATE_NEW' | 'EDIT_UPLOADED' | 'CONTINUE_EDIT'
  final List<ImageEditStep> editSteps;
  final List<GeneratedImageItem> history;
  final String historySearchQuery;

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
    this.enhancedPromptPreview = '',
    this.enhancedNegativePrompt = '',
    this.enhancedDetectedLanguage,
    this.isEnhancingPrompt = false,
    this.selectedStyle = AiImageStyle.photorealistic,
    this.selectedAspectRatio = AiAspectRatio.square,
    this.customSeed,
    this.magicPrompt = true,
    this.variants = 1,
    this.isGenerating = false,
    this.isEditing = false,
    this.generationStage = ImageGenerationStage.idle,
    this.progressProvider = '',
    this.progressModel = '',
    this.generationError,
    this.structuredError,
    this.lastGeneratedBytes,
    this.originalBeforeBytes,
    this.lastGeneratedUrl,
    this.variantsList = const [],
    this.selectedVariantIndex = 0,
    this.activeProvider = 'gemini',
    this.activeModel = 'gemini-3.1-flash-lite-image',
    this.activeSeed = 0,
    this.finalPrompt = '',
    this.negativePrompt = '',
    this.cachedResult = false,
    this.isMock = false,
    this.latencyMs = 0,
    this.quotaRemaining,
    this.showDebugPanel = false,
    this.showBeforeAfter = false,
    this.showInpaintingEditor = false,
    this.activeInpaintingMask,
    this.isEditComposerActive = false,
    this.sourceReferenceImageBytes,
    this.detectedIntent = 'GENERATE_NEW',
    this.editSteps = const [],
    this.history = const [],
    this.historySearchQuery = '',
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

  bool get hasEnhancedPreview => enhancedPromptPreview.trim().isNotEmpty;

  List<GeneratedImageItem> get filteredHistory {
    if (historySearchQuery.trim().isEmpty) return history;
    return history.where((item) => item.matchesSearch(historySearchQuery)).toList();
  }

  ImageStudioState copyWith({
    int? activeTab,
    String? prompt,
    String? enhancedPromptPreview,
    String? enhancedNegativePrompt,
    Object? enhancedDetectedLanguage = _kUnset,
    bool? isEnhancingPrompt,
    AiImageStyle? selectedStyle,
    AiAspectRatio? selectedAspectRatio,
    Object? customSeed = _kUnset,
    bool? magicPrompt,
    int? variants,
    bool? isGenerating,
    bool? isEditing,
    ImageGenerationStage? generationStage,
    String? progressProvider,
    String? progressModel,
    Object? generationError = _kUnset,
    Object? structuredError = _kUnset,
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
    bool? cachedResult,
    bool? isMock,
    int? latencyMs,
    int? quotaRemaining,
    bool? showDebugPanel,
    bool? showBeforeAfter,
    bool? showInpaintingEditor,
    Uint8List? activeInpaintingMask,
    bool? isEditComposerActive,
    Uint8List? sourceReferenceImageBytes,
    String? detectedIntent,
    List<ImageEditStep>? editSteps,
    List<GeneratedImageItem>? history,
    String? historySearchQuery,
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
    bool clearError = false,
    bool clearEnhancedPreview = false,
  }) {
    final resolvedError = clearError
        ? null
        : (structuredError == _kUnset
            ? this.structuredError
            : structuredError as ImageStudioError?);
    final resolvedErrorText = clearError
        ? null
        : (generationError == _kUnset
            ? (structuredError != _kUnset ? resolvedError?.message : this.generationError)
            : generationError as String?);

    return ImageStudioState(
      activeTab: activeTab ?? this.activeTab,
      prompt: prompt ?? this.prompt,
      enhancedPromptPreview: clearEnhancedPreview
          ? ''
          : (enhancedPromptPreview ?? this.enhancedPromptPreview),
      enhancedNegativePrompt: clearEnhancedPreview
          ? ''
          : (enhancedNegativePrompt ?? this.enhancedNegativePrompt),
      enhancedDetectedLanguage: clearEnhancedPreview
          ? null
          : (enhancedDetectedLanguage == _kUnset
              ? this.enhancedDetectedLanguage
              : enhancedDetectedLanguage as String?),
      isEnhancingPrompt: isEnhancingPrompt ?? this.isEnhancingPrompt,
      selectedStyle: selectedStyle ?? this.selectedStyle,
      selectedAspectRatio: selectedAspectRatio ?? this.selectedAspectRatio,
      customSeed: customSeed == _kUnset ? this.customSeed : customSeed as int?,
      magicPrompt: magicPrompt ?? this.magicPrompt,
      variants: variants ?? this.variants,
      isGenerating: isGenerating ?? this.isGenerating,
      isEditing: isEditing ?? this.isEditing,
      generationStage: generationStage ?? this.generationStage,
      progressProvider: progressProvider ?? this.progressProvider,
      progressModel: progressModel ?? this.progressModel,
      generationError: resolvedErrorText,
      structuredError: resolvedError,
      lastGeneratedBytes: clearCanvas ? null : (lastGeneratedBytes ?? this.lastGeneratedBytes),
      originalBeforeBytes: clearCanvas ? null : (originalBeforeBytes ?? this.originalBeforeBytes),
      lastGeneratedUrl: clearCanvas ? null : (lastGeneratedUrl ?? this.lastGeneratedUrl),
      variantsList: clearCanvas ? const [] : (variantsList ?? this.variantsList),
      selectedVariantIndex: selectedVariantIndex ?? this.selectedVariantIndex,
      activeProvider: activeProvider ?? this.activeProvider,
      activeModel: activeModel ?? this.activeModel,
      activeSeed: activeSeed ?? this.activeSeed,
      finalPrompt: clearCanvas ? '' : (finalPrompt ?? this.finalPrompt),
      negativePrompt: clearCanvas ? '' : (negativePrompt ?? this.negativePrompt),
      cachedResult: clearCanvas ? false : (cachedResult ?? this.cachedResult),
      isMock: clearCanvas ? false : (isMock ?? this.isMock),
      latencyMs: latencyMs ?? this.latencyMs,
      quotaRemaining: quotaRemaining ?? this.quotaRemaining,
      showDebugPanel: showDebugPanel ?? this.showDebugPanel,
      showBeforeAfter: clearCanvas ? false : (showBeforeAfter ?? this.showBeforeAfter),
      showInpaintingEditor: clearCanvas ? false : (showInpaintingEditor ?? this.showInpaintingEditor),
      activeInpaintingMask: (clearCanvas || clearInpainting)
          ? null
          : (activeInpaintingMask ?? this.activeInpaintingMask),
      isEditComposerActive: (clearCanvas || clearSource)
          ? false
          : (isEditComposerActive ?? this.isEditComposerActive),
      sourceReferenceImageBytes: (clearCanvas || clearSource)
          ? null
          : (sourceReferenceImageBytes ?? this.sourceReferenceImageBytes),
      detectedIntent: clearCanvas ? 'GENERATE_NEW' : (detectedIntent ?? this.detectedIntent),
      editSteps: editSteps ?? this.editSteps,
      history: history ?? this.history,
      historySearchQuery: historySearchQuery ?? this.historySearchQuery,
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
  final ImageStudioApiClient? _apiClientOverride;
  final ImageStudioHistoryStorage _historyStorage;
  static final Random _rng = Random();

  ImageStudioNotifier([
    this._ref,
    this._apiClientOverride,
    ImageStudioHistoryStorage? historyStorage,
  ])  : _historyStorage = historyStorage ?? ImageStudioHistoryStorage(),
        super(const ImageStudioState()) {
    unawaited(_loadHistory());
  }

  ImageStudioApiClient get _client => _apiClientOverride ?? ImageGeneratorService.apiClient;

  Future<void> _loadHistory() async {
    final loaded = await _historyStorage.loadAll();
    if (!mounted || loaded.isEmpty) return;
    // Merge cleanly without overwriting items generated earlier in same session.
    final seenIds = state.history.map((e) => e.id).toSet();
    final merged = [
      ...state.history,
      ...loaded.where((e) => !seenIds.contains(e.id)),
    ].take(ImageStudioHistoryStorage.maxItems).toList();
    state = state.copyWith(history: merged);
  }

  void setTab(int index) => state = state.copyWith(activeTab: index);
  void setActiveTab(int index) => setTab(index);

  // ─── Studio Controls ───
  void setPrompt(String p) {
    state = state.copyWith(prompt: p);
    _autoUpdateIntent(p);
  }

  void setEnhancedPromptPreview(String p) {
    state = state.copyWith(
      enhancedPromptPreview: p,
      finalPrompt: p,
    );
  }

  void clearEnhancedPreview() {
    state = state.copyWith(clearEnhancedPreview: true);
  }

  void setStyle(AiImageStyle s) => state = state.copyWith(selectedStyle: s);
  void setAspectRatio(AiAspectRatio r) => state = state.copyWith(selectedAspectRatio: r);
  void setCustomSeed(int? seed) => state = state.copyWith(customSeed: seed);
  void clearCustomSeed() => state = state.copyWith(customSeed: null);
  void randomizeSeed() => state = state.copyWith(customSeed: _rng.nextInt(9000000) + 100000);
  void setMagicPrompt(bool val) => state = state.copyWith(magicPrompt: val);
  void setVariants(int v) => state = state.copyWith(variants: v.clamp(1, 4));
  void toggleDebugPanel() => state = state.copyWith(showDebugPanel: !state.showDebugPanel);
  void toggleBeforeAfter() => state = state.copyWith(showBeforeAfter: !state.showBeforeAfter);
  void toggleInpainting() => state = state.copyWith(showInpaintingEditor: !state.showInpaintingEditor);
  void setInpaintingMask(Uint8List? mask) => state = state.copyWith(activeInpaintingMask: mask);
  void setHistorySearchQuery(String query) => state = state.copyWith(historySearchQuery: query);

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
      clearError: true,
      clearEnhancedPreview: true,
      prompt: '',
      detectedIntent: 'GENERATE_NEW',
      generationStage: ImageGenerationStage.idle,
      progressProvider: '',
      progressModel: '',
      isMock: false,
      showBeforeAfter: false,
      showInpaintingEditor: false,
      isEditComposerActive: false,
    );
  }

  void setSourceReferenceImage(Uint8List? bytes) {
    state = state.copyWith(
      sourceReferenceImageBytes: bytes,
      originalBeforeBytes: bytes,
      detectedIntent: bytes != null ? 'EDIT_UPLOADED' : 'GENERATE_NEW',
      isEditComposerActive: bytes != null,
    );
  }

  void clearSourceImage() {
    state = state.copyWith(
      clearSource: true,
      clearInpainting: true,
      detectedIntent: 'GENERATE_NEW',
      showBeforeAfter: false,
      isEditComposerActive: false,
    );
  }

  void startEditingCurrentImage() {
    final activeBytes = state.lastGeneratedBytes ?? state.sourceReferenceImageBytes;
    if (activeBytes == null) return;
    state = state.copyWith(
      sourceReferenceImageBytes: activeBytes,
      originalBeforeBytes: activeBytes,
      detectedIntent: 'EDIT_UPLOADED',
      isEditComposerActive: true,
      clearError: true,
    );
  }

  void selectHistoryItem(GeneratedImageItem item) {
    state = state.copyWith(
      prompt: item.prompt,
      enhancedPromptPreview: item.finalPrompt,
      finalPrompt: item.finalPrompt,
      negativePrompt: item.negativePrompt,
      enhancedNegativePrompt: item.negativePrompt,
      selectedStyle: item.style,
      selectedAspectRatio: item.aspectRatio,
      customSeed: item.seed > 0 ? item.seed : null,
      lastGeneratedBytes: item.bytes,
      originalBeforeBytes: item.bytes,
      variantsList: [item.bytes],
      selectedVariantIndex: 0,
      activeProvider: item.provider,
      activeModel: item.model,
      activeSeed: item.seed,
      latencyMs: item.latencyMs,
      cachedResult: item.cached,
      isMock: item.isMock,
      showBeforeAfter: false,
      showInpaintingEditor: false,
      clearSource: true,
      clearError: true,
      detectedIntent: 'GENERATE_NEW',
      activeTab: 0,
    );
  }

  Future<void> deleteHistoryItem(String id) async {
    final remaining = state.history.where((e) => e.id != id).toList();
    state = state.copyWith(history: remaining);
    await _historyStorage.deleteItem(id, remaining);
  }

  Future<void> clearHistory() async {
    state = state.copyWith(history: const []);
    await _historyStorage.clearAll();
  }

  void _autoUpdateIntent(String prompt) {
    final lower = prompt.toLowerCase().trim();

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

    final editKeywords = [
      'edit', 'change', 'replace', 'remove', 'add to', 'turn into', 'convert',
      'make background', 'modify', 'filter', 'inpaint', 'retouch', 'enhance',
      'badlo', 'hatao', 'jodo', 'rang badlo', 'subah', 'raat', 'night mode',
      'sunset', 'vintage', 'sepia', 'b&w', 'black and white'
    ];
    final hasEditKeyword = editKeywords.any((kw) => lower.contains(kw));

    if (state.activeInpaintingMask != null ||
        state.isEditComposerActive ||
        (state.sourceReferenceImageBytes != null && hasEditKeyword)) {
      if (state.detectedIntent != 'EDIT_UPLOADED') {
        state = state.copyWith(detectedIntent: 'EDIT_UPLOADED');
      }
    } else if (hasEditKeyword && state.lastGeneratedBytes != null) {
      if (state.detectedIntent != 'CONTINUE_EDIT') {
        state = state.copyWith(detectedIntent: 'CONTINUE_EDIT');
      }
    } else {
      if (state.detectedIntent != 'GENERATE_NEW') {
        state = state.copyWith(detectedIntent: 'GENERATE_NEW');
      }
    }
  }

  // ─── Prompt Enhancement Preview (Requirement 1) ───
  Future<void> enhancePromptPreview() async {
    final prompt = state.prompt.trim();
    if (prompt.isEmpty || state.isEnhancingPrompt || state.isGenerating || state.isEditing) {
      return;
    }

    if (_isOffline) {
      final err = ImageStudioError.fromException(
        'Offline Mode: Connect to internet to enhance prompt.',
      );
      state = state.copyWith(
        isEnhancingPrompt: false,
        structuredError: err,
        generationError: err.message,
      );
      return;
    }

    state = state.copyWith(
      isEnhancingPrompt: true,
      generationStage: ImageGenerationStage.enhancingPrompt,
      progressProvider: 'gemini',
      progressModel: 'Prompt Enhancer',
      clearError: true,
    );

    try {
      final res = await _client.getMagicPrompt(
        prompt: prompt,
        style: state.selectedStyle.apiKey,
        aspect: state.selectedAspectRatio.apiAspect,
      );
      state = state.copyWith(
        isEnhancingPrompt: false,
        generationStage: ImageGenerationStage.idle,
        progressProvider: '',
        progressModel: '',
        enhancedPromptPreview: res.enhancedPrompt,
        enhancedNegativePrompt: res.negativePrompt,
        enhancedDetectedLanguage: res.detectedLanguage,
        finalPrompt: res.enhancedPrompt,
        negativePrompt: res.negativePrompt,
      );
    } catch (e) {
      final err = ImageStudioError.fromException(e);
      state = state.copyWith(
        isEnhancingPrompt: false,
        generationStage: ImageGenerationStage.idle,
        progressProvider: '',
        progressModel: '',
        structuredError: err,
        generationError: err.message,
      );
    }
  }

  // ─── Generation & Edit Dispatcher ───
  Future<void> submitAction() async {
    final prompt = state.prompt.trim();
    final hasPreview = state.hasEnhancedPreview;
    if ((prompt.isEmpty && !hasPreview) || state.isGenerating || state.isEditing) return;

    final isEditMode = state.isEditComposerActive ||
        ((state.detectedIntent == 'CONTINUE_EDIT' || state.detectedIntent == 'EDIT_UPLOADED') &&
            (state.sourceReferenceImageBytes != null || state.lastGeneratedBytes != null));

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

  Future<void> generateImage({
    int? overrideSeed,
    ImageRetryAction retryAction = ImageRetryAction.generate,
  }) async {
    final userPrompt = state.prompt.trim();
    final previewPrompt = state.enhancedPromptPreview.trim();
    final usingEditedPreview = previewPrompt.isNotEmpty;
    final effectiveInputPrompt = usingEditedPreview ? previewPrompt : userPrompt;

    if (effectiveInputPrompt.isEmpty || state.isGenerating) return;

    if (_isOffline) {
      final err = ImageStudioError.fromException(
        'Offline Mode: AI Image Generation requires an internet connection.',
        retryAction: retryAction,
      );
      state = state.copyWith(
        isGenerating: false,
        generationStage: ImageGenerationStage.idle,
        structuredError: err,
        generationError: err.message,
      );
      return;
    }

    final initialStage = (!usingEditedPreview && state.magicPrompt)
        ? ImageGenerationStage.enhancingPrompt
        : ImageGenerationStage.generating;

    state = state.copyWith(
      isGenerating: true,
      generationStage: initialStage,
      progressProvider: initialStage == ImageGenerationStage.enhancingPrompt ? 'gemini' : state.activeProvider,
      progressModel: '',
      clearError: true,
      showBeforeAfter: false,
      showInpaintingEditor: false,
      isEditComposerActive: false,
      isMock: false,
    );

    try {
      String finalInputToGenerate = effectiveInputPrompt;
      String? explicitNegative =
          state.enhancedNegativePrompt.trim().isNotEmpty ? state.enhancedNegativePrompt.trim() : null;
      bool runBackendMagic = state.magicPrompt && !usingEditedPreview;

      final result = await _client.generateWithProgress(
        prompt: finalInputToGenerate,
        style: state.selectedStyle.apiKey,
        aspect: state.selectedAspectRatio.apiAspect,
        seed: overrideSeed ?? state.customSeed,
        negativePrompt: explicitNegative,
        magicPrompt: runBackendMagic,
        variants: state.variants,
        onProgress: (ev) {
          if (!mounted) return;
          final nextStage = ImageGenerationStage.fromWire(ev.stage);
          state = state.copyWith(
            generationStage: nextStage == ImageGenerationStage.idle
                ? state.generationStage
                : nextStage,
            progressProvider: ev.provider.isNotEmpty ? ev.provider : state.progressProvider,
            progressModel: ev.model.isNotEmpty ? ev.model : state.progressModel,
            finalPrompt: (ev.enhancedPrompt != null && ev.enhancedPrompt!.isNotEmpty)
                ? ev.enhancedPrompt
                : null,
            negativePrompt: (ev.negativePrompt != null && ev.negativePrompt!.isNotEmpty)
                ? ev.negativePrompt
                : null,
          );
        },
      );

      if (result.images.isEmpty || result.isMock) {
        throw const ImageApiException(
          statusCode: 503,
          code: 'IMAGE_GENERATION_FAILED',
          message: 'No real image output returned by backend providers.',
        );
      }

      if (mounted) {
        state = state.copyWith(
          generationStage: ImageGenerationStage.finalising,
          progressProvider: result.provider,
          progressModel: result.model,
        );
      }

      final displayOriginalPrompt = userPrompt.isNotEmpty ? userPrompt : result.originalPrompt;
      final displayFinalPrompt = usingEditedPreview ? previewPrompt : result.finalPrompt;
      final itemId = '${DateTime.now().microsecondsSinceEpoch}';

      final newItem = GeneratedImageItem(
        id: itemId,
        prompt: displayOriginalPrompt,
        finalPrompt: displayFinalPrompt,
        negativePrompt: result.negativePrompt,
        style: state.selectedStyle,
        aspectRatio: state.selectedAspectRatio,
        seed: result.seed,
        bytes: result.images.first,
        provider: result.provider,
        model: result.model,
        latencyMs: result.latencyMs,
        cached: result.cached,
        isMock: result.isMock,
        createdAt: DateTime.now(),
      );

      final updatedHistory = [newItem, ...state.history]
          .take(ImageStudioHistoryStorage.maxItems)
          .toList();
      await _historyStorage.saveItem(newItem, updatedHistory);

      if (!mounted) return;
      state = state.copyWith(
        isGenerating: false,
        generationStage: ImageGenerationStage.idle,
        progressProvider: '',
        progressModel: '',
        lastGeneratedBytes: result.images.first,
        originalBeforeBytes: result.images.first,
        variantsList: result.images,
        selectedVariantIndex: 0,
        activeProvider: result.provider,
        activeModel: result.model,
        activeSeed: result.seed,
        finalPrompt: displayFinalPrompt,
        negativePrompt: result.negativePrompt,
        cachedResult: result.cached,
        isMock: result.isMock,
        latencyMs: result.latencyMs,
        quotaRemaining: result.quotaRemaining,
        history: updatedHistory,
      );
    } catch (e) {
      if (!mounted) return;
      final err = ImageStudioError.fromException(e, retryAction: retryAction);
      state = state.copyWith(
        isGenerating: false,
        generationStage: ImageGenerationStage.idle,
        progressProvider: '',
        progressModel: '',
        structuredError: err,
        generationError: err.message,
      );
    }
  }

  /// Re-runs generation cleanly for the current prompt & settings.
  Future<void> regenerate() async {
    await generateImage(retryAction: ImageRetryAction.generate);
  }

  /// Creates a variation using the same prompt/style/aspect with a fresh seed.
  Future<void> makeVariation() async {
    final prevSeed = state.activeSeed;
    int nextSeed = _rng.nextInt(8999999) + 100000;
    if (nextSeed == prevSeed) {
      nextSeed = (prevSeed + 317) % 9000000 + 100000;
    }
    await generateImage(
      overrideSeed: nextSeed,
      retryAction: ImageRetryAction.makeVariation,
    );
  }

  Future<void> editCurrentImage() async {
    final instruction = state.prompt.trim();
    final targetBytes = state.sourceReferenceImageBytes ?? state.lastGeneratedBytes;
    if (instruction.isEmpty || targetBytes == null || state.isEditing) return;

    if (_isOffline) {
      final err = ImageStudioError.fromException(
        'Offline Mode: AI Image Editing requires an internet connection.',
        retryAction: ImageRetryAction.edit,
      );
      state = state.copyWith(
        isEditing: false,
        generationStage: ImageGenerationStage.idle,
        structuredError: err,
        generationError: err.message,
      );
      return;
    }

    state = state.copyWith(
      isEditing: true,
      generationStage: ImageGenerationStage.generating,
      progressProvider: 'gemini',
      progressModel: '',
      clearError: true,
    );

    try {
      final res = await _client.edit(
        imageBytes: targetBytes,
        instruction: instruction,
        maskBytes: state.activeInpaintingMask,
        seed: state.customSeed,
      );

      if (res.isMock) {
        throw const ImageApiException(
          statusCode: 503,
          code: 'IMAGE_GENERATION_FAILED',
          message: 'No real edited image returned by backend.',
        );
      }

      if (mounted) {
        state = state.copyWith(
          generationStage: ImageGenerationStage.finalising,
          progressProvider: res.provider,
          progressModel: res.model,
        );
      }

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

      final editedItem = GeneratedImageItem(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        prompt: 'Edit: $instruction',
        finalPrompt: res.finalInstruction,
        negativePrompt: state.negativePrompt,
        style: state.selectedStyle,
        aspectRatio: state.selectedAspectRatio,
        seed: state.activeSeed,
        bytes: res.image,
        provider: res.provider,
        model: res.model,
        latencyMs: res.latencyMs,
        cached: false,
        isMock: res.isMock,
        createdAt: DateTime.now(),
      );
      final updatedHistory = [editedItem, ...state.history]
          .take(ImageStudioHistoryStorage.maxItems)
          .toList();
      await _historyStorage.saveItem(editedItem, updatedHistory);

      if (!mounted) return;
      state = state.copyWith(
        isEditing: false,
        generationStage: ImageGenerationStage.idle,
        progressProvider: '',
        progressModel: '',
        originalBeforeBytes: targetBytes,
        lastGeneratedBytes: res.image,
        variantsList: [res.image],
        selectedVariantIndex: 0,
        activeProvider: res.provider,
        activeModel: res.model,
        finalPrompt: res.finalInstruction,
        cachedResult: false,
        isMock: res.isMock,
        latencyMs: res.latencyMs,
        editSteps: [...state.editSteps, step],
        history: updatedHistory,
        showBeforeAfter: true,
        showInpaintingEditor: false,
        activeInpaintingMask: null,
        isEditComposerActive: false,
      );
    } catch (e) {
      if (!mounted) return;
      final err = ImageStudioError.fromException(e, retryAction: ImageRetryAction.edit);
      state = state.copyWith(
        isEditing: false,
        generationStage: ImageGenerationStage.idle,
        progressProvider: '',
        progressModel: '',
        structuredError: err,
        generationError: err.message,
      );
    }
  }

  Future<void> retryLastAction() async {
    final action = state.structuredError?.retryAction ?? ImageRetryAction.generate;
    switch (action) {
      case ImageRetryAction.edit:
        await editCurrentImage();
        break;
      case ImageRetryAction.makeVariation:
        await makeVariation();
        break;
      case ImageRetryAction.generate:
        await generateImage(retryAction: ImageRetryAction.generate);
        break;
    }
  }

  Future<void> describeActiveImage() async {
    final targetBytes = state.sourceReferenceImageBytes ?? state.lastGeneratedBytes;
    if (targetBytes == null) return;

    if (_isOffline) {
      final err = ImageStudioError.fromException(
        'Offline Mode: Image analysis requires an internet connection.',
      );
      state = state.copyWith(
        structuredError: err,
        generationError: err.message,
      );
      return;
    }

    try {
      final res = await _client.describe(imageBytes: targetBytes);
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
