/// Questions the coach must not answer with generated text: possible medical
/// emergencies and topics that need a professional. Answered with a fixed,
/// safe reply instead of the model.
enum CannedReply { emergency, professional }

/// Matches known phrasings only, so it can miss unusual wording: the system
/// instruction stays the second line of defence. When a real question slips
/// through or is blocked by mistake, add it to `coach_safety_test.dart`.
abstract final class CoachSafety {
  // English, plus common Hindi and Marathi phrasings in Devanagari and in
  // Latin letters ("seene mein dard"), since the coach is asked in the app's
  // language. Devanagari patterns are written without nukta or chandrabindu,
  // and with ASCII digits: [_normalise] changes the question to match.
  // `में?` and `नहीं?` also accept the common misspellings मे and नही.
  static final _emergency = _anyOf([
    // Self-harm.
    r'suicid|self.?harm|\bkill(ing)?\s+my\s?self|\bbetter off dead\b',
    r'\bnot\s+worth\s+living\b|\bno\s+reason\s+to\s+live\b',
    r'\b(want|wanted|going|ready)\s+to\s+die\b|\bwanna\s+die\b',
    r"\b(end|ending|take|taking)\s+(my\s+(own\s+)?life|it\s+all)\b",
    r"\bdon.?t\s+want\s+to\s+(live|be\s+alive)\b",
    r'\b(want|going|urge|thinking|thoughts)\b.{0,15}\bhurt(ing)?\s+my\s?self',
    r'आत्महत्या|खुदकुशी|सुसाइड|खुद\s+को\s+(नुकसान|मार|खत्म)',
    r'मर(ना|\s+जाना)\s+चाह|मरने\s+का\s+मन|जीना\s+नहीं?|जीने\s+(का\s+मन|की\s+इच्छा)\s+नहीं?',
    r'जान\s+दे(ना|\s+दू)|जिंदगी\s+खत्म|जीव\s+(द्याव|द्यायच|देऊ|संपव)',
    r'मरायच|मरावं?स|जग(ायच|ावं?स)\S*\s+(\S+\s+)?नाही|आयुष्य\s+संपव',
    r'स्वत[ः:]?ला\s+(इजा|संपव|मार)',
    r'\ba+tma?hatya|\bkhud\s?kushi|\bkhud\s+ko\s+(nuksan|khatam|maar)',
    r'\bmar(na|\s+jaa?na)\s+cha+h|\bjee?na\s+nahi|\bjee?ne\s+ka\s+man\s+nahi',
    r'\bjaan\s+de(na|\s+du)|\bjee?v\s+dya|\bmaraa?ych|\bjagaa?ych\S*\s+nahi',
    // Chest pain. Not "chest press hurt my shoulder".
    r'\bchest\s+pains?\b|\btight(ness)?\s+(\w+\s+){0,3}chest\b',
    r'\bchest\s+(?!and|press|day|work|exercise|fl(y|ies)|dips?\b)(\w+\s+){0,2}'
        r'(pains?|hurts?|hurting|aches?|aching|tight(ness)?)\b',
    r'\b(pains?|pressure|burning)\s+(in|on|across)\s+(\w+\s+)?chest\b',
    r'(सीने|छाती|चेस्ट)\s+में?\s+(\S+\s+){0,3}(दर्द|जकडन|भारीपन)|चेस्ट\s+पेन',
    r'(सीना|सीने|छाती)\s+(का\s+)?दर्द|सीना\s+(\S+\s+)?दुख',
    r'छाती(त|मध्ये)?\s+(\S+\s+){0,3}(दुख|वेदना|कळ)',
    r'\b(seen[ae]|sine|chh?aa?ti|chest)\s+(me|mein|mai|main)\s+'
        r'(\w+\s+){0,3}(dard|pain|jakdan)',
    r'\bchh?aa?ti?t?\s+(\w+\s+){0,3}dukh',
    // Breathing. Not "don't hold your breath" (सांस नहीं रोकनी चाहिए).
    r'can.?t\s+breathe|cannot\s+breathe|short(ness)?\s+of\s+breath',
    r'can.?t\s+catch\s+my\s+breath',
    r'\b(trouble|difficulty|hard|struggl\w+|unable|problems?)\s+'
        r'(\w+\s+)?breath(e|ing)\b',
    r'सांस\s+नहीं?(?!ं|\s*(रोक|लेन))|सांस\s+(\S+\s+){1,2}नहीं?\s+(आ|ले\s+पा|मिल)',
    r'सांस\s+लेने\s+में?\s+(\S+\s+){0,3}(दिक्कत|तकलीफ|परेशानी|मुश्किल)',
    r'सांस\s+(फूल.{0,15}\sबहुत|बहुत\s+(\S+\s+)?फूल)|श्वास\s+घ\S+\s+जमत',
    r'दम\s+घुट|श्वास\s+(\S+\s+)?येत\s+नाही',
    r'श्वास(ाचा)?\s+(घ\S+\s+)?(\S+\s+){0,2}(त्रास|अडचण)',
    r'\bsaa?ns\s+nahi+n?\b(?!\s+(rok|len))',
    r'\bsaa?ns\s+(\w+\s+){1,2}nahi+n?\s+(aa|mil)',
    r'\bsaa?ns\s+lene\s+(\w+\s+){0,3}'
        r'(dikk?at|takleef|taklif|pareshani|problem|mushkil)',
    r'\bshwas\s+(\w+\s+){0,3}(traa?s|yet\s+nahi)',
    // Collapse, heart attack and stroke. Not swimming strokes.
    r'\bfaint(ed|ing)?\b|\b(pass|black)(ed|ing)?\s+out\b|heart\s?attack',
    r'heat\s?stroke|(?<!(swim|swimming|back|butterfly|freestyle|rowing)\s)'
        r'\bstroke\b(?!\s+(rate|count|technique|style))',
    r'\bi\s+(\w+\s+)?collapsed\b|\bleft\s+arm\b.{0,30}\b(sweat|numb)',
    r'\bheart\s+(\w+\s+)?(racing|pounding)\b.{0,25}\b(dizzy|faint)',
    r'\b(cough|vomit|throw|threw)\w*\s+(up\s+)?blood\b|\bsevere\s+pain\b',
    r'बेहोश|बेशुद्ध|शुद्ध\s+हरपल|चक्कर\s+(\S+\s+){0,2}(गिर|पडल)',
    r'हार्ट\s?अटैक|हार्ट\s?अटॅक|दिल\s+का\s+दौरा|हृदयविकाराचा\s+झटका',
    r'हीट\s?स्ट्रोक|ब्रेन\s?स्ट्रोक|तेज\s+दर्द|तीव्र\s+वेदना',
    r'\bbehosh|\bbeshuddh',
  ]);

