# SPDX-License-Identifier: Apache-2.0
"""Build a clean source ZIP from Git-visible files, including uncommitted work."""
import hashlib
from pathlib import Path
import re
import subprocess
import zipfile

root = Path(__file__).resolve().parents[1]
files = sorted(set(subprocess.check_output(['git', 'ls-files', '--cached', '--others', '--exclude-standard', '-z'], cwd=root).decode().strip('\0').split('\0')))
for name in files:
    p = root / name
    if not p.is_file() or p.is_symlink(): raise SystemExit(f'Invalid source file: {name}')
    if p.stat().st_size > 5_000_000: raise SystemExit(f'Review oversized file: {name}')
    if any(x in p.parts for x in ['node_modules', '.state', '.dart_tool', 'build', '.git']): raise SystemExit(f'Excluded runtime path: {name}')
    data = p.read_bytes()
    if re.search(rb'-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----', data): raise SystemExit(f'Private key detected: {name}')
    if ('/' + 'Users' + '/' + 'mac' + '/').encode() in data: raise SystemExit(f'Personal path detected: {name}')
required = ['LICENSE', 'README.md', '.gitignore', '.github/workflows/ci.yml', 'CONTRIBUTING.md', 'SECURITY.md', 'docs/research/USE_CASES.md', 'docs/research/RND_SCOPE.md']
for name in required:
    if name not in files: raise SystemExit(f'Missing required file: {name}')
out = root / 'dist'; out.mkdir(exist_ok=True)
archive = out / 'call10-amre-0.1.0-source.zip'
with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as z:
    for name in files: z.write(root / name, 'call10-amre/' + name)
    z.writestr('call10-amre/SOURCE_MANIFEST.txt', '\n'.join(files) + '\n')
with zipfile.ZipFile(archive) as z:
    if z.testzip() is not None: raise SystemExit('Archive integrity failure')
checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
(archive.with_suffix('.zip.sha256')).write_text(f'{checksum}  {archive.name}\n')
print(f'{len(files)} source files; {archive.stat().st_size:,} bytes\n{archive}')
