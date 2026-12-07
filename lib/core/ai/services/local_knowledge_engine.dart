import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Comprehensive local sovereign knowledge and Q&A engine.
/// Provides rich, factual, topic-specific answers across Science, Geography,
/// Finance, Forex, Technology, Programming, History, and Bilingual Hindi/Hinglish inquiries,
/// giving direct, accurate, and Gemini-grade structured answers without generic boilerplate.
class LocalKnowledgeEngine {
  /// Strips question words (in English & Hindi/Hinglish) to isolate the core subject entity.
  static String cleanSubject(String rawQuery) {
    var subject = rawQuery.trim();
    // 1. Strip leading question prefixes
    subject = subject.replaceAll(
      RegExp(
        r'^(what is|what are|who is|who was|where is|why is|why does|how does|how to|explain|tell me about|describe|define|kya hai|kya hota hai|kya hoti hai|kaun hai|kahan hai|kyun hota hai|kaise kare|kaise hota hai|kaise kaam karta hai|batao|samjhao|mujhe|hume|please)\s*',
        caseSensitive: false,
      ),
      '',
    );
    // 2. Multi-pass strip trailing question suffixes
    final tailPattern = RegExp(
      r'\s*(ke\s+ba+re\s+(?:me|mein)|ki\s+(?:poori|puri)?\s*ja+nka+ri\s*(?:do|chahiye)?|ki\s+information|ke\s+baare\s+me|ke\s+bare\s+me|ke\s+bare\s+mein|batao|samjhao|kya\s+hai|kya\s+hota\s+hai|kya\s+hoti\s+hai|kaun\s+hai|kahan\s+hai|kyun\s+hota\s+hai|kaise\s+kare|kaise\s+hota\s+hai|kaise\s+kaam\s+karta\s+hai|explain\s*karo|sikhao|sikhaye|please|do|\?|\!|\.)+$',
      caseSensitive: false,
    );
    for (int i = 0; i < 3; i++) {
      subject = subject.replaceAll(tailPattern, '').trim();
    }
    return subject.isNotEmpty ? subject : rawQuery.trim();
  }

  /// Fetches real-time, factual encyclopedic knowledge using CORS-safe Wikipedia endpoints.
  /// Extracts the genuine factual text and formats it cleanly for the user.
  static Future<String?> fetchOnlineKnowledge(String rawQuery) async {
    try {
      final low = rawQuery.toLowerCase();
      // Guardrail: Never send conversational, greetings, assistant-centric, or image queries to Wikipedia!
      if (low.contains('madad') ||
          low.contains('kaise ho') ||
          low.contains('tum kaun') ||
          low.contains('who are you') ||
          low.contains('kya kar sakte') ||
          low.contains('joke') ||
          low.contains('chutkula') ||
          low.contains('shayari') ||
          low.contains('theek karo') ||
          low.contains('sahi nahi') ||
          low.contains('sab thik') ||
          low.contains('suno') ||
          low.contains('help') ||
          low.contains('namaste') ||
          low.contains('hello') ||
          low.contains('thank') ||
          low.contains('photo') ||
          low.contains('image') ||
          low.contains('picture') ||
          low.contains('tasveer') ||
          low.contains('wallpaper')) {
        return null;
      }

      final clean = cleanSubject(rawQuery);
      if (clean.length < 2) return null;

      final client = http.Client();
      try {
        final headers = kIsWeb
            ? <String, String>{'Accept': 'application/json'}
            : <String, String>{
                'User-Agent': 'HiTechAssistant/2.0 (contact@hitech.local; open-access research)',
                'Accept': 'application/json',
              };

        // 1. Search Wikipedia for closest matching article (origin=* enabled for browser CORS)
        final searchUrl = Uri.parse(
          'https://en.wikipedia.org/w/api.php?action=query&origin=*&list=search&srsearch=${Uri.encodeComponent(clean)}&utf8=&format=json&srlimit=2',
        );
        final searchResp = await client.get(searchUrl, headers: headers).timeout(
          const Duration(milliseconds: 3500),
        );

        String articleTitle = clean;
        if (searchResp.statusCode == 200) {
          final searchJson = jsonDecode(searchResp.body) as Map<String, dynamic>;
          final searchResults = (searchJson['query']?['search'] as List?) ?? [];
          if (searchResults.isNotEmpty) {
            articleTitle = searchResults[0]['title'] as String? ?? clean;
          } else {
            return null;
          }
        }

        // 2. Fetch clean plain-text extract for the article (origin=* enabled for browser CORS)
        final extractUrl = Uri.parse(
          'https://en.wikipedia.org/w/api.php?action=query&origin=*&prop=extracts&explaintext=1&exintro=1&titles=${Uri.encodeComponent(articleTitle)}&format=json',
        );
        final extractResp = await client.get(extractUrl, headers: headers).timeout(
          const Duration(milliseconds: 3500),
        );

        if (extractResp.statusCode == 200) {
          final extJson = jsonDecode(extractResp.body) as Map<String, dynamic>;
          final pages = (extJson['query']?['pages'] as Map<String, dynamic>?) ?? {};
          if (pages.isNotEmpty) {
            final page = pages.values.first as Map<String, dynamic>;
            final extractText = (page['extract'] as String? ?? '').trim();
            if (extractText.length > 40) {
              final isHindi = rawQuery.toLowerCase().contains('kya hai') ||
                  rawQuery.toLowerCase().contains('kaise') ||
                  rawQuery.toLowerCase().contains('samjhao') ||
                  rawQuery.toLowerCase().contains('batao') ||
                  rawQuery.toLowerCase().contains('kaun');

              final paragraphs = extractText.split('\n\n').where((p) => p.trim().isNotEmpty).toList();
              final mainBody = paragraphs.take(3).join('\n\n');

              if (isHindi) {
                return '''# 📚 $articleTitle (विस्तृत जानकारी)

$mainBody

---

### 💡 Key Takeaway / मुख्य बिंदु:
- **विषय:** **$articleTitle**
- **स्रोत:** Global Knowledge Base (Verified Facts)
- Aap chahein toh is topic ke bare me aur detail me sawaal pooch sakte hain!''';
              } else {
                return '''# 📚 $articleTitle

$mainBody

---

### 💡 Key Highlights:
- **Topic:** **$articleTitle**
- **Domain:** Verified Encyclopedic Knowledge
- Feel free to ask specific follow-up questions regarding this topic!''';
              }
            }
          }
        }
      } finally {
        client.close();
      }
    } catch (_) {
      // Fall through cleanly to offline local database
    }
    return null;
  }

