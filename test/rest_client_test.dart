import 'dart:typed_data';

import 'package:delve/api/api_error.dart';
import 'package:delve/api/models/models.dart';
import 'package:delve/api/protocol.dart';
import 'package:delve/api/rest_client.dart';
import 'package:delve/voice/wav.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';
import 'support/ws_fixtures.dart';

void main() {
  late FakeServer server;
  setUp(() => server = FakeServer());

  DelveApi api({String? token, void Function()? onUnauthorized}) => DelveApi(
    server: testServer,
    token: token,
    adapter: server,
    onUnauthorized: onUnauthorized,
  );

  test('meta needs no token and parses', () async {
    final meta = await api().meta();
    expect((meta.apiRevision, meta.serverVersion), (22, '0.1.0'));
    expect(server.requests.single.headers['Authorization'], isNull);
    expect(server.requests.single.uri.toString(), '$testServer/api/v1/meta');
  });

  test('authenticated calls send the bearer token', () async {
    final status = await api(token: 'dlv_x').status();
    expect(status.thinkingRoute!.ok, isTrue);
    expect(server.requests.single.headers['Authorization'], 'Bearer dlv_x');
  });

  test('register sends code, name and version; returns the token', () async {
    server.on(
      'POST',
      '/api/v1/devices/register',
      (r) => FakeReply(201, {
        'device_id': 'd1',
        'name': (r.data as Map<String, Object?>)['name'],
        'token': 'dlv_new',
      }),
    );
    final dev = await api().register(
      '4821-0937',
      name: 'pixel',
      appVersion: '0.1.0',
    );
    expect((dev.deviceId, dev.name, dev.token), ('d1', 'pixel', 'dlv_new'));
    expect(server.requests.single.data, {
      'code': '4821-0937',
      'name': 'pixel',
      'app_version': '0.1.0',
    });
  });

  test('backend error codes are kept', () async {
    server.json(
      'POST',
      '/api/v1/devices/register',
      FakeServer.detail('invalid_code', 'unknown, used or expired code'),
      status: 400,
    );
    await expectLater(
      api().register('0000-0000'),
      throwsA(
        isA<ApiRequestError>()
            .having((e) => e.status, 'status', 400)
            .having((e) => e.code, 'code', 'invalid_code'),
      ),
    );
  });

  test('429 carries Retry-After', () async {
    server.on(
      'POST',
      '/api/v1/devices/register',
      (_) => FakeReply(429, FakeServer.detail('too_many_attempts'), {
        'retry-after': '42',
      }),
    );
    await expectLater(
      api().register('0000-0000'),
      throwsA(
        isA<ApiRateLimited>().having(
          (e) => e.retryAfter,
          'retryAfter',
          const Duration(seconds: 42),
        ),
      ),
    );
  });

  test('401 on an authenticated call reports it', () async {
    var told = 0;
    server.json(
      'GET',
      '/api/v1/status',
      FakeServer.detail('unauthorized'),
      status: 401,
    );
    await expectLater(
      api(token: 'dlv_old', onUnauthorized: () => told++).status(),
      throwsA(isA<ApiUnauthorized>()),
    );
    expect(told, 1);
  });

  test('no answer is "unreachable"', () async {
    server.unreachable = true;
    await expectLater(
      api().meta(),
      throwsA(
        isA<ApiUnreachable>().having(
          (e) => e.host,
          'host',
          'archlinux.example.ts.net',
        ),
      ),
    );
  });

  test('a body that is not the contract is a bad response', () async {
    server.json('GET', '/api/v1/meta', {'hello': 'world'});
    await expectLater(api().meta(), throwsA(isA<ApiBadResponse>()));
    server.json('GET', '/api/v1/meta', [1, 2, 3]);
    await expectLater(api().meta(), throwsA(isA<ApiBadResponse>()));
  });

  test('speech to text: the WAV as the raw body, the text back; the '
      "recognizer's failures by their codes", () async {
    final wav = wavOf(Uint8List(3200));
    server.json('POST', '/api/v1/stt', {
      'text': 'Nézd meg a vízállást.',
      'seconds': 0.1,
      'ms': 40,
    });
    final r = await api(token: 'dlv_x').transcribe(wav);
    expect((r.text, r.seconds, r.ms), ('Nézd meg a vízállást.', 0.1, 40));
    final req = server.requests.single;
    expect(req.uri.path, '/api/v1/stt');
    expect(req.contentType, startsWith('audio/wav'));
    expect(req.data, same(wav));
    expect(req.headers['Authorization'], 'Bearer dlv_x');

    server.json(
      'POST',
      '/api/v1/stt',
      FakeServer.detail('stt_unavailable'),
      status: 503,
    );
    await expectLater(
      api(token: 'dlv_x').transcribe(wav),
      throwsA(
        isA<ApiRequestError>()
            .having((e) => e.status, 'status', 503)
            .having((e) => e.code, 'code', 'stt_unavailable'),
      ),
    );
  });

  test('speech (V3c): speak=1 wakes the voice with the recording; an answer '
      'cut into segments; one segment as WAV bytes; the voice\'s failures by '
      'their codes', () async {
    final wav = wavOf(Uint8List(3200));
    server.json('POST', '/api/v1/stt', {
      'text': 'Mennyi?',
      'seconds': 0.1,
      'ms': 40,
    });
    await api(token: 'dlv_x').transcribe(wav, speak: true);
    expect(server.requests.last.uri.queryParameters, {'speak': '1'});
    await api(token: 'dlv_x').transcribe(wav);
    expect(server.requests.last.uri.queryParameters, isEmpty);

    server.json('POST', '/api/v1/tts/prepare', {
      'segments': ['Első.', ' ', 'Második.'],
      'cut': true,
    });
    final plan = await api(token: 'dlv_x').ttsPrepare('**Első.** Második.');
    expect(plan.segments, ['Első.', 'Második.']);
    expect(plan.cut, isTrue);
    expect(server.requests.last.data, {'text': '**Első.** Második.'});

    final voice = wavOf(Uint8List(4800), rate: 24000);
    server.on('POST', '/api/v1/tts', (_) => FakeReply(200, voice));
    final bytes = await api(token: 'dlv_x').tts('Első.');
    expect(bytes, voice);
    expect(readWav(bytes)!.rate, 24000);
    expect(server.requests.last.data, {'text': 'Első.'});
    expect(server.requests.last.headers['Authorization'], 'Bearer dlv_x');

    server.json(
      'POST',
      '/api/v1/tts',
      FakeServer.detail('tts_busy'),
      status: 503,
    );
    await expectLater(
      api(token: 'dlv_x').tts('Első.'),
      throwsA(
        isA<ApiRequestError>()
            .having((e) => e.status, 'status', 503)
            .having((e) => e.code, 'code', 'tts_busy'),
      ),
    );
  });

  test('unpair is a DELETE with the token and accepts 204', () async {
    await api(token: 'dlv_x').unpair();
    expect(server.calls, ['DELETE /api/v1/devices/me']);
    expect(server.requests.single.headers['Authorization'], 'Bearer dlv_x');
  });

  group('A3 endpoints', () {
    test('conversations: page, cursor and archived as query', () async {
      server.json('GET', '/api/v1/conversations', {
        'data': [sample('conversation')],
        'next_cursor': 'abc',
      });
      final page = await api(
        token: 't',
      ).conversations(limit: 20, cursor: 'xyz');
      expect(page.conversations.single.id, sample('conversation')['id']);
      expect(page.nextCursor, 'abc');
      expect(server.requests.single.uri.queryParameters, {
        'limit': '20',
        'cursor': 'xyz',
        'archived': 'false',
      });
    });

    test('messages carry their tool steps', () async {
      server.json('GET', '/api/v1/conversations/c_1/messages', {
        'data': [
          sample('message', {'id': 1, 'role': 'user'}),
          {
            ...sample('message', {'id': 2, 'role': 'assistant'}),
            'tool_steps': [sample('tool_step')],
          },
        ],
        'has_more': true,
      });
      final page = await api(token: 't').messages('c_1', before: 9);
      expect(page.hasMore, isTrue);
      expect(page.messages.map((m) => m.toolSteps.length), [0, 1]);
      expect(server.requests.single.uri.queryParameters, {
        'before': '9',
        'limit': '100',
      });
    });

    test('open runs, usage, approvals', () async {
      server.json('GET', '/api/v1/runs/open', {
        'data': [sample('open_run')],
      });
      server.json('GET', '/api/v1/conversations/c_1/usage', {
        'conversation_id': 'c_1',
        'totals': sample('conversation')['totals'],
        'context': sample('conversation')['context'],
        'runs': [sample('run')],
        'last_model': 'Qwen3.8-27B · IQ4_XS',
      });
      server.json('GET', '/api/v1/approvals', {
        'data': [sample('approval')],
      });
      final a = api(token: 't');
      expect(
        (await a.openRuns()).single.position,
        sample('open_run')['position'],
      );
      final usage = await a.usage('c_1');
      expect(usage.runs, hasLength(1));
      expect(
        (usage.lastModel, usage.runs.single.model),
        ('Qwen3.8-27B · IQ4_XS', 'Qwen3.8-27B · IQ4_XS'),
      );

      // M: a switch names the preset, forces only when asked; a dismiss
      server.json('POST', '/api/v1/system/llama', sample('system'));
      await a.switchModel('qwen38-27b-q6k');
      expect(server.requests.last.data, {
        'action': 'switch',
        'model': 'qwen38-27b-q6k',
      });
      await a.switchModel('qwen38-27b-q6k', force: true);
      expect(server.requests.last.data, {
        'action': 'switch',
        'model': 'qwen38-27b-q6k',
        'force': true,
      });
      final view = await a.dismissSwitch();
      expect(server.requests.last.data, {'action': 'dismiss'});
      expect(view.llama.models, hasLength(6));
      expect(
        (await a.approvals()).single.requestId,
        sample('approval')['request_id'],
      );
      expect(
        server.requests.last.uri.queryParameters['status'],
        'pending,expired_in_hermes',
      );
    });

    test('answer and patch send exactly the fields asked for', () async {
      server.on(
        'POST',
        '/api/v1/approvals/apr_1',
        (_) => FakeReply(200, sample('approval', {'status': 'approved_once'})),
      );
      server.on(
        'PATCH',
        '/api/v1/conversations/c_1',
        (_) => FakeReply(200, sample('conversation', {'thinking': true})),
      );
      final a = api(token: 't');
      expect(
        (await a.answerApproval('apr_1', ApprovalChoice.once)).status,
        'approved_once',
      );
      expect(server.requests.last.data, {'choice': 'once'});
      expect(
        (await a.patchConversation('c_1', thinking: true)).thinking,
        isTrue,
      );
      expect(server.requests.last.data, {'thinking': true});
    });

    test('a 409 keeps the backend code', () async {
      server.json(
        'POST',
        '/api/v1/approvals/apr_1',
        FakeServer.detail('approval_already_decided'),
        status: 409,
      );
      await expectLater(
        api(token: 't').answerApproval('apr_1', ApprovalChoice.deny),
        throwsA(
          isA<ApiRequestError>().having(
            (e) => e.code,
            'code',
            'approval_already_decided',
          ),
        ),
      );
    });
  });

  group('projects and handoffs', () {
    const pid = '0193c0a0-1111-7a00-8000-000000000001';
    const hid = '0193c0a3-4444-7a00-8000-000000000001';

    test('the list, a new project, a change, the end', () async {
      final a = api(token: 't');
      server.json('GET', '/api/v1/projects', FakeServer.sample('projects'));
      final list = await a.projects();
      expect(list.projects.single.name, 'Delve');
      expect(server.requests.last.uri.queryParameters, isEmpty);
      await a.projects(archived: true);
      expect(server.requests.last.uri.queryParameters, {'archived': 'true'});

      server.json(
        'POST',
        '/api/v1/projects',
        FakeServer.sample('project'),
        status: 201,
      );
      final made = await a.createProject(
        const ProjectIn(id: pid, name: 'Delve', localOnly: true),
      );
      expect(made.id, pid);
      expect(server.requests.last.data, {
        'id': pid,
        'name': 'Delve',
        'local_only': true,
      });

      server.json(
        'PATCH',
        '/api/v1/projects/$pid',
        FakeServer.sample('project'),
      );
      await a.patchProject(
        pid,
        const ProjectIn(archived: true, clear: {'notes_folder_id'}),
      );
      expect(server.requests.last.data, {
        'archived': true,
        'notes_folder_id': null,
      });

      server.json(
        'DELETE',
        '/api/v1/projects/$pid',
        FakeServer.sample('project_deleted'),
      );
      expect((await a.deleteProject(pid)).chats, 12);
    });

    test('a project with its memory and files; a chat moves', () async {
      final a = api(token: 't');
      server.json(
        'GET',
        '/api/v1/projects/$pid',
        FakeServer.sample('project_detail'),
      );
      final detail = await a.project(pid);
      expect((detail.memory.length, detail.files.length), (4, 3));

      server.json('GET', '/api/v1/projects/$pid/memory', {
        'data': [FakeServer.sample('project_memory')],
      });
      final entries = await a.projectMemory(
        pid,
        states: {MemoryState.proposed, MemoryState.accepted},
      );
      expect(entries.single.no, 12);
      expect(server.requests.last.uri.queryParameters, {
        'state': 'proposed,accepted',
      });

      server.json(
        'PATCH',
        '/api/v1/projects/$pid/memory/m1',
        FakeServer.sample('project_memory'),
      );
      await a.patchProjectMemory(
        pid,
        'm1',
        const ProjectMemoryPatch(state: MemoryState.accepted),
      );
      expect(server.requests.last.data, {'state': 'accepted'});

      server.json(
        'PATCH',
        '/api/v1/conversations/c_1',
        FakeServer.sample('conversation'),
      );
      await a.moveConversation('c_1', projectId: pid);
      expect(server.requests.last.data, {'project_id': pid});
      await a.moveConversation('c_1', projectId: null);
      expect(server.requests.last.data, {'project_id': null});
    });

    test('a handoff: the plan, the request, the text', () async {
      final a = api(token: 't');
      server.json(
        'GET',
        '/api/v1/conversations/c_1/handoff/plan',
        FakeServer.sample('handoff_plan'),
      );
      final plan = await a.handoffPlan('c_1', depth: HandoffDepth.thorough);
      expect(plan.suggest, 'flashnext-strata-128k');
      expect(server.requests.last.uri.queryParameters, {'depth': 'thorough'});

      server.json(
        'POST',
        '/api/v1/conversations/c_1/handoff',
        FakeServer.sample('handoff_running'),
        status: 202,
      );
      final asked = await a.requestHandoff('c_1');
      expect(asked.status, HandoffStatus.running);
      expect(server.requests.last.data, isEmpty);
      await a.requestHandoff(
        'c_1',
        const HandoffIn(mode: HandoffMode.fresh, memory: false),
      );
      expect(server.requests.last.data, {'mode': 'new', 'memory': false});

      server.json(
        'GET',
        '/api/v1/handoffs/$hid',
        FakeServer.sample('handoff_detail'),
      );
      expect((await a.handoff(hid)).text, startsWith('## 1. Cél'));
      server.json('GET', '/api/v1/handoffs', FakeServer.sample('handoffs'));
      final list = await a.handoffs(conversationId: 'c_1', limit: 5);
      expect(list.handoffs.length, 2);
      expect(server.requests.last.uri.queryParameters, {
        'conversation_id': 'c_1',
        'limit': '5',
      });
    });
  });
}
