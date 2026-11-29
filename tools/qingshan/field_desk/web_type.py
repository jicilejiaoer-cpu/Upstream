"""Build the portable print font from Noto Serif CJK SC for Godot's Web renderer."""
import argparse
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

GAME = Path(__file__).resolve().parents[3] / 'game'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('font', type=Path)
    args = parser.parse_args()
    characters = set(map(chr, range(32, 127)))
    characters.update((GAME.parent / 'CREDITS.md').read_text(encoding='utf-8'))
    for folder in ('data', 'scenes', 'src', 'tasks', 'components'):
        for path in (GAME / folder).rglob('*'):
            if path.suffix in {'.json', '.gd', '.tscn', '.tres'}:
                characters.update(path.read_text(encoding='utf-8'))
    font = TTFont(args.font, recalcTimestamp=False)
    options = subset.Options()
    options.name_IDs = ['*']
    options.name_languages = ['*']
    cutter = subset.Subsetter(options=options)
    cutter.populate(text=''.join(sorted(characters)))
    cutter.subset(font)
    font.save(GAME / 'assets/fonts/village_print.otf')


if __name__ == '__main__':
    main()
