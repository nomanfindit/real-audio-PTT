# SPDX-License-Identifier: Apache-2.0
"""Snapshot installed dependency license texts. Run after flutter pub get/npm ci."""
import json
from pathlib import Path
from urllib.parse import urlparse, unquote

root = Path(__file__).resolve().parents[1]
out = root / 'third_party' / 'licenses'
out.mkdir(parents=True, exist_ok=True)
previous = json.loads((root / 'third_party/dependencies.json').read_text()) if (root / 'third_party/dependencies.json').exists() else []
records = []

def collect(ecosystem, name, version, folder, declared=None):
    texts = []
    for p in folder.iterdir():
        if p.is_file() and p.name.lower().startswith(('license', 'licence', 'copying', 'notice')):
            filename = f'{ecosystem}-{name.replace("/", "__").replace("@", "")}-{version}-{p.name}'
            (out / filename).write_bytes(p.read_bytes())
            texts.append('licenses/' + filename)
    if not texts:
        old = next((r for r in previous if r['ecosystem'] == ecosystem and r['name'] == name and r['version'] == version), {})
        texts = [x for x in old.get('licenseFiles', []) if (root / 'third_party' / x).exists()]
    records.append({'ecosystem': ecosystem, 'name': name, 'version': version, 'declaredLicense': declared, 'licenseFiles': texts})

config_path = root / 'apps/reference_ptt/.dart_tool/package_config.json'
config = json.loads(config_path.read_text())
for pkg in config['packages']:
    uri = pkg['rootUri']
    folder = Path(unquote(urlparse(uri).path)) if uri.startswith('file:') else (config_path.parent / unquote(uri)).resolve()
    if folder.is_relative_to(root): continue
    pubspec = (folder / 'pubspec.yaml').read_text()
    version = next((line.split(':', 1)[1].strip().strip('"\'') for line in pubspec.splitlines() if line.startswith('version:')), 'sdk')
    collect('dart', pkg['name'], version, folder)
node = root / 'services/floor/node_modules'
for manifest in sorted(node.glob('*/package.json')) + sorted(node.glob('@*/*/package.json')):
    data = json.loads(manifest.read_text())
    collect('npm', data['name'], data['version'], manifest.parent, data.get('license'))
(root / 'third_party/dependencies.json').write_text(json.dumps(records, indent=2) + '\n')
missing = [r['name'] for r in records if not r['licenseFiles']]
print(f'{len(records)} installed packages inventoried; {len(missing)} without top-level license text: {missing}')
