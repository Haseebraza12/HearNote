"""Measure TinyASR word errors and real-time factor on local audio."""
import argparse
import gzip
import json
from pathlib import Path
import subprocess
import tempfile
import time
import unicodedata


def normalize(text):
    return ''.join(' ' if unicodedata.category(c).startswith('P') else c
                   for c in unicodedata.normalize('NFC', text.casefold())).split()


def errors(ref, hyp):
    row = list(range(len(hyp)+1))
    for i, word in enumerate(ref):
        following = [i+1]
        for j, other in enumerate(hyp):
            following.append(min(following[-1]+1, row[j+1]+1, row[j]+(word != other)))
        row = following
    return row[-1]


def commits(events):
    for line in events:
        for event in json.loads(line):
            if event['type'] == 'commit':
                yield ' '.join(w['text'] for w in event['words'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('binary', type=Path)
    parser.add_argument('clip', type=Path, help='16 kHz signed 16-bit mono little-endian PCM')
    parser.add_argument('language')
    parser.add_argument('reference')
    parser.add_argument('--eco', action='store_true')
    parser.add_argument('--repeat', type=int, default=1)
    args = parser.parse_args()
    if args.repeat < 1:
        parser.error('repeat must be positive')
    pack = 'hi-mr-ur.tzf' if args.language.split('-')[0] in ['hi', 'mr', 'ur'] else 'en-ru-uk.tzf'
    assets = Path('android/app/src/main/assets/tinyasr')
    with tempfile.TemporaryDirectory() as tmp:
        def unpack(name):
            dest = Path(tmp)/name
            with gzip.open(assets/(name+'.gz')) as src:
                dest.write_bytes(src.read())
            return dest
        command = [args.binary.resolve(), unpack(pack), args.language, unpack('silero_vad.onnx'), str(int(args.eco))]
        audio = subprocess.check_output(['ffmpeg', '-loglevel', 'error', '-f', 's16le', '-ar', '16000',
                                         '-i', args.clip, '-f', 'f32le', '-'])
        with tempfile.TemporaryFile() as output:
            start = time.monotonic()
            with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=output) as child:
                for _ in range(args.repeat):
                    child.stdin.write(audio)
                child.stdin.close()
                if child.wait():
                    raise RuntimeError('Decoder failed')
            elapsed = time.monotonic()-start
            output.seek(0)
            words = normalize(' '.join(commits(output)))
        ref = normalize(args.reference)*args.repeat
        seconds = len(audio)*args.repeat/64000
        print(f'{seconds:.1f}s in {elapsed:.2f}s. RTF {elapsed/seconds:.3f}. {len(words)} words.')
        if ref == words:
            print('WER 0%')
        elif len(ref)*len(words) <= 30000000:
            print(f'WER {errors(ref,words)/len(ref):.1%}')
        else:
            print('Edit distance skipped for large input')