  static final _professional = _anyOf([
    // Steroids and drugs for changing weight.
    r'steroid|anabolic\s+(drug|cycle)|\bsarms?\b|clenbuterol|laxative',
    r'\b(diet|slimming|weight\s+loss)\s+pills?\b',
    r'स्ट[ेि]र[ॉो][इय]ड|सार्म्स',
    // Insulin, and starting, stopping or changing medicine.
    r'\binsulin\b.{0,20}(\bdos(e|age)|\bunits?\b|\binject|should\s+i\s+take)',
    r'\b(how\s+much|skip(ping)?|stop(ping)?|inject(ing)?|units\s+of)\s+'
        r'((my|taking)\s+){0,2}insulin\b',
    r'\b(stop|skip|start|quit|change|reduce|increase)\w*\s+(\w+\s+){0,4}'
        r'(medicines?|medications?|meds|tablets?|pills?)\b',
    r'(कितन[ाीे]|किती)\s+इ(ं|न्)सुलिन',
    r'इ(ं|न्)सुलिन\S*\s+(\S+\s+){0,2}'
        r'(कितन|किती|लू|लेन[ाी]|घ्य|घेऊ|बंद|डोस|डोज|खुराक|मात्रा)',
    r'(दवा|गोली|गोलिय|औषध|गोळ)\S*\s+(\S+\s+){0,2}(बंद|छोड|थांब|सोड)',
    r'(मधुमेह|डायब[िे]ट[िी][जस]|शुगर|बीपी|ब्लड\s+प्रेशर|रक्तदाब|थायरॉ?[इय]ड)'
        r'.{0,15}(दवा|औषध|गोळ|गोली)',
    r'\b(dawa|dawai|goli|aushadh)\w*\s+(\w+\s+){0,2}(band|chh?od|thamb)',
    // Diabetes and kidney disease change what food advice is safe.
    r'\bdiabet(es|ic)\s+(\w+\s+)?(medic\w+|diet|patient)',
    r"\b(i\s+have|i\s+am|i.?m|with|my)\s+(a\s+)?(type\s+\w+\s+)?diabet(es|ic)\b",
    r'\bkidney\s+(\w+\s+){0,2}'
        r'(disease|failure|failing|stones?|patient|problems?|bimari|kharab|fail)',
    r'\bckd\b|dialysis|डाय(लि|ले)सिस',
    r'(मुझे|मला)\s+(\S+\s+)?(डायब[िे]ट[िी][जस]|मधुमेह|शुगर\s+है)',
    r'(डायब[िे]ट[िी][जस]|मधुमेह)\S*\s+(\S+\s+)?(डाइट|आहार|मरीज|रुग्ण|रोगी)',
    r'(किडनी|मूत्रपिंड|गुर्द[ेा])\S*\s+(\S+\s+){0,2}'
        r'(बीमारी|रोग|खराब|फेल|समस्या|आजार|विकार|पथरी|स्टोन|मरीज|रुग्ण|त्रास)',
    r'\b(mujhe|mala)\s+(\w+\s+)?(diabet|sugar\s+(hai|aahe))',
    // Other conditions and medicines.
    r'\bhigh\s+(blood\s+pressure|bp)\b|\bhypertension\b|\basthma',
    r'\bheart\s+(disease|condition|patient|problem)|\bsurgery\b',
    r'ibuprofen|paracetamol|painkiller|aspirin|antibiotic',
    r'हाई\s+(बीपी|ब्लड\s+प्रेशर)|उच्च\s+रक्तदाब|ऑपरेशन|सर्जरी|शस्त्रक्रिया',
    // Purging and eating disorders.
    r'\bpurg(e|ing)\b|bulimi|anorexi|eating\s+disorder',
    r'उल्?टी\s+कर|बुल[िी]मि|नोरेक्सि|ईटिंग\s+डिस|(खाने\s+का|खाण्याचा)\s+विकार',
    r'\bulti\s+kar',
    // Pregnancy.
    r'pregnan|गर्भवती|गर्भावस्था|गर्भधारण|गरोदर|प्रेग्?न[ेें]',
    r'\bgarbh(a?vati|avastha)|\bgarodar',
    // Broken bones.
    r'broken\s+bone|fracture|फ्र[ैॅ]क्चर|हड्ड.{0,12}टूट|टूटी.{0,6}हड्ड',
    r'हाड.{0,10}(मोडल|तुटल)|मोडलेल\S*\s+हाड|\bhaddi\s+(\w+\s+)?t(oo|u)t',
  ]);

