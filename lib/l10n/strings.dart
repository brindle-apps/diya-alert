import '../models/station.dart';

/// Small built-in translation table. Any key missing in Sinhala or Tamil falls back
/// to English. A native speaker should review every Sinhala and Tamil line before release.
class S {
  final String lang; // 'en', 'si', 'ta'
  const S(this.lang);

  static const _t = <String, Map<String, String>>{
    'en': {
      'appName': 'Flood Alert',
      'tagline': 'Know when your river rises. We watch the water level for you and warn you before a flood reaches your area.',
      'chooseLanguage': 'Choose your language',
      'whereLive': 'Where do you live?',
      'whereLiveSub': 'Pick your area. We will show the river gauges that matter to your home.',
      'riversHere': 'Rivers in this area',
      'tickToWatch': 'Tick the ones you want us to watch',
      'startWatching': 'Start watching',
      'myRivers': 'My rivers',
      'allSafe': 'Your rivers are safe right now',
      'notSafe': 'One or more rivers need attention',
      'normal': 'Normal',
      'alert': 'Alert',
      'minor': 'Minor flood',
      'major': 'Major flood',
      'critical': 'Critical',
      'rising': 'Rising',
      'falling': 'Falling',
      'steady': 'Steady',
      'belowAlert': 'below the Alert level',
      'updated': 'Updated',
      'noData': 'Live reading not available right now',
      'doNormal': 'No action needed.',
      'doAlert': 'Be ready. Keep your phone charged and watch for updates.',
      'doMinor': 'Prepare to leave. Move valuables up and pack documents, medicine and water.',
      'doMajor': 'Move to higher ground now.',
      'doCritical': 'Leave now for higher ground.',
      'whatLevelsMean': 'What each level means here',
      'settings': 'Settings',
      'addRiver': 'Change my rivers / area',
      'demo': 'Demo data',
      'callHelp': 'Call 117',
      'shelter': 'Find a safe place',
      'imSafe': "Tell family I'm safe",
      'stopAlarm': 'Stop alarm',
      'step1': 'Take people, medicine, ID and phone. Leave the rest.',
      'step2': 'Switch off electricity at the main switch.',
      'step3': 'Never walk or drive through moving water.',
    },
    'si': {
      'whereLive': 'ඔබ ජීවත් වන්නේ කොහේද?',
      'startWatching': 'නිරීක්ෂණය අරඹන්න',
      'myRivers': 'මගේ ගංගා',
      'normal': 'සාමාන්‍ය',
      'alert': 'අනතුරු ඇඟවීම',
      'minor': 'සුළු ගංවතුර',
      'major': 'මහා ගංවතුර',
      'critical': 'අතිශය අවදානම්',
      'rising': 'ඉහළ යමින්',
      'falling': 'පහළ යමින්',
      'doAlert': 'සූදානම්ව සිටින්න.',
      'doMinor': 'ඉවත්වීමට සූදානම් වන්න.',
      'doMajor': 'දැන්ම උස් ස්ථානයකට යන්න.',
      'doCritical': 'වහාම උස් ස්ථානයකට යන්න.',
      'settings': 'සැකසුම්',
    },
    'ta': {
      'whereLive': 'நீங்கள் எங்கு வசிக்கிறீர்கள்?',
      'startWatching': 'கண்காணிப்பைத் தொடங்கு',
      'myRivers': 'எனது ஆறுகள்',
      'normal': 'சாதாரணம்',
      'alert': 'எச்சரிக்கை',
      'minor': 'சிறு வெள்ளம்',
      'major': 'பெரு வெள்ளம்',
      'critical': 'மிக ஆபத்து',
      'rising': 'உயர்கிறது',
      'falling': 'குறைகிறது',
      'doAlert': 'தயாராக இருங்கள்.',
      'doMinor': 'வெளியேறத் தயாராகுங்கள்.',
      'doMajor': 'உடனே உயரமான இடத்திற்குச் செல்லுங்கள்.',
      'doCritical': 'உடனே உயரமான இடத்திற்குச் செல்லுங்கள்.',
      'settings': 'அமைப்புகள்',
    },
  };

  String t(String key) => _t[lang]?[key] ?? _t['en']![key] ?? key;

  String status(FloodStatus s) => t(s.name);

  String action(FloodStatus s) {
    switch (s) {
      case FloodStatus.normal:
        return t('doNormal');
      case FloodStatus.alert:
        return t('doAlert');
      case FloodStatus.minor:
        return t('doMinor');
      case FloodStatus.major:
        return t('doMajor');
      case FloodStatus.critical:
        return t('doCritical');
    }
  }
}
