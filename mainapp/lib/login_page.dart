import 'package:flutter/material.dart';
import 'package:mainapp/translate.dart';
import 'register_page.dart';
import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:lottie/lottie.dart';
import 'books_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Map<String, String>> _sendToServer(String username) async {
  final url = Uri.parse('http://10.0.2.2:5000/login');
  final data = {'username': username};

  try {
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(data),
    );

    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);
      return {
        'user_id': responseData['user_id'].toString(),
        'salt': responseData['salt'],
        'password_hash': responseData['password_hash'],
        if (responseData.containsKey('language'))
          'language': responseData['language'],
      };
    } else {
      return {'error': 'error'};
    }
  } catch (e) {
    print('Error sending data to server: $e');
    return {'error': 'error'};
  }
}

String _hashPassword(String input) {
  final bytes = utf8.encode(input);
  final digest = sha256.convert(bytes);
  return digest.toString();
}

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _rememberMe = false;

  void _login() async {
    if (_formKey.currentState!.validate()) {
      final username = _usernameController.text;
      final password = _passwordController.text;

      final response = await _sendToServer(username);

      if (response.containsKey('error')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not found or server error')),
        );
        return;
      }

      final salt = response['salt']!;
      final passwordHash = response['password_hash']!;
      final hashedPassword = _hashPassword(salt + password);

      if (hashedPassword == passwordHash) {
        if (response.containsKey('language')) {
          print('Setting language to: ${response['language']}');
          TranslatorService().setLanguage(response['language']!);
        }

        if (_rememberMe) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('remember_me', true);
          await prefs.setString('username', username);
          await prefs.setString('password', password);
        } else {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove('remember_me');
          await prefs.remove('username');
          await prefs.remove('password');
        }

        try {
          print('Sending user statistics for $username');
          print(
            http.post(
              Uri.parse('http://10.0.2.2:5000/user-statistics'),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({'username': username}),
            ),
          );
        } catch (e) {
          print('Error sending user statistics: $e');
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => BooksPage(username: username),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid username or password')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Color(0xFFC5BAFF)),
      backgroundColor: const Color(0xFFC5BAFF),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: SizedBox(
                height: 300,
                child: Lottie.asset('assets/FlyingBear.json'),
              ),
            ),
            const SizedBox(height: 16.0),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      filled: true,
                      fillColor: Color(0xFFFBFBFB),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                        borderSide: BorderSide(color: Colors.transparent),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                        borderSide: BorderSide(
                          color: Color(0xFF7C4DFF),
                          width: 2,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your username';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16.0),
                  TextFormField(
                    controller: _passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      filled: true,
                      fillColor: Color(0xFFFBFBFB),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                        borderSide: BorderSide(color: Colors.transparent),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                        borderSide: BorderSide(
                          color: Color(0xFF7C4DFF),
                          width: 2,
                        ),
                      ),
                    ),
                    obscureText: true,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password';
                      }
                      return null;
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('Ține-mă minte'),
                    value: _rememberMe,
                    onChanged: (bool? value) {
                      setState(() {
                        _rememberMe = value ?? false;
                      });
                    },
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 24.0),
                  Center(
                    child: ElevatedButton(
                      onPressed: _login,
                      child: const Text('Autentifică-te'),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Center(
              child: TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RegisterPage(),
                    ),
                  );
                },
                child: const Text("Nu ai cont? Înregistrează-te aici"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
