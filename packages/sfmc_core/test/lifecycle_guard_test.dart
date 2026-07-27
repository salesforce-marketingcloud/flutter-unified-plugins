// Copyright 2026 Salesforce, Inc
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice,
// this list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice,
// this list of conditions and the following disclaimer in the documentation
// and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its contributors
// may be used to endorse or promote products derived from this software without
// specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
// ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
// LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
// CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
// SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
// INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
// CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
// ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
// POSSIBILITY OF SUCH DAMAGE.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sfmc_core/sfmc_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'fires onDetach exactly once when the app reaches AppLifecycleState.detached',
      () async {
    var callCount = 0;
    registerDetachGuard(() async {
      callCount++;
    });

    // Simulate the app detaching from the engine.
    TestWidgetsFlutterBinding.instance
        .handleAppLifecycleStateChanged(AppLifecycleState.detached);
    await Future<void>.delayed(Duration.zero);

    expect(callCount, 1);

    // A repeated detach notification (native re-emitting the same state)
    // must not fire the callback again, since the observer self-removes.
    TestWidgetsFlutterBinding.instance
        .handleAppLifecycleStateChanged(AppLifecycleState.detached);
    await Future<void>.delayed(Duration.zero);

    expect(callCount, 1);
  });

  test('does not fire onDetach for non-detached lifecycle states', () async {
    var callCount = 0;
    final handle = registerDetachGuard(() async {
      callCount++;
    });
    addTearDown(handle.cancel);

    for (final state in [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
    ]) {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(state);
    }
    await Future<void>.delayed(Duration.zero);

    expect(callCount, 0);
  });

  test('cancel() removes the observer so a later detach does not fire onDetach',
      () async {
    var callCount = 0;
    final handle = registerDetachGuard(() async {
      callCount++;
    });

    handle.cancel();
    TestWidgetsFlutterBinding.instance
        .handleAppLifecycleStateChanged(AppLifecycleState.detached);
    await Future<void>.delayed(Duration.zero);

    expect(callCount, 0);
  });

  test('cancel() is idempotent', () async {
    final handle = registerDetachGuard(() async {});

    expect(handle.cancel, returnsNormally);
    expect(handle.cancel, returnsNormally);
  });
}
