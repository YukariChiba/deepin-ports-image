# deepin-ports image creation tool

For supported devices, check `./devices/`.

Non-free `injectbin` submodule is needed for some boards

## Usage

```
./build.sh {device}
COMPRESS=1 ./build.sh {device}
CACHE_ONLY=1 ./build.sh {device}
```

- `RESULTS_DIR`: output directory, defaults to `./results`.
- `CACHE_DIR`: base rootfs cache directory, defaults to `./cache`.
- `CACHE_ONLY=1`: only build or refresh the base rootfs cache, then exit. If the cache already exists, installed packages are upgraded and the cache archive is replaced.
- `COMPRESS=1`: also create a `.tar.xz` archive in `RESULTS_DIR`.

Checksum generation is done by `build.sh`; artifact transfer is handled by the workflow.

## Dependency

- mmdebstrap
- systemd-container
- systemd-binfmt
- qemu-user-static
- e2fsprogs
- dosfstools
- mtools
- zstd
- rhash
- genimage (optional, for full disk images)

## Docs

See `./docs/`.
