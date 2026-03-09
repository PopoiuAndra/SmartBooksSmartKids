import 'package:hive/hive.dart';
import 'package:translator/translator.dart';
import 'models/book.dart';

class TranslatorService {
  static final TranslatorService _instance = TranslatorService._internal();
  final GoogleTranslator _translator = GoogleTranslator();

  String _currentLanguage = 'ro';

  final Map<String, int> languageUsage = {'en': 0, 'ro': 0, 'es': 0, 'ru': 0};

  final Map<String, Map<String, dynamic>> originalBookData = {};

  final Map<String, Map<String, String>> uiTranslations = {
    'en': {
      'Statistici': 'Statistics',
      'Cărți citite\nsăpt. asta': 'Books read\nthis week',
      'Cărți citite\nsăpt. trecută': 'Books read\nlast week',
      'Evoluție\nfață de săpt. trecută': 'Evolution\nfrom last week',
      'Pagini citite': 'Pages read',
      'Timp lectură\n(minute)': 'Reading time\n(minutes)',
      'Streak': 'Streak',
      'Streak maxim': 'Max streak',
      'Vocea mea pentru lectură': 'My reading voice',
      'Înregistrează-ți vocea pentru o experiență cu adevărat de poveste': 'Record your voice for a truly story experience',
      'Voce salvată': 'Voice saved',
      'Limba aplicației': 'Application language',
      'Schimbă parola': 'Change password',
      'Schimbă': 'Change',
      'Deconectare': 'Logout',
      'Deconectează': 'Logout',
      'Parola veche': 'Old password',
      'Parola nouă': 'New password',
      'Completează ambele câmpuri!': 'Fill in both fields!',
      'Eroare server!': 'Server error!',
      'Parola a fost schimbată cu succes!': 'Password changed successfully!',
      'Eroare la schimbarea parolei!': 'Error changing password!',
      'Parola veche este greșită!': 'Old password is incorrect!',
      'Eroare la verificare!': 'Verification error!',
    },
    'es': {
      'Statistici': 'Estadísticas',
      'Cărți citite\nsăpt. asta': 'Libros leídos\nesta semana',
      'Cărți citite\nsăpt. trecută': 'Libros leídos\nsemana pasada',
      'Evoluție\nfață de săpt. trecută': 'Evolución\nde la semana pasada',
      'Pagini citite': 'Páginas leídas',
      'Timp lectură\n(minute)': 'Tiempo de lectura\n(minutos)',
      'Streak': 'Racha',
      'Streak maxim': 'Racha máxima',
      'Vocea mea pentru lectură': 'Mi voz para lectura',
      'Înregistrează-ți vocea pentru o experiență cu adevărat de poveste': 'Graba tu voz para una experiencia verdaderamente de cuento',
      'Voce salvată': 'Voz guardada',
      'Limba aplicației': 'Idioma de la aplicación',
      'Schimbă parola': 'Cambiar contraseña',
      'Schimbă': 'Cambiar',
      'Deconectare': 'Cerrar sesión',
      'Deconectează': 'Cerrar sesión',
      'Parola veche': 'Contraseña antigua',
      'Parola nouă': 'Nueva contraseña',
      'Completează ambele câmpuri!': '¡Completa ambos campos!',
      'Eroare server!': '¡Error del servidor!',
      'Parola a fost schimbată cu succes!': '¡Contraseña cambiada exitosamente!',
      'Eroare la schimbarea parolei!': '¡Error al cambiar la contraseña!',
      'Parola veche este greșită!': '¡La contraseña antigua es incorrecta!',
      'Eroare la verificare!': '¡Error de verificación!',
    },
    'ru': {
      'Statistici': 'Статистика',
      'Cărți citite\nsăpt. asta': 'Книги прочитанные\nна этой неделе',
      'Cărți citite\nsăpt. trecută': 'Книги прочитанные\nна прошлой неделе',
      'Evoluție\nfață de săpt. trecută': 'Эволюция\nс прошлой недели',
      'Pagini citite': 'Прочитанные страницы',
      'Timp lectură\n(minute)': 'Время чтения\n(минуты)',
      'Streak': 'Серия',
      'Streak maxim': 'Максимальная серия',
      'Vocea mea pentru lectură': 'Мой голос для чтения',
      'Înregistrează-ți vocea pentru o experiență cu adevărat de poveste': 'Запишите свой голос для по-настоящему сказочного опыта',
      'Voce salvată': 'Голос сохранен',
      'Limba aplicației': 'Язык приложения',
      'Schimbă parola': 'Изменить пароль',
      'Schimbă': 'Изменить',
      'Deconectare': 'Выйти',
      'Deconectează': 'Выйти',
      'Parola veche': 'Старый пароль',
      'Parola nouă': 'Новый пароль',
      'Completează ambele câmpuri!': 'Заполните оба поля!',
      'Eroare server!': 'Ошибка сервера!',
      'Parola a fost schimbată cu succes!': 'Пароль успешно изменен!',
      'Eroare la schimbarea parolei!': 'Ошибка при изменении пароля!',
      'Parola veche este greșită!': 'Старый пароль неверен!',
      'Eroare la verificare!': 'Ошибка проверки!',
    },
  };

  TranslatorService._internal();

  factory TranslatorService() => _instance;

  void setLanguage(String lang) {
    if (languageUsage.containsKey(lang)) {
      _currentLanguage = lang;
      translateBooks(Hive.box<Book>('books').values.toList());
    }
  }

  String get currentLanguage => _currentLanguage;

  Future<void> cacheOriginalBooks(List<Book> books) async {
    for (var book in books) {
      originalBookData[book.id] = {
        'title': book.title,
        'description': book.description,
      };
      print(
        'Cached original book data for ${book.id}: ${originalBookData[book.id]}',
      );
    }
  }

  Future<void> translateBooks(List<Book> books) async {
    print('Translating books to $_currentLanguage');
    if (_currentLanguage == 'ro') {
      print('No translation needed for Romanian');
      await restoreOriginalBooks(books);
      return;
    }
    for (var book in books) {
      book.title = await translate(
        removeDiacritics(originalBookData[book.id]!['title']),
      );
      book.description = await translate(
        removeDiacritics(originalBookData[book.id]!['description']),
      );
    }
  }

  Future<void> restoreOriginalBooks(List<Book> books) async {
    for (var book in books) {
      print('Print id ${originalBookData[book.id]}');
      print('Print title ${originalBookData[book.id]!['title']}');
      book.title = originalBookData[book.id]!['title'];
      book.description = originalBookData[book.id]!['description'];
    }
  }

  Future<String> translate(String text) async {
    if (_currentLanguage == 'ro') return text;
    final translation = await _translator.translate(text, to: _currentLanguage);
    return translation.text;
  }

  String removeDiacritics(String text) {
    return text;
  }

  String translateUI(String text) {
    if (_currentLanguage == 'ro') return text;
    return uiTranslations[_currentLanguage]?[text] ?? text;
  }
}
