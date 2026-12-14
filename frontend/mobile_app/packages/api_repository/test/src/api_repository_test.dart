import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  test('uses the configured gateway or localhost on desktop and web', () {
    const configured = String.fromEnvironment('API_BASE_URL');
    expect(
      GoApiClient().baseUrl,
      configured.isEmpty ? 'http://localhost:8000/api/v1' : configured,
    );
  });

  GoApiClient respondingWith(Object? data) => GoApiClient(
    client: MockClient(
      (_) async => http.Response(jsonEncode({'data': data}), 200),
    ),
  );

  group('getProfile', () {
    test(
      'accepts the Identity profile envelope and preserves counts',
      () async {
        final client = respondingWith({
          'profile': {'id': 'owner'},
          'followers_count': 4,
        });
        final result = await client.getProfile('me');
        expect(result['followers_count'], 4);
        expect(client.currentUserId, 'owner');
      },
    );

    test('supports flat responses without switching the viewer', () async {
      final client = respondingWith({'id': 'other'})..currentUserId = 'owner';
      expect((await client.getProfile('other'))['id'], 'other');
      expect(client.currentUserId, 'owner');
      await client.getProfile('me');
      expect(client.currentUserId, 'other');
    });

    test('rejects invalid profile shapes without changing session', () async {
      for (final data in [
        null,
        <int>[],
        {'profile': 'wrong'},
      ]) {
        final client = respondingWith(data)..currentUserId = 'owner';
        await expectLater(
          client.getProfile('me'),
          throwsA(isA<ApiException>()),
        );
        expect(client.currentUserId, 'owner');
      }
    });
  });

  group('createComment', () {
    for (final parent in [null, '', 'parent']) {
      test('maps a comment with parent "$parent"', () async {
        final client = GoApiClient(
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(request.url.path, '/api/v1/posts/post/comments');
            expect(jsonDecode(request.body), {
              'content': 'test',
              if (parent != null && parent.isNotEmpty)
                'replied_to_comment_id': parent,
            });
            return http.Response('{"data":{"id":"created"}}', 200);
          }),
        );
        final comment = await client.createComment(
          postId: 'post',
          content: 'test',
          repliedToCommentId: parent,
        );
        expect(comment['id'], 'created');
      });
    }

    test('rejects a non-object instead of reporting success', () async {
      await expectLater(
        respondingWith(<int>[]).createComment(postId: 'post', content: 'test'),
        throwsA(isA<ApiException>()),
      );
    });

    test('preserves moderation errors', () async {
      final client = GoApiClient(
        client: MockClient(
          (_) async => http.Response(
            '{"code":50002,"message":"blocked"}',
            400,
          ),
        ),
      );
      await expectLater(
        client.createComment(postId: 'post', content: 'test'),
        throwsA(isA<AIModerationException>()),
      );
    });
  });
}
