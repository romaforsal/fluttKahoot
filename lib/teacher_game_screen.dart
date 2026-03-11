import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'questions.dart';
import 'main_menu.dart'; // Added the import for the main menu

class TeacherGameScreen extends StatefulWidget {
  final String gameId;
  final int gameCode;

  const TeacherGameScreen({
    super.key, 
    required this.gameId, 
    required this.gameCode,
  });

  @override
  State<TeacherGameScreen> createState() => _TeacherGameScreenState();
}

class _TeacherGameScreenState extends State<TeacherGameScreen> {
  Timer? _timer;
  String _lastStatus = '';
  int _lastIndex = -1;
  bool _isProcessing = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Forces the game to show the answers
  Future<void> _forceReveal(int currentIndex) async {
    if (_isProcessing) return;
    _isProcessing = true;
    _timer?.cancel(); // Stop any running timer
    
    await FirebaseFirestore.instance.collection('games').doc(widget.gameId).update({
      'status': 'revealing_answer',
    });
    
    _isProcessing = false;
  }

  // Forces the game to move to the next question or finish
  Future<void> _forceNext(int currentIndex) async {
    if (_isProcessing) return;
    _isProcessing = true;
    _timer?.cancel(); // Stop any running timer
    
    if (currentIndex < kahootQuestions.length - 1) {
      await FirebaseFirestore.instance.collection('games').doc(widget.gameId).update({
        'status': 'playing',
        'currentQuestionIndex': currentIndex + 1,
        'answeredCount': 0, // Reset the counter for the new question
      });
    } else {
      await FirebaseFirestore.instance.collection('games').doc(widget.gameId).update({
        'status': 'finished',
      });
    }
    
    _isProcessing = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Controlling Game PIN: ${widget.gameCode}'),
        automaticallyImplyLeading: false, 
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('games').doc(widget.gameId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: CircularProgressIndicator());
          }

          final gameData = snapshot.data!.data() as Map<String, dynamic>;
          final status = gameData['status'];
          final currentIndex = gameData['currentQuestionIndex'] ?? 0;
          final answeredCount = gameData['answeredCount'] ?? 0;
          final totalPlayers = gameData['totalPlayers'] ?? 1;

          if (status == 'finished') {
            return _buildLeaderboard(context);
          }

          // --- AUTOMATIC TIMERS LOGIC ---
          if (status == 'playing') {
            // Auto-reveal if everyone has answered
            if (answeredCount >= totalPlayers && totalPlayers > 0) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _forceReveal(currentIndex);
              });
            } 
            // If it's a new question, start the 15-second countdown
            else if (_lastStatus != 'playing' || _lastIndex != currentIndex) {
              _lastStatus = 'playing';
              _lastIndex = currentIndex;
              _timer?.cancel();
              _timer = Timer(const Duration(seconds: 15), () => _forceReveal(currentIndex));
            }
          } else if (status == 'revealing_answer' && _lastStatus != 'revealing_answer') {
            // REMOVED THE 5 SECOND TIMER: Now it just waits for the teacher
            _lastStatus = 'revealing_answer';
            _timer?.cancel();
          }
          // ------------------------------

          final currentQuestion = kahootQuestions[currentIndex];
          final isLastQuestion = currentIndex == kahootQuestions.length - 1;
          final bool isRevealing = (status == 'revealing_answer');
          
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Question ${currentIndex + 1} of ${kahootQuestions.length}',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                  const SizedBox(height: 10),
                  // Show how many students have answered in real time
                  Text(
                    'Answers: $answeredCount / $totalPlayers',
                    style: const TextStyle(fontSize: 20, color: Colors.blueGrey, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 30),
                  Text(
                    currentQuestion['question'],
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  
                  if (isRevealing)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green, width: 2)
                      ),
                      child: Text(
                        'Correct Answer: ${currentQuestion['answers'][currentQuestion['correctIndex']]}',
                        style: const TextStyle(fontSize: 24, color: Colors.green, fontWeight: FontWeight.bold),
                      ),
                    ),
                  
                  const SizedBox(height: 60),
                  // The button now waits for manual input to go to the next question
                  ElevatedButton.icon(
                    onPressed: () => isRevealing ? _forceNext(currentIndex) : _forceReveal(currentIndex),
                    icon: Icon(isRevealing ? (isLastQuestion ? Icons.flag : Icons.skip_next) : Icons.fast_forward),
                    label: Text(
                      isRevealing ? (isLastQuestion ? 'Finish Game' : 'Next Question') : 'End Time Early', 
                      style: const TextStyle(fontSize: 24)
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isRevealing ? (isLastQuestion ? Colors.red : Colors.blue) : Colors.orange,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(300, 80),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLeaderboard(BuildContext context) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.all(20.0),
          child: Text('🏆 LEADERBOARD 🏆', style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('games')
                .doc(widget.gameId)
                .collection('players')
                .orderBy('score', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final players = snapshot.data!.docs;
              if (players.isEmpty) return const Center(child: Text('No players joined.'));

              return ListView.builder(
                itemCount: players.length,
                itemBuilder: (context, index) {
                  final playerData = players[index].data() as Map<String, dynamic>;
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    color: index == 0 ? Colors.amber[100] : Colors.white,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.deepPurple,
                        child: Text('${index + 1}', style: const TextStyle(color: Colors.white)),
                      ),
                      title: Text(playerData['name'] ?? 'Unknown', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      trailing: Text('${playerData['score'] ?? 0} pts', style: const TextStyle(fontSize: 20)),
                    ),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => const MainMenuScreen()),
                (Route<dynamic> route) => false,
              );
            },
            icon: const Icon(Icons.home),
            label: const Text('Return to Main Menu', style: TextStyle(fontSize: 20)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 60),
            ),
          ),
        ),
      ],
    );
  }
}