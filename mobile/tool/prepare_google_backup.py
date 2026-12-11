"""Read public OAuth build identifiers without exposing the Firebase config."""
import argparse
import json
import re
from pathlib import Path


def public_config(path, package, web_client_id=''):
    if web_client_id and not re.fullmatch(r'[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com', web_client_id):
        raise ValueError('Invalid public OAuth client ID.')
    if not path.exists():
        return {'package': package, 'webClientId': web_client_id, 'androidClients': []}
    data = json.loads(path.read_text(encoding='utf-8'))
    clients = [c for c in data.get('client', []) if
               c.get('client_info', {}).get('android_client_info', {}).get('package_name') == package]
    if not clients:
        raise ValueError('Firebase configuration does not match the Android package.')
    oauth = []
    for client in clients:
        oauth.extend(client.get('oauth_client', []))
        oauth.extend(client.get('services', {}).get('appinvite_service', {}).get('other_platform_oauth_client', []))
    web = sorted({c['client_id'] for c in oauth if c.get('client_type') == 3})
    if len(web) > 1 and not web_client_id:
        raise ValueError('Multiple Web OAuth clients found; set an explicit build client ID.')
    return {
        'package': package,
        'webClientId': web_client_id or (web[0] if web else ''),
        'androidClients': [
            {'clientId': c.get('client_id', ''),
             'sha1': c.get('android_info', {}).get('certificate_hash', '')}
            for c in oauth if c.get('client_type') == 1
        ],
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('config', type=Path)
    parser.add_argument('--package', default='com.monova.monova_app')
    parser.add_argument('--github-env', type=Path)
    parser.add_argument('--web-client-id', default='')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    info = public_config(args.config, args.package, args.web_client_id)
    args.output.write_text(json.dumps(info, indent=2), encoding='utf-8')
    if args.github_env and info['webClientId']:
        client = info['webClientId']
        if not client.endswith('.apps.googleusercontent.com') or '\n' in client:
            raise ValueError('Invalid public OAuth client ID.')
        with args.github_env.open('a', encoding='utf-8') as env:
            env.write('GOOGLE_CONFIG_WEB_CLIENT_ID=' + client + '\n')
    print('Public Google backup build identifiers saved. Web OAuth client present: %s; Android clients: %d.' %
          (bool(info['webClientId']), len(info['androidClients'])))
