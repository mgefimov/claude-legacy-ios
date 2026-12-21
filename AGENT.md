# Development

- iOS app: `ClaudeLegacy/`.
- Submodules: `packages/legacy-transpiler/` and `packages/Polyfills/`.
- Initialize dependencies: `git submodule update --init --recursive`.
- Requires Xcode, Node.js and Yarn Classic (1.x).
- Build an unsigned IPA: `./scripts/build.sh` → `build/output/ClaudeLegacy.ipa`.
- Xcode builds the transpiler automatically via `scripts/build-transpiler.sh`.
  Edit TypeScript in `packages/legacy-transpiler/src/`, never generated JS.
- Library checks: `yarn --cwd packages/legacy-transpiler test` and
  `yarn --cwd packages/legacy-transpiler typecheck`.
- After changing transforms, bump the library version or clear `transpiled-v*`
  Cache Storage entries before testing on a device.
- Commit library changes in its submodule, then record the new submodule commit
  in the app repository. Commit and push only when requested.
