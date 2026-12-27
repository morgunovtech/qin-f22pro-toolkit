#!/usr/bin/env python3
"""pack.py < classes.dex > OUT.apk — an unsigned package: the manifest below in Android's binary form, and the code.
There are no resources, so Android's own tools are not needed. Sign it with jarsigner."""
import io, struct, sys, zipfile

ANDROID = 'http://schemas.android.com/apk/res/android'
PACKAGE, VERSION = 'tech.morgunov.qinmac', (1, '1.0')
IDS = {'label': 0x01010001, 'name': 0x01010003, 'exported': 0x01010010, 'launchMode': 0x0101001d, 'screenOrientation': 0x0101001e,
       'theme': 0x01010000, 'versionCode': 0x0101021b, 'versionName': 0x0101021c, 'minSdkVersion': 0x0101020c,
       'targetSdkVersion': 0x01010270, 'configChanges': 0x0101001f, 'hasCode': 0x0101000c, 'allowBackup': 0x01010280}
REF, STR, INT, BOOL = 1, 3, 0x10, 0x12
MANIFEST = ('manifest', [('package', STR, PACKAGE), ('versionCode', INT, VERSION[0]), ('versionName', STR, VERSION[1])], [
    ('uses-sdk', [('minSdkVersion', INT, 28), ('targetSdkVersion', INT, 29)], []),
    ('uses-permission', [('name', STR, 'android.permission.BLUETOOTH')], []),
    ('uses-permission', [('name', STR, 'android.permission.BLUETOOTH_ADMIN')], []),
    ('application', [('theme', REF, 0x01030009), ('label', STR, 'Mac'), ('allowBackup', BOOL, 0)], [   # Theme.Black.NoTitleBar
        ('activity', [('name', STR, PACKAGE + '.Remote'), ('exported', BOOL, 1), ('launchMode', INT, 2),
                      ('screenOrientation', INT, 1), ('configChanges', INT, 0x4b0)], [
            ('intent-filter', [], [
                ('action', [('name', STR, 'android.intent.action.MAIN')], []),
                ('category', [('name', STR, 'android.intent.category.LAUNCHER')], [])])])])])

def chunk(kind, header, body=b''):
    return struct.pack('<HHI', kind, 8 + len(header), 8 + len(header) + len(body)) + header + body

def axml(root):
    pool = sorted(IDS, key=IDS.get)   # names of attributes come first, in the order of their numbers
    def s(x):
        if x not in pool: pool.append(x)
        return pool.index(x)
    out = []
    def node(tag, attrs, kids):
        rows = b''
        # Android looks attributes up in the order of their numbers.
        for name, kind, value in sorted(attrs, key=lambda a: IDS.get(a[0], 1 << 32)):
            ns = s(ANDROID) if name in IDS else 0xffffffff
            data = s(value) if kind == STR else (0xffffffff if kind == BOOL and value else value)
            rows += struct.pack('<IIIHBBI', ns, s(name), data if kind == STR else 0xffffffff, 8, 0, kind, data)
        out.append(chunk(0x102, struct.pack('<II', 1, 0xffffffff), struct.pack('<IIHHHHHH', 0xffffffff, s(tag), 20, 20, len(attrs), 0, 0, 0) + rows))
        for k in kids: node(*k)
        out.append(chunk(0x103, struct.pack('<II', 1, 0xffffffff), struct.pack('<II', 0xffffffff, s(tag))))
    ns = struct.pack('<II', s('android'), s(ANDROID))
    node(*root)
    body = chunk(0x100, struct.pack('<II', 1, 0xffffffff), ns) + b''.join(out) + chunk(0x101, struct.pack('<II', 1, 0xffffffff), ns)
    data, at = b'', []
    for x in pool:
        at.append(len(data)); data += struct.pack('<H', len(x)) + x.encode('utf-16le') + b'\0\0'
    data += b'\0' * (-len(data) % 4)
    strings = chunk(1, struct.pack('<IIIII', len(pool), 0, 0, 28 + 4 * len(pool), 0), struct.pack('<%dI' % len(pool), *at) + data)
    ids = chunk(0x180, b'', struct.pack('<%dI' % len(IDS), *sorted(IDS.values())))
    return chunk(3, b'', strings + ids + body)

out = io.BytesIO()
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for name, data in ('AndroidManifest.xml', axml(MANIFEST)), ('classes.dex', sys.stdin.buffer.read()):
        z.writestr(zipfile.ZipInfo(name, (2020, 1, 1, 0, 0, 0)), data, zipfile.ZIP_DEFLATED)
sys.stdout.buffer.write(out.getvalue())
