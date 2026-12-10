"""Check release archives without extracting question data or signing secrets."""
import hashlib
import struct
import sys
from pathlib import Path
from zipfile import ZipFile

root = Path(__file__).resolve().parent.parent
bank = (root / 'assets/content/uk_questions.enc').read_bytes()
for name in sys.argv[1:]:
    artifact = Path(name)
    with ZipFile(artifact) as archive:
        names = archive.namelist()
        bank_paths = [n for n in names if n.endswith('assets/content/uk_questions.enc')]
        assert len(bank_paths) == 1 and archive.read(bank_paths[0]) == bank, 'Encrypted bank mismatch'
        forbidden = [n for n in names if Path(n).suffix.lower() in {'.p8', '.jks', '.keystore'}
                     or Path(n).name in {'.env', 'key.properties', 'questions.json', 'uk_questions.json'}]
        assert not forbidden, f'Unexpected private/raw assets: {forbidden}'
        libraries = [n for n in names if n.endswith('.so') and ('arm64-v8a/' in n or 'x86_64/' in n)]
        assert libraries, 'Missing 64-bit native libraries'
        for library in libraries:
            data = archive.read(library)
            assert data[:6] == b'\x7fELF\x02\x01', f'Expected little-endian ELF64: {library}'
            offset = struct.unpack_from('<Q', data, 32)[0]
            entry_size, count = struct.unpack_from('<HH', data, 54)
            alignments = [struct.unpack_from('<Q', data, offset + i * entry_size + 48)[0]
                          for i in range(count) if struct.unpack_from('<I', data, offset + i * entry_size)[0] == 1]
            assert alignments and min(alignments) >= 16384, f'16KB alignment failure: {library}'
    print(f'{artifact.name}: encrypted bank verified; no private/raw assets; {len(libraries)} ELF64 libraries support 16KB alignment')
    hasher = hashlib.sha256()
    with artifact.open('rb') as file:
        for chunk in iter(lambda: file.read(8 * 1024 * 1024), b''):
            hasher.update(chunk)
    digest = hasher.hexdigest()
    print(f'{artifact.stat().st_size} bytes; SHA256 {digest}')
