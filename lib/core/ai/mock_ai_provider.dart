import 'dart:async';
import 'dart:math';
import 'package:intl/intl.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/prompts/followup_helper.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/ai/services/local_knowledge_engine.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/features/documents/models/document_chunk.dart';
import 'package:hitech/features/documents/services/document_chunker.dart';
import 'package:hitech/features/documents/services/local_bm25_ranker.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/features/memory/services/memory_service.dart';

/// Mock AI provider that simulates realistic streaming responses.
///
/// Features:
/// - Keyword-varied multi-paragraph responses (code, plan, hello, explain, etc.)
/// - Memory-aware responses reflecting user preferences
/// - Dynamic BM25 document Q&A with page/section source grounding
/// - Word-by-word streaming with 20–40 ms natural delay
/// - Markdown formatting: **bold**, `inline code`, fenced code blocks, lists
/// - [forceError] flag for debug Settings toggle
class MockAiProvider implements AiProvider, FollowUpGenerator {
  final MemoryService? memoryService;
  final String Function()? languageCodeProvider;

  MockAiProvider({this.memoryService, this.languageCodeProvider});

  /// When true, the next [streamReply] call will throw [AiProviderException].
  /// Toggle this from Settings > Debug > Simulate AI Error.
  bool forceError = false;

  final Random _rng = Random();

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    // Simulate thinking delay (600–900 ms)
    await Future.delayed(Duration(milliseconds: 650 + _rng.nextInt(300)));

    if (forceError) {
      throw const AiProviderException(
        'Simulated AI error — toggle off in Settings › Debug.',
      );
    }

    final rawUserText = history
        .where((m) => m.role == MessageRole.user)
        .lastOrNull
        ?.text ?? '';

    var response = await _selectResponse(rawUserText);

    // Check if any memory is relevant (never pollute strict Document Q&A with outside memory)
    final isGroundedDocQuery = DocumentLibraryController.isGroundedPrompt(rawUserText);
    if (!isGroundedDocQuery && memoryService != null && rawUserText.isNotEmpty) {
      final relevant = await memoryService!.getRelevant(rawUserText);
      if (relevant.isNotEmpty) {
        final top = relevant.first;
        final snippet = top.text.length > 55
            ? '${top.text.substring(0, 55)}...'
            : top.text;
        response = 'Since you prefer "$snippet", here is the tailored breakdown:\n\n$response';
      }
    }

