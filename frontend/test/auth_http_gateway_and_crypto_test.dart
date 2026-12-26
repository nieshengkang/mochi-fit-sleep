import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/mochi_auth_gateway.dart';
import 'package:mochi_fit_sleep/core/auth/mochi_sha256.dart';

void main() {
  test('Reject ambiguous endpoints before sending any credentials', () {
    for (final base in ['ftp://api.test', 'https://user:pw@api.test',
      'https://api.test?key=v', 'https://api.test/#part', 'https://api.test:99999',
      'missing-host', '']) {
      expect(MochiApiConfig(apiBaseUrl: base, policyVersion: 'test').isConfigured, isFalse);
    }
    expect(const MochiApiConfig(apiBaseUrl: 'https://api.test', policyVersion: 'test').isConfigured, isTrue);
  });

  test('An authenticated GET never follows a redirect', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final paths = <String>[];
    server.listen((request) async {
      paths.add(request.uri.path);
      request.response.statusCode = 302;
      request.response.headers.set(HttpHeaders.locationHeader, '/unexpected');
      await request.response.close();
    });
    final gateway = HttpMochiAuthGateway(config: MochiApiConfig(
      apiBaseUrl: 'http://127.0.0.1:${server.port}', policyVersion: 'test',
    ));
    addTearDown(gateway.close);
    await expectLater(gateway.getMe(sessionToken: 'test'), throwsA(isA<MochiApiError>()));
    expect(paths, hasLength(1));
  });

  test('MochiAuthCrypto.sha256Hex matches standard SHA-256 test vectors', () {
    expect(
      MochiAuthCrypto.sha256Hex(''),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    expect(
      MochiAuthCrypto.sha256Hex('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
    expect(
      MochiAuthCrypto.sha256Hex(
        'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
      ),
      '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    );
    final reqId = MochiAuthCrypto.generateRequestId('consent');
    expect(RegExp(r'^[A-Za-z0-9._:-]{16,64}$').hasMatch(reqId), isTrue);
  });

  test('HttpMochiAuthGateway fails closed when MOCHI_API_BASE_URL is empty', () async {
    final gateway = HttpMochiAuthGateway(
      config: const MochiApiConfig(
        apiBaseUrl: '',
        policyVersion: 'draft-v0.1-isolated',
      ),
    );
    addTearDown(gateway.close);

    await expectLater(
      () => gateway.loginPassword(username: 'mochi_user', password: 'Password123!'),
      throwsA(
        isA<MochiApiError>()
            .having((e) => e.statusCode, 'statusCode', 503)
            .having((e) => e.code, 'code', 'AUTH_CHANNEL_DISABLED'),
      ),
    );
  });

  test('HttpMochiAuthGateway speaks OpenAPI JSON, Bearer auth, and ErrorEnvelope over real HTTP', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    final recordedAuthHeaders = <String?>[];
    final recordedPaths = <String>[];

    server.listen((HttpRequest request) async {
      recordedPaths.add('${request.method} ${request.uri.path}');
      recordedAuthHeaders.add(request.headers.value(HttpHeaders.authorizationHeader));
      final bodyText = await utf8.decoder.bind(request).join();
      final bodyJson = bodyText.isNotEmpty ? jsonDecode(bodyText) as Map : const {};

      if (request.method == 'POST' && request.uri.path == '/api/v1/auth/password/register') {
        expect(bodyJson['acceptedPolicyVersion'], 'draft-v0.1-isolated');
        request.response.statusCode = 201;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'sessionId': 'ses_http_1',
          'sessionToken': 'tok_http_1',
          'expiresAtMs': 1900000000000,
          'accountId': 'acc_http_1',
          'accountStatus': 'active',
          'consent': {
            'saveEnabled': false,
            'consentVersion': 1,
            'policyVersion': 'draft-v0.1-isolated',
            'updatedAtMs': 1800000000000,
          },
          'wardrobe': {
            'equippedOutfit': 'moon_collar',
            'unlockedOutfits': [
              'moon_collar',
              'amber_headband',
              'moon_pillow',
              'cloud_cap',
              'aurora_phones',
            ],
            'trophy': {
              'unlocked': false,
              'rewardCode': 'star_trophy',
              'grantedAtMs': null,
              'sourceKind': null,
              'sourceRecordId': null,
            },
          },
          'isNewAccount': true,
        }));
      } else if (request.method == 'PUT' && request.uri.path == '/api/v1/me/consent') {
        expect(bodyJson['expectedConsentVersion'], 1);
        request.response.statusCode = 409;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'error': {
            'code': 'POLICY_VERSION_MISMATCH',
            'message': 'Policy updated',
            'retryable': false,
            'details': {'currentPolicyVersion': 'v1.2-prod'},
          },
        }));
      } else if (request.method == 'GET' &&
          request.uri.path == '/api/v1/account/deletion-requests/del_99') {
        request.response.statusCode = 200;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'deletionRequestId': 'del_99',
          'status': 'processing',
          'requestedAtMs': 1800000000000,
          'slaDeadlineAtMs': 1801800000000,
          'completedAtMs': null,
        }));
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });

    final gateway = HttpMochiAuthGateway(
      config: MochiApiConfig(
        apiBaseUrl: 'http://127.0.0.1:${server.port}',
        policyVersion: 'draft-v0.1-isolated',
      ),
    );
    addTearDown(gateway.close);

    final reg = await gateway.registerPassword(
      requestId: 'reg_http_test_0000001',
      username: 'mochi_http',
      password: 'Password123!',
      acceptedPolicyVersion: 'draft-v0.1-isolated',
    );
    expect(reg.accountId, 'acc_http_1');
    expect(reg.consent.saveEnabled, isFalse);
    expect(reg.isNewAccount, isTrue);

    await expectLater(
      () => gateway.updateConsent(
        sessionToken: reg.sessionToken,
        requestId: 'consent_http_test_001',
        saveEnabled: true,
        policyVersion: 'draft-v0.1-isolated',
        expectedConsentVersion: 1,
      ),
      throwsA(
        isA<MochiApiError>()
            .having((e) => e.code, 'code', 'POLICY_VERSION_MISMATCH')
            .having((e) => e.suggestedPolicyVersion, 'suggestedPolicyVersion', 'v1.2-prod'),
      ),
    );

    final delStatus = await gateway.getDeletionRequestStatus(
      deletionRequestId: 'del_99',
      statusToken: 'scoped_status_token_99',
    );
    expect(delStatus.status, 'processing');

    expect(recordedPaths, <String>[
      'POST /api/v1/auth/password/register',
      'PUT /api/v1/me/consent',
      'GET /api/v1/account/deletion-requests/del_99',
    ]);
    expect(recordedAuthHeaders, <String?>[
      null,
      'Bearer tok_http_1',
      'Bearer scoped_status_token_99',
    ]);
  });
}
