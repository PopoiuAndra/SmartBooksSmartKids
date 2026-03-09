import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:mainapp/translate.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:hive/hive.dart';
import 'package:mainapp/models/book.dart';

class BookPage extends StatefulWidget {
  final String bookId;
  final String autoRead;
  final String username;

  const BookPage({
    Key? key,
    required this.bookId,
    required this.autoRead,
    required this.username,
  }) : super(key: key);

  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  Map<String, dynamic>? bookDetails;
  List<Uint8List?>? pageImages;
  bool isLoading = true;
  final PageController _pageController = PageController();
  int currentPage = 0;
  final AudioPlayer audioPlayer = AudioPlayer();
  bool isPlaying = false;
  File? currentTempFile;
  int timpulDeCitire = 0;
  int nrPagini = 0;
  bool ultimaPagina = false;

  Stopwatch pageStopwatch = Stopwatch();
  int lastPage = 0;
  Map<int, int> pageTimes = {};
  final FlutterTts flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();
    fetchBookDetails();
    pageStopwatch.start();
    lastPage = 0;
  }

  Future<void> fetchBookDetails() async {
    try {
      print('[DEBUG] Requesting book details for id: ${widget.bookId}');
      final response = await http
          .get(Uri.parse('http://10.0.2.2:5000/api/book/${widget.bookId}'))
          .timeout(const Duration(seconds: 20));

      print('[DEBUG] Book details response status: ${response.statusCode}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<String> texts = List<String>.from(data['text']);

        if (TranslatorService().currentLanguage != 'ro') {
          texts = await Future.wait(
            texts.map((text) => TranslatorService().translate(text)),
          );
        }

        final box = await Hive.openBox<Book>('books');
        final bookFromHive = box.values.firstWhere(
          (b) => b.id.toString() == widget.bookId,
          orElse:
              () => Book(
                id: '',
                title: '',
                description: '',
                author: '',
                filters: [],
                picture: null,
              ),
        );

        List<Uint8List?>? loadedImages;
        if (bookFromHive.pages != null && bookFromHive.pages!.isNotEmpty) {
          print('[DEBUG] Using page images from Hive');
          loadedImages = bookFromHive.pages;
        } else {
          print('[DEBUG] No page images in Hive, only text will be shown');
          loadedImages = null;
        }

        setState(() {
          bookDetails = data;
          bookDetails!['text'] = texts;
          bookDetails!['title'] = bookFromHive.title;
          pageImages = loadedImages;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load book details');
      }
    } catch (e) {
      print('[DEBUG] Error fetching book details: $e');
      setState(() {
        isLoading = false;
      });
    }
  }

  void _handlePageChange(int index) async {
    await _pauseAudio();
    await flutterTts.stop();

    pageStopwatch.stop();
    int seconds = pageStopwatch.elapsed.inSeconds;
    pageTimes[lastPage] = (pageTimes[lastPage] ?? 0) + seconds;
    timpulDeCitire += seconds;

    if (seconds > 7) {
      nrPagini += 1;
    }

    if (bookDetails != null &&
        index == (bookDetails!['text'] as List).length - 1) {
      ultimaPagina = true;
    } else {
      ultimaPagina = false;
    }

    pageStopwatch.reset();
    pageStopwatch.start();
    lastPage = index;
  }

  Future<void> _playAudioForPage(int pageIndex) async {
    if (bookDetails != null) {
      try {
        if (widget.autoRead == "default" &&
            TranslatorService().currentLanguage != 'ro') {
          final text = (bookDetails!['text'] as List)[pageIndex];
          await flutterTts.setLanguage(TranslatorService().currentLanguage);
          await flutterTts.setSpeechRate(0.5);
          await flutterTts.setVolume(1.0);
          await flutterTts.speak(text);
          setState(() {
            isPlaying = true;
          });
          return;
        }

        String audioUrl;
        if (widget.autoRead == "default") {
          audioUrl =
              'http://10.0.2.2:5000/api/audio/${widget.bookId}/$pageIndex';
        } else {
          audioUrl =
              'http://10.0.2.2:5000/api/custom-audio/${widget.bookId}/$pageIndex/${widget.username}';
        }
        print('Fetching audio from: $audioUrl');

        final client = http.Client();
        final request = http.Request('GET', Uri.parse(audioUrl));
        final streamedResponse = await client.send(request);

        if (streamedResponse.statusCode == 200) {
          print(
            'Audio fetched successfully. Headers: ${streamedResponse.headers}',
          );

          final tempDir = await getTemporaryDirectory();
          print('Temporary directory: ${tempDir.path}');
          final tempFile = File('${tempDir.path}/temp_audio_$pageIndex.mp3');
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
          print('Creating temporary file: ${tempFile.path}');
          final fileSink = tempFile.openWrite();
          print('Writing to temporary file: ${tempFile.path}');

          try {
            await for (final chunk in streamedResponse.stream) {
              fileSink.add(chunk);
            }
            print('Finished writing to temporary file: ${tempFile.path}');
          } catch (e) {
            print('Error writing streamed audio to file: $e');
          } finally {
            await fileSink.flush();
            print('Flushed temporary file: ${tempFile.path}');
            await fileSink.close();
            print('Closed file sink for temporary file: ${tempFile.path}');
          }

          print('Closed file sink for temporary file: ${tempFile.path}');
          if (tempFile.existsSync()) {
            print('Audio file exists at: ${tempFile.path}');
          } else {
            print('Audio file does not exist at: ${tempFile.path}');
          }

          currentTempFile = tempFile;

          try {
            await audioPlayer.stop();
            await audioPlayer.setVolume(1.0);
            await audioPlayer.play(DeviceFileSource(tempFile.path));
            setState(() {
              isPlaying = true;
            });
            print('Playing audio from temporary file: ${tempFile.path}');
          } catch (e) {
            print('Error playing audio: $e');
          }
          print('Playing audio from temporary file: ${tempFile.path}');
        } else {
          print(
            'Failed to fetch audio. Status code: ${streamedResponse.statusCode}',
          );
        }
      } catch (e) {
        print('Error playing audio: $e');
      }
    } else {
      print('No audio available for this book');
    }
  }

  Future<void> _pauseAudio() async {
    try {
      if (isPlaying) {
        setState(() {
          if (mounted) {
            isPlaying = false;
          }
        });
        await audioPlayer.stop();
        print('Audio paused');
      }
    } catch (e) {
      print('Error pausing audio: $e');
    }
  }

  Future<void> _updateStatisticsOnServer() async {
    pageStopwatch.stop();
    int seconds = pageStopwatch.elapsed.inSeconds;
    pageTimes[lastPage] = (pageTimes[lastPage] ?? 0) + seconds;
    timpulDeCitire += seconds;
    if (seconds > 1) {
      nrPagini += 1;
    }
    if (bookDetails != null &&
        lastPage == (bookDetails!['text'] as List).length - 1) {
      ultimaPagina = true;
    }

    final url = Uri.parse('http://10.0.2.2:5000/update-statistics');
    try {
      await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'username': widget.username,
          'timpDeCitire': timpulDeCitire,
          'nrPagini': nrPagini,
          'ultimaPagina': ultimaPagina,
        }),
      );
      print(
        'Statistici trimise: timp=$timpulDeCitire, pagini=$nrPagini, ultima=$ultimaPagina',
      );
    } catch (e) {
      print('Eroare la trimiterea statisticilor: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        await _pauseAudio();
        await flutterTts.stop();
        return true;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFFFF1D5),
        body: Stack(
          children: [
            Positioned.fill(
              child:
                  isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : PageView.builder(
                        controller: _pageController,
                        itemCount: (bookDetails!['text'] as List).length,
                        onPageChanged: _handlePageChange,
                        itemBuilder: (context, index) {
                          Uint8List? imageBytes;
                          if (pageImages != null &&
                              pageImages!.length > index &&
                              pageImages![index] != null) {
                            imageBytes = pageImages![index];
                            print(
                              '[DEBUG] Using preloaded image for page $index, bytes: ${imageBytes?.length}',
                            );
                          } else {
                            print('[DEBUG] No preloaded image for page $index');
                          }
                          return _buildPageContent(context, index, imageBytes);
                        },
                      ),
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 8,
              child: CircleAvatar(
                backgroundColor: Colors.white.withOpacity(0.85),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFFA79ED8)),
                  onPressed: () => Navigator.of(context).maybePop(),
                  tooltip: 'Înapoi',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pauseAudio();
    flutterTts.stop();
    if (currentTempFile != null && currentTempFile!.existsSync()) {
      currentTempFile!.deleteSync();
    }
    _pageController.dispose();
    audioPlayer.dispose();

    _updateStatisticsOnServer();

    super.dispose();
  }

  Widget _buildPageContent(
    BuildContext context,
    int index,
    Uint8List? imageBytes,
  ) {
    print(
      '[DEBUG] _buildPageContent for page $index, imageBytes: ${imageBytes != null ? imageBytes.length : 'null'}',
    );
    final textWidget =
        imageBytes == null
            ? Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 16.0,
              ),
              child: Text(
                (bookDetails!['text'] as List)[index],
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontSize: 20,
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.justify,
              ),
            )
            : Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 8.0,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(
                    (bookDetails!['text'] as List)[index],
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      color: Colors.black87,
                      shadows: [
                        const Shadow(
                          blurRadius: 2,
                          color: Colors.black12,
                          offset: Offset(1, 1),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.justify,
                  ),
                ),
              ),
            );

    return Container(
      decoration:
          imageBytes != null
              ? BoxDecoration(
                image: DecorationImage(
                  image: MemoryImage(imageBytes),
                  fit: BoxFit.cover,
                ),
              )
              : const BoxDecoration(color: Color(0xFFFFF1D5)),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 70),
          textWidget,
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child:
                widget.autoRead != "none"
                    ? IconButton(
                      icon: Icon(
                        isPlaying
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_fill,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      tooltip: isPlaying ? 'Pauză audio' : 'Redă audio',
                      onPressed: () async {
                        if (isPlaying) {
                          await _pauseAudio();
                        } else {
                          await _playAudioForPage(index);
                        }
                        setState(() {});
                      },
                    )
                    : const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 24.0),
            child: Text(
              '${index + 1}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: const Color(0xFFA79ED8),
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
