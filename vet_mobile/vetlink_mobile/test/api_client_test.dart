import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vetlink_mobile/services/api_client.dart';

void main() {
  group('ApiClient response shape handling', () {
    test('parses wrapped auth payload', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'data': {
              'token': 'abc',
              'userId': 7,
              'role': 'farmer',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = ApiClient(baseUrl: 'http://localhost/api', httpClient: mockClient);
      final result = await api.login('a@b.com', 'pass', 'user');

      expect(result['token'], 'abc');
      expect(result['userId'], 7);
    });

    test('parses list inside data.items envelope', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'data': {
              'items': [
                {'id': 1, 'userId': 5, 'title': 'Alert', 'message': 'Case assigned', 'type': 'CASE', 'isRead': false},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = ApiClient(baseUrl: 'http://localhost/api', httpClient: mockClient);
      final result = await api.getNotificationsByUser(5);

      expect(result.length, 1);
      expect(result.first.title, 'Alert');
    });

    test('throws readable API error message', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'message': 'Invalid credentials'}),
          401,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = ApiClient(baseUrl: 'http://localhost/api', httpClient: mockClient);
      expect(
        () => api.login('a@b.com', 'wrong', 'user'),
        throwsA(isA<Exception>()),
      );
    });

    test('signup sends location id and role', () async {
      late Map<String, dynamic> capturedBody;
      final mockClient = MockClient((request) async {
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'token': 'new-token', 'userId': 11, 'role': 'farmer'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = ApiClient(baseUrl: 'http://localhost/api', httpClient: mockClient);
      await api.signup(
        'Test User',
        'test@example.com',
        'password123',
        'farmer',
        locationId: 99,
      );

      expect(capturedBody['locationId'], 99);
      expect(capturedBody['role'], 'farmer');
    });
  });
}
