import 'package:flutter/material.dart';
import 'teacher_screen.dart';
import 'student_screen.dart';

class MainMenuScreen extends StatelessWidget {
  const MainMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kahoot Clone'),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.school),
              label: const Text('Create Game (Teacher)'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(250, 60),
                textStyle: const TextStyle(fontSize: 18),
              ),
              onPressed: () {
                // Navigate to the Teacher Screen
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const TeacherScreen()),
                );
              },
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              icon: const Icon(Icons.person),
              label: const Text('Join Game (Student)'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(250, 60),
                textStyle: const TextStyle(fontSize: 18),
              ),
              onPressed: () {
                // Navigate to the Student Screen
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const StudentScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}