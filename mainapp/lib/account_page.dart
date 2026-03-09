import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:hive/hive.dart';
import 'package:mainapp/models/book.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:elevenlabs_flutter/elevenlabs_flutter.dart';
import 'package:elevenlabs_flutter/elevenlabs_config.dart';
import 'package:elevenlabs_flutter/elevenlabs_types.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'welcome_page.dart';
import 'translate.dart';

class AccountPage extends StatefulWidget {
  final String username;

  const AccountPage({Key? key, required this.username}) : super(key: key);

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  FlutterSoundRecorder? _audioRecorder;
  bool isRecording = false;
  String? _currentFilePath;
  int currentStoryIndex = 0;
  List<String> recordedFilePaths = [];
  String? createdVoiceName;

  static const List<String> storyTexts = [
    "1. Pisica piupeşte pe pervazul umbros.\n"
        "2. Vântul șuieră printre frunzele arămii.\n"
        "3. Trei tigri tineri trag trenul tandem.\n"
        "4. Susurul lin al pârâului aduce pace.\n"
        "5. Şoapta unei zâne poate schimba lumea.",

    "Tic-tac, tic-tac…\n"
        "Ceasul bate prin noapte,\n"
        "Pic-pac, pic-pac…\n"
        "Paşii mă ghidează spre visare!",

    "(Un text scurt, cu pauze intenționate şi schimbări de stare:)\n"
        "Astăzi, soarele zâmbește iar…\n"
        "(pauză)\n"
        "…dar poate fi și o mască de lumină pe o zi ploioasă.\n"
        "(joacă-te cu volumul şoptit)\n"
        "Cine știe ce surprize aduce vântul?\n"
        "(crescendo)\n"
        "Poate un zâmbet prietenos, poate o picătură de mister…",

    "În căsuța din căpșuni, trăia Codi, un șoricel curios.\n"
        "— „Codi, ai auzit zumzetul acela?” zise broasca.\n"
        "— „Zzz… zum!” răspunse Codi, cu glas tremurat de emoție.\n"
        "Și amândoi porniră spre luminița jucăușă de sub tufă.",

    "Baba Dochia porni spre munte cu cei nouă cojoace,\n"
        "iar vântul îi șoptea povești din vremuri demult apuse.",

    "(Obiectiv: voce joasă, suspin, ritm lent, sensul pierderii.)\n"
        "Pe străzile ude, pașii mei răsună ca un ecou al trecutului…\n"
        "(ton jos, ritm lent)\n"
        "În fiecare reflexie de geam caut chipul celui ce-am fost cândva.",

    "(Obiectiv: ton cald, ușor crescător, surprinderea frumuseții.)\n"
        "Privește cerul:\n"
        "stele scânteietoare,\n"
        "ca niște ochi de catifea ce veghează taina nopții.",

    "(Obiectiv: inflexiuni vesele, tonuri înalte, accent pe „mistere”.)\n"
        "O, ce va fi dincolo de colțul acela?\n"
        "(pauză scurtă)\n"
        "Vreau să descopăr mistere ascunse printre frunze!",

    "(Obiectiv: alternanță de șoaptă și voce puternică, ritm ostinat.)\n"
        "Inima îmi bate…\n"
        "(pauză foarte scurtă)\n"
        "ca un ciocan ce lovește ușile necunoscutului.",

    "(Obiectiv: energie maximă, ton ridicat, ritm rapid.)\n"
        "Hurrah! Ziua e a noastră!\n"
        "(voce plină, tinzând spre tonuri înalte)\n"
        "Să strigăm de fericire până la răsărit!",

    "(Obiectiv: ton jos, emoție controlată, ritm uniform.)\n"
        "Lacrimile mele curg line,\n"
        "ca picăturile de ploaie pe fereastra uitată.",

    "(Obiectiv: șoaptă la început, urmată de voce clară)\n"
        "Vino aproape…\n"
        "ascultă-ți propria voce cum îți spune povestea.",

    "(Obiectiv: voce profundă, inflexiuni lente, reverență.)\n"
        "Sub crengile vechi de stejar trăiesc amintiri milenare…\n"
        "(ton grav, ritm solemn)\n"
        "Aici, timpul pare să zâmbească cu răbdare.",

    "O rază jucăușă de soare alunecă printre crengile pomilor și te trezește cu un clinchet de rouă.\n"
        "(ton cald)\n"
        "Inima-ți tresaltă: astăzi te așteaptă o lume plină de aventuri colorate!",

    "Sub pietrele acoperite de mușchi, strălucește o cutiuță veche, încrustată cu motive misterioase.\n"
        "(voce ușor jos)\n"
        "Deschizi capacul… și un freamăt de emoție îți umple sufletul!",

    "Vântul adie printre muguri, iar aerul miroase a flori tinere și visuri proaspete.\n"
        "(crescendo)\n"
        "Pașii tăi urmează ritmul inimii care bate în armonie cu natura – un vals al bucuriei!",
  ];

