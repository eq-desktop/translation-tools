#!/usr/bin/env python3

import os
import json
import readline
import re
from pathlib import Path
import tempfile
import argparse
import shutil

def extract_texts(src_dir):
    texts = set()
    patterns = [
        r'Translation\.tr\s*\(\s*(["\'])(((?!\1)[^\\]|\\.)*)\1\s*\)',
        r'Translation\.tr\s*\(\s*`([^`]*(?:\\.[^`]*)*?)`\s*\)',
    ]
    for ext in ['*.qml', '*.js']:
        for file_path in Path(src_dir).rglob(ext):
            try:
                content = file_path.read_text(encoding='utf-8')
            except Exception:
                continue
            for pat in patterns:
                for m in re.findall(pat, content, re.MULTILINE | re.DOTALL):
                    text = m[1] if isinstance(m, tuple) and len(m) >= 2 else m
                    text = bytes(text, 'utf-8').decode('unicode_escape') if '\\u' in text else text
                    text = text.replace('\\n', '\n').replace('\\t', '\t').strip()
                    if text:
                        texts.add(text)
    return texts

def create_temp_json(texts):
    temp = tempfile.NamedTemporaryFile(mode='w', suffix='.json', delete=False, encoding='utf-8')
    json.dump({t: t for t in sorted(texts)}, temp, ensure_ascii=False, indent=2)
    temp.close()
    return temp.name

def update_or_create_translation_file(file_path, texts):
    translations = {}
    if file_path.exists():
        # Load existing translations
        with open(file_path, 'r', encoding='utf-8') as f:
            try:
                translations = json.load(f)
            except json.JSONDecodeError:
                translations = {}

        # Remove keys that no longer exist
        translations = {k: translations[k] for k in translations if k in texts}

    # Add missing keys with default value = key
    for t in texts:
        if t not in translations:
            translations[t] = t

    # Save translations
    with open(file_path, 'w', encoding='utf-8') as f:
        json.dump(translations, f, ensure_ascii=False, indent=2)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('-s', '--source-dir', required=True)
    parser.add_argument('-t', '--translations-dir', required=True)
    args = parser.parse_args()

    source_dir = Path(args.source_dir).resolve()
    translations_dir = Path(args.translations_dir).resolve()
    translations_dir.mkdir(parents=True, exist_ok=True)
    (translations_dir / "backups").mkdir(exist_ok=True)

    texts = extract_texts(source_dir)
    temp_file = create_temp_json(texts)
    print(f"Extracted {len(texts)} texts")
    print(f"Temporary translation file: {temp_file}")

    # Ask user which files to create
    files_input = input("Enter comma-separated language codes to create/update (e.g., en_EN,de_DE,it_IT): ").strip()
    languages = [lang.strip() for lang in files_input.split(',') if lang.strip()]

    for lang in languages:
        file_path = translations_dir / f"{lang}.json"
        backup_path = translations_dir / "backups" / f"{lang}.json.bak"

        if file_path.exists():
            shutil.copy2(file_path, backup_path)
            print(f"Backup created: {backup_path}")

        update_or_create_translation_file(file_path, texts)
        print(f"Translation file updated/created: {file_path}")

if __name__ == "__main__":
    main()
