import 'dart:convert';
import 'package:http/http.dart' as http;

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    print('');
    print('Usage:');
    print(
      'dart run tool/test_firebase_login.dart '
          '"email" "password" "apiKey"',
    );
    print('');
    return;
  }

  final email = args[0];
  final password = args[1];
  final apiKey = args[2];

  final url = Uri.parse(
    'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword'
        '?key=$apiKey',
  );

  print('Testing Firebase REST login...');
  print('Email: $email');

  try {
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'password': password,
        'returnSecureToken': true,
      }),
    );

    print('HTTP Status: ${response.statusCode}');
    print('');

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      print('✅ FIREBASE REST LOGIN SUCCESS');
      print('UID: ${data['localId']}');
      print('Email: ${data['email']}');
      print('Token received: ${data['idToken'] != null}');
    } else {
      print('❌ FIREBASE REST LOGIN FAILED');
      print('Error: ${data['error']?['message'] ?? response.body}');
    }
  } catch (e) {
    print('❌ REQUEST ERROR');
    print(e);
  }
}