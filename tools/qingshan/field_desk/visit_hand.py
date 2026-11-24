"""Subset Yozai Regular and set the pen spacing used on the handwritten records."""
import argparse
import json
from pathlib import Path

from fontTools import subset
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.ttLib import TTFont

GAME = Path(__file__).resolve().parents[3] / 'game'
OUT = GAME / 'assets/field_desk/register'


def reading_characters():
    words = ['0123456789 /·']
    for filename in ('field_book', 'book_progress', 'field_register'):
        words.extend(json.loads((GAME / f'data/{filename}.json').read_text()).values())
    sites = json.loads((GAME / 'data/old_sites.json').read_text())['sites']
    words.extend(site['name'] for site in sites)
    return set(''.join(words).replace('%d', '').replace('%s', '').replace('\n', ''))


def map_characters():
    """Include copy used by the atlas, its specimen pages and the developer's slip."""
    def strings(value):
        if isinstance(value, str):
            yield value
        elif isinstance(value, dict):
            for child in value.values():
                yield from strings(child)
        elif isinstance(value, list):
            for child in value:
                yield from strings(child)
    words = []
    for filename in ('field_panorama', 'field_records'):
        words.extend(strings(json.loads((GAME / f'data/{filename}.json').read_text())))
    atlas = json.loads((GAME / 'data/field_atlas.json').read_text())
    words.extend(site['new_name'] for site in atlas['sites'].values())
    return set(''.join(words).replace('%s', '').replace('%d', '').replace('\n', ''))


def set_pen_spacing(font, original_letters):
    """Stable contextual positioning keeps identical records identical on re-opening."""
    names = sorted({name for code, name in font.getBestCmap().items()
                    if 0x4E00 <= code <= 0x9FFF or chr(code).isdecimal()})
    # New atlas glyphs must not change the placement of the original journal lettering.
    cmap = font.getBestCmap()
    original = {cmap[ord(c)] for c in original_letters if ord(c) in cmap}
    book_names = [name for name in names if name in original]
    atlas_names = [name for name in names if name not in original]
    groups = [book_names[i::3] + atlas_names[i::3] for i in range(3)]
    features = ['languagesystem DFLT dflt;', 'languagesystem hani dflt;', 'languagesystem latn dflt;']
    for i, group in enumerate(groups):
        features.append(f"@lead{i} = [{' '.join(group)}];")
    features.append("@letters = [@lead0 @lead1 @lead2];")
    features.append("feature kern {")
    em = font['head'].unitsPerEm
    for i, (x, y, advance) in enumerate([(-.012, .032, -.034), (.008, -.029, -.020), (.004, .009, -.052)]):
        adjustments = ' '.join(str(round(quantity * em)) for quantity in (x, y, advance, 0))
        features.append(f"pos @lead{i} @letters' <{adjustments}>;")
    features.append("} kern;")
    addOpenTypeFeaturesFromString(font, '\n'.join(features), tables=['GPOS'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('font', type=Path)
    args = parser.parse_args()
    font = TTFont(args.font, recalcTimestamp=False)
    book_letters = reading_characters()
    characters = book_letters | map_characters()
    missing = sorted(ord(c) for c in characters if ord(c) not in font.getBestCmap())
    if missing:
        parser.error('missing ' + ', '.join(f'U+{n:04X}' for n in missing))
    options = subset.Options()
    options.name_IDs = ['*']
    options.name_languages = ['*']
    cutter = subset.Subsetter(options=options)
    cutter.populate(text=''.join(sorted(characters)))
    cutter.subset(font)
    set_pen_spacing(font, book_letters)
    names = font['name']
    # Give the subset its own family while retaining attribution and the OFL.
    replacements = {1: 'Visit Hand', 3: 'Upstream Visit Hand 1.0', 4: 'Visit Hand Regular',
                    6: 'VisitHand-Regular', 16: 'Visit Hand', 17: 'Regular'}
    for item in list(names.names):
        if item.nameID in replacements:
            names.setName(replacements[item.nameID], item.nameID, item.platformID, item.platEncID, item.langID)
    font.save(OUT / 'visit_hand.ttf')


if __name__ == '__main__':
    main()
