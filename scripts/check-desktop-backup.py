import json
from pathlib import Path
import subprocess
import sys
import zipfile


def verify(helper, directory, root):
    """2026-12-06：从项目中文样本往返真实图片并验证损坏归档不会覆盖配置。"""
    profile = json.loads((root / 'fixtures/portable-profile.json').read_bytes())
    image = root / 'resources/ICOStart-icon-preview.png'
    profile['customBackgroundPath'] = str(image)
    source = directory / '数据.json'
    archive = directory / '样本.icostart-backup'
    output = directory / '还原.json'
    assets = directory / 'assets'
    source.write_text(json.dumps(profile, ensure_ascii=False), encoding='utf-8')
    subprocess.run([helper, 'export', source, archive, assets], check=True)
    subprocess.run([helper, 'import', archive, output, assets], check=True)
    restored = json.loads(output.read_bytes())
    assert Path(restored['customBackgroundPath']).read_bytes() == image.read_bytes()
    restored['customBackgroundPath'] = str(image)
    assert profile == restored
    damaged = directory / 'damaged.icostart-backup'
    with zipfile.ZipFile(archive) as valid, zipfile.ZipFile(damaged, 'w') as bad:
        for name in valid.namelist():
            bad.writestr(name, b'{}' if name == 'profile.json' else valid.read(name))
    before = output.read_bytes()
    assert subprocess.run([helper, 'import', damaged, output, assets]).returncode != 0
    assert output.read_bytes() == before
    print('PASS: backup v2, Chinese fixture, image, integrity, atomic rejection')


if __name__ == '__main__':
    verify(sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3]))
