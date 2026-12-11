# Upstream LaZagne

| Field | Value |
| --- | --- |
| Repository | [AlessandroZ/LaZagne](https://github.com/AlessandroZ/LaZagne) |
| Pinned commit | `858ff6f95f5176ae3c3c50a3ffc86723bf500a99` |
| Submodule path | `upstream/` |

This build repo vendors upstream via a git submodule at the commit above. To refresh:

```bash
git submodule update --init --recursive
cd upstream && git fetch origin && git checkout 858ff6f95f5176ae3c3c50a3ffc86723bf500a99
```

Update this file and `BUILD.md` (generated in CI) when bumping the pin.