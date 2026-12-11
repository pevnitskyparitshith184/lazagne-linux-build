# Docker-based legacy glibc builds (amd64)

Modern CI hosts (Ubuntu 24.04) link PyInstaller bootloaders against **GLIBC_2.14+** (often **GLIBC_2.34+**), which fails on older enterprise Linux with messages such as:

```text
/lib64/libc.so.6: version 'GLIBC_2.14' not found
```

The **legacy** artifact is built inside **`quay.io/pypa/manylinux2014_x86_64`** (CentOS 7 / glibc 2.17 toolchain). That is the oldest image where `/opt/python` ships **shared libpython** and current PyInstaller still runs reliably.

| Build | Typical legacy max `GLIBC_*` | Host guidance |
| --- | --- | --- |
| `ubuntu-24.04` (default amd64 tarball) | GLIBC_2.34+ | Recent distros |
| `manylinux2014` (`*-legacy-glibc*`) | ~GLIBC_2.17 (see `BUILD-legacy-amd64.md`) | Older RHEL/CentOS 7–era x86_64 |

**Pre-GLIBC_2.14 hosts** (true RHEL 6–class): manylinux2014 binaries still require **GLIBC_2.14** and newer symbols. There is no maintained manylinux2010 + PyInstaller path without a custom shared-Python image. Collect `ls -l /lib64/libc.so.6` and `strings` output on the target (see root `README.md`).

```bash
git submodule update --init --recursive
bash scripts/build-legacy-amd64.sh
# Artifact: dist/lazagne-linux-amd64-legacy-glibc.tar.gz
```

ARM64 legacy is not provided (old manylinux arm images are unmaintained and heavy to validate).