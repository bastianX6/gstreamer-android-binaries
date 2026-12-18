# Recipe — 1.28.9.2-mtv.2 (armeabi-v7a OpenSSL dependency update to 3.5.10)
Baseline: published 1.28.9.2-mtv.1 asset sha256 4e8af7af191aab023fde00c07502042d0a145599169b304381fdaaf4b711db43
at recipe base 8904f89294bd847278b2ca24192d90c893719ddb. Only armeabi-v7a
libgstreamer_android.so is relinked; arm64-v8a/x86_64, headers, java/assets and
the MTV overlay archives stay byte-identical to the baseline. Per-ABI
glibconfig.h files are carried from the baseline (verified byte-identical to
the official SDK copies).
Provenance: NDK 30.0.16248370 was used only for the armeabi-v7a relink (and
the OpenSSL build below); arm64-v8a/x86_64 ship the baseline bytes built
with NDK 30.0.14904198. Do not rebuild those ABIs to reproduce mtv.2.
Preserve the baseline: download `gstreamer-android-1.28.9.2-mtv.1.zip` from
the `1.28.9.2-mtv.1` GitHub Release, verify the sha256 above, and extract it
as the starting `artifacts/` tree. The candidate tree differs from it only
in `armeabi-v7a/libgstreamer_android.so` and `versions.txt` (verified by a
full entry-hash diff of the published mtv.2 zip against the baseline tree).
SDK: official gstreamer-1.0-android-universal-1.28.9.tar.xz sha256
04ca3f41c8fc7359c4f92f3705ffee0533890b1f5ea94a49509f1ede0d241a53, extracted and
patched in the scratch clone by scripts/download_gstreamer_sdk.sh.
Overlay: mtvandroidmedia-1.28.9-mtv.1 @ 8c2d1ac5a2a88385aa29c35c97adfb4dc53f8adf;
armeabi-v7a libgstmtvandroidmedia.a sha256
874849ec52e350ddbada1800a0ee7a8ba77ae7bf4af022c70df0c735d262cdae.
OpenSSL: official 3.5.10 tarball sha256
809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03, built static
android-arm API29 with engines by scripts/build_openssl_armv7_3.5.10.sh
(NDK 30.0.16248370); for this release the previously verified static install
(libcrypto.a a19c1915f212d60d160b1bf79273f351782bf39b462a4b5388b206138c105117,
libssl.a d75ad8b27a6532a00315e99f7985dbbcaa0b8ab2b8fa3f46ec0385104c50b179)
from the 1.28.3.4 candidate was reused after hash/version verification —
the script rebuilds it cleanly:
  OPENSSL_TARBALL=<official openssl-3.5.10.tar.gz> \
    scripts/build_openssl_armv7_3.5.10.sh <workdir> <prefix>
Relink (the 1.28.9 script supports --abi, verified in its header):
  cp <prefix>/lib/libcrypto.a <prefix>/lib/libssl.a sdk/armv7/lib/
  ANDROID_HOME=<sdk with ndk/30.0.16248370> MTV_PLUGINS_OVERLAY_ROOT=<overlay> \
    scripts/build_gstreamer_so.sh --force --abi armeabi-v7a
Packaging: candidate tree = baseline artifacts/ with only
armeabi-v7a/libgstreamer_android.so replaced and versions.txt provenance
appended (mtv.2 zip sha256
6833c162d28146256d06d786433c66c0fc4fa7cf174d1ab7018e5d8b85df93fe).
Deterministic packaging (verified to reproduce that sha256 exactly from
the candidate tree; entries in path-parts order, no directory entries,
1980-01-01 timestamps, 0644, create_system 3, ZIP_DEFLATED):

```python
import zipfile, pathlib
root = pathlib.Path("artifacts")            # candidate tree root's artifacts/
out = "gstreamer-android-1.28.9.2-mtv.2.zip"
files = sorted((p for p in root.rglob("*") if p.is_file()),
               key=lambda p: tuple(("artifacts/" + str(p.relative_to(root))).split("/")))
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zz:
    for p in files:
        zi = zipfile.ZipInfo("artifacts/" + str(p.relative_to(root)),
                             date_time=(1980, 1, 1, 0, 0, 0))
        zi.external_attr = 0o644 << 16
        zi.create_system = 3
        zi.compress_type = zipfile.ZIP_DEFLATED
        zz.writestr(zi, p.read_bytes())
```

Two-run relink bit-reproducibility is not claimed for mtv.2 (one relink run);
the packaging step above is byte-exact for a given candidate tree.
Publishing order (per AGENTS.md): Maven package first, then the GitHub
Release zip as fallback.
