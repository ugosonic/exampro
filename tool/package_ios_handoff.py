"""Package native iOS source without credentials, raw questions or build caches."""
from pathlib import Path
import re
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parent.parent
version = re.search(r'^version:\s*([^+\s]+)', (root / 'pubspec.yaml').read_text(), re.M)[1]
target = root / f'build/ios-handoff/life-in-the-uk-ios-source-{version}.zip'
target.parent.mkdir(parents=True, exist_ok=True)
files = [root / n for n in ('pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml', 'README.md', 'tool/build_ios.sh')]
files += [root / n for n in ('assets/branding/uk_logo.png', 'assets/content/uk_questions.enc')]
for folder in ('lib', 'ios', 'test', 'docs'):
    for file in (root / folder).rglob('*'):
        if not file.is_file():
            continue
        parts = file.relative_to(root).parts
        if any(p in {'Pods', '.symlinks', 'ephemeral', 'xcuserdata', '.dart_tool', '.DS_Store'} for p in parts):
            continue
        if file.name in {'Generated.xcconfig', 'flutter_export_environment.sh', 'GeneratedPluginRegistrant.h', 'GeneratedPluginRegistrant.m', 'Podfile.lock'}:
            continue
        if file.suffix in {'.p8', '.jks', '.keystore'} or file.name.startswith('.env'):
            continue
        files.append(file)
with ZipFile(target, 'w', ZIP_DEFLATED) as archive:
    for file in sorted(set(files)):
        if not file.is_file():
            raise FileNotFoundError(file)
        archive.write(file, file.relative_to(root).as_posix())
        if file.name == 'build_ios.sh':
            entry = archive.getinfo(file.relative_to(root).as_posix())
            entry.create_system = 3
            entry.external_attr = 0o100755 << 16
print(f'{target}: {target.stat().st_size} bytes, {len(set(files))} source files')
