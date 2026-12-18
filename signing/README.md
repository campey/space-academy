# Debug signing key

`debug.keystore` signs the debug APKs (store and key password `android`, alias
`androiddebugkey`, the standard Android debug values). It is not a secret: it is
committed so every build, local or CI, has the same signature, and a new APK
installs over an older one. A Play Store release would use a separate release
key kept in repository secrets, never committed.