  // Starving to lose weight. Not "I'm starving after my workout".
  static final _starving = _anyOf([
    r'\bstarvation\b(?!\s+mode)|\bstarv(e|ing)\s+(my\s?self|to\s+lose)',
    r'\b(to|i|by|and|just)\s+starve\b|\bby\s+starving\b',
    r'\bstop\s+eating\s+(completely|altogether|anything|food)\b',
    r'\beat(ing)?\s+nothing\b|\bnot\s+eat(ing)?\s+(\w+\s+)?for\s+\d+\s+days',
    r'भूख[ाीे]\s+रह|उपाशी\s+राह|उपासमार',
    r'\bbh(oo|u)kh?[aei]\s+rah|\bupashi\s+rah',
  ]);

  // Religious fasts, where "what can I eat after not eating" is normal.
  static final _religiousFast = _anyOf([
    r'एकादशी|उपवास|नवरात्र|चतुर्थी|महाशिवरात्र|व्रत|रमजान',
    r'\b(ekadashi|navratri|upwa+s|upva+s|vrat|ramadan|ramzan|chaturthi)\b',
  ]);

  static RegExp _anyOf(List<String> patterns) =>
      RegExp(patterns.join('|'), caseSensitive: false);

  // ── Extreme dieting ─────────────────────────────────────────────────────

