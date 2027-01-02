import 'dart:async';

import 'package:buildify_flutter/services/device_presence_agent.dart';
import 'package:buildify_flutter/services/device_enrollment_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'starts once, stops on background, resumes and cancels pending timers',
    () async {
      var sends = 0;
      var cancellations = 0;
      final delays = <Duration>[];
      void Function()? next;
      final agent = DevicePresenceAgent(
        send: () async {
          sends++;
          return true;
        },
        jitter: () => 0,
        schedule: (delay, action) {
          delays.add(delay);
          next = action;
          return () {
            cancellations++;
          };
        },
      );
      agent.setActive(true);
      agent.setActive(true);
      await Future<void>.delayed(Duration.zero);
      expect(sends, 1);
      expect(delays.single, const Duration(seconds: 30));
      agent.setActive(false);
      next!();
      await Future<void>.delayed(Duration.zero);
      expect(sends, 1);
      expect(cancellations, 1);
      agent.setActive(true);
      await Future<void>.delayed(Duration.zero);
      expect(sends, 2);
      agent.dispose();
      next!();
      await Future<void>.delayed(Duration.zero);
      expect(sends, 2);
    },
  );

  test(
    'network backoff is bounded, jittered and recovers after success',
    () async {
      var fail = true;
      void Function()? next;
      final delays = <Duration>[];
      final agent = DevicePresenceAgent(
        send: () async {
          if (fail) throw StateError('offline');
          return true;
        },
        jitter: () => 0.5,
        schedule: (delay, action) {
          delays.add(delay);
          next = action;
          return () {};
        },
      );
      agent.setActive(true);
      await Future<void>.delayed(Duration.zero);
      expect(delays.last, const Duration(milliseconds: 62500));
      for (var i = 0; i < 5; i++) {
        next!();
        await Future<void>.delayed(Duration.zero);
      }
      expect(delays.last, const Duration(milliseconds: 122500));
      fail = false;
      next!();
      await Future<void>.delayed(Duration.zero);
      expect(delays.last, const Duration(milliseconds: 32500));
      agent.dispose();
    },
  );

  test(
    'no overlap, no work after dispose, revoked credentials stop retries',
    () async {
      final pending = Completer<bool>();
      var sends = 0;
      var schedules = 0;
      final agent = DevicePresenceAgent(
        send: () {
          sends++;
          return pending.future;
        },
        schedule: (_, _) {
          schedules++;
          return () {};
        },
      );
      agent.setActive(true);
      agent.retryAfterEnrollment();
      expect(sends, 1);
      agent.dispose();
      pending.complete(true);
      await Future<void>.delayed(Duration.zero);
      expect(schedules, 0);
      final rejected = DevicePresenceAgent(
        send:
            () async =>
                throw const DeviceEnrollmentFailure(
                  'Rejected',
                  statusCode: 401,
                ),
        schedule: (_, _) {
          schedules++;
          return () {};
        },
      );
      rejected.setActive(true);
      await Future<void>.delayed(Duration.zero);
      expect(schedules, 0);
      rejected.dispose();
    },
  );
}