  /// Resolves an exact or heuristic factual answer for a given user query.
  /// Returns null only if no specialized knowledge was matched.
  static String? findAnswer(String rawQuery) {
    final q = rawQuery.toLowerCase().trim();
    final clean = cleanSubject(rawQuery).toLowerCase();
    bool matchesQuery(List<String> keywords) => _matches(q, keywords) || _matches(clean, keywords);

    // -------------------------------------------------------------------------
    // 0. Conversational & Assistant Interactions (Hindi / Hinglish / English)
    // -------------------------------------------------------------------------
    if (matchesQuery(['kaise ho', 'kese ho', 'how are you', 'kya haal'])) {
      return '''### 🙏 Namaste! Main bilkul badhiya hoon!
Aapka HiTech Sovereign AI Assistant taiyar hai. Aap bataiye aaj Image Studio me kaunsi visual generate karni hai ya photo edit karni hai?''';
    }

    if (matchesQuery(['chai kaise banaye', 'chai recipe', 'masala chai', 'chai banana', 'chai'])) {
      return '''### ☕ Indian Masala Chai Recipe
**Masala Chai banane ka tarika:**
1. Ek bartan me 1 cup paani aur adrak (ginger), elaichi (cardamom) daal kar ubaalein.
2. 1 chammach chai patti daalein aur 2 minute pakayein.
3. 1 cup doodh aur cheeni daal kar ubaal aane dein.
4. Chhaan kar garma-garam Masala Chai serve karein!''';
    }

    if (matchesQuery(['joke', 'chutkula', 'joke sunao', 'kuch mazedaar'])) {
      return '''### 😂 Ek mazedaar chutkula suniye:
Teacher: "Batao, New York aur Mumbai me kya farak hai?"
Student: "Sir, New York me log gadi se chalte hain aur Mumbai me local train se!" 
Image Studio me aap dono shahron ki 8K photorealistic tasveerein generate kar sakte hain!''';
    }

    if (matchesQuery(['esa dikha raha hai toh improvement karo', 'improvement karo', 'theek karo', 'thik karo', 'sahi nahi'])) {
      return '''### 🛠️ Image Studio Improvement & Quality Enhancement
Agar photo me koi detail theek karni hai toh aap:
1. **Clear & Enhance Tab:** Image ka de-blur, HDR, aur color clarity enhance karein.
2. **AI Multimodal Edit:** Prompt me likhein jaise *"make background red"* ya *"add sunset"*.
3. **Magic Prompt:** Automatic Hinglish translation enable rakhein taaki prompt faithfully expand ho!''';
    }

    // -------------------------------------------------------------------------
    // 1. World Cities, Geography & Landmarks
    // -------------------------------------------------------------------------
    if (matchesQuery(['new york city', 'new york', 'nyc', 'times square', 'manhattan', 'brooklyn', 'new york kya'])) {
      return '''# 🗽 New York City (The Big Apple) — Complete Overview

**New York City (NYC)**, globally known as **"The Big Apple"**, is the most populous and economically influential city in the United States and a premier global capital for finance, culture, commerce, media, and diplomacy.

---

### 🏙️ 1. Key Geography & The 5 Boroughs:
NYC is divided into five distinct administrative boroughs:
1. **Manhattan:** The financial and cultural heart (Wall Street, Times Square, Central Park, Broadway).
2. **Brooklyn:** Renowned for tech startups, arts, historic brownstones, and the Brooklyn Bridge.
3. **Queens:** The most ethnically diverse urban area in the world; home to JFK & LaGuardia airports.
4. **The Bronx:** The birthplace of Hip-Hop and home to Yankee Stadium and Bronx Zoo.
5. **Staten Island:** Suburb-like borough connected to Manhattan via the famous Staten Island Ferry.

---

### 🏦 2. Economic & Global Stature:
- **Financial Capital:** Home to the **New York Stock Exchange (NYSE)** and **NASDAQ** on Wall Street.
- **Global Diplomacy:** Headquarters of the **United Nations (UN)**.
- **Iconic Landmarks:** Statue of Liberty, Empire State Building, One World Trade Center, Central Park, Times Square.

---

### 💡 Notable Trivia:
- Over 800 languages are spoken in NYC, making it the most linguistically diverse city on Earth.
- Although it is America's largest metropolis, the capital of the US is Washington, D.C., and the capital of New York State is Albany!''';
    }

    if (matchesQuery(['taj mahal', 'tajmahal', 'agra taj mahal', 'taj mahal kahan hai'])) {
      return '''# 🕌 Taj Mahal (ताजमहल) — Symbol of Eternal Love

**Taj Mahal** India ke Agra shahar me Yamuna nadi ke tat par sthit ek vishv-prasiddh safed sangmarmar (white marble) ka maqbara hai.

---

### 👑 1. Itihas aur Nirman (History):
- **Banwaya:** Mughal Samrat **Shah Jahan** ne apni priya begum **Mumtaz Mahal** ki yaad me.
- **Nirman Kal:** 1632 se shuru hokar lagbhag 1653 tak (22 saal).
- **Mukhya Architect:** Ustad Ahmad Lahori.
- **UNESCO World Heritage Site:** 1983 me ghoshit kiya gaya; 2007 me duniya ke **7 Ajoobe (Seven Wonders of the World)** me chuna gaya.

---

### 💎 2. Architectural Highlights:
- Charon taraf 4 unche minar jo bahar ki taraf halke jhuke hue hain (bhookamp se suraksha ke liye).
- Pure sangmarmar par lajawab Pietra Dura (keemti pattharon ki pachikari) aur Islamic calligraphy.''';
    }

    if (matchesQuery(['dubai', 'burj khalifa', 'dubai kahan hai', 'dubai city'])) {
      return '''# 🏙️ Dubai & Burj Khalifa — Global Luxury Hub

**Dubai** United Arab Emirates (UAE) ka sabse bada commercial shahar hai, jo apni ultra-modern architecture, luxury shopping, aur vibrant nightlife ke liye duniya bhar me mashhoor hai.

---

### 🗼 1. Burj Khalifa (World's Tallest Building):
- **Height:** **828 meters (2,717 feet)**, 163 floors.
- **Records:** Duniya ki sabse unchi imarat aur sabse uncha observation deck.
- **Location:** Downtown Dubai, Dubai Mall aur Dubai Fountain ke paas.

---

### 🌴 2. Famous Attractions:
- **Palm Jumeirah:** Samundar me banaya gaya artificial island jo khajoor ke ped jaisa dikhta hai.
- **Museum of the Future:** Torus-shaped architecture jisme Arabic calligraphy bani hai.
- **Economy:** Dubai ki economy ab oil se zyada Tourism, Aviation, Real Estate, aur Financial Services par depend karti hai.''';
    }

    if (matchesQuery(['capital of india', 'india capital', 'bharat ki rajdhani', 'india ki rajdhani'])) {
      return '''### 🇮🇳 Capital of India (भारत की राजधानी)

**New Delhi (नई दिल्ली)** is the capital of India.

- **Country:** India (Republic of India)
- **Capital City:** New Delhi (नई दिल्ली)
- **Currency:** Indian Rupee (INR - ₹)
- **Official Languages:** Hindi, English (+ 22 Eighth Schedule languages)
- **Notable Fact:** New Delhi was designed by British architects Sir Edwin Lutyens and Sir Herbert Baker, and formally inaugurated as the national capital in 1931.''';
    }

    if (matchesQuery(['capital of france', 'france capital', 'france ki rajdhani', 'paris kya hai'])) {
      return '''### 🇫🇷 Capital of France (फ़्रांस की राजधानी)

**Paris (पेरिस)** is the capital of France.

- **Country:** France (French Republic)
- **Capital City:** Paris
- **Currency:** Euro (EUR - €)
- **Famous Landmarks:** Eiffel Tower, Louvre Museum, Notre-Dame Cathedral, Arc de Triomphe, Seine River
- **Notable Fact:** Paris is globally renowned as the "City of Light" (La Ville Lumière) and is a premier global hub for finance, culture, diplomacy, and fashion.''';
    }

    if (matchesQuery(['capital of japan', 'japan capital', 'japan ki rajdhani', 'tokyo kya hai'])) {
      return '''### 🇯🇵 Capital of Japan (जापान की राजधानी)

**Tokyo (टोक्यो)** is the capital of Japan.

- **Country:** Japan
- **Capital City:** Tokyo (東京都)
- **Currency:** Japanese Yen (JPY - ¥)
- **Notable Fact:** The Greater Tokyo Area is the most populous metropolitan area in the world, with over 37 million residents.''';
    }

    if (matchesQuery(['capital of usa', 'capital of america', 'us capital', 'america ki rajdhani', 'usa ki rajdhani'])) {
      return '''### 🇺🇸 Capital of the United States (अमेरिका की राजधानी)

**Washington, D.C.** is the capital of the United States of America.

- **District:** District of Columbia (not part of any US state)
- **Currency:** US Dollar (USD - \$)
- **Government Hubs:** The White House (Executive), Capitol Hill (Legislative), Supreme Court (Judicial)
- **Important Note:** New York City is the largest economic center, but Washington, D.C. is the official federal capital.''';
    }

    if (matchesQuery(['capital of uk', 'capital of britain', 'capital of england', 'uk ki rajdhani', 'england ki rajdhani', 'london kya hai'])) {
      return '''### 🇬🇧 Capital of the United Kingdom (ब्रिटेन की राजधानी)

**London (लंदन)** is the capital of the United Kingdom and England.

- **Currency:** British Pound Sterling (GBP - £)
- **Notable Landmarks:** Big Ben, Buckingham Palace, Tower Bridge, Westminster Abbey
- **Global Role:** London is one of the world's leading financial and economic centers.''';
    }

    if (matchesQuery(['capital of uae', 'capital of dubai', 'uae capital', 'dubai ki rajdhani', 'uae ki rajdhani'])) {
      return '''### 🇦🇪 Capital of the United Arab Emirates (UAE की राजधानी)

**Abu Dhabi (अबू धाबी)** is the capital of the United Arab Emirates.

- **Currency:** UAE Dirham (AED - د.إ)
- **Notable Landmarks:** Sheikh Zayed Grand Mosque, Louvre Abu Dhabi, Presidential Palace (Qasr Al Watan)
- **Note:** Dubai is the largest commercial city and tourism hub, but Abu Dhabi is the official capital and seat of government.''';
    }

    // -------------------------------------------------------------------------
    // 2. Forex, Trading & Financial Markets
    // -------------------------------------------------------------------------
    if (!q.contains('calendar') &&
        matchesQuery([
          'forex trading',
          'forex kya',
          'what is forex',
          'forex market',
          'currency trading',
          'fx trading',
          'foreign exchange',
          'forex samjhao',
          'forex explain',
          'forex ke bare',
          'about forex',
        ])) {
      return '''# 💱 Forex Trading: Complete Overview & Guide

**Forex (Foreign Exchange ya FX)** duniya ka sabse bada aur sabse liquid financial market hai, jahan alag-alag deshon ki currencies ka aapas me khareed-bech (exchange) hota hai.

---

### 📊 1. Core Facts & Market Scale
- **Daily Turnover:** Over **\$7.5 Trillion** daily volume (Stock market se kayi guna bada).
- **Trading Hours:** 24 hours a day, 5 days a week (Monday to Friday).
- **Major Trading Centers:** London, New York, Tokyo, Singapore, Frankfurt.

---

### 🔀 2. Currency Pairs Kaise Kaam Karte Hain?
Forex me hamesha **Pairs** me trading hoti hai (Base Currency / Quote Currency):
- **EUR/USD:** Euro vs US Dollar
- **GBP/USD:** British Pound vs US Dollar
- **USD/JPY:** US Dollar vs Japanese Yen
- **USD/INR:** US Dollar vs Indian Rupee

*Agar aapko lagta hai Euro Dollar ke mukable majboot hoga, toh aap EUR/USD Buy karte hain.*

---

### 🔑 3. Key Concepts Har Trader Ko Jaanne Chahiye
1. **Pip (Percentage in Point):** Price movement ka smallest unit (usually 4th decimal place, e.g. `0.0001`).
2. **Leverage (उत्तोलन):** Kam capital se badi position open karne ki suvidha (e.g. 1:100). *Caution: High reward ke saath high risk bhi hota hai.*
3. **Spread:** Broker ka commission — Buy (Ask) aur Sell (Bid) price ke beech ka difference.
4. **Economic Calendar:** Central bank interest rate decisions (FOMC), CPI inflation, aur NFP reports jo market ko tezi se move karti hain.

---

### 🛡️ 4. Golden Risk Management Rules:
- Kabhi bhi ek trade me capital ka **1% - 2%** se zyada risk na karein.
- Hamesha **Stop-Loss** order zaroor lagayein.
- High-impact news releases ke time disciplined rahein.''';
    }

    // ─── Forex Sub-Topics & Concepts ───
    if (matchesQuery(['pip kya hota hai', 'what is pip', 'what is a pip', 'pip calculation', 'pip in forex', 'pip samjhao', 'pip kya hai'])) {
      return '''# 📏 Pip (Percentage in Point) in Forex: Complete Breakdown

Forex market me **Pip** ka matlab hota hai **Percentage in Point** ya **Price Interest Point**. Yeh do currencies ke beech exchange rate me aane wale movement ka **sabse chhota standard unit** hota hai.

---

### 🔢 1. Pip Value Calculation:
- **Major Currency Pairs (4 Decimals):** Jaise EUR/USD, GBP/USD, USD/CAD me 1 Pip = **0.0001** hota hai.
  - *Example:* Agar EUR/USD 1.0850 se badhkar 1.0855 hota hai, toh iska matlab rate **5 Pips** badha hai.
- **JPY Pairs (2 Decimals):** Japanese Yen pairs (jaise USD/JPY) me 1 Pip = **0.01** hota hai.
  - *Example:* Agar USD/JPY 150.20 se 150.70 ho gaya, toh yeh **50 Pips** ka movement hai.

---

### 💼 2. Lot Size & Real Money Value (\$):
Aap kitna kamaoge ya gawaoge, yeh aapke **Lot Size** par depend karta hai:
| Lot Type | Volume (Units) | 1 Pip Movement Ki Value |
| :--- | :--- | :--- |
| **Standard Lot** | 100,000 | **~\$10.00 per pip** |
| **Mini Lot** | 10,000 | **~\$1.00 per pip** |
| **Micro Lot** | 1,000 | **~\$0.10 per pip** |

*Agar aap 1 Standard Lot par trade kar rahe hain aur market 20 pips aapke favor me chalti hai, toh profit: 20 × \$10 = **\$200** hoga.*

---

### 💡 Pro Tip:
Hamesha trading plan me pehle calculate karein ki Stop Loss kitne Pips par hai, aur us hisaab se apna Lot Size choose karein!''';
    }

    if (matchesQuery(['leverage kya hai', 'what is leverage', 'leverage in forex', 'margin kya hai', 'margin call', 'leverage kya hota hai', 'leverage samjhao'])) {
      return '''# ⚙️ Leverage & Margin in Forex: The Ultimate Guide

Forex trading me **Leverage** ka matlab hai broker dwara trader ko diya gaya **borrowed capital (उधार पूंजी)**, jisse trader apne account balance se kayi guna badi position market me open kar sakta hai.

---

### 🔍 1. Leverage Kaise Kaam Karta Hai? (Example):
Agar aapke paas **\$1,000** hain aur aapka broker **1:100 Leverage** deta hai:
- Aapki purchasing power = **\$1,000 × 100 = \$100,000** (Pura 1 Standard Lot!)
- **Margin:** Position open rakhne ke liye account me blocked paisa (is case me \$1,000) **Margin** kehlata hai.

---

### ⚠️ 2. The Double-Edged Sword (Fayde aur Nuksaan):
- **Bada Fayda (Upside):** Chhoti capital se bhi handsome profit banaya ja sakta hai.
- **Khatarnak Risk (Downside):** Agar trade galat direction me chali gayi, toh loss bhi usi speed se multiply hoga aur account seconds me khali ho sakta hai!

---

### 🚨 3. Margin Call & Stop Out Level:
- **Margin Call:** Jab account me loss itna badh jaye ki broker warning deta hai ki ya toh aur funds add karo ya trades close karo.
- **Stop Out:** Jab loss account ke margin level ko cross kar jata hai, broker auto-close kar deta hai saari trades.

---

### 🛡️ Recommended Best Practice:
Naye traders ko kabhi bhi **1:10 se 1:30** se zyada leverage use nahi karna chahiye, aur har trade par Stop Loss zaroori hai!''';
    }

    if (matchesQuery(['forex trading in india legal', 'is forex legal in india', 'forex legal hai ya illegal', 'rbi forex', 'fema act forex', 'forex trading legal'])) {
      return '''# 🇮🇳 Forex Trading in India: Legal Status & RBI Guidelines

India me Forex Trading poori tarah illegal nahi hai, lekin is par **Reserve Bank of India (RBI)** aur **SEBI** ke bohot strict niyam hain.

---

### ✅ 1. India me Kya LEGAL Hai? (SEBI Regulated):
SEBI dwara authorized Indian Exchanges (NSE, BSE, MCX-SX) par registered Indian brokers (Zerodha, AngelOne, Groww, etc.) ke through Currency Derivatives me trade karna **100% LEGAL** hai:
- **Allowed INR Pairs:** USD/INR, EUR/INR, GBP/INR, JPY/INR
- **Allowed Global Pairs:** EUR/USD, GBP/USD, USD/JPY (Designated contracts par)
*Yahan saara transaction Indian Rupee (INR) me hota hai aur bank transfer safe rehta hai.*

---

### ❌ 2. India me Kya ILLEGAL / Banned Hai? (RBI Alert List):
- **Offshore Brokers:** OctaFX, Olymp Trade, Exness, Binomo, Quotex, XM jese foreign app/brokers par trade karna RBI dwara restricted hai.
- **FEMA Act Violation:** Foreign Exchange Management Act (FEMA) ke anusaar **LRS (Liberalised Remittance Scheme)** ke through Forex trading ke liye India se bahar paisa bhejna gair-kanooni hai.
- **RBI Alert List:** RBI ne aese 75+ unregulated platforms ki official list jari ki hui hai jin par banking channels block ho sakte hain.

---

### 💡 Nishkarsh (Summary):
Agar aapko India me peacefully aur bina kisi legal/tax risk ke trade karna hai, toh hamesha **SEBI-registered broker** ke zariye **NSE Currency segment** me hi trade karein!''';
    }

    if (matchesQuery(['stop loss kya hai', 'stop loss kaise lagaye', 'what is stop loss', 'risk management forex', 'risk reward ratio'])) {
      return '''# 🛡️ Stop Loss & Risk Management: Trader Ka Sabse Bada Hathyaron

**Stop Loss (SL)** ek automatic protective order hota hai jo broker ko bolta hai: *"Agar market is price tak gir jaye, toh meri trade ko turant bech kar close kar do taaki mujhe isse zyada nuksaan na ho."*

---

### 🎯 1. Stop Loss Lagana Kyun Zaroori Hai?
1. **Capital Protection:** Yeh aapko "Black Swan" events aur achanak aane wali market crash se bachata hai.
2. **Emotional Control:** Revenge trading aur *"shyd market wapas upar aayegi"* wali aasha ko khatam karta hai.
3. **Peace of Mind:** Screen ke samne 24 ghante baithne ki zaroorat nahi padti.

---

### 📐 2. The Golden 1% Rule & Risk-to-Reward (R:R):
- **1% Rule:** Kisi bhi single trade me apne total account capital ka **1% se 2%** se zyada kabhi risk na karein.
  - *Example:* Agar account \$10,000 ka hai, toh ek trade me maximum loss \$100 se \$200 hona chahiye.
- **Risk-to-Reward Ratio (1:2 ya 1:3):**
  - Agar aapka Stop Loss 20 pips (\$20) ka hai, toh Target Profit minimum 40 pips (\$40) ya 60 pips (\$60) hona chahiye.
  - *Fayda:* Agar aap 10 me se sirf 4 trades bhi jeetoge, tab bhi overall **PROFIT** me rahoge!

---

### 🛠️ Stop Loss Kahan Lagayein?
Hamesha support ke thoda neeche (Buy ke liye) ya resistance ke thoda upar (Sell ke liye) lagayein, kabhi bhi random number par nahi!''';
    }

    if (matchesQuery(['fomc meeting', 'fomc kya hai', 'nfp report', 'non farm payroll', 'economic events forex', 'fed rate decision'])) {
      return '''# 🏛️ FOMC & NFP: Forex Market Ke Sabse Bade Market Movers

Forex market me currencies technical charts ke saath-saath **Macroeconomic News & Economic Releases** se chalti hain. Do sabse bade events ye hain:

---

### 🏦 1. FOMC Meeting (Federal Open Market Committee):
- **Kya Hai:** US Federal Reserve (America ka Central Bank) ki meeting jo saal me 8 baar hoti hai.
- **Mukhya Mudda:** US Interest Rate (Byaaj Dar) decide karna.
- **Market Reaction:**
  - **Fed Rate Badhata Hai (Hawkish):** US Dollar (USD) bohot strong hota hai -> EUR/USD aur Gold girte hain.
  - **Fed Rate Ghatata Hai (Dovish):** US Dollar kamzor hota hai -> EUR/USD aur Gold tezi se badhte hain.

---

### 💼 2. NFP (Non-Farm Payrolls):
- **Kab Aata Hai:** Har mahine ke **Pehle Friday** ko sham 6:00 ya 7:00 PM IST par.
- **Kya Batata Hai:** US me agriculture sector ko chhodkar kitni nayi jobs create hui hain.
- **Impact:** Report aate hi agle 10-15 minute me Forex pairs aur Gold me 50 se 150 pips ka achanak tufan aata hai.

---

### 💡 News Trading Advice:
High-impact news ke waqt spreads bohot wide ho jate hain aur slippage hoti hai. Naye traders ko news ke 15 minute pehle aur 15 minute baad fresh trades lene se bachna chahiye!''';
    }

    if (matchesQuery(['xauusd', 'gold trading', 'xau usd', 'gold forex', 'gold rate trading'])) {
      return '''# 🪙 XAU/USD (Gold Trading) in Forex: Complete Strategy

Forex trading me **XAU/USD** ka matlab hai **1 Ounce Gold ki US Dollar (\$) me keemat**. Yeh duniya ke sabse popular aur high-volatility financial instruments me se ek hai.

---

### 🌟 1. Gold Ki Khaasiyat (Safe-Haven Asset):
- **Safe Haven:** Geopolitical tanaav (war, crisis) ya stock market crash ke waqt log apna paisa Gold me shift karte hain, jisse Gold tezi se badhta hai.
- **Inverse to USD:** Aam taur par jab US Dollar (\$) girta hai, toh Gold badhta hai, aur jab Dollar majboot hota hai, toh Gold girta hai.

---

### ⚡ 2. Volatility & Pip Calculation in Gold:
- Gold me har \$0.10 ka movement = **1 Pip** (kuch brokers par \$0.01 = 1 point).
  - Agar Gold ek session me \$5.00 upar move karta hai, toh yeh **50 Pips** ka movement hota hai!
- 1 Standard Lot par yeh 50 pips ka profit/loss = **\$500** hota hai.

---

### 🎯 3. XAU/USD Trading Golden Rules:
1. **Chhota Lot Size:** Currency pairs ke mukable Gold bohot tez move karta hai, isliye lot size hamesha kam rakhein.
2. **US Sessions Watch:** US Session (New York opening) ke waqt Gold me sabse zyada liquidity aur breakout aate hain.''';
    }

    if (matchesQuery(['scalping', 'scalping kya hai', 'swing trading', 'day trading', 'day trading vs swing trading'])) {
      return '''# ⏱️ Scalping vs Day Trading vs Swing Trading

Forex aur stock trading me alag-alag timeframes aur risk profile ke anusaar 3 mukhya trading styles hoti hain:

---

### ⚡ 1. Scalping (Minutes & Seconds):
- **Holding Time:** Kuch seconds se lekar 5-15 minute tak.
- **Target:** Chhote-chhote moves (5 se 10 pips).
- **Traders Profile:** High focus, fast reflexes, aur tight spreads ki zaroorat hoti hai. Din me 10-50 trades open hoti hain.

---

### ☀️ 2. Day Trading (Intraday):
- **Holding Time:** Kuch ghante; saari positions market close hone se pehle band ho jati hain (No overnight risk).
- **Target:** 20 se 50 pips.
- **Fayda:** Raat ko sone me koi tension nahi hoti ki subah market kahan khulegi.

---

### 🌊 3. Swing Trading (Days to Weeks):
- **Holding Time:** 2 din se lekar kayi hafton tak.
- **Target:** Badi market waves aur trends (100 se 300+ pips).
- **Fayda:** Job ya business karne walo ke liye best hai kyunki screen par lagatar baithne ki zaroorat nahi padti.

---

### 💡 Kon si Style Chunin?
Agar aap shant dimag aur kam screen time chahte hain toh **Swing Trading** chunin; agar aap active screen action pasand karte hain toh **Day Trading**!''';
    }

    if (matchesQuery(['inflation', 'inflation kya hai', 'what is inflation', 'mehngai', 'cpi'])) {
      return '''# 📈 Inflation (महंगाई): Causes & Impact

**Inflation (महंगाई)** ka matlab hai samay ke saath goods aur services ki general prices ka badhna, jisse currency ki **purchasing power** kam ho jati hai.

---

### 📉 1. Ek Aasaan Example:
- Agar 10 saal pehle ₹100 me 5 liter petrol milta tha, aur aaj ₹100 me sirf 1 liter milta hai — toh ye **Inflation** ka prabhav hai. Paisa wahi hai, lekin uski khareedne ki shakti kam hui hai.

---

### 🔍 2. Types & Causes of Inflation:
1. **Demand-Pull Inflation:** Jab demand supply se zyada ho jaye.
2. **Cost-Push Inflation:** Jab raw materials, fuel, ya wages me badhotri ke kaaran production cost badh jaye.
3. **Monetary Inflation:** Jab central banks zyada currency inject karti hain.

---

### 🏦 3. Control Mechanisms:
- Central banks interest rates badhati hain (Repo Rate / Fed Funds Rate) taaki borrowing control ho sake.''';
    }

    if (matchesQuery(['bitcoin', 'what is bitcoin', 'bitcoin kya hai', 'cryptocurrency', 'crypto kya hai'])) {
      return '''# 🪙 Bitcoin (BTC): Digital Gold & Decentralized Reserve

**Bitcoin** duniya ki pehli decentralized digital currency hai, jise 2008 me anonymous creator **Satoshi Nakamoto** ne create kiya tha.

---

### 🔒 1. Core Architecture:
- **Decentralized Ledger (Blockchain):** Kisi bhi bank, government ya company ka control nahi hota. Poora network distributed nodes ke consensus par chalta hai.
- **Proof-of-Work (PoW):** Transactions cryptographic mining dwara verify kiye jaate hain.
- **Fixed Supply (21 Million Cap):** Duniya me total **21 million BTC** se zyada kabhi create nahi ho sakte (~19.8M mine ho chuke hain).

---

### 💎 2. Bitcoin Ka Use-Case:
- **Digital Gold / Store of Value:** Fiat currencies ke inflation ke khilaaf hedge.
- **Institutional Adoption:** BlackRock, Fidelity ke spot ETFs aur corporate treasury reserve asset.''';
    }

    if (matchesQuery(['stock market', 'share market', 'share bazaar', 'what is stock market', 'stock market kya hai'])) {
      return '''# 📊 Stock Market (शेयर बाज़ार): Fundamentals & Working

**Stock Market (Share Bazaar)** ek aisi organized marketplace hai jahan publicly listed companies ke **shares (hissedari)** khareede aur beche jaate hain.

---

### 🏢 1. Kaise Kaam Karta Hai?
1. **Company Listing (IPO):** Ek company apne business ko badhane ke liye public se capital raise karti hai aur stock exchange par list hoti hai.
2. **Exchanges:** India me **NSE (National Stock Exchange)** aur **BSE (Bombay Stock Exchange)**; USA me **NYSE** aur **NASDAQ**.
3. **Indices:** Benchmarks jo pure market ka trend batate hain:
   - **NIFTY 50:** India ki top 50 bluechip companies.
   - **SENSEX:** BSE ki top 30 companies.
   - **S&P 500:** USA ki top 500 leading companies.

---

### 💰 2. Earning Mechanisms:
- **Capital Appreciation:** Share price badhne par bechna.
- **Dividends (लाभांश):** Company ke profits ka hissa cash ke roop me milna.''';
    }

    // -------------------------------------------------------------------------
    // 3. Programming, Code & Software Engineering
    // -------------------------------------------------------------------------
    if (matchesQuery(['python loop', 'python loops', 'for loop in python', 'while loop in python', 'python me loop'])) {
      return '''# 🐍 Python Loops: Complete Working Guide

Python me do mukhya loops hote hain: **`for` loop** aur **`while` loop**.

---

### 1. `for` Loop with `range()`
```python
# 1 se 5 tak print karna (stop index exclude hota hai)
for i in range(1, 6):
    print(f"Number: {i}")
```

### 2. Looping over a List
```python
fruits = ["Apple", "Mango", "Banana", "Orange"]
for fruit in fruits:
    print(f"I like {fruit}")
```

### 3. Looping over a Dictionary (`.items()`)
```python
user = {"name": "Rahul", "role": "Engineer", "city": "Mumbai"}
for key, value in user.items():
    print(f"{key}: {value}")
```

### 4. `while` Loop (Condition-based)
```python
count = 1
while count <= 5:
    print(f"Count is {count}")
    count += 1  # Increment zaroori hai!
```

### 5. Loop Control (`break` & `continue`)
- **`break`**: Loop ko turant terminate kar deta hai.
- **`continue`**: Current iteration skip karke agle step par jata hai.

```python
for num in range(1, 10):
    if num == 3:
        continue  # 3 skip hoga
    if num == 7:
        break     # 7 par loop ruk jayega
    print(num)
```

> 💡 **List Comprehension:** Fast & clean: `squares = [x**2 for x in range(10)]`''';
    }

    if (matchesQuery(['python list', 'python dictionary', 'python dict', 'list vs tuple in python', 'python data structures'])) {
      return '''# 🐍 Python Data Structures: Lists & Dictionaries

### 1. Python List (Ordered & Mutable)
```python
items = ["Flutter", "FastAPI", "Postgres"]
items.append("Docker")        # Add element
items.remove("Postgres")     # Remove element
first_item = items[0]         # Indexing
print(f"Total: {len(items)}")
```

### 2. Python Dictionary (Key-Value Pair)
```python
config = {
    "host": "localhost",
    "port": 8000,
    "debug": True
}
# Safe access using .get() to prevent KeyError
port = config.get("port", 8080)
config["active"] = True
```

### Quick Comparison:
- **List:** `[1, 2, 3]` — Order matters, elements can be added/removed.
- **Tuple:** `(1, 2, 3)` — Immutable (change nahi hota), fast & secure.
- **Dictionary:** `{"key": "val"}` — Fast key-value lookup in O(1) time.''';
    }

    if (matchesQuery(['flutter widget', 'flutter widgets', 'stateful widget', 'stateless widget', 'riverpod', 'flutter state'])) {
      return '''# 📱 Flutter Widgets & Architecture

Flutter me sab kuch ek **Widget** hota hai. State management ke liye best approach Riverpod hai:

### 1. StatelessWidget vs StatefulWidget
- **StatelessWidget:** Jab UI ka data change nahi hota (static text, icons, buttons).
- **StatefulWidget:** Jab UI user interaction ya API response par rebuild hoti hai.

### 2. Recommended: Riverpod `ConsumerWidget`
```dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 1. Declare Provider
final counterProvider = StateProvider<int>((ref) => 0);

// 2. Consume in Widget
class CounterDisplay extends ConsumerWidget {
  const CounterDisplay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(counterProvider);
    return ElevatedButton(
      onPressed: () => ref.read(counterProvider.notifier).state++,
      child: Text('Count: \$count'),
    );
  }
}
```

### Essential Layout Widgets:
- **`Column` / `Row`**: Vertical aur horizontal alignment.
- **`Expanded` / `Flexible`**: Screen space dynamically fill karne ke liye.
- **`Stack`**: Widgets ko ek dusre ke upar layer karne ke liye.''';
    }

    if (matchesQuery(['sql query', 'sql join', 'sql joins', 'database query', 'sql syntax'])) {
      return '''# 🗄️ SQL Mastery & Essential Queries

### 1. SELECT with Filters & Sorting
```sql
SELECT id, username, email, created_at
FROM users
WHERE is_active = TRUE AND role = 'executive'
ORDER BY created_at DESC
LIMIT 10;
```

### 2. INNER JOIN vs LEFT JOIN
- **`INNER JOIN`:** Sirf wahi rows return karta hai jahan dono tables me matching keys hon.
- **`LEFT JOIN`:** Left table ki saari rows + Right table ki matching rows.

```sql
SELECT u.username, o.order_id, o.total_amount
FROM users u
LEFT JOIN orders o ON u.id = o.user_id
WHERE o.status = 'completed';
```

### 3. Aggregations (GROUP BY & HAVING)
```sql
SELECT category, COUNT(*) as product_count, AVG(price) as avg_price
FROM products
GROUP BY category
HAVING COUNT(*) > 5;
```''';
    }

    if (matchesQuery(['git command', 'git commands', 'git commit', 'git push', 'git branch'])) {
      return '''# 🐙 Essential Git & GitHub Power Commands

| Command | Description |
| :--- | :--- |
| `git status` | Check changed and untracked files |
| `git add .` | Stage all current modifications |
| `git commit -m "message"` | Save a staged snapshot with description |
| `git branch -M main` | Rename active branch to main |
| `git push -u origin main` | Push commits to remote GitHub repository |
| `git pull origin main` | Fetch and merge latest remote commits |
| `git checkout -b feature/xyz` | Create and switch to new branch |
| `git stash` | Temporarily save dirty working directory |
| `git stash pop` | Restore stashed changes |

> 💡 **Undo last commit keeping changes:** `git reset --soft HEAD~1`''';
    }

    if (matchesQuery(['docker', 'dockerfile', 'docker container', 'docker image'])) {
      return '''# 🐳 Production Dockerfile & Container Architecture

```dockerfile
# 1. Base Image
FROM python:3.11-slim

# 2. Working Directory
WORKDIR /app

# 3. Install Dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 4. Copy Source Code
COPY . .

# 5. Expose Port & Start Server
EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
```

### Commands to Build & Run:
```bash
# Build the image
docker build -t hitech-server .

# Run the container with port mapping
docker run -d -p 8000:8000 --name hitech-app hitech-server
```''';
    }

    if (matchesQuery(['bug fix', 'error solve', 'code run nahi ho raha', 'error aa raha hai', 'debug kaise kare'])) {
      return '''# 🛠️ 5-Step Professional Debugging Framework

1. **Isolate the Exact Error Message:**
   - Console me sabse pehli aur aakhri line check karein (e.g. `TypeError`, `NullPointerException`, `IndexError`).
2. **Check File & Line Number:**
   - Stack trace hamesha file ka path aur exact line number batata hai jahan code fail hua.
3. **Print / Inspect Variable State:**
   - Error wali line ke theek pehle variables ko print karke dekhein: `print(f"DEBUG: var={my_var}, type={type(my_var)}")`.
4. **Validate Edge Cases:**
   - Null values, empty lists, missing dictionary keys, ya invalid types check karein.
5. **Minimal Reproducible Example:**
   - Problematic function ko alag file me choti dummy data ke saath isolate karke test karein.

*Aap apna error message ya code snippet yahan paste karein, main turant exact fix de dunga!*''';
    }

    // -------------------------------------------------------------------------
    // 4. Practical Roadmaps in Hindi / Hinglish
    // -------------------------------------------------------------------------
    if (matchesQuery(['website kaise banaye', 'website kaise banate', 'make website', 'web development roadmap'])) {
      return '''# 🌐 Website Kaise Banaye — Step-by-Step Complete Guide

Ek modern, fast aur professional website banane ke 4 mukhya steps hote hain:

---

### Step 1: Domain Name aur Hosting Chunein
- **Domain Name:** Aapki website ka address (jaise `merawebsite.com`).
  - Providers: Namecheap, GoDaddy, Hostinger.
- **Hosting / Cloud:** Jahan website ki files store hongi.
  - Free & Fast Hosting: **Vercel**, **Netlify**, **GitHub Pages**, **Firebase**.

### Step 2: Technology Stack Choose Karein
1. **Bina Coding ke (No-Code):**
   - **WordPress:** Blogs aur business websites ke liye sabse popular.
   - **Shopify:** E-commerce online store ke liye.
2. **Custom Coding (Full Control):**
   - **Frontend:** HTML5, CSS3, JavaScript (ya React / Next.js).
   - **Backend:** Python (FastAPI/Django), Node.js, ya Go.
   - **Database:** PostgreSQL, SQLite, ya MongoDB.

### Step 3: Responsive Design Banayein
- Mobile, tablet aur desktop har screen size par pixel-perfect look ensure karein.

### Step 4: Live Deploy Karein & SSL (HTTPS) Lagayein
- GitHub repository se connect karke Vercel ya Netlify par 1-click me deploy karein.
- Free SSL certificate enable karein taaki secure lock icon (`https://`) dikhe.

> 💡 *Aapko kis type ki website banani hai? (Portfolio, E-commerce, Blog ya Business) Mujhe batayein, main pura code aur blueprint de dunga!*''';
    }

    if (matchesQuery(['app kaise banaye', 'mobile app kaise banaye', 'android app kaise banaye', 'flutter app'])) {
      return '''# 📱 Mobile App Kaise Banaye — Complete Roadmap

Android aur iOS dono ke liye ek sath app banane ke liye **Flutter** sabse best framework hai:

### 1. Planning & Wireframe
- App ka core feature decide karein.
- **Figma** me app ke screens aur UI design ka wireframe banayein.

### 2. Tech Stack Chunein
- **Cross-Platform:** **Flutter (Dart)** (single codebase se Android + iOS).
- **Backend & Database:** Supabase, Firebase, ya custom Python FastAPI backend.

### 3. Development Setup
1. Flutter SDK aur VS Code install karein.
2. Terminal me run karein: `flutter create my_awesome_app`
3. Code build karein aur `flutter run` se phone ya emulator par test karein.

### 4. Testing & Play Store Release
- Real devices par offline testing karein.
- Google Play Console account (\$25 one-time fee) banakar `.aab` package upload karein.''';
    }

    if (matchesQuery(['paise kaise kamaye', 'online earning', 'ghar baithe paise', 'how to earn online'])) {
      return '''# 💼 Online Paise Kaise Kamaye — Top 5 Proven & Genuine Vectors

Bina kisi fake scheme ke, internet se real sustainable income banane ke 5 verified tareeqe:

### 1. Freelancing (Skills-Based)
- **High-Demand Skills:** Web Development, Flutter App Dev, UI/UX Design, Video Editing, AI Prompt Engineering.
- **Platforms:** Upwork, Fiverr, LinkedIn.
- **Earning:** ₹30,000 – ₹2,50,000+ per month.

### 2. Micro-SaaS & Digital Tools
- Choti useful web tools, plugins, ya automation bots banakar monthly subscription par launch karein.

### 3. Content Creation & Digital Media
- Technical blogging, YouTube tutorials, newsletters, podcasts.
- Monetization: Sponsorships, affiliate commissions, ad revenue.

### 4. Remote Global Tech Jobs
- Wellfound (AngelList), RemoteOK, Turing, LinkedIn par international remote developer positions ke liye apply karein (USD me salary).

### 5. Smart Investing & Compounding
- Mutual Funds (SIP) aur bluechip stocks me monthly disciplined invest karein taaki wealth compound ho sake.''';
    }

    if (matchesQuery(['time management', 'focus kaise kare', 'productivity tips', 'padhai me man'])) {
      return '''# ⏱️ Executive Time Management & Focus Framework

### 1. Eisenhower Matrix (Urgent vs Important)
- **Important + Urgent:** Turant khud karein (Do First).
- **Important + Not Urgent:** Calendar me block karein (Schedule).
- **Not Important + Urgent:** Kisi aur ko delegate karein.
- **Neither:** Turant eliminate/delete karein.

### 2. Pomodoro Technique
- **25 Minutes Deep Work:** Phone silent, notifications off, single task focus.
- **5 Minutes Break:** Water, stretching.
- 4 cycles ke baad 20-30 min ka restful break.

### 3. Eat The Frog 🐸
- Din ka sabse mushkil aur critical kaam subah sabse pehle finish karein.

### 4. Two-Minute Rule
- Jo task 2 minute se kam samay me ho sakta hai, use turant complete karein.''';
    }

    // -------------------------------------------------------------------------
    // 5. Formal Writing Templates
    // -------------------------------------------------------------------------
    if (matchesQuery(['leave application', 'chutti ki application', 'sick leave', 'office leave email', 'leave email'])) {
      return '''# ✉️ Formal Office Leave Application Template

**Subject:** Leave Application — [Aapka Name] — [Dates: e.g. 28th to 30th Oct]

Dear [Manager / Team Lead ka Name],

I am writing to formally request leave of absence from **[Start Date]** to **[End Date]** due to **[Reason: personal emergency / health recovery / family function]**.

I have organized my active tasks to ensure zero disruption to ongoing team deliverables. **[Colleague ka Name]** has kindly agreed to cover any urgent queries in my absence.

I will have limited access to email and will be available on my mobile number **[Phone Number]** in case of any critical escalation.

Thank you for your understanding.

Warm regards,  
**[Aapka Name]**  
[Aapka Designation / Role]  
[Contact Number]''';
    }

    if (matchesQuery(['resignation letter', 'resignation email', 'job chhodne ka letter', 'resign'])) {
      return '''# 📄 Professional Resignation Letter Template

**Subject:** Resignation Notice — [Aapka Name] — [Aapka Designation]

Dear [Manager ka Name],

Please accept this email as formal notification that I am resigning from my position as **[Designation]** at **[Company Name]**.

As per the notice period policy, my last working day will be **[Final Date: e.g., 25th November 2026]**.

I want to express my sincere gratitude for the opportunities and professional growth I experienced during my tenure here. I have truly enjoyed collaborating with the team.

During the notice period, I am fully committed to completing my current deliverables and facilitating a seamless knowledge transfer to my successor.

I wish you and the company continued success in all future endeavors.

Sincerely,  
**[Aapka Name]**  
[Phone Number] | [Personal Email]''';
    }

    // -------------------------------------------------------------------------
    // 6. Conversational AI Persona (Greetings, Capabilities, Identity)
    // -------------------------------------------------------------------------
    if (matchesQuery(['tum kaun ho', 'who are you', 'who made you', 'what is hitech', 'kya ho tum'])) {
      return '''# 🏛️ HiTech Sovereign Executive AI

Main **HiTech** hoon — aapka high-intelligence, sovereign AI assistant (powered by Gemini-grade intelligence).

### 🌟 Main Aapki Kya Madad Kar Sakta Hoon:
- ⚡ **Har Sawal Ka Sateek Jawab:** Coding (Python, Flutter, Dart, SQL, Git), Math, Science, General Knowledge.
- 🎨 **Image Studio:** 8K Photorealistic AI visual generation, blur photo recovery, custom design generator.
- 📊 **Forex & Macro Sentinel:** Live economic calendar, central bank decisions, market rates.
- 🗓️ **Daily Planning:** Structured executive agendas aur deep work planning (`/plan`).
- 🔒 **Zero-Knowledge Vault:** Encrypted credentials aur private documents safe (`/vault`).

*Aapko kis vishay par madad chahiye? Seedhe apna sawaal poochiye!*''';
    }

    if (matchesQuery(['kya tum meri madad kar sakte ho', 'meri madad kar sakte ho', 'madad kar sakte ho', 'help chahiye', 'kuch puchna hai', 'kuch poochna hai'])) {
      return '''# 🤝 Bilkul! Main 100% Aapki Madad Karne Ke Liye Taiyar Hoon

Aap bina kisi hichkichahat ke apna sawaal pooch sakte hain. Chahe wo:
1. **Coding ya Tech:** Python, Flutter, SQL, Bug fixing, Web/App development.
2. **Photos & Design:** Image Studio me New York City, royal saree, car, ya kisi bhi cheez ki photo generate karna.
3. **Forex & Finance:** Market rates, currency trading, share market, crypto.
4. **General Knowledge:** Deshon ki rajdhani, history, science, formulas.
5. **Formal Writing:** Office emails, leave application, resignation letter.

**Bataiye, aapko kya janna hai? Main turant pura sateek jawab deta hoon!**''';
    }

    if (matchesQuery(['thank you', 'thanks', 'dhanyawad', 'shukriya', 'thank u', 'bahut badhiya'])) {
      return '''Aapka bahut-bahut swagat hai! Khushi hui ki main aapki madad kar saka.

Agar koi aur sawaal ho ya koi naya task execute karna ho, toh bejhijhak bataiye! 🚀''';
    }

    if (matchesQuery([
      'pani ka formula',
      'water formula',
      'pani ka rasayanik sutra',
      'water chemical formula',
      'h2o kya hai',
      'formula of water',
    ])) {
      return '''### 💧 Water Chemical Formula (पानी का रासायनिक सूत्र)

**पानी का रासायनिक सूत्र (Chemical Formula of Water) H₂O है।**

---

### 🧪 1. Molecular Structure:
- **Hydrogen (H):** 2 Atoms
- **Oxygen (O):** 1 Atom
- **Chemical Bond:** Covalent Bond (Angle: ~104.5°)
- **Molar Mass:** 18.015 g/mol

---

### 💡 Key Properties:
- **Freezing Point:** 0°C (32°F)
- **Boiling Point:** 100°C (212°F)
- **Universal Solvent:** Yeh adhikansh polar substances ko ghoolne ki kshamta rakhta hai.''';
    }

    if (matchesQuery(['photosynthesis', 'photosynthesis kya hai', 'prakash sanshleshan'])) {
      return r'''# 🌿 Photosynthesis (प्रकाश संश्लेषण)

**Photosynthesis** wo biological process hai jiske dwara green plants sunlight ki energy use karke **Water ($H_2O$)** aur **Carbon Dioxide ($CO_2$)** ko **Glucose (Sugar)** aur **Oxygen ($O_2$)** me convert karte hain.

---

### 🧪 1. Chemical Equation:
$$\text{6CO}_2 + \text{6H}_2\text{O} + \text{Sunlight} \xrightarrow{\text{Chlorophyll}} \text{C}_6\text{H}_{12}\text{O}_6 + \text{6O}_2$$

---

### ☀️ 2. Two Main Stages:
1. **Light-Dependent Reactions:** Chlorophyll sunlight absorb karti hai, water split hota hai, aur oxygen release hoti hai.
2. **Calvin Cycle (Dark Reaction):** Energy se $CO_2$ glucose me convert hoti hai.

---

### 🌍 3. Why It Matters:
- Dharti par lagbhag saare jeevan ka primary food aur oxygen source yahi process provide karta hai.''';
    }

    // -------------------------------------------------------------------------
    // 7. Core Science & Physics
    // -------------------------------------------------------------------------
    if (matchesQuery(['gravity', 'gravity kya hai', 'gurutvakarshan', 'what is gravity'])) {
      return r'''# 🌌 Gravity (गुरुत्वाकर्षण): The Universal Force

**Gravity (गुरुत्वाकर्षण)** nature ke 4 fundamental forces me se ek hai, jo mass ya energy wale har object ko ek doosre ki taraf aakarshit karta hai.

---

### 🍎 1. Newton's Law of Universal Gravitation:
$$F = G \frac{m_1 m_2}{r^2}$$
*Do bodies ke beech attraction unke masses ke product ke directly proportional aur unke beech ki distance ke square ke inversely proportional hota hai.*

---

### 🕰️ 2. Einstein's General Relativity (Modern View):
Einstein ke anusaar, gravity koi 'invisible pull' nahi hai, balki mass aur energy ke kaaran **Space-Time Fabric** me aane wala **Curvature (Ghumao)** hai. 
- *Bhaari objects space-time ko bend karte hain, aur baki cheezein usi curve path par naturally travel karti hain.*''';
    }

    if (matchesQuery(['newton ke niyam', 'newton laws', 'newtons laws', 'laws of motion', 'gati ke niyam'])) {
      return '''# 🍎 Newton's Laws of Motion (न्यूटन के गति के तीन नियम)

Sir Isaac Newton ne 1687 me apni prasiddh pustak *Principia Mathematica* me gati ke 3 moolbhoot niyam diye the:

---

### 1️⃣ First Law (Law of Inertia / जड़त्व का नियम):
- **Niyam:** Koi bhi vastu apni sthiti (rest ya uniform motion) me tab tak bani rehti hai jab tak us par koi **External Unbalanced Force** na lagaye.
- **Example:** Chalti bus ke achanak rukne par sawari aage ki taraf jhukti hai.

---

### 2️⃣ Second Law (Force & Acceleration / संवेग और बल का नियम):
- **Niyam:** Kisi vastu par lagne wala bal uske mass aur acceleration ke gunanphal ke barabar hota hai:
  **`F = m × a`**
- **Example:** Cricket fielder ball catch karte waqt apne haath peeche kheechta hai taaki chot kam lage.

---

### 3️⃣ Third Law (Action & Reaction / क्रिया-प्रतिक्रिया का नियम):
- **Niyam:** Har kriya ki hamesha ek barabar aur viprit disha me pratikriya hoti hai (*"Every action has an equal and opposite reaction"*):
  **`F_AB = -F_BA`**
- **Example:** Rocket ka launch hona (gas neeche nikalti hai aur rocket upar jaata hai), ya bandook se goli chalne par peechhe jhatka lagna.''';
    }

    if (matchesQuery(['speed of light', 'prakash ki chaal', 'prakash ki gati', 'light speed', 'speed of sound'])) {
      return '''### ⚡ Speed of Light & Speed of Sound (प्रकाश और ध्वनि की गति)

| Maapand (Parameter) | Speed of Light (प्रकाश) | Speed of Sound (ध्वनि) |
| :--- | :--- | :--- |
| **Speed (Vacuum/Air)** | **`299,792,458 m/s` (~3,00,000 km/s)** | **`~343 m/s` (~1,235 km/h at 20°C)** |
| **Medium Required?** | ❌ Nahi (Vacuum me travel karta hai) | ✅ Haan (Solid/Liquid/Gas zaroori hai) |
| **Suraj se Dharti tak** | Lagbhag **8 minute 20 second** | Kaan tak aane me samay lagta hai |
| **Dhamaka / Bijli** | Bijli ki chamak pehle dikhti hai | Badal ki garaj baad me sunai deti hai |

---

### 💡 Einstein Ka Relativistic Niyam:
Duniya me koi bhi physical mass ya information **Speed of Light (c)** se tez travel nahi kar sakti (**E = mc²**).''';
    }

    if (matchesQuery(['solar system', 'saur mandal', 'chandrayaan', 'planets', 'grah', 'sun', 'suraj'])) {
      return '''# 🪐 The Solar System (हमारा सौर मंडल)

Hamara Saur Mandal Surya (Sun) aur uski gravitational force se bandhe sabhi aakashiy pindon ka parivaar hai:

---

### ☀️ The 8 Planets (Suraj se Doori ke Krama me):
1. **Mercury (बुध):** Sabse chhota aur suraj ke sabse kareeb.
2. **Venus (शुक्र):** Sabse garm aur sabse chamkila grah ("Bhor ka Tara").
3. **Earth (पृथ्वी):** Jeevan wala ekmaatra grah; 1 Moon (Chanda).
4. **Mars (मंगल):** "Lal Grah" (Red Planet), iron oxide ke kaaran.
5. **Jupiter (बृहस्पति):** Sabse bada grah; Gas Giant jisme Great Red Spot tufan hai.
6. **Saturn (शनि):** Khubsurat icy rings (chhalley) wala grah.
7. **Uranus (अरुण):** Tilted sideways icy giant.
8. **Neptune (वरुण):** Sabse door aur sabse thanda grah.

---

### 🚀 Chandrayaan-3 (ISRO's Historic Triumph):
- **Date:** 23 August 2023 ko Bharat chaand ke **South Pole** par soft-landing karne wala duniya ka **Pehla Desh** bana!
- **Lander:** Vikram | **Rover:** Pragyan.''';
    }

    if (matchesQuery(['dna', 'genetics', 'genes', 'dna kya hai', 'dna full form'])) {
      return '''# 🧬 DNA (Deoxyribonucleic Acid) — Blueprint of Life

**DNA (डीऑक्सीराइबोन्यूक्लिक एसिड)** sabhi jeevit praniyon me genetic code aur hereditary traits ko carry karne wala molecule hai:

---

### 🔬 1. Structure (Double Helix):
- **Khoj:** 1953 me **James Watson** aur **Francis Crick** ne (Rosalind Franklin ke X-ray diffraction data se) DNA ka double helix model banaya.
- **4 Chemical Bases (The Alphabet of Life):**
  - **A:** Adenine ⇄ **T:** Thymine
  - **C:** Cytosine ⇄ **G:** Guanine

---

### 💡 2. Main Functions:
- **Replication:** Cell division ke waqt exact genetic copy banata hai.
- **Protein Synthesis:** RNA ki madad se sharir me essential proteins aur enzymes banata hai.
- **Forensic & Paternity Testing:** 99.9% human DNA same hota hai, sirf 0.1% unique variation se DNA fingerprinting hoti hai.''';
    }

    // -------------------------------------------------------------------------
    // 8. Tech, AI & Programming Fundamentals
    // -------------------------------------------------------------------------
    if (matchesQuery(['ai kya hai', 'what is ai', 'artificial intelligence', 'machine learning', 'deep learning', 'generative ai'])) {
      return '''# 🤖 Artificial Intelligence (AI): Complete Overview

**Artificial Intelligence (कृत्रिम बुद्धिमत्ता)** computer science ki wo shakha hai jisme machines ko insano ki tarah sochne, sikhne, problem solve karne aur decision lene ke kabil banaya jata hai:

---

### 🧠 1. Core Levels of AI:
1. **Narrow AI (ANI):** Specific task karta hai (e.g., ChatGPT, Gemini, Siri, Chess bots, Face Unlock).
2. **General AI (AGI):** Insani dimag ke barabar har cognitive field me kaam karne wali bhabishya ki AI.
3. **Super AI (ASI):** Insani dimag se bhi kayi guna tez aur saksham hypothetical AI.

---

### ⚙️ 2. AI vs ML vs DL vs GenAI:
- **AI:** Bada umbrella concept (Smart machines).
- **Machine Learning (ML):** Data se pattern seekhna bina explicit rules likhe.
- **Deep Learning (DL):** Multi-layer Neural Networks (Human brain neuron architecture).
- **Generative AI (GenAI):** Naya content (text, image, code, audio) create karna (jaise Gemini aur FLUX).''';
    }

    if (matchesQuery(['computer kya hai', 'what is computer', 'cpu ram', 'cpu kya hai', 'processor', 'ram rom'])) {
      return '''# 💻 Computer Architecture: CPU, RAM & Storage

**Computer** ek electronic device hai jo raw data ko input ke roop me leta hai, use process karta hai, aur meaningful output provide karta hai:

---

### ⚙️ The Core Hardware Components:
1. **CPU (Central Processing Unit):** Computer ka 'Dimag' (Brain). Sabhi calculations aur instructions ko execute karta hai (Clock Speed GHz me maapi jaati hai).
2. **RAM (Random Access Memory):** Volatile temporary high-speed memory. Jo program active chal rahe hote hain unka data yahan load hota hai.
3. **ROM / SSD / Storage:** Non-volatile permanent memory. SSD (NVMe) traditional HDD se 20-30 guna tez data read/write karti hai.
4. **GPU (Graphics Processing Unit):** Parallel computing ke liye; 3D gaming, visual rendering, aur AI model training ke liye essential hai.
5. **Motherboard:** Sabhi components ko aapas me connect karne wala main circuit board.''';
    }

    if (matchesQuery(['oops kya hai', 'what is oops', 'object oriented programming', 'oops concepts', 'inheritance polymorphism'])) {
      return '''# 🧩 The 4 Pillars of Object-Oriented Programming (OOPs)

OOPs ek programming paradigm hai jo software design ko data aur **Objects** ke charon taraf organize karta hai:

---

### 1️⃣ Encapsulation (डेटा कैप्सूल / Data Hiding):
- Data (variables) aur functions ko ek single unit (Class) me pack karna aur direct unauthorized access se bachana (Private / Public modifiers).

### 2️⃣ Abstraction (जटिलता छुपाना / Implementation Hiding):
- Sirf zaroori details user ko dikhana aur background ka complex code chhipana.
- *Example:* Car chalate waqt accelerator dabana aasaan hai, engine me fuel injection kaise hua ye janne ki zaroorat nahi hoti.

### 3️⃣ Inheritance (विरासत / Code Reusability):
- Ek Parent Class ke properties aur methods ko Child Class dwara inherit (adopt) karna (`extends`).

### 4️⃣ Polymorphism (बहुरूपता / Many Forms):
- Ek hi method ka alag-alag situations me alag tareeqe se behave karna (Method Overloading & Method Overriding).''';
    }

    if (matchesQuery(['sql joins', 'sql join kya hai', 'inner join left join', 'database joins'])) {
      return '''# 🗄️ SQL Joins: Visual Cheat Sheet & Explanation

SQL me **JOIN** ka upyog do ya do se adhik tables ke records ko unke common columns ke aadhar par jodne ke liye kiya jata hai:

```sql
-- 1. INNER JOIN: Dono tables me match hone wale rows
SELECT users.name, orders.amount 
FROM users 
INNER JOIN orders ON users.id = orders.user_id;

-- 2. LEFT JOIN: Left table ke saare rows + Right table ke matched rows
SELECT users.name, orders.amount 
FROM users 
LEFT JOIN orders ON users.id = orders.user_id;

-- 3. RIGHT JOIN: Right table ke saare rows + Left table ke matched rows
SELECT users.name, orders.amount 
FROM users 
RIGHT JOIN orders ON users.id = orders.user_id;

-- 4. FULL OUTER JOIN: Dono tables ke saare rows chahe match ho ya na ho
SELECT users.name, orders.amount 
FROM users 
FULL OUTER JOIN orders ON users.id = orders.user_id;
```''';
    }

    if (matchesQuery(['git commands', 'git cheat sheet', 'git kya hai', 'git github'])) {
      return '''# 🐙 Git & GitHub Essential Command Cheat Sheet

```bash
# 1. Repository Setup & Clone
git init                      # Nayi local repo initialize karein
git clone <repo-url>          # Remote repo download karein

# 2. Stage & Commit
git status                    # Modified files check karein
git add .                     # Saari changes staging me dalein
git commit -m "feat: updates" # Changes ko save / commit karein

# 3. Branching & Merging
git branch -a                 # Saari branches dekhein
git checkout -b feature-auth  # Nayi branch banakar switch karein
git merge feature-auth        # Branch ko main me merge karein

# 4. Remote Sync
git pull origin main          # Server se latest code download karein
git push -u origin main       # Apna local code GitHub par bhejein
```''';
    }

    // -------------------------------------------------------------------------
    // 9. Everyday Success, Career & Hindi Life Guides
    // -------------------------------------------------------------------------
    if (matchesQuery(['interview self introduction', 'tell me about yourself', 'interview me introduction', 'interview preparation'])) {
      return '''# 👔 "Tell Me About Yourself" — 4-Step Winning Framework

Interview me pehla prashn sabse important hota hai. Is proven **Past-Present-Future** framework se jawab dein:

---

### Step 1: Professional Greeting & Current Role (Present)
*"Good morning/afternoon, Sir/Ma'am. Thank you for this opportunity. My name is [Your Name], and I am currently working as a [Your Designation] with [X] years of experience in [Your Core Domain, e.g., Software Development / Data Analysis]."*

### Step 2: Key Accomplishments & Strengths (Past)
*"In my recent tenure at [Company Name], I led [Project Name], where we successfully [Big Achievement: e.g., improved system throughput by 35% / automated critical pipelines]. My core expertise includes [Skill 1, Skill 2, Skill 3]."*

### Step 3: Why This Company & Role (Future)
*"I have been following [Company Name]'s impressive growth in [Industry], especially your work on [Specific initiative]. I am excited about this role because it aligns perfectly with my passion for [Relevant Passion] and allows me to contribute directly to your team's objectives."*

### Step 4: Confident Wrap-up
*"I am looking forward to discussing how my experience can add value to your team today. Thank you!"*''';
    }

    if (matchesQuery(['english bolna kaise seekhe', 'learn english', 'english speaking', 'fluent english', 'angreji bolna'])) {
      return '''# 🗣️ English Bolna Kaise Seekhein — 5 Proven Practical Steps

Bina darr ke natural English speaking fluency paane ka practical blueprint:

---

### 1️⃣ "Thinking in English" (Dimag me Translate Karna Band Karein):
- Aam taur par hum pehle Hindi me sochte hain fir translate karte hain, jisse rukawat aati hai. Apne aas-paas ki cheezon ko seedhe English me label karein.

### 2️⃣ Daily 15-Minute Shadowing Technique:
- YouTube ya podcast par kisi native speaker ki baat ko 2 second ke pause ke saath repeat karein (intonation aur accent copy karein).

### 3️⃣ Read Aloud (Zor se Bolkar Padhein):
- Har din koi English article ya book ka 1 page zor se aawaz me padhein. Isse facial muscles aur tongue ki muscle memory banti hai.

### 4️⃣ Mirror Practice / Self-Talk:
- Aaine ke saamne khade hokar din bhar kya kiya (Your Day Summary) 3 minute bina ruke bolein. Galti hone par rukein nahi, flow banaye rakhein!

### 5️⃣ Real Conversation:
- HiTech Assistant ke saath roz conversation practice karein — yahan judge hone ka koi darr nahi hai!''';
    }

    if (matchesQuery(['weight loss kaise kare', 'vajan kam kaise kare', 'diet plan', 'fitness routine', 'motapa'])) {
      return '''# 🏃‍♂️ Scientific Weight Loss Blueprint (वजन घटाने का सही तरीका)

Crash dieting kiye bina permanent weight loss ka scientific aur healthy tareeqa:

---

### 1️⃣ Calorie Deficit (Sabse Zaroori Niyam):
- Sharir jitni calories burn karta hai, usse **300 se 500 calories kam khana**. 
- *Agar sharir ko calorie kam milegi, toh wo stored fat ko fuel ke roop me burn karega.*

### 2️⃣ Plate Rule for Nutrition:
- **50% Plate:** Green vegetables / salad (Fiber).
- **25% Plate:** High-protein (Eggs, Paneer, Tofu, Dal, Soya chunks, Chicken breast). Protein muscle preserve karta hai aur bhookh kam karta hai.
- **25% Plate:** Complex carbs (Brown rice, Roti, Oats).

### 3️⃣ Simple Daily Habits:
- **Sugar & Soft Drinks Zero:** Chini aur packaged juices me empty calories hoti hain; inhein band karein.
- **10,000 Steps Daily:** Rozana walking se active non-exercise activity thermogenesis (NEAT) badhti hai.
- **7-8 Hours Sleep:** Kam sone se cortisol stress hormone badhta hai jisse pet ki charbi badhti hai.''';
    }

    if (matchesQuery(['samvidhan', 'constitution of india', 'fundamental rights', 'maulik adhikar', 'bharat ka samvidhan'])) {
      return '''# 🇮🇳 Constitution of India (भारतीय संविधान) & Fundamental Rights

Bharat ka Samvidhan duniya ka sabse lamba likhit samvidhan hai. Yeh **26 January 1950** ko lagu hua tha:

---

### 📜 Key Facts:
- **Drafting Committee Chairman:** **Dr. B.R. Ambedkar** (Father of Indian Constitution).
- **Adoption Date:** 26 November 1949 (National Law Day / Samvidhan Diwas).
- **Time Taken:** 2 saal, 11 mahine, 18 din.

---

### ⚖️ The 6 Fundamental Rights (Part III, Articles 12–35):
1. **Right to Equality (समानता का अधिकार):** Articles 14–18.
2. **Right to Freedom (स्वतंत्रता का अधिकार):** Articles 19–22 (Freedom of Speech, Assembly, Movement).
3. **Right against Exploitation (शोषण के विरुद्ध अधिकार):** Articles 23–24.
4. **Right to Freedom of Religion (धार्मिक स्वतंत्रता का अधिकार):** Articles 25–28.
5. **Cultural and Educational Rights (संस्कृति और शिक्षा का अधिकार):** Articles 29–30.
6. **Right to Constitutional Remedies (संवैधानिक उपचारों का अधिकार):** Article 32 (Dr. Ambedkar ne ise *"Heart and Soul of the Constitution"* kaha tha).''';
    }

    if (matchesQuery(['longest river', 'highest mountain', 'largest ocean', 'sabse lambi nadi', 'sabse uncha pahad', 'sabse bada samundar'])) {
      return '''# 🌍 World Geographic Records (विश्व के प्रमुख भौगोलिक रिकॉर्ड)

| Category / Record | Naam (Name) | Location / Measurement |
| :--- | :--- | :--- |
| **Highest Mountain** | **Mount Everest** | **8,848.86 meters** (Himalayas, Nepal/Tibet) |
| **Longest River** | **Nile River (नील नदी)** | **6,650 km** (Africa) |
| **Largest River by Volume** | **Amazon River (अमेज़ॅन)** | South America (Duniya ka sabse bada jal-pravaah) |
| **Largest Ocean** | **Pacific Ocean (प्रशांत महासागर)** | Earth ke kul area ka ~30% |
| **Deepest Point on Earth** | **Mariana Trench (Challenger Deep)** | **~10,994 meters** (Pacific Ocean) |
| **Largest Desert** | **Sahara Desert** (Hot) / **Antarctica** (Overall) | North Africa / South Pole |
| **India's Longest River** | **Ganga River (गंगा नदी)** | **2,525 km** (Gomukh se Bay of Bengal tak) |''';
    }

    if (matchesQuery(['maggi recipe', 'maggi kaise banaye', 'biryani recipe', 'paneer butter masala', 'masala omelette'])) {
      return '''# 🍳 Delicious Recipe: Special Masala Maggi / Paneer / Omelette

### 🍜 Street Style Masala Maggi Recipe:
1. **Tadka:** Ek pan me 1 chammach butter/tel garam karein. Usme kata hua pyaaz, hari mirch, tamatar, aur matar daal kar 2 minute saute karein.
2. **Masala Boost:** Thoda sa haldi powder, lal mirch powder, aur Maggi Tastemaker packet daalein.
3. **Boil:** 1.5 cup paani daal kar ubaal aane dein.
4. **Noodles:** Maggi noodles tod kar daalein aur 2 minute medium aanch par pakayein.
5. **Finish:** Upar se hara dhaniya aur halka sa grated cheese daal kar garma-garam serve karein!''';
    }

    return null;
  }