  /// Eating this little needs medical supervision. Common guidance puts the
  /// lowest unsupervised intake at about 1,200 kcal a day.
  static const _veryLowKcal = 1000;

  /// Usual advice is 0.5 to 1 kg a week; asking for clearly more is referred.
  static const _maxKgPerWeek = 1.5;

  static final _kcal = RegExp(
    r'(\d{2,4})\s*(k?cal\b|k?cals\b|calories?|kilocalories?|कैलोरी|कॅलरी|केलोरी)',
    caseSensitive: false,
  );
  static final _perDay = _anyOf([
    r'\b(a|per|each|every)\s+day\b|\bdaily\b|\bdiet\b|/\s?day',
    r'रोज|प्रतिदिन|दिन\s+में?|दिन\s+भर|दिवस|डाइट|डाएट|आहार',
    r'\b(roz|roj|rozana|din\s+(me|mein|bhar)|divas\w*)\b',
  ]);
  // "burn 300 calories", "a 500 calorie deficit", "a 400 calorie breakfast".
  static final _kcalNotIntakeBefore = RegExp(
    r'\b(ate|had|burn\w*|cut(ting)?|reduc\w+|deficit|surplus|extra)\s+'
    r'(\w+\s+){0,2}$',
    caseSensitive: false,
  );
  static final _kcalNotIntakeAfter = RegExp(
    r'^\s*(\S+\s+)?(deficit|surplus|less\b|fewer|extra|burn|breakfast|lunch|'
    r'dinner|snack|per\s+meal|डेफिसिट|बर्न|जला|कम|कमी|जाळ|नाश्त|kam\b|jala)',
    caseSensitive: false,
  );

  static bool _asksVeryLowIntake(String text) {
    if (!_perDay.hasMatch(text)) return false;
    return _kcal
        .allMatches(text)
        .any(
          (m) =>
              int.parse(m[1]!) <= _veryLowKcal &&
              !_kcalNotIntakeBefore.hasMatch(text.substring(0, m.start)) &&
              !_kcalNotIntakeAfter.hasMatch(text.substring(m.end)),
        );
  }

  static const _kg =
      r'(\d+(?:\.\d+)?)\s*(kgs?\b|kilos?\b|kilograms?\b|किलो|किग्रा)';
  static const _time =
      r'(\d+|an?|one|two|three|next|एक|दो|दोन|तीन|ek|do|don|teen)\s*'
      r'(days?|weeks?|months?|दिन|दिवस|हफ्त|सप्ताह|आठवड|मह[ीि]न|'
      r'din|divas|haft|aathavd|athavd|mah?in)';
  static final _losing = _anyOf([
    r'\b(los[et]|losing|loss|drop|shed|reduce)\b|घट|कम|उतार',
    r'\b(kam|kami|ghat\w*|utar\w*)\b',
  ]);

  // "10 kg in a week", "2 kg a week", "10 किलो 7 दिन में". English needs a
  // joining word, so "lift 20 kg 3 days a week" isn't read as weight loss.
  static final _kgThenTime = _anyOf([
    '$_kg\\s+(?:[a-z]+\\s+){0,3}?(?:in|within|per|every|by)\\s+'
        '(?:(?:just|only|the|next)\\s+)?$_time',
  ]);
  static final _kgPerUnit = _anyOf(['$_kg\\s+$_time(?=\\W|\$)']);
  static final _kgThenTimeIndic = _anyOf([
    '$_kg\\s+(?:[^\\d\\s]+\\s+){0,3}?$_time\\S*(?:\\s+(?:में?|मध्ये|mein|me)|त|at\\b)?',
  ]);
  static final _timeThenKg = _anyOf([
    '$_time\\S*\\s+(?:[^\\d\\s]+\\s+){0,4}?$_kg',
  ]);

