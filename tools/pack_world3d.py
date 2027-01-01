"""world3d를 더블클릭으로 열리는 HTML 한 장으로 묶는다. 사용: python3 tools/pack_world3d.py <esbuild 경로> <출력 파일>"""
import base64, pathlib, re, subprocess, sys

root = pathlib.Path(__file__).resolve().parent.parent / 'world3d'
js = subprocess.run([sys.argv[1], str(root / 'js/main.js'), '--bundle', '--minify', '--format=iife', '--charset=utf8',
                     f'--alias:three={root / "vendor/three.module.min.js"}'], check=True, capture_output=True, text=True).stdout
css = re.sub(r'url\((fonts/[^)]+)\)', lambda m: 'url(data:font/woff2;base64,' + base64.b64encode((root / m[1]).read_bytes()).decode() + ')', (root / 'style.css').read_text())
html = (root / 'index.html').read_text()
html = re.sub(r'<script type="importmap">.*?</script>\n', '', html)
html = html.replace('<link rel="stylesheet" href="style.css">', '<style>' + css + '</style>')
html = html.replace('<script type="module" src="js/main.js"></script>', '<script>' + js.replace('</script', '<\\/script') + '</script>')
pathlib.Path(sys.argv[2]).write_text(html)
