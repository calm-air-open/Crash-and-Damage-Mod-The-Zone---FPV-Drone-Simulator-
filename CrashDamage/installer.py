#!/usr/bin/env python3
"""Install/remove Crash & Damage without changing game binaries or native autoloads."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sys
import shlex
import tempfile

ROOT = Path(__file__).resolve().parent
BEGIN = b'; BEGIN CrashDamage owned autoload v1\n'
END = b'; END CrashDamage owned autoload v1\n'

class InstallError(Exception):
    pass

def sha(data):
    return hashlib.sha256(data).hexdigest()

def atomic(path, data):
    handle, name = tempfile.mkstemp(prefix='.'+path.name+'-', dir=path.parent)
    try:
        with os.fdopen(handle, 'wb') as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(name, path)
    finally:
        if os.path.exists(name):
            os.unlink(name)

def layout(selection):
    selected = Path(selection).expanduser().absolute()
    executable = selected if selected.is_file() else None
    if selected.is_symlink():
        raise InstallError('Choose the actual game location, not a symbolic link.')
    if selected.is_file():
        selected = selected.parent
    if selected.suffix.lower()=='.app':
        selected = selected/'Contents'/'MacOS'
    elif selected.is_dir() and not (selected/'Contents').exists():
        apps = list(selected.glob('*.app'))
        if len(apps)==1:
            selected = apps[0]/'Contents'/'MacOS'
        elif len(apps)>1:
            raise InstallError('Choose The Zone.app itself; this folder has several apps.')
    if not selected.is_dir():
        raise InstallError('Game folder does not exist.')
    # Reject links throughout the write path, including override and mod folder.
    if any(p.is_symlink() for p in [selected, *selected.parents]):
        raise InstallError('Use a game folder with no symbolic-link parents.')
    resources = selected.parent/'Resources' if selected.name=='MacOS' else selected
    native_elf = False
    if executable is not None:
        with executable.open('rb') as stream:native_elf = stream.read(4)==b'\x7fELF'
    if not list(resources.glob('*.pck')) and not list(selected.glob('*.exe')) and not native_elf:
        raise InstallError('No Godot game pack or Windows executable found. Choose the game folder, executable, or macOS app.')
    for name in ['override.cfg','CrashDamage']:
        if (selected/name).is_symlink():
            raise InstallError('Refusing a symbolic-link '+name+'.')
    return selected

def payload_files():
    manifest = json.loads((ROOT/'manifest.json').read_text(encoding='utf-8'))
    files = {}
    for relative, expected in manifest['files'].items():
        p = Path(relative)
        if p.is_absolute() or '..' in p.parts or '\\' in relative or not relative.startswith('runtime/'):
            raise InstallError('Invalid package manifest.')
        source = ROOT/p
        if source.is_symlink() or not source.is_file():
            raise InstallError('Package is incomplete: '+relative)
        data = source.read_bytes()
        if sha(data)!=expected:
            raise InstallError('Package integrity check failed: '+relative)
        files[str(p.relative_to('runtime')).replace('\\','/')] = data
    if 'loader.gd' not in files:
        raise InstallError('Package loader is missing.')
    return files

def config_bytes(path):
    data = path.read_bytes() if path.exists() else b''
    try:
        data.decode('utf-8-sig')
    except UnicodeDecodeError as exc:
        raise InstallError('Existing override is not UTF-8; left it unchanged.') from exc
    return data

def block_for(folder):
    # Godot strings use JSON-compatible quoting; never alter any native service.
    script = (folder/'CrashDamage'/'loader.gd').as_posix()
    return BEGIN+b'[autoload]\nCrashDamage='+json.dumps('*'+script, ensure_ascii=False).encode('utf-8')+b'\n'+END

def state_for(folder):
    state_path = folder/'CrashDamage'/'install-state.json'
    if state_path.is_symlink():
        raise InstallError('Installation record is a symbolic link.')
    if not state_path.is_file():
        raise InstallError('No owned installation record. Existing files were left unchanged.')
    state = json.loads(state_path.read_text(encoding='utf-8'))
    if state.get('schema')!=1 or state.get('game_folder')!=str(folder):
        raise InstallError('Installation moved or its record changed. Reinstall at the original location first.')
    return state

def check_files(target, state):
    for relative, expected in state['files'].items():
        p = Path(relative)
        if p.is_absolute() or '..' in p.parts or '\\' in relative:
            raise InstallError('Invalid installation record.')
        path = target/p
        if path.is_symlink() or not path.is_file() or sha(path.read_bytes())!=expected:
            raise InstallError('An installed mod file changed; left it intact: '+relative)
    expected_names = set(state['files'])|{'install-state.json','override-before.bin'}
    actual = {p.relative_to(target).as_posix() for p in target.rglob('*') if p.is_file() or p.is_symlink()}
    if actual!=expected_names or any(p.is_symlink() for p in target.rglob('*')):
        raise InstallError('Mod folder contains added files or symbolic links; left it intact.')
    backup = target/'override-before.bin'
    if not backup.is_file() or sha(backup.read_bytes())!=state.get('before_sha256'):
        raise InstallError('Override backup changed; left installation intact.')

def install(folder):
    files = payload_files()
    override = folder/'override.cfg'
    before = config_bytes(override)
    target = folder/'CrashDamage'
    if target.exists():
        state = state_for(folder)
        check_files(target,state)
        if state['files']!={p:sha(d) for p,d in files.items()}:
            raise InstallError('A different version is installed. Uninstall it first; preferences will be kept.')
        if before.count(block_for(folder))!=1:
            raise InstallError('Owned override block changed; left installation intact.')
        return 'This version is already installed.'
    # Existing shared collision managers would double-own crash/replay behaviour.
    if BEGIN in before or END in before or re.search(rb'^\s*(CrashDamage|ZoneMods)\s*=',before,re.M):
        raise InstallError('A CrashDamage or ZoneMods loader is already configured. Remove/disable it with its own installer first.')
    for name in [b'ZSteam',b'FPVOffline']:
        if re.search(rb'^\s*'+name+rb'\s*=',before,re.M):
            raise InstallError('This installer targets the normal licensed game, not an offline replacement.')
    staging = Path(tempfile.mkdtemp(prefix='.CrashDamage-stage-',dir=folder))
    prefix = b'' if not before or before.endswith(b'\n') else b'\n'
    block = block_for(folder)
    after = before+prefix+block
    state = {'schema':1,'version':'0.1.1-beta','game_folder':str(folder),'files':{p:sha(d) for p,d in files.items()},'before_exists':override.exists(),'before_sha256':sha(before),'installed_override_sha256':sha(after),'prefix':prefix.decode('ascii'),'block':block.decode('utf-8')}
    try:
        for relative,data in files.items():
            path=staging/relative;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
        (staging/'override-before.bin').write_bytes(before)
        (staging/'install-state.json').write_text(json.dumps(state,indent=2)+'\n',encoding='utf-8')
        if config_bytes(override)!=before:
            raise InstallError('Override changed during install. Close the game and try again.')
        os.replace(staging,target)
        try:
            atomic(override,after)
        except BaseException:
            shutil.rmtree(target)
            raise
    finally:
        if staging.exists():shutil.rmtree(staging)
    return 'Installed. Start the game normally, then open Crash & Damage on the main menu or press F9.'

def uninstall(folder):
    override = folder/'override.cfg';target = folder/'CrashDamage'
    state = state_for(folder);check_files(target,state)
    current = config_bytes(override)
    block = state['block'].encode('utf-8')
    if block!=block_for(folder) or current.count(block)!=1:
        raise InstallError('Owned override block changed; refusing to remove unrelated configuration.')
    if sha(current)==state['installed_override_sha256']:
        after = (target/'override-before.bin').read_bytes()
        remove_override = not state['before_exists']
    else:
        after = current.replace(block,b'',1)
        remove_override = False
    # A later assignment can otherwise inherit our appended [autoload] section.
    tail = current.split(block,1)[1]
    tail_lines = [line.strip() for line in tail.splitlines() if line.strip() and not line.lstrip().startswith((b';',b'#'))]
    if tail_lines and not tail_lines[0].startswith(b'['):
        raise InstallError('Settings were appended inside the owned section; manual merge is required.')
    if remove_override:override.unlink()
    else:atomic(override,after)
    shutil.rmtree(target)
    return 'Uninstalled. Crash & Damage preferences and native game saves are preserved.'

def interactive():
    print('Crash & Damage 0.1.1 beta — The Zone')
    print('Close the game before installing or removing this mod.')
    action = input('Install [I], uninstall [U], or status [S]? ').strip().lower()
    action = {'i':'install','u':'uninstall','s':'status'}.get(action,action)
    if action not in ['install','uninstall','status']:raise InstallError('Unknown action.')
    selected = input('Drag/paste the game folder, executable, or .app here: ').strip().strip('"').strip("'")
    if os.name!='nt':
        try:
            parts=shlex.split(selected)
            if len(parts)==1:selected=parts[0]
        except ValueError:pass
    return action,selected

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action',nargs='?',choices=['install','uninstall','status'])
    parser.add_argument('--game',type=Path)
    parser.add_argument('--game-closed',action='store_true',help='Confirm that the game is closed (required for noninteractive changes).')
    args = parser.parse_args()
    if args.action is None:
        action,selection = interactive()
    else:
        action=args.action;selection=args.game
        if selection is None:raise InstallError('--game is required.')
        if action!='status' and not args.game_closed:raise InstallError('Close the game and supply --game-closed.')
    folder=layout(selection)
    if action=='install':print(install(folder))
    elif action=='uninstall':print(uninstall(folder))
    else:print('Owned installation present.' if (folder/'CrashDamage'/'install-state.json').is_file() else 'Not installed.')

if __name__=='__main__':
    try:
        if sys.version_info<(3,9):raise InstallError('Python 3.9 or newer is required.')
        main()
    except (InstallError,OSError,ValueError,KeyError) as exc:
        print('Could not complete operation: '+str(exc),file=sys.stderr);sys.exit(1)