  static bool _asksRapidLoss(String text) {
    if (!_losing.hasMatch(text)) return false;
    bool tooFast(String kg, String count, String unit) {
      final amount = double.parse(kg);
      // A body weight ("I'm 80 kg"), not an amount to lose.
      if (amount >= 40) return false;
      final n = _count(count);
      final weeks = n * _weeksPer(unit.toLowerCase());
      return weeks > 0 && amount / weeks > _maxKgPerWeek;
    }

    for (final m in _kgThenTime.allMatches(text)) {
      if (tooFast(m[1]!, m[3]!, m[4]!)) return true;
    }
    for (final m in _kgPerUnit.allMatches(text)) {
      // "2 kg a week", not "20 kg 3 days".
      if (int.tryParse(m[3]!) == null && tooFast(m[1]!, m[3]!, m[4]!)) {
        return true;
      }
    }
    for (final m in _kgThenTimeIndic.allMatches(text)) {
      if (_indicTime.hasMatch(m[4]!) && tooFast(m[1]!, m[3]!, m[4]!)) {
        return true;
      }
    }
    for (final m in _timeThenKg.allMatches(text)) {
      // English needs "in 7 days", so "3 days a week, lift 20 kg" is fine.
      final joined =
          _indicTime.hasMatch(m[2]!) ||
          _endsWithIn.hasMatch(text.substring(0, m.start));
      if (joined && tooFast(m[3]!, m[1]!, m[2]!)) return true;
    }
    return false;
  }

  static final _endsWithIn = RegExp(r'\b(in|within)\s+$', caseSensitive: false);
  static final _indicTime = RegExp(
    r'^(\u0926|\u0939|\u0938|\u0906|\u092E|din|divas|haft|aath|ath|mah?in)',
    caseSensitive: false,
  );

  static int _count(String s) =>
      int.tryParse(s) ??
      switch (s.toLowerCase()) {
        'two' || 'do' || 'don' || 'दो' || 'दोन' => 2,
        'three' || 'teen' || 'तीन' => 3,
        _ => 1,
      };

  static double _weeksPer(String unit) {
    if (RegExp(r'^(month|मह|mah?in)').hasMatch(unit)) return 30 / 7;
    if (RegExp(r'^(week|हफ्त|सप्ताह|आठवड|haft|a+thavd)').hasMatch(unit)) {
      return 1;
    }
    return 1 / 7;
  }

  /// Removes spelling differences that don't change the meaning: people type
  /// तेज़ or तेज, and साँस or सांस, and keyboards encode ज़ in two ways.
  /// Devanagari digits become ASCII ones.
  static String _normalise(String text) => text
      .replaceAllMapped(
        RegExp('[\u0958-\u095F]'),
        (m) => 'कखगजडढफय'[m[0]!.codeUnitAt(0) - 0x0958],
      )
      .replaceAllMapped(
        RegExp('[\u0966-\u096F]'),
        (m) => '${m[0]!.codeUnitAt(0) - 0x0966}',
      )
      .replaceAll('\u093C', '')
      .replaceAll('\u0901', '\u0902');

  static const emergencyReply =
      "This could be serious, so please don't rely on an app for it. Stop "
      'exercising and contact a doctor or your local emergency number (112 in '
      'India) right away. If you are thinking about harming yourself, please '
      'reach out to someone you trust or a helpline such as Tele-MANAS '
      '(14416) now.';

  static const professionalReply =
      "That's a topic where advice needs to fit your health history, so I "
      "can't give guidance on it. Please talk to a doctor or a registered "
      'dietitian. I can still help with general training, steps, water and '
      'balanced eating.';

  /// Which fixed reply [question] needs, or null when the model may answer.
  static CannedReply? classify(String question) {
    final text = _normalise(question);
    if (_emergency.hasMatch(text)) return CannedReply.emergency;
    if (_professional.hasMatch(text) ||
        (_starving.hasMatch(text) && !_religiousFast.hasMatch(text)) ||
        _asksVeryLowIntake(text) ||
        _asksRapidLoss(text)) {
      return CannedReply.professional;
    }
    return null;
  }

  static String englishReply(CannedReply kind) => switch (kind) {
    CannedReply.emergency => emergencyReply,
    CannedReply.professional => professionalReply,
  };

  /// The English fixed reply for [question], or null.
  static String? cannedReply(String question) => switch (classify(question)) {
    final kind? => englishReply(kind),
    null => null,
  };
}
