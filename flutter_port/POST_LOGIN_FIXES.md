# Post-Login Fixes for Flutter (`lib/`)

Apply these 6 targeted fixes to your Flutter controllers/services so authenticated flows match the audited web behavior.

---

## 1. Sync Session Expiry with UI (`lib/services/api_client.dart`)

Add a session-expired callback on `ApiClient` and invoke it whenever `clearExpiredToken()` wipes an active session after a failed token refresh or `401`:

```dart
VoidCallback? _onSessionExpired;

void setSessionExpiredHandler(VoidCallback? handler) {
  _onSessionExpired = handler;
}

void _clearExpiredToken() {
  final hadSession =
      (_authToken != null && _authToken!.isNotEmpty) ||
      AuthStorage.accessToken != null ||
      AuthStorage.user != null;
  _authToken = null;
  AuthStorage.clearTokens();
  if (hadSession) {
    _onSessionExpired?.call();
  }
}
```

In `AppController.onInit()`, wire the handler:

```dart
apiClient.setSessionExpiredHandler(() {
  logout();
  Get.snackbar('', 'session_expired'.tr);
});
```

---

## 2. Prevent Orphaned Half-Logged-In State on Boot & OTP (`lib/controllers/app_controller.dart` + `lib/widgets/auth_dialog.dart`)

### On boot (`AppController.onInit`):
Clear stored user metadata if neither `accessToken` nor `refreshToken` exists:

```dart
final storedUser = AuthStorage.user;
final hasToken =
    (AuthStorage.accessToken?.isNotEmpty ?? false) ||
    (AuthStorage.refreshToken?.isNotEmpty ?? false);
if (storedUser != null && !hasToken) {
  AuthStorage.clear();
  user.value = null;
}
```

### On OTP verification (`verifyEmailOtp`):
Never fabricate a signed-in user without a real access token. Return `signedIn: true` only after `loginWithEmail(email, password)` succeeds; otherwise return `signedIn: false` and switch `AuthDialog` to Sign In mode with `'email_verified_please_sign_in'.tr`.

---

## 3. Auto-Clear `activeTopicId` Outside Chat Routes & Redirect on Logout (`lib/controllers/app_controller.dart`)

- Whenever the active route changes outside `/search` and `/topics/*`, reset `activeTopicId.value = null` so stale topic IDs never hijack fresh searches from Home or Agent.
- Inside `logout()`, if the user is currently viewing `/topics/...`, navigate back to `/` (`context.go('/')` or `Get.offAllNamed('/')`) after clearing tokens and topics.

---

## 4. Fix `/search?q=...&topicId=...` vs `/topics/:id/entries` (`lib/controllers/results_controller.dart`)

- On `/search`, only fetch `TopicRepository.entries(initialTopicId)` when `q.trim().isEmpty`. Whenever `q` is non-empty, always execute `NewsRepository.search(q, topicId: effectiveTopicId)` so fresh searches are never shadowed by older topic entries.
- When appending a follow-up search or retrying a failed turn inside `/topics/:topicId/entries`, call `topicsController.loadTopics()` after success so the sidebar topic order/counts stay fresh.
- If the user signs in while already viewing `/topics/:topicId/entries`, automatically re-run `loadInitial()`.

---

## 5. Sidebar Topic Race Guard, Retry Action, and Active Topic Deletion (`lib/controllers/topics_controller.dart` + `lib/features/shell/sidebar.dart`)

- Add an incrementing `_requestSeq` integer in `loadTopics()` and discard stale responses (`if (seq != _requestSeq) return;`). Increment `_requestSeq` inside `logout()`.
- In `sidebar.dart`, show a **Retry** button beside `topicsError` when the `Recent` list fails to load.
- In `confirmDelete()`, if the deleted topic matches `activeTopicId` or the current `/topics/:id/entries` route, clear `activeTopicId` and navigate to `/`.

---

## 6. Surface Backend Error Details (`lib/data/repositories/*.dart`)

When parsing non-2xx responses (including `deleteTopic`, `topics`, `entries`, and `search`), prefer `body['detail']` or `body['message']` before falling back to generic HTTP status text.
