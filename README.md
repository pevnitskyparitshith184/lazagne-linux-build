# lazagne-linux-build

Prebuilt, **fully offline** [LaZagne](https://github.com/AlessandroZ/LaZagne) CLI binaries for Linux **x86_64 (amd64)** and **aarch64 (arm64)**.

Upstream source is pinned in [`UPSTREAM.md`](UPSTREAM.md) (git submodule at commit `858ff6f95f5176ae3c3c50a3ffc86723bf500a99`). Python dependencies from upstream `requirements.txt` (Linux lines) are bundled into the binary with **PyInstaller one-file** — **no `pip` or network access** is required on the target host.

## Legal / authorized use only

LaZagne is a **security research** tool that recovers credentials stored on a system. **Use only on systems you own or where you have explicit written authorization.** Unauthorized access to computer systems is illegal. The maintainers of this build repo are not responsible for misuse.

## Downloads

Releases: [github.com/pevnitskyparitshith184/lazagne-linux-build/releases](https://github.com/pevnitskyparitshith184/lazagne-linux-build/releases)

Each release includes:

- `lazagne-linux-amd64.tar.gz` — x86_64 binary and metadata  
- `lazagne-linux-arm64.tar.gz` — ARM64 binary and metadata  
- `BUILD.md` — bundled dependency versions, upstream commit, and UPX size metadata  
- `checksums.txt` — SHA-256 of release files  

Verify before use:

```bash
sha256sum -c checksums.txt
```

## Offline usage on Linux

1. Copy the tarball for your architecture to the air-gapped host (USB, etc.).
2. Extract and run:

```bash
tar -xzf lazagne-linux-amd64.tar.gz   # or lazagne-linux-arm64.tar.gz
chmod +x laZagne
./laZagne -h
./laZagne --version
```

### CLI invocations (same as upstream LaZagne on Linux)

The executable name is **`laZagne`** (upstream spelling). Examples:

| Action | Command |
| --- | --- |
| Help | `./laZagne -h` |
| Version | `./laZagne --version` |
| Run all modules | `./laZagne all` |
| One category (e.g. browsers) | `./laZagne browsers` |
| One browser | `./laZagne browsers -firefox` |
| Save results (text) | `./laZagne all -oN` |
| Save JSON | `./laZagne all -oJ -output /path/to/dir` |
| Verbose | `./laZagne all -vv` |
| Quiet + all formats | `./laZagne all -quiet -oA` |

WiFi and some system modules may require **root** (`sudo ./laZagne wifi`, etc.), as in upstream documentation.

No Python installation is required on the target machine.

## Build from source (connectivity required)

```bash
git clone --recursive https://github.com/pevnitskyparitshith184/lazagne-linux-build.git
cd lazagne-linux-build
bash scripts/build.sh
# Binary: dist/<arch>/laZagne
```

CI installs **UPX** (`upx-ucl`) and runs `upx --best` (fallback `--lzma`) on the PyInstaller ELF before packaging. Packed binaries are smaller; some AV/sandbox tools may flag UPX — use only on authorized systems. See generated `BUILD.md` for before/after sizes per build.

## CI

GitHub Actions (`.github/workflows/build.yml`) builds on `ubuntu-24.04` and `ubuntu-24.04-arm`, runs `./laZagne -h` as a smoke test, and publishes assets when a `v*` tag is pushed.