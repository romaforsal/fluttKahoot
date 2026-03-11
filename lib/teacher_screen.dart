import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';
import 'teacher_game_screen.dart';

class TeacherScreen extends StatefulWidget {
  const TeacherScreen({super.key});

  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  String? gameId;
  int? gameCode;
  bool isCreating = false;

  // Function to generate PIN and create the game in Firebase
  Future<void> createKahootGame() async {
    setState(() => isCreating = true);
    
    try {
      final db = FirebaseFirestore.instance;
      // Generate a random 6-digit code
      final generatedCode = Random().nextInt(900000) + 100000; 

      // Create a new document in the 'games' collection
      DocumentReference newGameRef = await db.collection('games').add({
        'code': generatedCode,
        'status': 'waiting',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Update the UI with the generated code and document ID
      setState(() {
        gameId = newGameRef.id;
        gameCode = generatedCode;
      });
    } finally {
      setState(() => isCreating = false);
    }
  }

  Future<void> startKahootGame() async {
    if (gameId != null && gameCode != null) {
      // 1. Get the total number of players currently in the lobby
      final playersQuery = await FirebaseFirestore.instance
          .collection('games')
          .doc(gameId)
          .collection('players')
          .get();
          
      // 2. Update the database setting the totalPlayers and starting the count at 0
      await FirebaseFirestore.instance.collection('games').doc(gameId).update({
        'status': 'playing',
        'currentQuestionIndex': 0,
        'answeredCount': 0,
        'totalPlayers': playersQuery.docs.length,
      });

      // 3. Teleport the teacher
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => TeacherGameScreen(
              gameId: gameId!,
              gameCode: gameCode!,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Teacher Dashboard')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // If game is not created yet, show the "Create Game" button
              if (gameCode == null)
                ElevatedButton(
                  onPressed: isCreating ? null : createKahootGame,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(200, 60),
                  ),
                  child: isCreating 
                      ? const CircularProgressIndicator() 
                      : const Text('Generate Game PIN', style: TextStyle(fontSize: 18)),
                )
              // If game is created, show the PIN and the list of players
              else ...[
                const Text('JOIN WITH PIN:', style: TextStyle(fontSize: 20)),
                Text(
                  '$gameCode', 
                  style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, letterSpacing: 5),
                ),
                const SizedBox(height: 30),
                const Text('Connected Students:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10), // Un pequeño espacio
                
                // --- NUEVO BOTÓN AÑADIDO ---
                ElevatedButton.icon(
                  onPressed: startKahootGame,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start Game', style: TextStyle(fontSize: 18)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                ),
                // ---------------------------
                
                const Divider(),
                
                // Real-time listener for the 'players' subcollection
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('games')
                        .doc(gameId)
                        .collection('players')
                        .orderBy('joinedAt')
                        .snapshots(),
                    builder: (context, snapshot) {
                      // While waiting for data connection
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      // Get the list of player documents
                      final players = snapshot.data?.docs ?? [];
                      
                      // If no one has joined yet
                      if (players.isEmpty) {
                        return const Center(
                          child: Text('Waiting for players to join...', style: TextStyle(fontStyle: FontStyle.italic)),
                        );
                      }

                      // If there are players, display them in a list
                      return ListView.builder(
                        itemCount: players.length,
                        itemBuilder: (context, index) {
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.person, color: Colors.deepPurple),
                              title: Text(players[index]['name'], style: const TextStyle(fontSize: 18)),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ]
            ],
          ),
        ),
      ),
    );
  }
}