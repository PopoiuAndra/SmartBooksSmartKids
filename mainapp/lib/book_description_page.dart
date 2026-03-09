import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:mainapp/translate.dart';
import 'models/book.dart';
import 'book_page.dart';

class BookDescriptionPage extends StatefulWidget {
  final String bookId;
  final String username;

  const BookDescriptionPage({
    Key? key,
    required this.bookId,
    required this.username,
  }) : super(key: key);

  @override
  State<BookDescriptionPage> createState() => _BookDescriptionPageState();
}

class _BookDescriptionPageState extends State<BookDescriptionPage>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? bookDetails;
  bool isLoading = true;
  String autoRead = "none";
  bool isLoved = false;

  late AnimationController _controller;
  late Animation<double> _animation1;
  late Animation<double> _animation2;
  late Animation<double> _rotation1;
  late Animation<double> _rotation2;

  Future<void> toggleFavorite() async {
    final url = Uri.parse('http://10.0.2.2:5000/api/favorite');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'username': widget.username,
          'bookId': widget.bookId,
          'isLoved': isLoved,
        }),
      );
      if (response.statusCode != 200) {
        print('Failed to update favorite status');
      }
    } catch (e) {
      print('Error sending favorite: $e');
    }
  }

  String removeDiacritics(String text) {
    return text
        .replaceAll('ș', 's')
        .replaceAll('Ș', 'S')
        .replaceAll('ț', 't')
        .replaceAll('Ț', 'T')
        .replaceAll('ă', 'a')
        .replaceAll('â', 'a')
        .replaceAll('î', 'i')
        .replaceAll('Ă', 'A')
        .replaceAll('Â', 'A')
        .replaceAll('Î', 'I');
  }

  @override
  void initState() {
    super.initState();
    fetchBookDetails();
    fetchUserFavorites();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _animation1 = Tween<double>(
      begin: -10,
      end: 10,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _rotation1 = Tween<double>(
      begin: -0.08,
      end: 0.08,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    _animation2 = Tween<double>(begin: -10, end: 10).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.5, 1.0, curve: Curves.easeInOut),
      ),
    );
    _rotation2 = Tween<double>(begin: 0.08, end: -0.08).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.5, 1.0, curve: Curves.easeInOut),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> fetchBookDetails() async {
    try {
      var box = Hive.box<Book>('books');
      final book = box.values.firstWhere((b) => b.id == widget.bookId);
      if (book != null) {
        setState(() {
          bookDetails = {
            'id': book.id,
            'title': book.title,
            'author': book.author,
            'picture': book.picture,
            'description': book.description,
          };
          isLoading = false;
        });
      } else {
        setState(() {
          isLoading = false;
          bookDetails = null;
        });
      }
    } catch (e) {
      print('Error fetching book details from Hive: $e');
      setState(() {
        isLoading = false;
        bookDetails = null;
      });
    }
  }

  Future<void> fetchUserFavorites() async {
    final url = Uri.parse('http://10.0.2.2:5000/api/user-favorites');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'username': widget.username}),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final favorites = List<String>.from(data['favorites'] ?? []);
        setState(() {
          isLoved = favorites.contains(widget.bookId);
        });
      }
    } catch (e) {
      print('Error fetching favorites: $e');
    }
  }

  Future<Map<String, dynamic>?> _fetchUserVoice() async {
    final fetchVoiceUrl = Uri.parse('http://10.0.2.2:5000/get-user-voice');

    try {
      final response = await http.post(
        fetchVoiceUrl,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'username': widget.username}),
      );

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return responseData['voice'];
      } else {
        print('Failed to fetch user voice: ${response.body}');
        return null;
      }
    } catch (e) {
      print('Error fetching user voice: $e');
      return null;
    }
  }

  void _showVoiceSelectionMenu() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (BuildContext context) {
        return FutureBuilder<Map<String, dynamic>?>(
          future: _fetchUserVoice(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            } else if (snapshot.hasError) {
              return const Center(child: Text('Error loading voice options'));
            } else {
              final userVoice = snapshot.data;
              final isRomanian = TranslatorService().currentLanguage == 'ro';
              return Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FutureBuilder<String>(
                      future: TranslatorService().translate(
                        'Selectează Opțiunea de Citire',
                      ),
                      builder:
                          (context, snapshot) => Text(
                            snapshot.data ?? 'Selectează Opțiunea de Citire',
                            style: const TextStyle(
                              fontSize: 18.0,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                    ),
                    const SizedBox(height: 16.0),
                    ListTile(
                      leading: const Icon(Icons.volume_off),
                      title: FutureBuilder<String>(
                        future: TranslatorService().translate('Fără Audio'),
                        builder:
                            (context, snapshot) =>
                                Text(snapshot.data ?? 'Fără Audio'),
                      ),
                      onTap: () {
                        setState(() {
                          autoRead = "none";
                        });
                        Navigator.pop(context);
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.record_voice_over),
                      title: FutureBuilder<String>(
                        future: TranslatorService().translate(
                          'Vocea Implicită',
                        ),
                        builder:
                            (context, snapshot) =>
                                Text(snapshot.data ?? 'Vocea Implicită'),
                      ),
                      onTap: () {
                        setState(() {
                          autoRead = "default";
                        });
                        Navigator.pop(context);
                      },
                    ),
                    if (isRomanian && userVoice != null) ...[
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.person),
                        title: Text(userVoice['name'] ?? 'Vocea Personalizată'),
                        onTap: () {
                          setState(() {
                            autoRead = userVoice['id'];
                          });
                          Navigator.pop(context);
                        },
                      ),
                    ],
                  ],
                ),
              );
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.pink,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Navigator.of(context).maybePop();
          },
        ),
        centerTitle: true,
      ),
      body:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : bookDetails == null
              ? const Center(child: Text('Failed to load book details'))
              : Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/vivid-blurred-colorful-wallpaper-background_58702-2768.avif',
                      fit: BoxFit.cover,
                    ),
                  ),
                  Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.max,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (bookDetails!['picture'] != null &&
                              bookDetails!['picture'].toString().isNotEmpty)
                            Center(
                              child: AnimatedBuilder(
                                animation: _animation1,
                                builder: (context, child) {
                                  return Transform.rotate(
                                    angle: _rotation1.value,
                                    origin: const Offset(110, 75),
                                    child: child,
                                  );
                                },
                                child: Container(
                                  width: 220,
                                  height: 150,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20.0),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 6,
                                    ),
                                  ),
                                  clipBehavior: Clip.none,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14.0),
                                    child:
                                        (bookDetails!['picture'] != null &&
                                                bookDetails!['picture']
                                                    .toString()
                                                    .isNotEmpty)
                                            ? (() {
                                              try {
                                                return Image.memory(
                                                  bookDetails!['picture'],
                                                  fit: BoxFit.cover,
                                                  errorBuilder:
                                                      (
                                                        context,
                                                        error,
                                                        stackTrace,
                                                      ) => const Icon(
                                                        Icons.broken_image,
                                                        size: 80,
                                                      ),
                                                );
                                              } catch (_) {
                                                return const Icon(
                                                  Icons.broken_image,
                                                  size: 80,
                                                );
                                              }
                                            })()
                                            : const Icon(
                                              Icons.broken_image,
                                              size: 80,
                                            ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const Center(child: Text('No Image Available')),

                          const SizedBox(height: 16.0),

                          Center(
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.85),
                                borderRadius: BorderRadius.circular(16.0),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 8,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(20.0),
                              margin: const EdgeInsets.symmetric(vertical: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    removeDiacritics(bookDetails!['title']),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: 'customFont2',
                                      fontSize: 26,
                                    ),
                                  ),
                                  const SizedBox(height: 8.0),
                                  Text(
                                    bookDetails!['author'] != null &&
                                            bookDetails!['author']
                                                .toString()
                                                .isNotEmpty
                                        ? 'Autor: ${bookDetails!['author']}'
                                        : 'Autor necunoscut',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium?.copyWith(
                                      fontStyle: FontStyle.italic,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 12.0),
                                  Container(
                                    width: 80,
                                    height: 2,
                                    color: Colors.grey.shade400,
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 8.0,
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      bookDetails!['description'] ??
                                          'No Description Available',
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.bodyMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 20.0),
                                  if (widget.username != "guest")
                                    Center(
                                      child: IconButton(
                                        icon: Icon(
                                          isLoved
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          color: Colors.pink,
                                          size: 36,
                                        ),
                                        onPressed: () async {
                                          setState(() {
                                            isLoved = !isLoved;
                                          });
                                          await toggleFavorite();
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 32.0),

                          Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedBuilder(
                                  animation: _controller,
                                  builder: (context, child) {
                                    return Transform.translate(
                                      offset: Offset(0, _animation1.value),
                                      child: Transform.rotate(
                                        angle: _rotation1.value,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      shape: const CircleBorder(),
                                      backgroundColor:
                                          autoRead == "none"
                                              ? Color(0xFFBDDDE4)
                                              : Color(0xFF9FB3DF),
                                      padding: const EdgeInsets.all(32),
                                      elevation: 8,
                                    ),
                                    onPressed: () {
                                      _showVoiceSelectionMenu();
                                    },
                                    child: const Icon(
                                      Icons.volume_up,
                                      size: 40,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 40.0),
                                AnimatedBuilder(
                                  animation: _controller,
                                  builder: (context, child) {
                                    return Transform.translate(
                                      offset: Offset(0, _animation2.value),
                                      child: Transform.rotate(
                                        angle: _rotation2.value,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      shape: const CircleBorder(),
                                      backgroundColor: Color(0xFFBDDDE4),
                                      padding: const EdgeInsets.all(32),
                                      elevation: 8,
                                    ),
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (context) => BookPage(
                                                bookId: widget.bookId,
                                                autoRead: autoRead,
                                                username: widget.username,
                                              ),
                                        ),
                                      );
                                    },
                                    child: const Text(
                                      '📖',
                                      style: TextStyle(fontSize: 40.0),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}
