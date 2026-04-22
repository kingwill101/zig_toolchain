# `cjson_probe_example`

This example shows a package-owned Zig wrapper over a vendored third-party C
library.

- The vendored source lives under `zig/vendor/cjson/`
- The checked-in upstream release is `cJSON v1.7.19` under the MIT license
- Zig consumes the upstream header with `@cImport`
- The exported ABI stays package-owned and generator-friendly

Useful commands:

```sh
dart run build_runner build --delete-conflicting-outputs
dart test
zig build test
```
