# Docker-based legacy glibc builds (amd64)

Modern CI hosts (Ubuntu 24.04) link PyInstaller bootloaders against **GLIBC_2.14+**, which fails on older enterprise Linux with messages such as:

```text
/lib64/libc.so.6: version 'GLIBC_2.14' not found
```

The **legacy** artifact is built inside **`quay.io/pypa/manylinux2010_x86_64`** (glibc 2.12-era baseline). We use manylinux2010 rather than manylinux2014 because CentOS 7 / manylinux2014 binaries still reference **GLIBC_2.14** and up.

```bash
git submodule update --init --recursive
bash scripts/build-legacy-amd64.sh
# Artifact: dist/lazagne-linux-amd64-legacy-glibc.tar.gz
```

ARM64 legacy is not provided (old manylinux arm images are unmaintained and heavy to validate).