  Map<String, dynamic>? userStatistics;
  bool isLoadingStatistics = false;
  String? statisticsError;

  String selectedLanguage = TranslatorService().currentLanguage;

  @override
  void initState() {
    super.initState();
    _fetchUserVoice();
    _audioRecorder = FlutterSoundRecorder();
    _initializeRecorder();
    _fetchUserStatistics();
  }

  Future<void> _fetchUserStatistics() async {
    setState(() {
      isLoadingStatistics = true;
      statisticsError = null;
    });
    final url = Uri.parse('http://10.0.2.2:5000/user-statistics');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'username': widget.username}),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          userStatistics = data['statistics'];
          isLoadingStatistics = false;
        });
      } else {
        setState(() {
          statisticsError = 'Eroare la încărcarea statisticilor!';
          isLoadingStatistics = false;
        });
      }
    } catch (e) {
      setState(() {
        statisticsError = 'Eroare la conectare!';
        isLoadingStatistics = false;
      });
    }
  }

  Widget _buildStatisticsSection() {
    final int booksThisWeek =
        userStatistics?['total_books_read_this_week']?['count'] ?? 0;
    final int booksLastWeek =
        userStatistics?['total_books_read_last_week']?['count'] ?? 0;
    int diff = booksThisWeek - booksLastWeek;
    double percent =
        booksLastWeek == 0
            ? (booksThisWeek == 0 ? 0 : 100)
            : (diff / booksLastWeek * 100);
    String percentText =
        percent > 0
            ? '+${percent.toStringAsFixed(0)}%'
            : percent < 0
            ? '${percent.toStringAsFixed(0)}%'
            : '0%';

    final stats = [
      {
        'label': TranslatorService().translateUI('Cărți citite\nsăpt. asta'),
        'icon': Icons.menu_book,
        'value': '$booksThisWeek',
      },
      {
        'label': TranslatorService().translateUI('Cărți citite\nsăpt. trecută'),
        'icon': Icons.menu_book_outlined,
        'value': '$booksLastWeek',
      },
      {
        'label': TranslatorService().translateUI('Evoluție\nfață de săpt. trecută'),
        'icon': Icons.trending_up,
        'value': percentText,
      },
      {
        'label': TranslatorService().translateUI('Pagini citite'),
        'icon': Icons.chrome_reader_mode,
        'value': '${userStatistics?['pages_read'] ?? 0}',
      },
      {
        'label': TranslatorService().translateUI('Timp lectură\n(minute)'),
        'icon': Icons.timer,
        'value':
            '${(userStatistics?['reading_time'] ?? 0) != 0 ? (userStatistics?['reading_time']) ~/ 60 : 0}',
      },
      {
        'label':
            '${TranslatorService().translateUI('Streak')}: ${userStatistics?['reading_streak']?['current_streak'] ?? 0}\n${TranslatorService().translateUI('Streak maxim')}: ${userStatistics?['reading_streak']?['longest_streak'] ?? 0}',
        'icon': Icons.local_fire_department,
        'value': '',
      },
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF8BBD0), Color(0xFFF06292), Color(0xFFAD1457)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.pinkAccent.withOpacity(0.15),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              TranslatorService().translateUI('Statistici'),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFFAD1457),
                letterSpacing: 1.2,
              ),
            ),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1,
            children:
                stats.map((stat) {
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.93),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.pink.withOpacity(0.08),
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          stat['icon'] as IconData,
                          color: Colors.pink[400],
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        if ((stat['value'] as String).isNotEmpty)
                          Text(
                            stat['value']!.toString(),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          stat['label'].toString() ?? '',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
          ),
        ],
      ),
    );
  }

  String _hashPassword(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _initializeRecorder() async {
    try {
      await _requestPermissions();
      await _audioRecorder?.openRecorder();
      print('Recorder initialized successfully');
    } catch (e) {
      print('Error initializing recorder: $e');
    }
  }

  Future<void> _requestPermissions() async {
    final microphoneStatus = await Permission.microphone.request();
    if (microphoneStatus.isDenied) {
      throw Exception('Microphone permission is required.');
    }
  }

  Future<void> _startRecording() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      _currentFilePath =
          '${directory.path}/recording_${currentStoryIndex + 1}.aac';
      await _audioRecorder?.startRecorder(
        toFile: _currentFilePath,
        codec: Codec.aacADTS,
      );
      setState(() {
        isRecording = true;
      });
      print('Recording started: $_currentFilePath');
    } catch (e) {
      print('Error starting recording: $e');
    }
  }

  Future<void> _stopRecording() async {
    try {
      await _audioRecorder?.stopRecorder();
      setState(() {
        isRecording = false;
      });
      if (_currentFilePath != null) {
        recordedFilePaths.add(_currentFilePath!);
        print('Recording stopped and saved: $_currentFilePath');
      }
    } catch (e) {
      print('Error stopping recording: $e');
    }
  }

  void _recordVoice() {
    String? voiceName;
    String? selectedGender;
    String? selectedAge;
    String? nameError;
    String? genderError;
    String? ageError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Procesul de generare a vocii este rapid, însă poate dura până la 2 minute.',
                    style: TextStyle(
                      fontSize: 16.0,
                      fontWeight: FontWeight.w400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16.0),
                  TextField(
                    decoration: InputDecoration(
                      labelText: 'Introduceți numele vocii',
                      border: const OutlineInputBorder(),
                      errorText: nameError,
                    ),
                    onChanged: (value) {
                      setModalState(() {
                        voiceName = value.trim();
                        nameError = null;
                      });
                    },
                  ),
                  const SizedBox(height: 16.0),
                  const Text(
                    'Selectați genul:',
                    style: TextStyle(
                      fontSize: 16.0,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    value: selectedGender,
                    decoration: InputDecoration(
                      labelText: 'Gen',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      filled: true,
                      fillColor: Colors.grey[200],
                      errorText: genderError,
                    ),
                    hint: const Text('Alegeți genul'),
                    items: [
                      DropdownMenuItem(
                        value: 'Female',
                        child: Row(
                          children: const [
                            Icon(Icons.female, color: Colors.pink),
                            SizedBox(width: 8.0),
                            Text('Femeie'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'Male',
                        child: Row(
                          children: const [
                            Icon(Icons.male, color: Colors.blue),
                            SizedBox(width: 8.0),
                            Text('Bărbat'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'Neutral',
                        child: Row(
                          children: const [
                            Icon(Icons.person, color: Colors.green),
                            SizedBox(width: 8.0),
                            Text('Neutru'),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setModalState(() {
                        selectedGender = value;
                        genderError = null;
                      });
                    },
                  ),
                  const SizedBox(height: 16.0),
                  const Text(
                    'Selectați vârsta:',
                    style: TextStyle(
                      fontSize: 16.0,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    value: selectedAge,
                    decoration: InputDecoration(
                      labelText: 'Vârstă',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      filled: true,
                      fillColor: Colors.grey[200],
                      errorText: ageError,
                    ),
                    hint: const Text('Alegeți vârsta'),
                    items: [
                      DropdownMenuItem(
                        value: 'Young',
                        child: Row(
                          children: const [
                            Icon(Icons.child_care, color: Colors.orange),
                            SizedBox(width: 8.0),
                            Text('<30 ani'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'Middle Aged',
                        child: Row(
                          children: const [
                            Icon(Icons.person, color: Colors.teal),
                            SizedBox(width: 8.0),
                            Text('30-60 ani'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'Old',
                        child: Row(
                          children: const [
                            Icon(Icons.elderly, color: Colors.brown),
                            SizedBox(width: 8.0),
                            Text('60+ ani'),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setModalState(() {
                        selectedAge = value;
                        ageError = null;
                      });
                    },
                  ),
                  const SizedBox(height: 16.0),
                  Center(
                    child: ElevatedButton(
                      onPressed: () {
                        setModalState(() {
                          if (voiceName == null || voiceName!.isEmpty) {
                            nameError = 'Numele vocii este obligatoriu!';
                          }
                          if (selectedGender == null) {
                            genderError = 'Genul este obligatoriu!';
                          }
                          if (selectedAge == null) {
                            ageError = 'Vârsta este obligatorie!';
                          }
                        });

                        if (nameError != null ||
                            genderError != null ||
                            ageError != null) {
                          return;
                        }

                        Navigator.of(context).pop();
                        _startRecordingProcess(
                          voiceName!,
                          selectedGender!,
                          selectedAge!,
                        );
                      },
                      child: const Text('Începeți înregistrarea'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _startRecordingProcess(
    String voiceName,
    String selectedGender,
    String selectedAge,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Înregistrează Vocea',
                        style: TextStyle(
                          fontSize: 18.0,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          currentStoryIndex = 0;
                          recordedFilePaths.clear();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16.0),
                  Center(
                    child: IconButton(
                      icon: Icon(
                        Icons.mic,
                        size: 48.0,
                        color: isRecording ? Colors.green : Colors.red,
                      ),
                      onPressed: () async {
                        if (isRecording) {
                          await _stopRecording();
                        } else {
                          await _startRecording();
                        }
                        setModalState(() {});
                      },
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  const Center(
                    child: Text(
                      'Înregistrează tot textul odată. Dacă vrei să reîncepi, apasă din nou butonul cu microfon. Când ai terminat, apasă butonul Următoarul Text.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16.0),
                  Container(
                    height: 200.0,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Scrollbar(
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          storyTexts[currentStoryIndex],
                          style: const TextStyle(fontSize: 16.0),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16.0),
                  Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        if (isRecording) {
                          await _stopRecording();
                        }
                        if (currentStoryIndex < storyTexts.length - 1) {
                          setState(() {
                            currentStoryIndex++;
                          });
                          Navigator.of(context).pop();
                          _startRecordingProcess(
                            voiceName,
                            selectedGender,
                            selectedAge,
                          );
                        } else {
                          makeNewVoice(voiceName, selectedGender, selectedAge);
                          Navigator.of(context).pop();
                        }
                      },
                      child: Text(
                        currentStoryIndex < storyTexts.length - 1
                            ? 'Următorul Text'
                            : 'Finalizează Înregistrarea',
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void makeNewVoice(
    String voiceName,
    String selectedGender,
    String selectedAge,
  ) async {
    final elevenLabs = ElevenLabsAPI();

    await elevenLabs.init(
      config: ElevenLabsConfig(
        baseUrl: 'https://api.elevenlabs.io',
        apiKey: 'ELEVEN_LABS_API_KEY',
      ),
    );

    try {
      print("Recorded file paths: $recordedFilePaths");

      final response = await elevenLabs.addVoice(
        AddVoiceRequest(
          name: voiceName,
          description:
              'A playful, expressive, clear, and not robotic voice with a Romanian accent used to read children\'s stories.',
          files: recordedFilePaths,
          labels:
              '{"Language": "Romanian", "Gender": "$selectedGender", "Age": "$selectedAge"}',
        ),
      );

      print('New voice added successfully: ${response.hashCode}');
      print('Response: $response');

      final saveResponse = await _saveVoiceToDatabase(voiceName, response);
      if (saveResponse == 'Voice saved successfully') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('New voice added and saved successfully!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Voice added but failed to save in database: $saveResponse',
            ),
          ),
        );
      }

      setState(() {
        createdVoiceName = voiceName;
      });
    } catch (e) {
      print('Error adding new voice: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Error adding new voice.')));
    } finally {
      setState(() {
        recordedFilePaths.clear();
        currentStoryIndex = 0;
      });
    }
  }

  Future<String> _saveVoiceToDatabase(String voiceName, String voiceId) async {
    final saveVoiceUrl = Uri.parse('http://10.0.2.2:5000/save-user-voice');

    final data = {
      'username': widget.username,
      'voice_name': voiceName,
      'voice_id': voiceId,
    };

    try {
      final response = await http.post(
        saveVoiceUrl,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(data),
      );

      if (response.statusCode == 201) {
        return 'Voice saved successfully';
      } else {
        return 'Failed to save voice: ${response.body}';
      }
    } catch (e) {
      return 'Error saving voice to database: $e';
    }
  }

  Future<void> _fetchUserVoice() async {
    final fetchVoiceUrl = Uri.parse('http://10.0.2.2:5000/get-user-voice');

    try {
      final response = await http.post(
        fetchVoiceUrl,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'username': widget.username}),
      );

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        setState(() {
          createdVoiceName = responseData['voice']?['name'];
        });
      } else {
        print('Failed to fetch user voice: ${response.body}');
        setState(() {
          createdVoiceName = null;
        });
      }
    } catch (e) {
      print('Error fetching user voice: $e');
      setState(() {
        createdVoiceName = null;
      });
    }
  }

  void deleteVoice() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirmă Ștergerea'),
          content: const Text('Ești sigur că vrei să ștergi această voce?'),
          actions: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text('Nu'),
                ),
                const SizedBox(width: 16.0),
                TextButton(
                  onPressed: () async {
                    final response = await _deleteVoiceFromDatabase();
                    if (response == 'Voice deleted successfully') {
                      setState(() {
                        createdVoiceName = null;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Voice deleted successfully!'),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to delete voice: $response'),
                        ),
                      );
                    }
                    Navigator.of(context).pop();
                  },
                  child: const Text('Sunt sigur'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<String> _deleteVoiceFromDatabase() async {
    final deleteVoiceUrl = Uri.parse('http://10.0.2.2:5000/delete-user-voice');

    try {
      final dbResponse = await http.post(
        deleteVoiceUrl,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'username': widget.username}),
      );

      if (dbResponse.statusCode != 200) {
        return 'Failed to delete voice from database: ${dbResponse.body}';
      }

      final dbResponseData = json.decode(dbResponse.body);
      print('Database response: $dbResponseData');
      final voiceId = dbResponseData['voice_id'];
      print('Voice ID: $voiceId');

      final elevenLabs = ElevenLabsAPI();

      await elevenLabs.init(
        config: ElevenLabsConfig(
          baseUrl: 'https://api.elevenlabs.io',
          apiKey: 'ELEVEN_LABS_API_KEY',
        ),
      );

      final response = await elevenLabs.deleteVoice(voiceId);
      print('Voice deleted successfully from ElevenLabs: ${response.hashCode}');
      print('Response: $response');

      return 'Voice deleted successfully';
    } catch (e) {
      return 'Error deleting voice: $e';
    }
  }

  void _showChangePasswordSheet() {
    String oldPassword = '';
    String newPassword = '';
    String? errorText;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (BuildContext context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            top: 24,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    TranslatorService().translateUI('Schimbă parola'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: TranslatorService().translateUI('Parola veche'),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      oldPassword = value;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: TranslatorService().translateUI('Parola nouă'),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      newPassword = value;
                    },
                  ),
                  if (errorText != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        errorText!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () async {
                      if (oldPassword.isEmpty || newPassword.isEmpty) {
                        setModalState(() {
                          errorText = TranslatorService().translateUI('Completează ambele câmpuri!');
                        });
                        return;
                      }

                      final url = Uri.parse('http://10.0.2.2:5000/login');
                      try {
                        final response = await http.post(
                          url,
                          headers: {'Content-Type': 'application/json'},
                          body: json.encode({'username': widget.username}),
                        );
                        if (response.statusCode != 200) {
                          setModalState(() {
                            errorText = TranslatorService().translateUI('Eroare server!');
                          });
                          print('Error response: ${response.body}');
                          return;
                        }
                        final data = json.decode(response.body);
                        final salt = data['salt'];
                        final passwordHash = data['password_hash'];

                        final hashedOldPassword = _hashPassword(
                          salt + oldPassword,
                        );

                        if (hashedOldPassword == passwordHash) {
                          final newPasswordHash = _hashPassword(
                            salt + newPassword,
                          );
                          final changeUrl = Uri.parse(
                            'http://10.0.2.2:5000/schimba-parola',
                          );
                          final changeResponse = await http.post(
                            changeUrl,
                            headers: {'Content-Type': 'application/json'},
                            body: json.encode({
                              'username': widget.username,
                              'new_password_hash': newPasswordHash,
                            }),
                          );
                          if (changeResponse.statusCode == 200) {
                            setModalState(() {
                              errorText = null;
                            });
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  TranslatorService().translateUI('Parola a fost schimbată cu succes!'),
                                ),
                              ),
                            );
                            Navigator.of(context).pop();
                          } else {
                            setModalState(() {
                              errorText = TranslatorService().translateUI('Eroare la schimbarea parolei!');
                              print('Error response: ${changeResponse.body}');
                            });
                          }
                        } else {
                          setModalState(() {
                            errorText = TranslatorService().translateUI('Parola veche este greșită!');
                          });
                        }
                      } catch (e) {
                        setModalState(() {
                          errorText = TranslatorService().translateUI('Eroare la verificare!');
                        });
                      }
                    },
                    child: const Text('Schimbă parola'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _changeLanguage(String lang) async {
    setState(() {
      selectedLanguage = lang;
    });

    final url = Uri.parse('http://10.0.2.2:5000/change-language');
    try {
      await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'username': widget.username, 'language': lang}),
      );
    } catch (e) {
      print('Eroare la actualizarea limbii în DB: $e');
    }

    TranslatorService().setLanguage(lang);

    var box = await Hive.openBox<Book>('books');
    final books = box.values.toList();

    if (lang == 'ro') {
      TranslatorService().restoreOriginalBooks(books);
    } else {
      await TranslatorService().translateBooks(books);
    }
    for (var i = 0; i < books.length; i++) {
      await box.putAt(i, books[i]);
    }

    // Actualizează interfața pentru a reflecta noua limbă
    setState(() {
      // Forțează rebuild-ul UI-ului cu noua limbă
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.pink,
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context, selectedLanguage);
          },
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/vivid-blurred-colorful-wallpaper-background_58702-2768.avif',
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 24,
                      horizontal: 16,
                    ),
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 8,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundImage: AssetImage('assets/minion.jpg'),
                          backgroundColor: Colors.grey[200],
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.username,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Icon(
                                    Icons.menu_book,
                                    color: Colors.blue,
                                    size: 28,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${userStatistics?['total_books_read_this_week']?['count'] ?? 0}',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF4F8CFF), Color(0xFF1A237E)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 8,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslatorService().translateUI('Vocea mea pentru lectură'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Container(
                            width: 120,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.amber,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (createdVoiceName == null)
                          Row(
                            children: [
                              RawMaterialButton(
                                onPressed: _recordVoice,
                                fillColor: Colors.red,
                                shape: const CircleBorder(),
                                constraints: const BoxConstraints.tightFor(
                                  width: 48,
                                  height: 48,
                                ),
                                child: const Icon(
                                  Icons.mic,
                                  color: Colors.white,
                                  size: 26,
                                ),
                                elevation: 4,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  TranslatorService().translateUI('Înregistrează-ți vocea pentru o experiență cu adevărat de poveste'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${TranslatorService().translateUI('Voce salvată')}: $createdVoiceName',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.white,
                                ),
                                onPressed: deleteVoice,
                                tooltip: 'Șterge vocea',
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),

                  _buildStatisticsSection(),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.93),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 8,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.language,
                              color: Colors.blue,
                              size: 28,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                TranslatorService().translateUI('Limba aplicației'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            DropdownButton<String>(
                              value: selectedLanguage,
                              underline: Container(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'ro',
                                  child: Text('Română'),
                                ),
                                DropdownMenuItem(
                                  value: 'en',
                                  child: Text('English'),
                                ),
                                DropdownMenuItem(
                                  value: 'es',
                                  child: Text('Español'),
                                ),
                                DropdownMenuItem(
                                  value: 'ru',
                                  child: Text('Русский'),
                                ),
                              ],
                              onChanged: (value) async {
                                if (value != null) {
                                  await _changeLanguage(value);
                                }
                              },
                            ),
                          ],
                        ),
                        const Divider(height: 32, thickness: 1.2),
                        Row(
                          children: [
                            const Icon(
                              Icons.lock_reset,
                              color: Colors.orange,
                              size: 28,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                TranslatorService().translateUI('Schimbă parola'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: _showChangePasswordSheet,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(TranslatorService().translateUI('Schimbă')),
                            ),
                          ],
                        ),
                        const Divider(height: 32, thickness: 1.2),
                        Row(
                          children: [
                            const Icon(
                              Icons.logout,
                              color: Colors.red,
                              size: 28,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                TranslatorService().translateUI('Deconectare'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () async {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.clear();
                                if (!mounted) return;
                                Navigator.of(context).pushAndRemoveUntil(
                                  MaterialPageRoute(
                                    builder: (context) => const WelcomePage(),
                                  ),
                                  (route) => false,
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(TranslatorService().translateUI('Deconectează')),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