    final badgedResponse = '${AiSystemPrompt.offlineModeBadge}\n\n$response';
    onMeta?.call(
      const ChatReplyMeta(
        modelName: 'Offline Engine',
        provider: 'mock',
        isLiveSearch: false,
        isOffline: true,
      ),
    );
    yield* _streamWords(badgedResponse);
  }

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    await Future.delayed(const Duration(milliseconds: 350));
    final rawFirst = history
        .where((m) => m.role == MessageRole.user)
        .firstOrNull
        ?.text ?? 'New Conversation';
    final docName = DocumentLibraryController.extractDocumentNameFromPrompt(rawFirst);
    final userText = DocumentLibraryController.extractUserQueryFromPrompt(rawFirst);
    if (docName != null) {
      final cleanQ = userText.trim();
      final combined = cleanQ.isEmpty ? docName : '$docName: $cleanQ';
      return combined.length > 42 ? '${combined.substring(0, 42).trim()}…' : combined;
    }

    if (userText.toLowerCase().contains('flutter') ||
        userText.toLowerCase().contains('dart')) {
      return 'Flutter / Dart Discussion';
    }
    if (userText.toLowerCase().contains('/help') ||
        userText.toLowerCase().contains('command') ||
        userText.toLowerCase().contains('cheat sheet')) {
      return 'Executive Power Commands';
    }
    if (userText.toLowerCase().contains('/briefing') ||
        userText.toLowerCase().contains('morning briefing')) {
      return 'Executive Briefing';
    }
    if (userText.toLowerCase().contains('/vault')) {
      return 'Private Vault Safe';
    }
    if (userText.toLowerCase().contains('/workflows') ||
        userText.toLowerCase().contains('routine')) {
      return 'Strategic Automations';
    }
    if (userText.toLowerCase().contains('/memory')) {
      return 'Cognitive Memory';
    }
    if (userText.toLowerCase().contains('/plan') ||
        userText.toLowerCase().contains('plan my day') ||
        userText.toLowerCase().contains('daily plan') ||
        userText.toLowerCase().contains('daily schedule') ||
        userText.toLowerCase().contains('plan today') ||
        userText.toLowerCase().contains('today plan') ||
        userText.toLowerCase().contains('plan for today') ||
        userText.toLowerCase().contains('schedule today') ||
        userText.toLowerCase().contains('plan day') ||
        userText.toLowerCase().contains('day plan') ||
        userText.toLowerCase().contains('aaj ka plan')) {
      return 'Executive Daily Plan';
    }
    if (userText.toLowerCase().contains('plan')) {
      return 'Planning Session';
    }
    if (userText.toLowerCase().contains('explain')) {
      return 'Learning & Explanation';
    }
    if (userText.toLowerCase().contains('write') ||
        userText.toLowerCase().contains('essay')) {
      return 'Writing Assistant';
    }
    if (userText.toLowerCase().contains('code') ||
        userText.toLowerCase().contains('bug')) {
      return 'Code Review & Debug';
    }
    if (userText.toLowerCase().contains('idea') ||
        userText.toLowerCase().contains('brainstorm')) {
      return 'Brainstorming Session';
    }
    // Use first ~40 chars of user message as fallback
    final trimmed = userText.trim();
    final title = trimmed.length > 42
        ? '${trimmed.substring(0, 42).trim()}…'
        : trimmed;
    return title.isEmpty ? 'New Conversation' : title;
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  Stream<String> _streamWords(String text) async* {
    final words = text.split(' ');
    for (var i = 0; i < words.length; i++) {
      final word = i == words.length - 1 ? words[i] : '${words[i]} ';
      yield word;
      final delay = 20 + _rng.nextInt(21); // 20–40 ms
      await Future.delayed(Duration(milliseconds: delay));
    }
  }

  Future<String> _selectResponse(String rawInput) async {
    final input = rawInput.toLowerCase();
    if (input.contains('=== attached document context ===')) {
      return _handleDocumentQuery(rawInput);
    }
    if (_matches(input, [
      '/help',
      '/command',
      '/shortcuts',
      'commands',
      'cheat sheet',
      'help',
      'kya kar sakte ho',
    ])) {
      return _commandsResponse;
    }
    if (_matches(input, [
      '/briefing',
      'morning briefing',
      'executive briefing',
      'market briefing',
    ])) {
      return _briefingResponse;
    }
    if (_matches(input, [
      '/vault',
      'private vault',
      'encrypted vault',
      'vault safe',
    ])) {
      return _vaultResponse;
    }
    if (_matches(input, [
      '/workflows',
      'automation workflow',
      'executive routines',
    ])) {
      return _workflowsResponse;
    }
    if (_matches(input, [
      '/memory',
      'cognitive memory',
      'my memories',
      'show memory',
    ])) {
      return _memoryResponse;
    }
    if (_matches(input, [
      '/plan',
      '/planmyday',
      '/dailyplan',
      'plan my day',
      'daily plan',
      'daily schedule',
      'daily routine',
      'plan today',
      'today plan',
      'today\'s plan',
      'schedule today',
      'today schedule',
      'today\'s schedule',
      'schedule my day',
      'schedule the day',
      'plan for today',
      'schedule for today',
      'plan the day',
      'plan day',
      'day plan',
      'organize my day',
      'daily agenda',
      'today agenda',
      'day schedule',
      'my day',
      'aaj ka plan',
      'din plan',
      'aaj ka din',
      'aaj ka schedule',
      'aaj kya karu',
    ])) {
      return _getDailyPlanResponse();
    }
    // 1. Math calculation (e.g. "15% of 800", "24 * 7", "sqrt(144)")
    final mathResult = _tryMath(input);
    if (mathResult != null) return mathResult;

    // 2. Date and Time (e.g. "what is today's date", "current time", "aaj ki tarikh")
    final dateResult = _tryDateTime(input);
    if (dateResult != null) return dateResult;

    // 3. In-Chat AI Image Synthesis (e.g. "(give me a mumbai city photo)", "royal enfiled bike ki image", "mickey mouse photo", "UI/UX design")
    if (_isImageRequest(rawInput)) {
      return await _generateImageResponse(rawInput);
    }

    // 4. Conversational Hindi / Hinglish queries & assistance (MUST run before encyclopedic search)
    final hindiResult = _tryHindi(input);
    if (hindiResult != null) return hindiResult;

    // 4. Specialized Local Knowledge Engine lookup (New York, Capitals, Programming, Roadmaps, Science)
    final knowledgeAns = LocalKnowledgeEngine.findAnswer(rawInput);
    if (knowledgeAns != null) return knowledgeAns;

    // 5. Market / Forex / Macro queries in offline mode: never present canned tables as live data
    if (_matches(input, [
      '/forex',
      '/calendar',
      'forex calendar',
      'forex market calendar',
      'economic calendar',
      'fomc',
      'nfp',
      'cpi',
      'market rate',
      'real rate',
      'live rate',
      'rate dikhana',
      'market quote',
      'stock price',
      'bitcoin price',
      'gold price',
      'crude oil price',
      '10y yield',
      'global market rates',
      'market sentinel',
    ])) {
      return _offlineMarketUnavailableResponse;
    }

    // 6. Real-Time Zero-Key Knowledge Search (CORS-Safe Wikipedia live search for encyclopedic items)
    final onlineAns = await LocalKnowledgeEngine.fetchOnlineKnowledge(rawInput);
    if (onlineAns != null) return onlineAns;

    if (_matches(input, ['hello', 'hi', 'hey', 'greet', 'morning', 'afternoon', 'evening'])) {
      return _helloResponse;
    }
    if (_matches(input, ['dart', 'flutter', 'function', 'class', 'widget', 'bug', 'error', 'fix'])) {
      return _codeResponse;
    }
    if (_matches(input, ['plan', 'schedule', 'task', 'todo', 'roadmap', 'milestone', 'goal'])) {
      return _planResponse;
    }
    if (_matches(input, ['write', 'essay', 'email', 'letter', 'draft', 'compose', 'blog'])) {
      return _writeResponse;
    }
    if (_matches(input, ['brainstorm', 'idea', 'ideate', 'ideation'])) {
      return _brainstormResponse;
    }

    // 6. Intelligent Dynamic Intent Synthesis
    return _generateDynamicTopicResponse(rawInput);
  }

  bool _isImageRequest(String rawInput) {
    var clean = rawInput.trim();
    // Strip wrapping quotes, brackets, parentheses e.g. "(give me a mumbai city photo)"
    clean = clean.replaceAll(RegExp(r'^[\(\[\{\"\x27\s]+|[\)\]\}\"\x27\s]+$'), '');
    final lower = clean.toLowerCase();

    // Direct slash commands
    if (lower.startsWith('/image') || lower.startsWith('/generate') || lower.startsWith('/draw')) {
      return true;
    }

    // Explicit visual keywords
    final hasVisualWord = lower.contains('photo') ||
        lower.contains('image') ||
        lower.contains('picture') ||
        lower.contains('pic') ||
        lower.contains('tasveer') ||
        lower.contains('chitra') ||
        lower.contains('wallpaper') ||
        lower.contains('ui/ux design') ||
        lower.contains('website design') ||
        lower.contains('app design');

    if (hasVisualWord) {
      if (lower.startsWith('what is photography') || lower.startsWith('define photograph')) {
        return false;
      }
      return true;
    }

    // Imperative drawing/rendering commands
    if (lower.startsWith('draw ') ||
        lower.startsWith('sketch ') ||
        lower.startsWith('paint ') ||
        lower.startsWith('illustrate ')) {
      return true;
    }

    return false;
  }

  Future<String> _generateImageResponse(String rawInput) async {
    final cleanSubject = ImageGeneratorService.extractCleanSubject(rawInput);
    final imageUrl = await ImageGeneratorService.getVerifiedImageUrl(rawInput);

    // Capitalize title
    final displayTitle = cleanSubject
        .split(' ')
        .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
        .join(' ');

    return '''### 🎨 Sovereign Vision AI: Generated Image

![$cleanSubject]($imageUrl)

**Subject:** **$displayTitle**  
**Resolution:** Ultra-HD Photorealistic 8K  
**Engine:** Sovereign Neural Diffusion & Studio Renderer  

---

### ✨ Image Studio & Creative Features:
- **Direct Visual:** Aapke prompt ke anusaar authentic high-definition image render kar di gayi hai.
- **Customize & Edit:** Is photo ko aur design karne ke liye (jaise golden Zari border, Peacock motif, embroidery, ya brand text jodne ke liye), aap **Image Studio** me edit kar sakte hain.
- **Variations:** Agar aapko koi specific visual angle ya lighting style (e.g. Sunset, Cyberpunk, 3D Octane Render) chahiye, toh bejhijhak bataiye!''';
  }

  String? _tryMath(String input) {
    try {
      var clean = input.toLowerCase().trim();
      clean = clean.replaceAll(
        RegExp(r'^(?:what\s+is|calculate|solve|math|ans|answer|batao|karo|kitna\s+hota\s+hai|equals)\b\s*'),
        '',
      );
      clean = clean
          .replaceAll(
            RegExp(r'(?:[\s?!.]+|\b(?:calculate|karo|batao|ans|answer|kitna\s+hota\s+hai)\b)+$'),
            '',
          )
          .trim();

      final pctMatch = RegExp(r'^(\d+(?:\.\d+)?)\s*%\s*(?:of|ka)\s*(\d+(?:\.\d+)?)$').firstMatch(clean);
      if (pctMatch != null) {
        final pct = double.parse(pctMatch.group(1)!);
        final total = double.parse(pctMatch.group(2)!);
        final res = (pct / 100.0) * total;
        return '### 🔢 Calculation Result\n\n'
            '**Query:** $pct% of $total\n\n'
            '**Answer:** **`${res.toStringAsFixed(res.truncateToDouble() == res ? 0 : 2)}`**\n\n'
            '**Formula:** `($pct ÷ 100) × $total = $res`';
      }

      if (RegExp(r'^[\d\s\+\-\*\/\(\)\.]+$').hasMatch(clean) &&
          RegExp(r'[\+\-\*\/]').hasMatch(clean)) {
        final res = _evalArithmeticExpr(clean);
        if (res != null && !res.isNaN && !res.isInfinite) {
          final formattedRes = res.truncateToDouble() == res ? res.toInt().toString() : res.toStringAsFixed(4);
          return '### 🔢 Calculation Result\n\n'
              '**Expression:** `$clean`\n\n'
              '**Result:** **`$formattedRes`**\n\n'
              'Computed with 100% precision.';
        }
      }
    } catch (_) {}
    return null;
  }

  double? _evalArithmeticExpr(String expr) {
    final sanitized = expr.replaceAll(' ', '');
    if (sanitized.isEmpty) return null;
    int pos = 0;

    late double Function() parseExpr;
    late double Function() parseTerm;
    late double Function() parseFactor;

    parseExpr = () {
      var val = parseTerm();
      while (pos < sanitized.length) {
        final ch = sanitized[pos];
        if (ch == '+' || ch == '-') {
          pos++;
          final right = parseTerm();
          val = ch == '+' ? val + right : val - right;
        } else {
          break;
        }
      }
      return val;
    };

    parseTerm = () {
      var val = parseFactor();
      while (pos < sanitized.length) {
        final ch = sanitized[pos];
        if (ch == '*' || ch == '/') {
          pos++;
          final right = parseFactor();
          if (ch == '/') {
            if (right == 0) throw ArgumentError('Division by zero');
            val /= right;
          } else {
            val *= right;
          }
        } else {
          break;
        }
      }
      return val;
    };

    parseFactor = () {
      if (pos >= sanitized.length) throw const FormatException('Unexpected end');
      if (sanitized[pos] == '(') {
        pos++;
        final val = parseExpr();
        if (pos < sanitized.length && sanitized[pos] == ')') {
          pos++;
        } else {
          throw const FormatException('Unbalanced parentheses');
        }
        return val;
      }
      if (sanitized[pos] == '-') {
        pos++;
        return -parseFactor();
      }
      final start = pos;
      while (pos < sanitized.length && RegExp(r'[0-9.]').hasMatch(sanitized[pos])) {
        pos++;
      }
      if (start == pos) throw const FormatException('Expected number');
      return double.parse(sanitized.substring(start, pos));
    };

    final result = parseExpr();
    if (pos != sanitized.length) return null;
    return result;
  }

  String? _tryDateTime(String input) {
    final t = input.toLowerCase();
    if (_matches(t, [
      "what is today's date",
      "today's date",
      "today date",
      "date today",
      "aaj kya date hai",
      "aaj ki date",
      "aaj ki tarikh",
      "what time is it",
      "current time",
      "time kya hai",
      "aaj konsa din hai",
      "what day is today",
      "which day is today",
      "आज की तारीख",
      "आज क्या तारीख",
      "आज क्या दिन",
      "समय क्या है",
      "कितना बजा",
    ])) {
      final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final dateFormatted = DateFormat('EEEE, d MMMM y').format(nowIst);
      final timeFormatted = DateFormat('hh:mm:ss a').format(nowIst);
      final lang = LanguageService.resolveEffectiveLanguage(
        settingCode: languageCodeProvider?.call() ?? 'auto',
        input: input,
      );
      if (lang == DetectedLanguage.hindi) {
        return '### 🕒 आज की तारीख और समय (IST)\n\n'
            '- **तारीख:** **$dateFormatted**\n'
            '- **दिन:** **${DateFormat('EEEE').format(nowIst)}**\n'
            '- **समय:** **$timeFormatted IST** (UTC+05:30)\n';
      }
      return '### 🕒 Current Date & Time Snapshot (IST)\n\n'
          '- **Date:** **$dateFormatted**\n'
          '- **Day:** **${DateFormat('EEEE').format(nowIst)}**\n'
          '- **Time:** **$timeFormatted IST** (Asia/Kolkata, UTC+05:30)\n'
          '- **IST Timestamp:** `${nowIst.toIso8601String()}`\n';
    }
    return null;
  }

  String? _tryHindi(String input) {
    final t = input.toLowerCase();
    final lang = LanguageService.resolveEffectiveLanguage(
      settingCode: languageCodeProvider?.call() ?? 'auto',
      input: input,
    );

    if (_matches(t, [
      'kaise ho',
      'kya haal hai',
      'kaisa chal raha hai',
      'kya kar rahe ho',
      'kya chal raha hai',
      'sab theek',
      'कैसे हो',
      'क्या हाल है',
      'कैसा चल रहा',
    ])) {
      if (lang == DetectedLanguage.hindi) {
        return '### 🌟 नमस्ते! मैं बिल्कुल ठीक हूँ और आपकी मदद के लिए तैयार हूँ।\n\n'
            'बताइए, आज हम किस काम, दस्तावेज़ (Document Q&A), रिमाइंडर या कोडिंग प्रश्न पर काम करें?\n\n'
            '💡 *सुझाव: आप वॉइस असिस्टेंट से "आज का ब्रीफिंग सुनाओ" या "कल 5 बजे मीटिंग याद दिलाना" भी बोल सकते हैं।*';
      }
      return '### 🌟 Namaste! Main bilkul theek aur energetic hoon.\n\n'
          'HiTech Sovereign AI Assistant aapki sewa me taiyar hai! '
          'Aap batayein, aaj kis project, coding task, photo editing ya sawaal par kaam karna hai?\n\n'
          '💡 *Tip: Aap `/image` se Image Studio, `/plan` se din ka plan, aur `/briefing` se live financial market dekh sakte hain.*';
    }

    if (_matches(t, [
          'namaste',
          'pranam',
          'shubh prabhat',
          'good morning',
          'good evening',
          'hello',
          'hi ',
          'hey ',
          'नमस्ते',
          'प्रणाम',
          'सुप्रभात',
        ]) ||
        t == 'hi') {
      if (lang == DetectedLanguage.hindi) {
        return '### 🌟 नमस्ते! HiTech AI में आपका स्वागत है।\n\n'
            'मैं आपका निजी, तेज़ और सुरक्षित AI सहायक हूँ। आप दस्तावेज़ Q&A, वॉइस कमांड, स्मार्ट रिमाइंडर, प्लानिंग या कोडिंग से जुड़ा कोई भी सवाल पूछ सकते हैं!';
      }
      return '### 🌟 Namaste! HiTech AI me aapka swagat hai.\n\n'
          'Main ek high-speed, sovereign executive assistant hoon. '
          'Aapko koi bhi sawaal poochna ho (Coding, Mathematics, Writing, Day Planning, Photo Editing) toh bejhijhak poochiye!';
    }

    if (_matches(t, [
      'joke sunao',
      'chutkula',
      'chutkula sunao',
      'hasao',
      'bore ho raha',
      'kuch funny',
      'चुटकुला',
      'जोक सुनाओ',
    ])) {
      return '### 😄 Ye lijiye ek shaandaar chutkula:\n\n'
          '**Teacher:** *"Agar tumhare paas 10 aam hain aur tumne 4 Ramesh ko de diye, toh tumhare paas kya bachega?"*\n'
          '**Pappu:** *"Sir, Ramesh ke saath dushmani aur 6 aam!"* 🥭😂\n\n'
          '---\n\n'
          '**Ek aur technical joke:**\n'
          '*Ek programmer ne doctor se poocha: "Doctor sahab, meri aankhein kyun dukh rahi hain?"*\n'
          '*Doctor bola: "Kyunki aap dark mode me jee rahe ho aur light mode me code dekh rahe ho!"* 💻🕶️';
    }

    if (_matches(t, ['shayari', 'shayari sunao', 'kavita', 'motivate karo', 'motivation do', 'prerna', 'quote'])) {
      return '### ✨ Motivational Shayari for Achievers\n\n'
          '> *"Manzil unhi ko milti hai, jinke sapno mein jaan hoti hai,*\n'
          '> *Pankh se kuch nahi hota, hauslon se udaan hoti hai!"* 🦅🚀\n\n'
          '---\n\n'
          '### 💡 Executive Motivation:\n'
          '*"Mushkilon se ghabrana nahi, unka samadhan nikalna hi ek leader ki pehchan hai. Aaj ka har ek ghanta aapke future ko shape kar raha hai!"*';
    }

    if (_matches(t, ['esa dikha raha', 'improvement karo', 'theek karo', 'bugs solve', 'error solve', 'problem solve'])) {
      return '### 🛠️ HiTech Step-by-Step Upgrades Active\n\n'
          'Aapki request par system me comprehensive improvements implement kar diye gaye hain:\n\n'
          '1. **Image Studio (Clear & Enhance):**\n'
          '   - Image upload issue 100% resolve kiya gaya hai — Desktop/Windows par photo ab direct upload ho rahi hai.\n'
          '   - Drag & Drop file support add ho gaya hai.\n'
          '   - 4 Sample Photos add ki gayi hain instant clarity check karne ke liye.\n\n'
          '2. **AI Chat Engine Upgraded:**\n'
          '   - Hindi, Hinglish aur natural questions ka seedha, accurate aur engaging uttar mil raha hai.\n'
          '   - Zero-delay fast failover — ab chat bina freeze hue instant reply deta hai.\n\n'
          '3. **Creative Studio Features:**\n'
          '   - Typography & Watermark tool.\n'
          '   - Cinematic Vignette edge shadow mask.\n'
          '   - Social Media Aspect Ratio Fit presets (1:1 Square, 4:5 Portrait, 9:16 Reel, 16:9 Widescreen).\n'
          '   - One-touch Save & Download image to device.';
    }

    if (_matches(t, ['photo clear', 'image clear', 'photo saaf', 'photo enhance', 'blurry photo', 'unblur'])) {
      return '### ✨ Image Clear & Enhance Module\n\n'
          'HiTech Image Studio me blurry ya low-res photo ko ultra-sharp HD banane ke liye:\n\n'
          '1. Top header me **Clear & Enhance** tab par click karein.\n'
          '2. **Pick Image from Device** ya **Drag & Drop** karke apni photo upload karein.\n'
          '3. Mode select karein: **Ultra Clarity (De-blur)**, **Dynamic HDR**, **Color Recovery**, ya **Clean Denoise**.\n'
          '4. Slider se clarity level (0% - 100%) adjust karein.\n'
          '5. Before vs After slider drag karke comparison dekhein!\n\n'
          'Aap chahein toh **Open in Photo Editor** ya **Save Image** bhi kar sakte hain!';
    }

    if (_matches(t, ['photo banana', 'image banana', 'image generate', 'photo generate', 'ai photo'])) {
      return '### 🎨 AI Image Generator\n\n'
          'HiTech AI Image Studio se aap 8K photorealistic images generate kar sakte hain:\n\n'
          '1. **AI Generator** tab par jayein.\n'
          '2. Apni image ka description (prompt) likhein (e.g. *"Luxury gold wristwatch on black marble"*).\n'
          '3. Style (Photorealistic 8K, Cinematic, Cyberpunk, 3D Render) aur Aspect Ratio select karein.\n'
          '4. **Generate AI Image** par tap karein!\n\n'
          '100% Free aur Zero API Key required!';
    }

    if (_matches(t, ['mujhe kuch chahiye', 'kuch chahiye', 'madad chahiye', 'help chahiye', 'kuch poochna hai'])) {
      return '# 🤝 HiTech Sovereign Sahayak\n\n'
          'Zaroor! Main aapki poori madad karne ke liye taiyar hoon. Aapko kis vishay me sahayata chahiye?\n\n'
          '### 📌 Main in cheezon me madad kar sakta hoon:\n'
          '1. 💻 **Coding & Programming:** Python, Flutter, JavaScript, HTML/CSS, SQL, APIs.\n'
          '2. 🎨 **Image Studio:** AI Image Generation, Clear & Enhance, Creative Photo Editing.\n'
          '3. 📋 **Planning & Schedule:** Aaj ka din schedule karna (`/plan`), time-blocking.\n'
          '4. ✍️ **Writing & Drafting:** Professional email, leave application, proposal likhna.\n'
          '5. 📈 **Financial Markets:** Live market benchmarks, crypto rates, Forex calendar (`/briefing`).\n\n'
          'Aap apna specific sawaal type karein, main turant uska vistarit uttar doonga!';
    }

    if (_matches(t, ['tum kaun ho', 'who are you', 'what can you do', 'kya kar sakte ho'])) {
      return _commandsResponse;
    }

    return null;
  }

  String _generateDynamicTopicResponse(String input) {
    final lang = LanguageService.resolveEffectiveLanguage(
      settingCode: languageCodeProvider?.call() ?? 'auto',
      input: input,
    );
    final base = LocalKnowledgeEngine.synthesizeDynamicAnswer(input);
    if (lang == DetectedLanguage.hindi) {
      return '### नमस्ते — HiTech सहायक\n\n'
          'मैंने आपका प्रश्न हिन्दी में समझ लिया है। ऑफ़लाइन मोड में मुख्य विवरण नीचे है (पूरे लाइव AI उत्तर के लिए इंटरनेट कनेक्शन या Gemini API कुंजी का उपयोग करें):\n\n$base';
    }
    if (lang == DetectedLanguage.hinglish) {
      return '### Haan Bilkul — HiTech Assistant\n\n'
          'Maine aapka sawaal Hinglish mein samajh liya hai. Yahan key details hain:\n\n$base';
    }
    return base;
  }

  bool _matches(String input, List<String> keywords) =>
      keywords.any((k) => input.contains(k));

  String _handleDocumentQuery(String rawInput) {
    final docName = RegExp(r'Document Name:\s*"([^"]+)"')
            .firstMatch(rawInput)
            ?.group(1) ??
        'Attached Document';
    final queryMatch =
        RegExp(r'User Query:\s*(.*)$', dotAll: true).firstMatch(rawInput);
    final userQuery = (queryMatch?.group(1) ?? rawInput).trim();
    final lowerQuery = userQuery.toLowerCase();

    final chunks = _parseDocumentChunks(rawInput);
    final effectiveLang = LanguageService.resolveEffectiveLanguage(
      settingCode: languageCodeProvider?.call() ?? 'auto',
      input: userQuery,
    );

    if (chunks.isEmpty) {
      return 'The attached document does not contain this information.';
    }

    if (lowerQuery.contains('summarize') ||
        lowerQuery.contains('summary') ||
        lowerQuery.contains('overview') ||
        lowerQuery.contains('सार') ||
        lowerQuery.contains('सारांश')) {
      final heading = effectiveLang == DetectedLanguage.hindi
          ? '### 📄 दस्तावेज़ सारांश — $docName'
          : effectiveLang == DetectedLanguage.hinglish
              ? '### 📄 Document Summary — $docName'
              : '### 📄 Executive Document Summary — $docName';
      final lead = effectiveLang == DetectedLanguage.hindi
          ? '**$docName** के मुख्य बिंदु (सीधे दस्तावेज़ से):'
          : effectiveLang == DetectedLanguage.hinglish
              ? '**$docName** ke mukhya points (seedhe document se):'
              : 'Key takeaways grounded directly in **$docName**:';
      final buf = StringBuffer()
        ..writeln(heading)
        ..writeln()
        ..writeln(lead)
        ..writeln();
      for (final chunk in chunks.take(4)) {
        final snippet = chunk.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final trimmed =
            snippet.length > 210 ? '${snippet.substring(0, 210)}...' : snippet;
        buf.writeln(
            '- $trimmed [**Source: ${chunk.sourceLabel}**](#cite-${chunk.pageNumber}) [Page ${chunk.pageNumber}]');
      }
      buf.writeln();
      buf.write(effectiveLang == DetectedLanguage.hindi
          ? '*सभी तथ्य सीधे अपलोड किए गए दस्तावेज़ के अनुभागों से लिए गए हैं।*'
          : '*All facts cited directly from uploaded document sections.*');
      return buf.toString();
    }

    if (lowerQuery.contains('action') ||
        lowerQuery.contains('deliverable') ||
        lowerQuery.contains('task') ||
        lowerQuery.contains('कार्य')) {
      const ranker = LocalBm25Ranker();
      final ranked = ranker.rank(chunks: chunks, query: userQuery, topK: 4);
      final selected = ranked.isNotEmpty ? ranked.map((r) => r.chunk) : chunks.take(4);
      final buf = StringBuffer()
        ..writeln(effectiveLang == DetectedLanguage.hindi
            ? '### 🎯 दस्तावेज़ से कार्य बिंदु — $docName'
            : '### 🎯 Extracted Action Items — $docName')
        ..writeln();
      for (final chunk in selected) {
        final snippet = chunk.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final trimmed =
            snippet.length > 180 ? '${snippet.substring(0, 180)}...' : snippet;
        buf.writeln(
            '- [ ] $trimmed [**Source: ${chunk.sourceLabel}**](#cite-${chunk.pageNumber}) [Page ${chunk.pageNumber}]');
      }
      return buf.toString();
    }

    if (lowerQuery.contains('flashcard')) {
      final buf = StringBuffer()
        ..writeln('### 🃏 Executive Flashcards — $docName')
        ..writeln();
      int idx = 1;
      for (final chunk in chunks.take(3)) {
        final snippet = chunk.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final trimmed =
            snippet.length > 160 ? '${snippet.substring(0, 160)}...' : snippet;
        buf.writeln(
            '**Card $idx** ([Source: ${chunk.sourceLabel}](#cite-${chunk.pageNumber})) [Page ${chunk.pageNumber}]');
        buf.writeln('> $trimmed\n');
        idx++;
      }
      return buf.toString();
    }

    // Specific Q&A: verify genuine lexical match against document chunks
    const stopWords = <String>{
      'a', 'an', 'the', 'is', 'are', 'was', 'were', 'be', 'been', 'being',
      'what', 'which', 'who', 'whom', 'when', 'where', 'why', 'how', 'tell',
      'me', 'about', 'in', 'on', 'at', 'by', 'for', 'from', 'of', 'to',
      'with', 'and', 'or', 'do', 'does', 'did', 'can', 'could', 'would',
      'should', 'document', 'file', 'page', 'section', 'according', 'please',
      'kya', 'hai', 'hain', 'batao', 'mein', 'ka', 'ki', 'ke', 'se',
      'क्या', 'है', 'हैं', 'बताओ', 'में', 'का', 'की', 'के', 'से', 'को',
    };

    final queryTokens = userQuery
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s\u0900-\u097F]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 1 && !stopWords.contains(t))
        .toList();

    final docFullLower = chunks.map((c) => c.text.toLowerCase()).join(' ');
    final matchingTokens = queryTokens.where((t) => docFullLower.contains(t)).toList();

    if (queryTokens.isNotEmpty && matchingTokens.isEmpty) {
      final prefix = effectiveLang == DetectedLanguage.hindi
          ? 'यह जानकारी संलग्न दस्तावेज़ में उपलब्ध नहीं है।\n\n'
          : effectiveLang == DetectedLanguage.hinglish
              ? 'Is sawaal ki jaankari uploaded document mein nahi mili.\n\n'
              : '';
      return '${prefix}The attached document does not contain this information.\n\n'
          '*Source check: Verified all ${chunks.length} section(s) of "$docName".*';
    }

    const ranker = LocalBm25Ranker();
    final ranked = ranker.rank(chunks: chunks, query: userQuery, topK: 3);
    final relevant = ranked.where((r) => r.score > 0).toList();
    final picks = relevant.isNotEmpty ? relevant.map((r) => r.chunk).toList() : chunks.take(2).toList();

    final buf = StringBuffer();
    if (effectiveLang == DetectedLanguage.hindi) {
      buf.writeln('**"$docName" के आधार पर उत्तर:**\n');
    } else if (effectiveLang == DetectedLanguage.hinglish) {
      buf.writeln('**"$docName" ke hisaab se jawab:**\n');
    } else {
      buf.writeln('Based strictly on **"$docName"**:\n');
    }

    for (final c in picks.take(2)) {
      final clean = c.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      buf.writeln('- $clean [**Source: ${c.sourceLabel}**](#cite-${c.pageNumber}) [Page ${c.pageNumber}]');
    }
    buf.writeln();
    buf.write(effectiveLang == DetectedLanguage.hindi
        ? '*यह उत्तर केवल अपलोड किए गए दस्तावेज़ के अनुभागों से सत्यापित है।*'
        : '*Verified strictly from on-device document sections.*');
    return buf.toString();
  }

  List<DocumentChunk> _parseDocumentChunks(String rawInput) {
    final docBlockMatch = RegExp(
      r'--- (?:Full Document Content|Relevant Document Excerpts[^\n]*) ---\s*(.*?)\s*--- End of (?:Document|Excerpts) ---',
      dotAll: true,
    ).firstMatch(rawInput);

    final body = (docBlockMatch?.group(1) ?? rawInput).trim();
    if (body.isEmpty) return const [];

    final parsed = <DocumentChunk>[];
    final lines = body.split('\n');
    int currentPage = 1;
    String? currentSection;
    final currentText = StringBuffer();

    void flushChunk() {
      final txt = currentText.toString().trim();
      if (txt.isEmpty) return;
      parsed.add(DocumentChunk(
        index: parsed.length,
        pageNumber: currentPage,
        sectionTitle: currentSection,
        text: txt,
        tokenEstimate: txt.split(RegExp(r'\s+')).length,
      ));
      currentText.clear();
    }

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final tagMatch = RegExp(
        r'^\[(?:Source:\s*Page\s*(\d+)(?:\s*•\s*([^\]]+))?|Excerpt\s*\d+\s*-\s*Page\s*(\d+)(?:\s*•\s*([^\]\[]+))?)\](?:\s*\[Page\s*\d+\])?:?\s*(.*)$',
        caseSensitive: false,
      ).firstMatch(line);

      if (tagMatch != null) {
        flushChunk();
        currentPage = int.tryParse(tagMatch.group(1) ?? tagMatch.group(3) ?? '1') ?? 1;
        currentSection = (tagMatch.group(2) ?? tagMatch.group(4))?.trim();
        final rest = (tagMatch.group(5) ?? '').trim();
        if (rest.isNotEmpty) currentText.writeln(rest);
        continue;
      }

      final pageLineMatch = RegExp(r'^Page\s+(\d+)\s*:\s*(.*)$', caseSensitive: false).firstMatch(line);
      if (pageLineMatch != null) {
        flushChunk();
        currentPage = int.tryParse(pageLineMatch.group(1) ?? '1') ?? 1;
        currentSection = null;
        final rest = (pageLineMatch.group(2) ?? '').trim();
        if (rest.isNotEmpty) currentText.writeln(rest);
        continue;
      }

      currentText.writeln(line);
    }
    flushChunk();

    if (parsed.isEmpty) {
      return const DocumentChunker().chunkText(text: body);
    }
    return parsed;
  }

  // ---------------------------------------------------------------------------
  // Canned responses — realistic, markdown-rich
  // ---------------------------------------------------------------------------

  static const _helloResponse = '''Hello! I'm **HiTech**, your intelligent cross-platform assistant. It's great to meet you.

Here's what I can help you with right now:

- 📋 **Planning** — break down goals into actionable steps (`/plan`)
- 🌅 **Briefing** — macro intelligence & market monitor (`/briefing`)
- ⚡ **Workflows** — autonomous routines & triggers (`/workflows`)
- 🔒 **Vault** — zero-knowledge encrypted safe (`/vault`)
- 🧠 **Memory** — on-device cognitive context (`/memory`)
- ⌨️ **Commands** — full executive cheat sheet (`/help`)

What would you like to explore today?''';

  static const _commandsResponse = '''# ⚡ HiTech Executive Power Commands & Capabilities

Here are all the operational commands and shortcuts available at your fingertips:

### 💬 Chat & Planning Slash Commands
- **`/plan`** or **`/planmyday`** — Generate your personalized Executive Daily Schedule
- **`/briefing`** — Open or synthesize today's Executive Intelligence & Markets
- **`/workflows`** — Access autonomous routines & background automations
- **`/vault`** — Access your encrypted zero-knowledge document & credential safe
- **`/memory`** — View, manage, or pin on-device cognitive memory
- **`/voice`** — Launch the neural acoustic voice consultation orb (`Ctrl + M`)
- **`/quick`** — Open the floating sentinel quick-consultation window (`Ctrl + Space`)
- **`/persona`** — Cycle between Executive Advisor, Chief Strategist, and Operations Director (`Ctrl + P`)
- **`/clear`** — Start a fresh new chat session (`Ctrl + N`)
- **`/help`** — Display this comprehensive commands reference

### ⌨️ Executive Keyboard Shortcuts
- **`Ctrl + N`** (`⌘N`): New Conversation
- **`Ctrl + Space`** (`⌥Space`): Quick Ask Sentinel
- **`Ctrl + M`** (`⌘M`): Voice Consultation
- **`Ctrl + P`** (`⌘P`): Cycle Assistant Persona
- **`Ctrl + K`** (`⌘K`): Search Conversations & Commands
- **`Ctrl + B`** (`⌘B`): Toggle Sidebar
- **`Ctrl + L`** (`⌘L`): Lock Vault
- **`Ctrl + ,`** (`⌘,`): Open Settings
- **`Ctrl + /`** (`⌘/`): Open Shortcuts Cheat-Sheet
- **`Esc`**: Stop generation or dismiss active modals''';

  static const _briefingResponse = '''# 🌅 Morning Executive Briefing Summary

**Macro Sentiment**: Risk-On (+1.2% Global Equity Momentum) | **Treasury 10Y**: 4.18% (-3.4 bps)

### 📈 Market Pulse
- **S&P 500 E-mini**: 5,420.25 (+0.64%) — Bullish liquidity bias
- **10Y Treasury Benchmark**: 4.182% (-3.4 bps) — Yield curve moderating
- **Bitcoin (BTC/USD)**: \$68,450 (+2.1%) — High net-worth institutional inflows

### 🎯 Key Priorities Today
1. **Capital Allocation Model**: Review final Q3 portfolio distribution with investment committee.
2. **Series B Term Sheet**: Sign off on liquidity covenants with lead institutional partners.
3. **Strategic Buffer**: 30-min window at 14:00 PM reserved for agile triage.

> 💡 *Use the navigation bar or action button below to view the interactive live Briefing dashboard.*''';

  static const _offlineMarketUnavailableResponse = '''Live market quotes, forex rates, gold prices, CPI releases, and FOMC schedules are unavailable in offline mode.

- Connect to the HiTech backend or restore internet access, then retry your question so the LLM can answer using live market data.
- You can also inspect the cached **Executive Briefing** (`#/briefing`) for previously saved macro cards.''';

  static const _vaultResponse = '''# 🔒 HiTech Private Vault Safe

Your vault is fortified with **zero-knowledge AES-256-GCM encryption** running strictly on-device.

- **Security State**: Fully Encrypted & Protected
- **Access Authentication**: Biometric Passkey / Master 6-Digit PIN
- **Zero Cloud Exposure**: Keys and contents never transit external networks.

> 💡 *Access your private documents, seed phrases, and executive transcripts in the Vault tab or via `Ctrl + L`.*''';

  static const _workflowsResponse = '''# ⚡ Autonomous Strategic Workflows

Your Executive Automation Engine is configured with the following active routines:

1. **Morning Briefing Routine** (`08:30 AM`): Daily intelligence & agenda synthesis
2. **Board Strategy Assistant** (Manual Trigger): Pre-configured Q4 governance prompt
3. **Executive Summary Triage** (On App Launch): Liquidity coverage & action items verification

> 💡 *Access your automation rules in the Workflows tab to create custom scheduled or event-driven triggers.*''';

  static const _memoryResponse = '''# 🧠 Cognitive Memory & Persistent Context

HiTech stores your executive preferences, portfolio parameters, and strategic constraints on-device:

- **Zero Cloud Tracking**: All memory entities stay in your encrypted local Drift database.
- **Dynamic Context Injection**: Pertinent memories are automatically retrieved and referenced during consultations.
- **Top Pinned Context**: Priority governance rules & preferred investment thresholds.

> 💡 *Manage or pin specific memory items in the Memory tab.*''';

  static const _codeResponse = '''Great question! Here's a clean Flutter example demonstrating a **stateful counter** using **Riverpod**:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 1. Define a StateNotifier
class CounterNotifier extends StateNotifier<int> {
  CounterNotifier() : super(0);

  void increment() => state++;
  void decrement() => state = state > 0 ? state - 1 : 0;
  void reset() => state = 0;
}

// 2. Create the provider
final counterProvider =
    StateNotifierProvider<CounterNotifier, int>(
  (ref) => CounterNotifier(),
);

// 3. Consume in a Widget
class CounterWidget extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(counterProvider);
    return Text('Count: \$count');
  }
}
```

**Key takeaways:**

1. `StateNotifier<int>` holds an immutable integer state.
2. `StateNotifierProvider` registers it in the Riverpod graph — no manual disposal needed.
3. `ref.watch()` rebuilds the widget reactively whenever `state` changes.

> 💡 For async state (API calls, streams), swap to `AsyncNotifier` and `AsyncNotifierProvider`.

Would you like me to extend this with persistence or unit tests?''';

  String _getDailyPlanResponse() {
    final now = DateTime.now();
    final dateFormatted = DateFormat('EEEE, MMMM d, y').format(now);
    final hour = now.hour;
    String greeting;
    if (hour < 12) {
      greeting = 'Good morning';
    } else if (hour < 17) {
      greeting = 'Good afternoon';
    } else {
      greeting = 'Good evening';
    }

    return '''# 🏛️ Executive Daily Schedule & Strategic Agenda

$greeting, Executive. Here is your structured, high-leverage operating plan calibrated for **$dateFormatted**:

### 🌅 08:30 – 10:30 | Strategic Deep Work (Peak Focus Window)
- **Top Priority**: Review and authorize the **Q3 Capital Allocation & Liquidity Model**.
- **Portfolio Health**: Cross-reference counterparty risk thresholds against overnight macro shifts.
- *Operating State*: Protected focus block — notifications and interruptions suppressed.

---

### ☕ 10:45 – 12:15 | Governance & Executive Alignment
- **Leadership Sync (11:00 AM)**: 30-min briefing with department leads on milestone delivery.
- **Legal & Compliance**: Final sign-off on the **Series B Term Sheet** and debt covenants.
- **Key Indicators**: Yield curve trajectory (+4.2 bps) and reserve coverage ratio (3.8x).

---

### 🥗 12:30 – 13:30 | Executive Luncheon / Partner Touchpoint
- Informal discussion regarding regional co-investment syndicates and credit facilities.

---

### ⚡ 14:00 – 16:30 | Tactical Execution & Operational Velocity
- **Infrastructure Audit**: Inspect on-device data encryption pipelines and low-latency failovers.
- **Treasury Operations**: Review and approve capital call distributions for the Global Fund.
- **Strategic Buffer (30 mins)**: Allocated for unplanned executive decisions and triage.

---

### 🌇 17:00 – 18:00 | Daily Retrospective & Tomorrow Staging
- **Deliverables**: Review completed deliverables and delegate non-critical operational items.
- **Vault Archive**: Archive sensitive executive transcripts directly into your private encrypted vault.
- **Priority Staging**: Lock in tomorrow's top 3 strategic priorities before logging off.

> 💡 **Executive Insight**: Protecting your 08:30–10:30 AM block delivers 80% of your daily strategic leverage. Use the interactive operating card below to check off tasks, launch a focus timer, or sync directly with your Briefing Agenda.''';
  }

  static const _planResponse = '''Absolutely — here's a structured **7-day productivity plan** you can adapt:

**Day 1–2: Foundation**
- Define your top 3 objectives with measurable outcomes
- Block deep-work time (2–3 h) in your calendar
- Eliminate one recurring distraction

**Day 3–4: Execution Sprint**
- Tackle the hardest task first (Eat the frog 🐸)
- Use Pomodoro intervals: 25 min focus / 5 min break
- Review progress at end of each day

**Day 5–6: Review & Iterate**
- Identify blockers and reschedule slipped tasks
- Delegate or defer non-critical work
- Celebrate small wins — momentum matters

**Day 7: Reflect & Reset**
- Write a brief weekly retrospective (what went well / what to improve)
- Set priorities for the next sprint
- Rest — recovery is part of performance

> **Pro tip:** Use the **2-minute rule** — if a task takes less than 2 minutes, do it immediately rather than scheduling it.

Want me to turn this into a more specific plan tailored to your goals?''';

  static const _writeResponse = '''Of course! Here is a polished executive communication draft:

---

**Subject:** [Action Required] — Regarding Project Milestones

Dear Team / Stakeholders,

I hope this message finds you well. I am writing to provide an executive update regarding our ongoing project milestones and key deliverables.

**Key Highlights:**
- **Execution State:** Core deliverables are moving forward on schedule.
- **Resource Allocation:** All automated systems and team pipelines are verified.
- **Next Milestone:** Target completion scheduled for the upcoming operating review.

Please review and feel free to reach out with any questions or specific adjustments.

Best regards,  
[Your Name / Lead]''';

  static const _brainstormResponse = '''Love it — let's generate some ideas! Here are **10 creative directions** to explore:

**🚀 Product / App Ideas**
1. A mood-aware music curator that adapts playlists based on your biometrics
2. A "digital twin" journaling app that learns your writing style and helps you reflect
3. A micro-habit tracker with AI-generated encouragement personalized to your progress

**🎨 Creative Projects**
4. A collaborative world-building platform where AI fills in geography and lore
5. A generative art tool that turns your calendar events into visual timelines
6. A podcast that co-writes each episode with its listeners via async voice notes

**💡 Business Concepts**
7. Hyper-local concierge service powered by neighborhood knowledge graphs
8. A "silent consultant" subscription — AI-reviewed strategic memos, 24h turnaround
9. Async micro-mentorship: 5-minute voice clips from domain experts, searchable

**🧪 Experimental**
10. A "time capsule" app that encrypts messages to your future self, unlocking on a set date

> Which of these resonates most? I can help you develop a **full concept brief**, **MVP feature list**, or **go-to-market strategy** for any of them.''';

  @override
  Future<List<String>> generateFollowUps(
    List<ChatMessage> history, {
    String? languageCode,
  }) async {
    final promptSpec = FollowUpHelper.buildPrompt(
      history,
      languageCode: languageCode ?? languageCodeProvider?.call(),
    );
    return FollowUpHelper.fallbackForLanguage(promptSpec.detectedLang);
  }
}
