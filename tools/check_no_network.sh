#!/bin/sh
# Fails if any networking, web view or analytics API appears in the app or core sources.
# The app must never send your tasks anywhere. This is a guard against accidents: review every change too.
set -e
cd "$(dirname "$0")/.."
PATTERN='https?://|URL\(string|NSURLConnection|CloudKit|CKContainer|UIPasteboard|NSUserActivity|CoreSpotlight|os_log|Logger\(|print\(|NSLog|URLSession|URLRequest|NWConnection|NWPathMonitor|CFStream|import Network|WKWebView|WebKit|SFSafariViewController|openURL|Link\(destination|UIApplication\.shared\.open|Firebase|Crashlytics|Sentry|Analytics|Mixpanel|Amplitude'
if grep -rnE "$PATTERN" App/Sources Packages/LockInCore/Sources; then
  echo "Network or analytics API found – not allowed in this app." >&2
  exit 1
fi
echo "No network or analytics APIs found."
