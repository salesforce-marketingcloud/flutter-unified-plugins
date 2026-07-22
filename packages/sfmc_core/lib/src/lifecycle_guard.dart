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

import 'dart:async';

import 'package:flutter/widgets.dart';

/// A handle returned by [registerDetachGuard] that allows explicit
/// cancellation of the lifecycle observer before the app detaches.
///
/// Calling [cancel] multiple times is safe and idempotent.
///
/// @nodoc
/// Public only so it can cross package boundaries (consumed by the SFMC
/// modules; sfmc_core is the shared contract per ADR-0001). It is an internal
/// lifecycle mechanism, not an app-facing API, so it is excluded from the
/// generated Dart Doc.
class SfmcDetachHandle {
  SfmcDetachHandle._(this._cancel);
  final void Function() _cancel;

  /// Cancels the detach guard, removing the observer and preventing the
  /// callback from firing. Safe to call multiple times.
  void cancel() => _cancel();
}

/// Registers a [WidgetsBindingObserver] that invokes [onDetach] when the app
/// reaches [AppLifecycleState.detached], then automatically removes itself.
///
/// Returns an [SfmcDetachHandle] that the module stores in place of its old
/// observer field. The handle enables explicit cancellation and acts as the
/// register-once sentinel (non-null == registered).
///
/// **Usage pattern:**
/// ```dart
/// class MyModule {
///   static SfmcDetachHandle? _detachHandle;
///
///   static void _ensureLifecycleObserver() {
///     _detachHandle ??= registerDetachGuard(_disposeLifecycle);
///   }
///
///   static Future<void> _disposeLifecycle() async {
///     // ... module-specific teardown
///     _detachHandle = null;  // allow re-registration on re-attach
///   }
/// }
/// ```
///
/// **Add-to-app re-attach:** After detach, setting the handle to null and
/// calling [registerDetachGuard] again works correctly for Flutter engine
/// re-attach scenarios.
///
/// **Async teardown:** The [onDetach] callback may be async. The callback is
/// fire-and-forget; if the engine is shutting down, the Future may not
/// complete. This is expected behavior for lifecycle teardown.
///
/// @nodoc
/// Public only so it can cross package boundaries (consumed by the SFMC
/// modules; sfmc_core is the shared contract per ADR-0001). It is an internal
/// lifecycle mechanism, not an app-facing API, so it is excluded from the
/// generated Dart Doc.
SfmcDetachHandle registerDetachGuard(Future<void> Function() onDetach) {
  // Use the host's existing WidgetsBinding rather than forcing
  // WidgetsFlutterBinding.ensureInitialized(): these guards are only registered
  // lazily once the app is already running (via the modules' stream/listener
  // getters), so a binding is guaranteed to exist. This matches the original
  // module observers and avoids installing the standard binding inside an
  // add-to-app host that intentionally supplies its own WidgetsBinding.
  late final _SfmcDetachObserver obs;
  var live = true;

  void cancel() {
    if (!live) return;
    live = false;
    WidgetsBinding.instance.removeObserver(obs);
  }

  obs = _SfmcDetachObserver(onDetach: () {
    // Self-remove synchronously before invoking teardown to prevent
    // double-fire if the platform re-emits AppLifecycleState.detached
    cancel();
    // Fire-and-forget: async teardown may not complete if engine is shutting
    // down. unawaited() makes the intentional discard explicit for the linter.
    unawaited(onDetach());
  });

  WidgetsBinding.instance.addObserver(obs);
  return SfmcDetachHandle._(cancel);
}

/// Private observer that fires the detach callback once and only once.
class _SfmcDetachObserver with WidgetsBindingObserver {
  _SfmcDetachObserver({required this.onDetach});

  final void Function() onDetach;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      onDetach();
    }
  }
}
