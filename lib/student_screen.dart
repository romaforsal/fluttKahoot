import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'student_waiting_screen.dart';

class StudentScreen extends StatefulWidget {
  const StudentScreen({super.key});

  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  final TextEditingController pinController = TextEditingController();
  final TextEditingController nameController = TextEditingController();
  bool isConnecting = false;

  // Function to validate the PIN and join the game
  Future<void> joinKahootGame() async {
    // Basic validation to avoid empty fields
    if (pinController.text.isEmpty || nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both PIN and Name')),
      );
      return;
    }

    setState(() => isConnecting = true);
    
    try {
      // Step 1: Sign in anonymously to get database write permissions
      await FirebaseAuth.instance.signInAnonymously();
      
      final db = FirebaseFirestore.instance;
      final int inputPin = int.tryParse(pinController.text) ?? 0;
      final String studentName = nameController.text.trim();

      // Step 2: Search for the game with the exact PIN and waiting status
      final querySnapshot = await db.collection('games')
          .where('code', isEqualTo: inputPin)
          .where('status', isEqualTo: 'waiting')
          .get();

      // Step 3: Check if the game was found
      if (querySnapshot.docs.isNotEmpty) {
        // Extract the unique game ID
        final gameId = querySnapshot.docs.first.id;
        
        // Add the student to the 'players' subcollection of that specific game
        await db.collection('games').doc(gameId).collection('players').add({
          'name': studentName,
          'joinedAt': FieldValue.serverTimestamp(),
        });

        // Navigate to the Waiting Room
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => StudentWaitingScreen(
                gameId: gameId,
                studentName: studentName,
              ),
            ),
          );
        }
      } else {
        // Game not found or already started
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid PIN or game already started')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isConnecting = false);
      }
    }
  }

  @override
  void dispose() {
    pinController.dispose();
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Join Kahoot')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.gamepad, size: 80, color: Colors.deepPurple),
              const SizedBox(height: 30),
              // Input field for the Game PIN
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Game PIN',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.numbers),
                ),
              ),
              const SizedBox(height: 20),
              // Input field for the Student's Name
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Nickname',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 30),
              // Join Button
              ElevatedButton(
                onPressed: isConnecting ? null : joinKahootGame,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 60),
                ),
                child: isConnecting 
                    ? const CircularProgressIndicator() 
                    : const Text('Enter', style: TextStyle(fontSize: 20)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}