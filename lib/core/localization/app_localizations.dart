import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hitech/core/localization/language_service.dart';

/// Application localization strings across English, Hindi (Devanagari), and Hinglish.
class AppLocalizations {
  final Locale locale;
  final String settingCode;

  const AppLocalizations(this.locale, {this.settingCode = 'auto'});

  static const supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
  ];

  static const localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  static AppLocalizations of(BuildContext context, {String settingCode = 'auto'}) {
    final locale = Localizations.maybeLocaleOf(context) ?? const Locale('en');
    return AppLocalizations(locale, settingCode: settingCode);
  }

  String get _langKey {
    final mode = AppLanguageMode.fromCode(settingCode);
    switch (mode) {
      case AppLanguageMode.hindi:
        return 'hi';
      case AppLanguageMode.hinglish:
        return 'hinglish';
      case AppLanguageMode.english:
        return 'en';
      case AppLanguageMode.auto:
        return locale.languageCode == 'hi' ? 'hi' : 'en';
    }
  }

  String tr(String key) {
    final map = _strings[key];
    if (map == null) return key;
    return map[_langKey] ?? map['en'] ?? key;
  }

  static const Map<String, Map<String, String>> _strings = {
    'nav_briefing': {
      'en': 'Dashboard',
      'hi': 'डैशबोर्ड',
      'hinglish': 'Dashboard',
    },
    'nav_forex': {
      'en': 'Forex Calendar',
      'hi': 'फॉरेक्स कैलेंडर',
      'hinglish': 'Forex Calendar',
    },
    'nav_chat': {
      'en': 'AI Chat',
      'hi': 'एआई चैट',
      'hinglish': 'AI Chat',
    },
    'nav_documents': {
      'en': 'Documents',
      'hi': 'दस्तावेज़',
      'hinglish': 'Documents',
    },
    'nav_vault': {
      'en': 'Vault',
      'hi': 'वॉल्ट',
      'hinglish': 'Vault',
    },
    'nav_image_studio': {
      'en': 'Image Studio',
      'hi': 'इमेज स्टूडियो',
      'hinglish': 'Image Studio',
    },
    'nav_workflows': {
      'en': 'Workflows',
      'hi': 'वर्कफ़्लो',
      'hinglish': 'Workflows',
    },
    'nav_settings': {
      'en': 'Settings',
      'hi': 'सेटिंग्स',
      'hinglish': 'Settings',
    },
    'chat_new': {
      'en': 'New Conversation',
      'hi': 'नई बातचीत',
      'hinglish': 'Nayi Chat',
    },
    'chat_input_hint': {
      'en': 'Ask HiTech anything... (try "/" for commands)',
      'hi': 'HiTech से कुछ भी पूछें... (कमांड के लिए "/" लिखें)',
      'hinglish': 'HiTech se kuch bhi poochein... (commands ke liye "/" likhein)',
    },
    'briefing_pending_tasks': {
      'en': 'Pending Tasks',
      'hi': 'पेंडिंग टास्क',
      'hinglish': 'Pending Tasks',
    },
    'docs_title': {
      'en': 'Documents Library',
      'hi': 'दस्तावेज़ लाइब्रेरी',
      'hinglish': 'Documents Library',
    },
    'docs_subtitle': {
      'en': 'Upload PDFs, text files, or notes for verified Document Q&A',
      'hi': 'दस्तावेज़ Q&A के लिए PDF, TXT या नोट्स अपलोड करें',
      'hinglish': 'Document Q&A ke liye PDF, TXT ya notes upload karein',
    },
    'docs_upload_btn': {
      'en': 'Upload File (PDF, TXT, MD, DOCX)',
      'hi': 'फ़ाइल अपलोड करें (PDF, TXT, MD)',
      'hinglish': 'File Upload Karein (PDF, TXT, MD)',
    },
    'docs_new_note': {
      'en': 'Create Text Note',
      'hi': 'नया टेक्स्ट नोट बनाएँ',
      'hinglish': 'Naya Text Note Banayein',
    },
    'docs_ask_in_chat': {
      'en': 'Ask in Chat',
      'hi': 'चैट में पूछें',
      'hinglish': 'Chat Mein Poochein',
    },
    'docs_empty': {
      'en': 'No documents saved yet. Upload a PDF, TXT file, or create a note to start.',
      'hi': 'अभी कोई दस्तावेज़ सहेजा नहीं गया है। शुरू करने के लिए PDF, TXT फ़ाइल या नोट अपलोड करें।',
      'hinglish': 'Abhi koi document saved nahi hai. Start karne ke liye PDF, TXT file ya note upload karein.',
    },
    'settings_title': {
      'en': 'Executive Preferences & Sovereign Settings',
      'hi': 'सेटिंग्स और प्राथमिकताएँ',
      'hinglish': 'Executive Preferences & Settings',
    },
    'settings_subtitle': {
      'en': 'Personalize design atmosphere, neural voices, and zero-knowledge privacy',
      'hi': 'थीम, भाषा, वॉइस और प्राइवेसी सेटिंग्स कस्टमाइज़ करें',
      'hinglish': 'Theme, language, voice aur privacy settings customize karein',
    },
    'settings_language_title': {
      'en': 'Language & Executive Localization',
      'hi': 'भाषा और स्थानीयकरण',
      'hinglish': 'Language & Localization',
    },
    'settings_language_subtitle': {
      'en': 'Select Auto to automatically reply in Hindi, Hinglish, or English, or pin a specific language.',
      'hi': 'ऑटो पहचान चुनें या अंग्रेज़ी, हिन्दी या हिंग्लिश भाषा सेट करें।',
      'hinglish': 'Auto detect rakhein ya English, Hindi, Hinglish select karein.',
    },
    'settings_voice_title': {
      'en': 'Neural Voice Synthesis',
      'hi': 'वॉइस और स्पीच सेटिंग्स',
      'hinglish': 'Voice & Speech Settings',
    },
    'reminder_confirm_title': {
      'en': 'Confirm Smart Reminder',
      'hi': 'स्मार्ट रिमाइंडर कन्फर्म करें',
      'hinglish': 'Smart Reminder Confirm Karein',
    },
    'reminder_save_task': {
      'en': 'Save Task & Remind Me',
      'hi': 'टास्क सहेजें और याद दिलाएँ',
      'hinglish': 'Task Save Karein & Remind Karein',
    },
    'reminder_task_title': {
      'en': 'TASK TITLE',
      'hi': 'टास्क शीर्षक',
      'hinglish': 'TASK TITLE',
    },
    'reminder_edit': {
      'en': 'Edit',
      'hi': 'बदलें',
      'hinglish': 'Edit',
    },
    'reminder_cancel': {
      'en': 'Cancel',
      'hi': 'रद्द करें',
      'hinglish': 'Cancel',
    },
    'reminder_today': {
      'en': 'Today',
      'hi': 'आज',
      'hinglish': 'Aaj',
    },
    'reminder_tomorrow': {
      'en': 'Tomorrow',
      'hi': 'कल',
      'hinglish': 'Kal',
    },
    'voice_title': {
      'en': 'HiTech Voice Consultation',
      'hi': 'हाईटेक वॉइस असिस्टेंट',
      'hinglish': 'HiTech Voice Consultation',
    },
    'voice_stop_listening': {
      'en': 'Stop Listening',
      'hi': 'सुनना रोकें',
      'hinglish': 'Stop Listening',
    },
    'voice_stop_speaking': {
      'en': 'Stop Speaking',
      'hi': 'बोलना रोकें',
      'hinglish': 'Stop Speaking',
    },
    'voice_send_chat': {
      'en': 'Send to Chat',
      'hi': 'चैट में भेजें',
      'hinglish': 'Send to Chat',
    },
  };
}

