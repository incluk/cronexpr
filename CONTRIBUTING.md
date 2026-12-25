# Contributing to `incluk/cronexpr`

Thank you for your interest in contributing to `incluk/cronexpr`!

## Development Workflow

1. **Install MoonBit**: Follow [moonbitlang.com/download](https://www.moonbitlang.com/download).
2. **Format & Check**:
   ```bash
   moon info
   moon fmt
   moon check --deny-warn
   ```
3. **Run All Tests** (Debug & Release):
   ```bash
   moon test
   moon test --release
   ```
4. **Verify Multi-Target Builds**:
   ```bash
   moon build --target wasm-gc
   moon build --target js
   moon run cmd/main
   ```

## Coding Guidelines

- Keep the library **zero external dependencies** (MoonBit standard library only).
- Organize code in `///|` block style and keep each module focused on a single responsibility.
- Add blackbox (`*_test.mbt`) or whitebox (`*_wbtest.mbt`) tests for every new feature or bug fix.
- Run `moon info && moon fmt` before committing so `.mbti` interface files and formatting stay clean.
- Use clear, conventional commit messages (e.g. `feat(parser): ...`, `fix(calendar): ...`, `test(...): ...`).
