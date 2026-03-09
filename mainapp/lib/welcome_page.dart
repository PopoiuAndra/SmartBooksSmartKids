import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'login_page.dart';
import 'books_page.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    const TextStyle customTextStyle = TextStyle(
      fontFamily: 'CustomFont2',
      fontSize: 18.0,
      color: Color(0xFFA79ED8),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFBDDDE4),
      body: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Lottie.asset(
                'assets/Bear.json',
                width: 300,
                height: 300,
                fit: BoxFit.contain,
              ),
            ),
          ),

          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 60.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      Text(
                        'Bun venit!',
                        style: TextStyle(
                          fontFamily: 'CustomFont2',
                          fontSize: 64.0,
                          fontWeight: FontWeight.bold,
                          foreground:
                              Paint()
                                ..style = PaintingStyle.stroke
                                ..strokeWidth = 6
                                ..color = const Color(0xFFA79ED8),
                        ),
                      ),
                      const Text(
                        'Bun venit!',
                        style: TextStyle(
                          fontFamily: 'CustomFont2',
                          fontSize: 64.0,
                          color: Color(0xFFC5BAFF),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32.0),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFF1D5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40.0,
                        vertical: 16.0,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const LoginPage(),
                        ),
                      );
                    },
                    child: const Text(
                      'Înregistreaza-te',
                      style: customTextStyle,
                    ),
                  ),

                  const SizedBox(height: 16.0),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFF1D5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40.0,
                        vertical: 16.0,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (context) => const BooksPage(username: "guest"),
                        ),
                      );
                    },
                    child: const Text(
                      'Intra ca Vizitator',
                      style: customTextStyle,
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
