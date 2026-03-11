import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'student_game_screen.dart';

class StudentWaitingScreen extends StatelessWidget {
  final String gameId;
  final String studentName;

  const StudentWaitingScreen({
    super.key, 
    required this.gameId, 
    required this.studentName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Waiting Room'),
        automaticallyImplyLeading: false, // Quita el botón de ir atrás
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('games').doc(gameId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasData && snapshot.data!.exists) {
            final gameData = snapshot.data!.data() as Map<String, dynamic>;
            final status = gameData['status'];

            // Si el profesor cambia el estado a 'playing', aquí lanzaremos la pantalla de preguntas
            if (status == 'playing') {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => StudentGameScreen(
                      gameId: gameId,
                      studentName: studentName,
                    ),
                  ),
                );
              });
            }
          }

          // Interfaz mientras el estado sigue siendo 'waiting'
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.hourglass_bottom, size: 80, color: Colors.deepPurple),
                const SizedBox(height: 30),
                Text(
                  'You are in, $studentName!',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Waiting for the teacher to start...',
                  style: TextStyle(fontSize: 18, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}