"""Simulator-only: rewrite the repo's fake profiles for our team/bundle and CMS-sign them with its SelfSigned.p12."""
import plistlib, subprocess, sys, os, tempfile, json
repo, out = sys.argv[1], sys.argv[2]
cfg = json.load(open(os.path.expanduser('~/.config/undergram/configuration.json')))
team, bid = cfg['team_id'], cfg['bundle_id']
src = f'{repo}/build-system/fake-codesigning'
os.makedirs(out, exist_ok=True)
tmp = tempfile.mkdtemp()
# any signer works: Make.py reads profiles with `openssl smime -verify -noverify`
subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-subj', '/CN=undergram-sim', '-days', '3650',
                '-keyout', f'{tmp}/k.pem', '-out', f'{tmp}/k.pem.crt'], check=True, capture_output=True)
open(f'{tmp}/k.pem', 'a').write(open(f'{tmp}/k.pem.crt').read())
for f in os.listdir(f'{src}/profiles'):
    raw = subprocess.run(['openssl', 'smime', '-inform', 'der', '-verify', '-noverify', '-in', f'{src}/profiles/{f}'], check=True, capture_output=True).stdout
    p = plistlib.loads(raw)
    e = p['Entitlements']
    old = e['application-identifier']
    suffix = old.split('ph.telegra.Telegraph', 1)[1]
    e['application-identifier'] = f'{team}.{bid}{suffix}'
    e['com.apple.developer.team-identifier'] = team
    if 'com.apple.security.application-groups' in e:
        e['com.apple.security.application-groups'] = [f'group.{bid}']
    p['TeamIdentifier'] = [team]
    p['ExpirationDate'] = __import__('datetime').datetime(2036, 1, 1)
    open(f'{tmp}/p.plist', 'wb').write(plistlib.dumps(p))
    subprocess.run(['openssl', 'smime', '-sign', '-binary', '-nodetach', '-outform', 'der', '-in', f'{tmp}/p.plist',
                    '-signer', f'{tmp}/k.pem', '-out', f'{out}/{f}'], check=True, capture_output=True)
    print(f, e['application-identifier'])
