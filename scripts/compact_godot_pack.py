"""Losslessly share identical payloads and use Godot 4.6's native GDDL entries.

Build-time dependency: libzstd (also distributed with Git for Windows).
The player's unmodified Godot release template reads the resulting PCK directly.
"""
import ctypes
import ctypes.util
import hashlib
import os
import struct
from pathlib import Path

HEADER = struct.Struct("<4s5I2Q")
ENTRY = struct.Struct("<QQ16sI")
DELTA_FLAG = 4
EMPTY = (0, 0, hashlib.md5(b"").digest(), 0)
COMPRESS = {".bin", ".json", ".res", ".rf", ".sample", ".wav", ".tscn", ".tres"}
STREAMED_HASH_PATHS = frozenset(
    Path(__file__).with_name("release_streamed_hash_paths.txt").read_text(encoding="utf-8").splitlines()
)


class Zstd:
    def __init__(self):
        library = os.environ.get("ZSTD_LIBRARY") or ctypes.util.find_library("zstd")
        if not library and os.name == "nt":
            git = Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Git"
            library = git / "mingw64/bin/libzstd.dll"
        if not library:
            raise RuntimeError("Install libzstd or set ZSTD_LIBRARY to its path")
        self.lib = ctypes.CDLL(str(library))
        ptr, size, integer = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int
        for name, result, args in [
            ("createCCtx", ptr, []), ("freeCCtx", size, [ptr]),
            ("CCtx_setParameter", size, [ptr, integer, integer]),
            ("CCtx_refPrefix", size, [ptr, ptr, size]),
            ("compressBound", size, [size]),
            ("compress2", size, [ptr, ptr, size, ptr, size]),
            ("isError", integer, [size]), ("getErrorName", ctypes.c_char_p, [size]),
        ]:
            fn = getattr(self.lib, "ZSTD_" + name)
            fn.restype, fn.argtypes = result, args
        self.ctx = self.lib.ZSTD_createCCtx()
        if not self.ctx:
            raise MemoryError("ZSTD_createCCtx")

    def check(self, result):
        if self.lib.ZSTD_isError(result):
            raise ValueError(self.lib.ZSTD_getErrorName(result).decode())
        return result

    def encode(self, data, prefix=b""):
        # A long enough window lets city variants reuse an entire shared mesh.
        window = min(30, max(10, (len(data) + len(prefix)).bit_length()))
        for param, value in [(100, 4), (101, window), (160, int(bool(prefix))), (201, 1)]:
            self.check(self.lib.ZSTD_CCtx_setParameter(self.ctx, param, value))
        self.check(self.lib.ZSTD_CCtx_refPrefix(self.ctx, prefix, len(prefix)))
        buf = ctypes.create_string_buffer(self.lib.ZSTD_compressBound(len(data)))
        n = self.check(self.lib.ZSTD_compress2(self.ctx, buf, len(buf), data, len(data)))
        return b"GDDL\x01" + buf[:n]

    def close(self):
        self.lib.ZSTD_freeCCtx(self.ctx)


def read_index(src):
    header = HEADER.unpack(src.read(HEADER.size))
    if header[:5] != (b"GDPC", 3, 4, 6, 2) or header[5] != 2:
        raise ValueError("Expected a standalone, unencrypted Godot 4.6.2 PCK")
    src.seek(header[-1])
    count, = struct.unpack("<I", src.read(4))
    files = {}
    for _ in range(count):
        length, = struct.unpack("<I", src.read(4))
        path = src.read(length).rstrip(b"\0").decode("utf-8")
        offset, size, digest, flags = ENTRY.unpack(src.read(ENTRY.size))
        if flags or path in files:
            raise ValueError(f"Expected plain packer input at {path}")
        files[path] = offset + header[-2], size, digest
    return files


def compact_pack(source, target, checksums):
    codec = Zstd()
    try:
        with source.open("rb") as src, target.open("w+b") as dst:
            write_pack(src, dst, codec, checksums)
    finally:
        codec.close()


def write_pack(src, dst, codec, checksums):
    files = read_index(src)
    with checksums.open("w", encoding="utf8", newline="\n") as manifest:
        for path, (_, _, digest) in sorted(files.items()):
            manifest.write(f"{path}\t{digest.hex()}\n")
    dst.write(bytes(128))
    catalog, payloads, originals, mesh_bases = {}, {}, {}, {}

    def store(data, flags=0):
        digest = hashlib.sha256(data).digest()
        if digest not in payloads:
            dst.write(bytes(-dst.tell() % 16))
            payloads[digest] = dst.tell() - 128, len(data), hashlib.md5(data).digest()
            dst.write(data)
        return (*payloads[digest], flags)

    def read(path):
        offset, size, expected = files[path]
        src.seek(offset)
        data = src.read(size)
        if hashlib.md5(data).digest() != expected:
            raise ValueError(f"Source PCK checksum mismatch: {path}")
        return data

    for path in sorted(files):
        raw = read(path)
        # Godot 4.6.2 hashes these resources with fixed-size reads. Delta entries
        # use FileAccessMemory, which reports short reads at EOF as warnings.
        # Keep this before alias lookup so identical data cannot inherit a delta.
        if path in STREAMED_HASH_PATHS:
            catalog[path] = [store(raw)]
            continue
        identity = hashlib.sha256(raw).digest()
        if identity in originals:
            catalog[path] = originals[identity]
            continue
        suffix = Path(path).suffix.lower()
        chain = []
        if suffix in COMPRESS and len(raw) >= 32768:
            patch = codec.encode(raw)
            if suffix == ".res" and len(raw) >= 1048576:
                # Choose a basis by asset name, never by a claimed equivalence.
                # The patch represents every byte that differs, including UIDs.
                key = Path(path).name
                if key in mesh_bases:
                    basis = mesh_bases[key]
                    prefix = read(basis)
                    delta = codec.encode(raw, prefix)
                    if len(delta) < len(patch) // 2:
                        chain = catalog[basis] + [store(delta, DELTA_FLAG)]
                else:
                    mesh_bases[key] = path
            if not chain and len(patch) < len(raw) * 0.88:
                chain = [EMPTY, store(patch, DELTA_FLAG)]
        if not chain:
            chain = [store(raw)]
        originals[identity] = catalog[path] = chain

    directory = dst.tell()
    dst.write(struct.pack("<I", sum(map(len, catalog.values()))))
    for path, chain in sorted(catalog.items()):
        name = path.encode("utf-8")
        name += bytes(-len(name) % 4)
        for entry in chain:
            dst.write(struct.pack("<I", len(name)) + name + ENTRY.pack(*entry))
    print(f"Compact PCK: {len(files):,} paths, {dst.tell():,} bytes", flush=True)
    dst.seek(0)
    dst.write(HEADER.pack(b"GDPC", 3, 4, 6, 2, 2, 128, directory))
