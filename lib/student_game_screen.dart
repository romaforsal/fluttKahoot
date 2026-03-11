import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'questions.dart';
import 'main_menu.dart';

class StudentGameScreen extends StatefulWidget {
  final String gameId;
  final String studentName;

  const StudentGameScreen({
    super.key, 
    required this.gameId, 
    required this.studentName,
  });

  @override
  State<StudentGameScreen> createState() => _StudentGameScreenState();
}

class _StudentGameScreenState extends State<StudentGameScreen> {
  int? lastSeenQuestionIndex;
  bool hasAnswered = false;
  int selectedAnswerIndex = -1;
  DateTime? questionStartTime;
  int lastPointsEarned = 0; // NEW: Tracks points earned in current round
  
  final int timePerQuestionMs = 15000;

  Color getAnswerColor(int index) {
    switch (index) {
      case 0: return Colors.red;
      case 1: return Colors.blue;
      case 2: return Colors.orange;
      case 3: return Colors.green;
      default: return Colors.grey;
    }
  }

  Future<void> submitAnswer(int selectedIndex, int correctIndex) async {
    if (hasAnswered) return;

    setState(() {
      hasAnswered = true;
      selectedAnswerIndex = selectedIndex;
    });

    final bool isCorrect = (selectedIndex == correctIndex);
    int pointsEarned = 0;
    
    if (isCorrect && questionStartTime != null) {
      final int elapsedMs = DateTime.now().difference(questionStartTime!).inMilliseconds;
      int timeLeftMs = timePerQuestionMs - elapsedMs;
      
      if (timeLeftMs < 0) timeLeftMs = 0;

      pointsEarned = ((timeLeftMs / timePerQuestionMs) * 1000).round();
      if (pointsEarned > 1000) pointsEarned = 1000;
    }

    setState(() {
      lastPointsEarned = pointsEarned;
    });

    final db = FirebaseFirestore.instance;

    // 1. Update the student's personal score
    if (pointsEarned > 0) {
      final query = await db.collection('games').doc(widget.gameId)
          .collection('players').where('name', isEqualTo: widget.studentName).get();
          
      if (query.docs.isNotEmpty) {
        final playerId = query.docs.first.id;
        await db.collection('games').doc(widget.gameId)
            .collection('players').doc(playerId).update({
          'score': FieldValue.increment(pointsEarned),
        });
      }
    }

    // 2. Tell the teacher screen that we have answered!
    await db.collection('games').doc(widget.gameId).update({
      'answeredCount': FieldValue.increment(1),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Playing as: ${widget.studentName}'),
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

          if (status == 'finished') {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.emoji_events, size: 100, color: Colors.amber),
                  const SizedBox(height: 20),
                  const Text(
                    'Game Over!\nCheck the teacher screen for results.', 
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold), 
                    textAlign: TextAlign.center
                  ),
                  const SizedBox(height: 50),
                  ElevatedButton.icon(
                    onPressed: () {
                      // Returns to main menu and clears navigation history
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
                      minimumSize: const Size(250, 60),
                    ),
                  ),
                ],
              ),
            );
          }

          final currentQuestion = kahootQuestions[currentIndex];
          final int correctIndex = currentQuestion['correctIndex'];

          // NEW: Reveal screen with Points
          if (status == 'revealing_answer') {
            final bool isCorrect = (selectedAnswerIndex == correctIndex);
            final bool didNotAnswer = (selectedAnswerIndex == -1);

            // StreamBuilder to get the REAL-TIME total score from Firebase
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('games').doc(widget.gameId)
                  .collection('players').where('name', isEqualTo: widget.studentName).snapshots(),
              builder: (context, playerSnapshot) {
                int totalScore = 0;
                if (playerSnapshot.hasData && playerSnapshot.data!.docs.isNotEmpty) {
                  // NEW: Safely extract data as a Map to prevent crashes if the field is missing
                  final playerData = playerSnapshot.data!.docs.first.data() as Map<String, dynamic>;
                  totalScore = playerData['score'] ?? 0;
                }

                return Container(
                  width: double.infinity,
                  color: didNotAnswer ? Colors.grey : (isCorrect ? Colors.green : Colors.red),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        didNotAnswer ? Icons.timer_off : (isCorrect ? Icons.check_circle : Icons.cancel),
                        size: 120,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        didNotAnswer ? 'Time is Up!' : (isCorrect ? 'Correct!' : 'Wrong!'),
                        style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 20),
                      // Show points earned in this round (only if they answered)
                      if (!didNotAnswer)
                        Text(
                          '+ $lastPointsEarned points',
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      const SizedBox(height: 40),
                      // Show total accumulated score
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(20)
                        ),
                        child: Text(
                          'Total Score: $totalScore',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              }
            );
          }

          // Reset local values if a new question starts
          if (lastSeenQuestionIndex != currentIndex) {
            lastSeenQuestionIndex = currentIndex;
            hasAnswered = false;
            selectedAnswerIndex = -1;
            lastPointsEarned = 0;
            questionStartTime = DateTime.now(); 
          }

          final List<String> answers = List<String>.from(currentQuestion['answers']);

          if (hasAnswered) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 30),
                  Text('Answer submitted!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),
                  Text('Waiting for others...', style: TextStyle(fontSize: 18, fontStyle: FontStyle.italic)),
                ],
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey<int>(currentIndex), 
                  tween: Tween<double>(begin: 1.0, end: 0.0),
                  duration: Duration(milliseconds: timePerQuestionMs),
                  builder: (context, value, _) {
                    return LinearProgressIndicator(
                      value: value,
                      minHeight: 10,
                      backgroundColor: Colors.grey[300],
                      color: value > 0.3 ? Colors.green : Colors.red,
                    );
                  },
                ),
                const SizedBox(height: 20),
                Text(
                  'Question ${currentIndex + 1} of ${kahootQuestions.length}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                Text(
                  currentQuestion['question'],
                  style: const TextStyle(fontSize: 24),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.5,
                    ),
                    itemCount: answers.length,
                    itemBuilder: (context, index) {
                      return ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: getAnswerColor(index),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () => submitAnswer(index, correctIndex),
                        child: Text(
                          answers[index],
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}