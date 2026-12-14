4. Device Credential Manager Integration on Flutter Web

On mobile PWAs (iOS Safari 16+ & Android Chrome), native OS Keychain / Google Password Manager integration works via the Web Credential Management API (navigator.credentials.create / navigator.credentials.get) using PasswordCredential or Passkeys (WebAuthn), paired with flutter_secure_storage (which uses WebCrypto AES-GCM + IndexedDB on web) for storing the active X-User-Token.

    How it behaves on iOS & Android PWAs:

        When a user enters their username and passcode, the browser triggers the native OS "Save Password / Passkey to Keychain / Google Password Manager" prompt.

        On subsequent visits or after switching users, tapping the username field invokes Face ID / Touch ID / Android Biometrics to auto-fill credentials directly from the device credential manager.

        The active session api_token is encrypted via WebCrypto (flutter_secure_storage) so tokens never sit in plaintext localStorage.