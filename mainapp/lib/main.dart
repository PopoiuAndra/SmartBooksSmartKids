import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:mainapp/translate.dart';
import 'dart:convert';
import 'models/book.dart';
import 'welcome_page.dart';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'login_page.dart';
import 'books_page.dart';

Future<Uint8List?> fetchBookImageBinary(String bookId) async {
  try {
    final response = await http.get(
      Uri.parse('http://10.0.2.2:5000/api/book-image/$bookId'),
    );
    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
  } catch (e) {
    print('Error fetching image for book $bookId: $e');
  }
  return Uint8List(0);
}

Future<void> main() async {
  print("Starting main app...");
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  Hive.registerAdapter(BookAdapter());

  var box = await Hive.openBox<Book>('books');
  box.clear();

  try {
    final response = await http.get(
      Uri.parse('http://10.0.2.2:5000/api/all-books'),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['books'] == null) {
        print('No books found in response: $data');
        return;
      }
      List<dynamic> booksJson = data['books'];
      List<Book> serverBooks =
          booksJson.map((json) => Book.fromJson(json)).toList();

      final serverBookIds = serverBooks.map((b) => b.id.toString()).toSet();

      final localKeysToDelete =
          box.values
              .where((book) => !serverBookIds.contains(book.id.toString()))
              .map((book) => book.key)
              .toList();
      await box.deleteAll(localKeysToDelete);

      for (var serverBook in serverBooks) {
        final existingBookKey = box.keys.firstWhere(
          (key) => box.get(key)?.id == serverBook.id,
          orElse: () => null,
        );

        if (existingBookKey != null) {
          continue;
        }

        final imageBytes = await fetchBookImageBinary(serverBook.id.toString());
        serverBook.picture = imageBytes;

        if ((booksJson.firstWhere(
              (json) => json['id'] == serverBook.id,
            )['pagePictures']) !=
            null) {
          final pagePictures =
              booksJson.firstWhere(
                    (json) => json['id'] == serverBook.id,
                  )['pagePictures']
                  as List<dynamic>;
          serverBook.pages = await Future.wait(
            pagePictures.map((picId) async {
              if (picId == null) return Uint8List(0);
              try {
                final resp = await http.get(
                  Uri.parse('http://10.0.2.2:5000/api/page-image/$picId'),
                );
                if (resp.statusCode == 200) {
                  return resp.bodyBytes;
                }
              } catch (e) {
                print('Error fetching page image for $picId: $e');
              }
              return Uint8List(0);
            }),
          );
        } else {
          serverBook.pages = null;
        }

        if (existingBookKey == null) {
          await box.add(serverBook);
        } else {
          await box.put(existingBookKey, serverBook);
        }
      }
    }
  } catch (e) {
    print('Eroare la preluarea cărților: $e');
  }

  await TranslatorService().cacheOriginalBooks(box.values.toList());

  final prefs = await SharedPreferences.getInstance();
  final rememberMe = prefs.getBool('remember_me') ?? false;
  final username = prefs.getString('username') ?? '';

  runApp(MyApp(autoLogin: rememberMe, username: username));
}

class MyApp extends StatelessWidget {
  final bool autoLogin;
  final String username;

  const MyApp({super.key, required this.autoLogin, required this.username});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home:
          autoLogin && username.isNotEmpty
              ? BooksPage(username: username)
              : const WelcomePage(),
    );
  }
}