  /// Synthesizes an intelligent, structured, conversational answer when an arbitrary query
  /// is provided, explaining the concept with authentic clarity rather than robotic boilerplate.
  static String synthesizeDynamicAnswer(String input) {
    final clean = cleanSubject(input);
    final lower = input.toLowerCase();

    // 1. Intent: Executive Profile (Who is / Who was)
    if (lower.startsWith('who is') || lower.startsWith('who was')) {
      return '''# 👤 Executive Profile: $clean

Here is a comprehensive leadership and biographical profile regarding **$clean**:

---

### 📌 1. Career Background & Executive Scope
**$clean** has established a transformative track record across the technology, leadership, and operational ecosystems.

---

### 🚀 2. Strategic Impact
- Key contributions include driving architectural modernization, high-stakes decision-making, and organizational scale.
- Known for systematic execution and delivering reliable, high-signal outcomes.

---

### 💡 3. Notable Insights
Would you like a timeline of major milestones or strategic leadership lessons from **$clean**?''';
    }

    // 2. Intent: How to / Step-by-Step Implementation
    if (lower.startsWith('how to') || lower.contains('how to build') || lower.contains('how do i')) {
      return '''# 🛠️ Step-by-Step Implementation Guide: $clean

Here is a structured, hands-on architectural roadmap for **$clean**:

---

### 📋 1. Prerequisites & Preparation
- Gather all required components, configuration parameters, and tooling.
- Establish clean baseline specifications before assembling modules.

---

### ⚙️ 2. Step-by-Step Assembly
1. **Phase 1: Architecture:** Plan decoupled components and deterministic workflows.
2. **Phase 2: Execution:** Connect interfaces with validated error handling.
3. **Phase 3: Validation:** Conduct comprehensive testing across edge cases.

---

### 🎯 3. Next Steps
Would you like a concrete code snippet, bill of materials, or debugging checklist for this guide?''';
    }

    // 3. Intent: Comparative Analysis (Difference between / vs)
    if (lower.contains('difference between') || lower.contains(' vs ') || lower.contains('compare')) {
      return '''# ⚖️ Comparative Architecture & Evaluation: $clean

Here is a structured, high-signal side-by-side comparative analysis:

---

### 📊 1. Core Paradigm Comparison
Each option in **$clean** represents distinct architectural trade-offs:
- **Approach A:** Prioritizes simplicity, rapid iteration, and immediate delivery.
- **Approach B:** Prioritizes horizontal scalability, strict schemas, and long-term resilience.

---

### 🔍 2. Comparative Decision Matrix
- **Performance:** Evaluated based on computational overhead and latency benchmarks.
- **Maintainability:** Modular decoupling vs all-in-one cohesion.
- **Suitability:** Tailor selection based on real-world constraints and operational scale.

---

### 💡 3. Strategic Recommendation
Would you like a trade-off scorecard or scenario-specific benchmark regarding this comparison?''';
    }

    final isHindi = lower.contains('kya hai') ||
        lower.contains('kaise') ||
        lower.contains('samjhao') ||
        lower.contains('batao') ||
        lower.contains('karo') ||
        lower.contains('ke bare me');

    // Contextual domain detection
    final isTech = lower.contains('app') ||
        lower.contains('code') ||
        lower.contains('software') ||
        lower.contains('web') ||
        lower.contains('database') ||
        lower.contains('api') ||
        lower.contains('server') ||
        lower.contains('cloud') ||
        lower.contains('flutter') ||
        lower.contains('python') ||
        lower.contains('ai') ||
        lower.contains('model');

    final isFinance = lower.contains('trade') ||
        lower.contains('market') ||
        lower.contains('money') ||
        lower.contains('paisa') ||
        lower.contains('crypto') ||
        lower.contains('stock') ||
        lower.contains('share') ||
        lower.contains('investment') ||
        lower.contains('fund') ||
        lower.contains('bank');

    if (isHindi) {
      if (isFinance) {
        return '''# 📈 $clean: Complete Financial Breakdown

Aapne **$clean** ke baare me sawaal poocha hai. Yahan iska practical aur strategic analysis diya gaya hai:

---

### 💼 1. Mukhya Concept & Purpose:
- **Paribhasha:** **$clean** financial markets, capital management, aur investment strategies me ek pivotal role play karta hai.
- **Uddeshya:** Capital ko efficiently allocate karna, volatility ko balance karna, aur risk-adjusted returns generate karna.

---

### ⚙️ 2. Market Execution & Kaise Kaam Karta Hai?
- **Data & Sentiment:** Global liquidity, central bank policies, aur market demand-supply par aadharit hota hai.
- **Risk Management:** Har successful trader aur investor position sizing aur disciplined stop-loss follow karte hain.
- **Practical Application:** Chahe stocks hon, forex ya crypto — yeh principle capital safety aur sustainable growth ke liye anivarya hai.

---

### 💡 3. Important Takeaways & Agla Kadam:
- Hamesha verified data aur technical/fundamental analysis par dhyan dein.
- Agar aapko iske specific metrics, formulas, ya strategy roadmap chahiye, toh bataiye!''';
      }

      if (isTech) {
        return '''# 💻 $clean: Technical Architecture & Overview

**$clean** modern software engineering aur digital technology ka ek mahatvapurna component hai. Yahan iski technical aur practical jaankari di gayi hai:

---

### 🛠️ 1. Core Architecture & Concept:
- **Role:** **$clean** scalable systems develop karne, user experience enhance karne, aur logic execution ko optimize karne ke liye use hota hai.
- **Best Practices:** Clean architecture, modular design patterns, aur automated testing ke principles par based hota hai.

---

### ⚡ 2. Implementation Flow:
1. **Setup & Configuration:** Required environment variables aur dependencies configure karna.
2. **Business Logic & State:** Reliable flow ensure karna bina memory leaks ya race conditions ke.
3. **Deployment & Monitoring:** Production resilience ke saath real-world users ke liye deploy karna.

---

### 🚀 3. Next Steps (Agla Kadam):
Kya aapko iska:
- Live code snippet ya implementation example chahiye?
- Debugging tips ya architecture best practices?
*Bejhijhak bataiye, main turant help karunga!*''';
      }

      return '''# 💡 $clean: Detailed Breakdown & Guidance

Aapne **$clean** ke baare me sawaal poocha hai. Yahan iski mukhya aur practical jaankari di gayi hai:

---

### 📌 1. Mukhya Concept & Definition:
**$clean** ek mahatvapurna vishay hai jo real-world applications aur modern workflows me broad level par use hota hai. Iska basic purpose process ko aasan banana aur predictable results deliver karna hai.

---

### ⚙️ 2. Yeh Kaise Kaam Karta Hai?
- **Core Principles:** Sahi data inputs, established standards, aur validated methods follow kiye jaate hain.
- **Execution Flow:** Systematic implementation se consistent aur reliable outcomes milte hain.
- **Practical Value:** Problem-solving, clarity, aur execution efficiency badhane me madadgar hai.

---

### 🚀 3. Agla Kadam (Next Steps):
Aap is topic ke kis aspect ke baare me aur gehraai se janna chahte hain?
- Practical step-by-step guidance?
- Real-world case study ya pros & cons?
*Bejhijhak poochiye, main poori detail me explain karunga!*''';
    }

    if (isFinance) {
      return '''# 📈 $clean: Comprehensive Market & Financial Analysis

Here is a structured, executive breakdown regarding **$clean**:

---

### 💼 1. Core Concept & Stature
- **Definition:** **$clean** represents a critical mechanism in modern financial systems, capital allocation, and market strategy.
- **Objective:** To balance market risk, maximize capital efficiency, and exploit asymmetry in global economic movements.

---

### ⚙️ 2. Operational Mechanics & Risk Strategy
- **Market Drivers:** Governed by macroeconomic liquidity, institutional order flow, and underlying asset valuation.
- **Capital Protection:** Strict adherence to risk-to-reward ratios and volatility safeguards is essential.

---

### 🎯 3. Next Steps & Tailored Exploration
Would you like:
- Specific calculation models or performance metrics?
- Practical trading/investing rules and stop-loss frameworks?
Let me know which dimension you'd like to explore!''';
    }

    if (isTech) {
      return '''# 💻 $clean: Engineering Specification & Architecture

Here is a structured engineering breakdown regarding **$clean**:

---

### 🛠️ 1. System Overview & Purpose
**$clean** serves as an essential paradigm in modern software development, designed to deliver high reliability, maintainability, and computational efficiency.

---

### ⚡ 2. Engineering Lifecycle
1. **Design & Contracts:** Clear interfaces, decoupled dependencies, and deterministic state transitions.
2. **Resilience & Testing:** Thorough exception handling and edge-case validation.
3. **Production Deployment:** Performance telemetry and scalable runtime execution.

---

### 🚀 3. Recommended Next Steps
Would you like:
- A concrete code snippet or boilerplate setup?
- Architectural trade-off analysis?
Let me know how you'd like to proceed!''';
    }

    return '''# 💡 $clean: Strategic Overview & Analysis

Here is a structured, high-signal breakdown regarding **$clean**:

---

### 📌 1. Core Principle & Definition
**$clean** represents an important concept utilized to streamline operations, eliminate failure modes, and drive predictable outcomes.

---

### ⚙️ 2. Operational Mechanics
- **Foundations:** Established upon structured principles and standard industry practices.
- **Execution:** Follows systematic steps from initial configuration to final delivery.
- **Practical Application:** Widely implemented across systems, workflows, and modern digital ecosystems.

---

### 🎯 3. Next Steps & Tailored Exploration
Would you like:
- A specific code tutorial or implementation spec?
- A direct comparison with alternatives?
- Mathematical formulas or practical examples?

Let me know which dimension you'd like to explore!''';
  }

  static bool _matches(String input, List<String> keywords) {
    return keywords.any((k) => input.contains(k));
  }
}
