import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:mainapp/translate.dart';
import 'book_description_page.dart';
import 'account_page.dart';
import 'models/book.dart';
import 'package:dart_levenshtein/dart_levenshtein.dart';
import 'package:fuzzywuzzy/fuzzywuzzy.dart';
import 'dart:typed_data';

class BooksPage extends StatefulWidget {
  final String username;

  const BooksPage({super.key, required this.username});

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  final int itemsPerPage = 4;
  int currentPage = 1;
  List<dynamic> books = [];
  List<dynamic> allBookIds = [];
  Map<int, List<dynamic>> pageCache = {};
  bool hasNextPage = true;
  bool isLoading = false;
  final TextEditingController _searchController = TextEditingController();

  Set<int> selectedFilters = {};

  final List<String> filtersBase = [
    'Favorite',
    '3-5 ani',
    '6-8 ani',
    'Fantezie',
    'Magie',
    'Educațional',
    'Animale',
    'Prietenie',
    'Aventură',
    'All',
  ];

  late List<String> filters;

  bool filtersLoaded = false;

  List<dynamic> displayedBooks = [];

  String currentSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _initFilters();
    fetchBooks();
  }

  Future<void> _initFilters() async {
    if (TranslatorService().currentLanguage == 'ro') {
      filters = List<String>.from(filtersBase);
    } else {
      filters = await Future.wait(
        filtersBase.map(
          (f) => TranslatorService().translate(
            TranslatorService().removeDiacritics(f),
          ),
        ),
      );
    }
    setState(() {
      filtersLoaded = true;
    });
  }

  Future<void> fetchBooks() async {
    setState(() {
      isLoading = true;
    });

    var box = await Hive.box<Book>('books');
    print('--- Cărți în Hive ---');
    for (var book in box.values) {
      print('${book.id}: ${book.title}');
    }
    final allBooks = box.values.toList();

    allBookIds = allBooks.map((b) => b.id.toString()).toList();

    setState(() {
      books = allBooks;
      displayedBooks = books.take(itemsPerPage).toList();
      isLoading = false;
    });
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

  Future<void> searchBooks() async {
    final query = _searchController.text.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    currentSearchQuery = query;

    var box = Hive.box<Book>('books');
    final allBooks = box.values.toList();

    List<Book> filteredBooks = [];
    if (query.isEmpty) {
      filteredBooks = allBooks;
    } else {
      final scored = <Map<String, dynamic>>[];
      for (var book in allBooks) {
        final title =
            (book.title).toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
        final score = partialRatio(query, title);
        if (score > 40) {
          scored.add({'book': book, 'score': score});
        }
      }
      scored.sort((a, b) => b['score'].compareTo(a['score']));
      filteredBooks = scored.map((e) => e['book'] as Book).toList();
    }

    final selectedFilterNames =
        selectedFilters
            .where((i) => i != 0 && i != filters.length - 1)
            .map((i) => filtersBase[i])
            .toList();

    if (selectedFilterNames.isNotEmpty) {
      filteredBooks =
          filteredBooks
              .where(
                (b) => selectedFilterNames.every((f) => b.filters.contains(f)),
              )
              .toList();
    }

    setState(() {
      books = filteredBooks;
      allBookIds = books.map((b) => b.id.toString()).toList();
      currentPage = 1;
      displayedBooks = books.take(itemsPerPage).toList();
    });
  }

  void loadMoreBooks() {
    final nextLength = min(displayedBooks.length + itemsPerPage, books.length);
    setState(() {
      displayedBooks = books.take(nextLength).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!filtersLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final int gridRows = 4;
    final int gridCols = 5;
    final double width = MediaQuery.of(context).size.width;
    final double height = MediaQuery.of(context).size.height;

    final List<Offset> positions = [];
    final rand = Random(42);

    for (int row = 0; row < gridRows; row++) {
      for (int col = 0; col < gridCols; col++) {
        final cellWidth = width / gridCols;
        final cellHeight = height / gridRows;
        final baseX = col * cellWidth + cellWidth / 2;
        final baseY = row * cellHeight + cellHeight / 2;
        final dx = baseX + (rand.nextDouble() - 0.5) * cellWidth * 0.6;
        final dy = baseY + (rand.nextDouble() - 0.5) * cellHeight * 0.6;
        positions.add(Offset(dx, dy));
      }
    }
    final starCount = positions.length;
    final sizes = List.generate(
      starCount,
      (i) => 20.0 + rand.nextDouble() * 40.0,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFC5BAFF),
      body: Stack(
        children: [
          CustomPaint(
            size: Size.infinite,
            painter: StarPainter(
              starCount,
              const Color(0xFF7C4DFF),
              positions,
              sizes,
            ),
          ),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 36, 20, 18),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.85),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(32),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.07),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Center(
                            child: FutureBuilder<String>(
                              future:
                                  TranslatorService().currentLanguage == 'ro'
                                      ? Future.value('Cărți')
                                      : TranslatorService().translate('Carti'),
                              builder: (context, snapshot) {
                                final title = snapshot.data ?? 'Cărți';
                                return Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                    letterSpacing: 1.2,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        if (widget.username.isNotEmpty &&
                            widget.username != 'guest')
                          IconButton(
                            icon: const Icon(
                              Icons.account_circle,
                              color: Colors.purple,
                              size: 32,
                            ),
                            onPressed: () async {
                              String lastLanguage =
                                  TranslatorService().currentLanguage;
                              final result = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) => AccountPage(
                                        username: widget.username,
                                      ),
                                ),
                              );
                              if (result != null && result != lastLanguage) {
                                await _initFilters();
                                await fetchBooks();
                                setState(() {});
                                lastLanguage = result;
                              }
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FutureBuilder<String>(
                      future:
                          TranslatorService().currentLanguage == 'ro'
                              ? Future.value('Caută cărți...')
                              : TranslatorService().translate('Caută cărți...'),
                      builder: (context, snapshot) {
                        final hintText = snapshot.data ?? 'Caută cărți...';
                        return TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: hintText,
                            prefixIcon: IconButton(
                              icon: Icon(Icons.search, color: Colors.grey[600]),
                              onPressed: () async {
                                await searchBooks();
                                FocusScope.of(context).unfocus();
                              },
                            ),
                            suffixIcon:
                                _searchController.text.isNotEmpty
                                    ? IconButton(
                                      icon: Icon(
                                        Icons.clear,
                                        color: Colors.grey[600],
                                      ),
                                      onPressed: () async {
                                        _searchController.clear();
                                        FocusScope.of(context).unfocus();
                                        setState(() {
                                          currentPage = 1;
                                        });
                                        await fetchBooks();
                                      },
                                    )
                                    : null,
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.95),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 0,
                              horizontal: 16,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onChanged: (value) {
                            setState(() {});
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 38,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: filters.length,
                        itemBuilder: (context, index) {
                          final isSelected = selectedFilters.contains(index);
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.0,
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    isSelected
                                        ? const Color(0xFFD1C4E9)
                                        : const Color(0xFFF6E3C2),
                                foregroundColor: Colors.black87,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              onPressed: () async {
                                setState(() {
                                  if (index == filters.length - 1) {
                                    selectedFilters.clear();
                                    fetchBooks();
                                    return;
                                  }
                                  if (isSelected) {
                                    selectedFilters.remove(index);
                                  } else {
                                    selectedFilters.add(index);
                                  }
                                });

                                if (selectedFilters.isEmpty) {
                                  fetchBooks();
                                  return;
                                }

                                var box = Hive.box<Book>('books');
                                final allBooks = box.values.toList();

                                if (selectedFilters.contains(0) &&
                                    widget.username.isNotEmpty &&
                                    widget.username != 'guest') {
                                  final response = await http.post(
                                    Uri.parse(
                                      'http://10.0.2.2:5000/api/user-favorites',
                                    ),
                                    headers: {
                                      'Content-Type': 'application/json',
                                    },
                                    body: json.encode({
                                      'username': widget.username,
                                    }),
                                  );
                                  if (response.statusCode == 200) {
                                    final favData = json.decode(response.body);
                                    final favoriteIds = List<String>.from(
                                      favData['favorites'] ?? [],
                                    );
                                    allBooks.removeWhere(
                                      (b) => !favoriteIds.contains(b.id),
                                    );
                                  }
                                }

                                final selectedFilterNames =
                                    selectedFilters
                                        .where(
                                          (i) =>
                                              i != 0 && i != filters.length - 1,
                                        )
                                        .map((i) => filtersBase[i])
                                        .toList();

                                setState(() {
                                  if (selectedFilterNames.isEmpty) {
                                    books = allBooks;
                                  } else {
                                    books =
                                        allBooks
                                            .where(
                                              (b) => selectedFilterNames.every(
                                                (f) => b.filters.contains(f),
                                              ),
                                            )
                                            .toList();
                                  }
                                  displayedBooks =
                                      books.take(itemsPerPage).toList();
                                });
                              },
                              child: Text(
                                filters[index],
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isSelected
                                          ? Colors.deepPurple
                                          : Colors.black87,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child:
                    isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : books.isEmpty
                        ? const Center(child: Text('No books found.'))
                        : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 12,
                          ),
                          itemCount:
                              displayedBooks.length +
                              (displayedBooks.length < books.length ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index < displayedBooks.length) {
                              final book = displayedBooks[index];
                              return GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => BookDescriptionPage(
                                            bookId: book.id.toString(),
                                            username: widget.username,
                                          ),
                                    ),
                                  );
                                },
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  padding: EdgeInsets.zero,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.92),
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.07),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  height:
                                      MediaQuery.of(context).size.height / 4,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 1,
                                        child: ClipRRect(
                                          borderRadius: const BorderRadius.only(
                                            topLeft: Radius.circular(18),
                                            bottomLeft: Radius.circular(18),
                                          ),
                                          child: SizedBox.expand(
                                            child:
                                                (book.picture != null &&
                                                        book.picture
                                                            .toString()
                                                            .isNotEmpty)
                                                    ? _buildBookImage(
                                                      book.picture,
                                                      double.infinity,
                                                    )
                                                    : Image.asset(
                                                      'assets/BookPic.png',
                                                      fit: BoxFit.cover,
                                                      width: double.infinity,
                                                      height: double.infinity,
                                                    ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12.0,
                                            vertical: 8.0,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                removeDiacritics(
                                                  book.title ?? '',
                                                ),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleLarge
                                                    ?.copyWith(
                                                      fontFamily: 'CustomFont2',
                                                      fontSize: 18,
                                                      color:
                                                          Colors
                                                              .deepPurple[700],
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 4),
                                              // Autor
                                              Text(
                                                'de ${book.author ?? "Autor necunoscut"}',
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.bodySmall?.copyWith(
                                                  fontSize: 14,
                                                  color: Colors.grey[700],
                                                  fontStyle: FontStyle.italic,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 8),
                                              // Descriere
                                              Text(
                                                book.description ?? '',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      fontSize: 15,
                                                      color: Colors.black87,
                                                    ),
                                                maxLines: 3,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            } else {
                              // Buton Load More
                              return Center(
                                child: TextButton(
                                  onPressed: loadMoreBooks,
                                  child: const Text('Încarcă mai multe'),
                                ),
                              );
                            }
                          },
                        ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBookImage(Uint8List? picture, double imageSize) {
    if (picture == null || picture.isEmpty) {
      return Image.asset(
        'assets/BookPic.png',
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }
    return Image.memory(
      picture,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) {
        return Image.asset(
          'assets/BookPic.png',
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        );
      },
    );
  }
}

class StarPainter extends CustomPainter {
  final int starCount;
  final Color color;
  final List<Offset> positions;
  final List<double> sizes;

  StarPainter(this.starCount, this.color, this.positions, this.sizes);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withOpacity(0.22);
    for (int i = 0; i < starCount; i++) {
      _drawStar(canvas, positions[i], sizes[i], paint);
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Paint paint) {
    const int points = 5;
    final path = Path();
    for (int i = 0; i <= points * 2; i++) {
      final angle = pi / points * i;
      final r = i.isEven ? radius : radius / 2.5;
      final x = center.dx + r * cos(angle);
      final y = center.dy + r * sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
