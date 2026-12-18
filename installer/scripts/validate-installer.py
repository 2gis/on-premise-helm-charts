#!/usr/bin/env python3
"""Проверяет state-файлы installer'а.

Проверки:
  - ingressPaths в labels совпадает с ingress-формами шаблонов чарта
    (для внешних чартов без локальных шаблонов label не сверяется);
  - файлы .set.yaml / .set.yaml.gotmpl / .values.yaml.gotmpl подключены
    в соответствующие секции set / setTemplate / values;
  - values/_common.values.yaml.gotmpl и values/_common.set.yaml.gotmpl
    подключены ко всем релизам и стоят в правильном порядке.

Usage: python3 installer/scripts/validate-installer.py [--group core]
Exit: 0 — ошибок нет; 1 — есть ошибки.
"""
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SERVICES_DIR = ROOT / 'installer/helmfile/services'
CHARTS_DIR = ROOT / 'charts'

SECTION_RE = re.compile(r'^    (values|set|setTemplate|secrets|hooks):\s*$')


def classify_values(line: str):
    """Слой values-строки (rank — порядок слоёв)."""
    if 'dgctl/auto_values' in line:
        return 0, 'auto-values'
    if 'values/dgctl.yaml.gotmpl' in line:
        return 1, 'dgctl'
    if 'values/ingressAnnotations.yaml.gotmpl' in line:
        return 2, 'ingress-annotations'
    if 'values/ingressAnnotations/' in line:
        return 3, 'ingress-annotations-overlay'
    if 'values/_common.values.yaml.gotmpl' in line:
        return 5, 'generic-values-slot'
    if re.search(r'values/[\w-]+/[\w-]+/_common\.yaml\.gotmpl', line):
        return 6, 'consumer-common'
    if re.search(r'values/[\w-]+/[\w-]+/[^/]*\.yaml\.gotmpl', line) and (
        '%s' in line or '.Environment.Name' in line
    ):
        return 7, 'consumer-env'
    if re.search(r'values/[\w-]+(?:/[\w-]+)?\.yaml\.gotmpl', line):
        return 4, 'vendor-shared'
    return None, None


def split_sections(text: str):
    """[(section, text), ...] — все секции всех релизов по порядку."""
    out, name, buf = [], None, []
    for ln in text.splitlines(keepends=True):
        m = SECTION_RE.match(ln)
        if m:
            if name:
                out.append((name, ''.join(buf)))
            name, buf = m.group(1), [ln]
        elif name is not None:
            buf.append(ln)
    if name:
        out.append((name, ''.join(buf)))
    return out


def chart_of(text: str):
    m = re.search(r'chart:\s*\{\{[^}]*\}\}/([\w-]+)', text)
    return m.group(1) if m else None


def chart_shapes(chart: str):
    """Формы ingress, реально используемые chart-шаблонами (None = чарт внешний/отсутствует)."""
    d = CHARTS_DIR / chart / 'templates'
    if not d.is_dir():
        return None
    shapes = set()
    for f in sorted(d.rglob('*.yaml')):
        t = f.read_text()
        if 'generic-chart.ingress.tpl' in t:
            shapes.add('ingress')
        if 'ingress' in f.name:
            for m in re.finditer(r'\.Values\.((?:[\w-]+\.)*)ingress\b', t):
                shapes.add((m.group(1) or '') + 'ingress')
    return shapes


def check_service(path: Path):
    text = path.read_text()
    problems = []
    notes = []

    # 1. кросс-чек ingressPaths ↔ chart-шаблоны (по каждому релизу файла)
    releases = re.split(r'(?m)^(?=  - name:)', text)
    release_blocks = [b for b in releases if b.startswith('  - name:')] or [text]
    checked_charts = {}
    for blk in release_blocks:
        m = re.search(r'ingressPaths: "([^"]*)"', blk)
        shapes = [s.strip() for s in m.group(1).split(',') if s.strip()] if m else None
        chart = chart_of(blk)
        local_shapes = chart_shapes(chart) if chart else None
        if chart:
            checked_charts[chart] = sorted(shapes) if shapes else []
        if chart is None or local_shapes is None:
            if shapes:
                notes.append(f'внешний чарт {chart or "oci"}: формы {shapes} локально не проверить')
        elif local_shapes:
            if shapes is None:
                problems.append(
                    f'нет ingressPaths label, chart {chart} использует формы {sorted(local_shapes)}'
                )
            else:
                unknown = sorted(set(shapes) - local_shapes)
                missing = sorted(local_shapes - set(shapes))
                if unknown:
                    problems.append(
                        f'формы {unknown} не найдены в chart {chart} (chart: {sorted(local_shapes)})'
                    )
                if missing:
                    problems.append(
                        f'формы {missing} chart {chart} не перечислены в ingressPaths'
                    )
                if not shapes:
                    problems.append('ingressPaths label пуст')
        else:
            if shapes:
                problems.append(
                    f'ingressPaths задан, но chart {chart} не использует ingress ({shapes})'
                )

    sections = split_sections(text)
    st_texts = [t for n, t in sections if n == 'setTemplate']
    set_texts = [t for n, t in sections if n == 'set']
    vals_texts = [t for n, t in sections if n == 'values']

    # 2. секция ↔ расширение файла
    for t in set_texts:
        if '.set.yaml.gotmpl' in t:
            problems.append('.set.yaml.gotmpl в секции set (ожидается setTemplate)')
        if '.values.yaml.gotmpl' in t:
            problems.append('.values.yaml.gotmpl в секции set (ожидается values)')
    for t in st_texts:
        if re.search(r'\.set\.yaml(?!\.gotmpl)', t):
            problems.append('.set.yaml в секции setTemplate (ожидается set)')
        if '.values.yaml.gotmpl' in t:
            problems.append('.values.yaml.gotmpl в секции setTemplate (ожидается values)')

    # 3. общие слоты и их порядок
    generic_val_blocks = 0
    for vi, vt in enumerate(vals_texts):
        ranked = []
        for ln in vt.splitlines():
            r, name = classify_values(ln)
            if r is not None:
                ranked.append((r, name, ln.strip()))
        if not ranked:
            continue
        # блок values из templates: (только dgctl) — не релиз
        if not any(name in ('vendor-shared', 'generic-values-slot', 'consumer-common', 'consumer-env')
                   for _, name, _ in ranked):
            continue
        generic_idx = [i for i, (r, _, _) in enumerate(ranked) if r == 5]
        if not generic_idx:
            problems.append(
                f'values/_common.values.yaml.gotmpl не подключён (values/_common.values.yaml.gotmpl не в values, блок #{vi + 1})'
            )
            continue
        generic_val_blocks += 1
        if len(generic_idx) != 1:
            problems.append(f'values/_common.values.yaml.gotmpl повторяется в values-блоке #{vi + 1}')
        gi = generic_idx[0]
        vendor_before = [i for i, (r, _, _) in enumerate(ranked) if r == 4 and i < gi]
        if not vendor_before:
            problems.append(f'values/_common.values.yaml.gotmpl идёт до shared values инсталлятора (блок #{vi + 1})')
        consumer_before = [name for i, (r, name, _) in enumerate(ranked) if r in (6, 7) and i < gi]
        if consumer_before:
            problems.append(
                f'values/_common.values.yaml.gotmpl идёт после пользовательских слоёв {consumer_before} (блок #{vi + 1})'
            )

    generic_set_blocks = 0
    for si, st in enumerate(st_texts):
        if 'values/_common.set.yaml.gotmpl' not in st:
            problems.append(
                f'values/_common.set.yaml.gotmpl не подключён (values/_common.set.yaml.gotmpl не в setTemplate, блок #{si + 1})'
            )
            continue
        generic_set_blocks += 1
        if st.count('values/_common.set.yaml.gotmpl') != 1:
            problems.append(f'values/_common.set.yaml.gotmpl повторяется в setTemplate-блоке #{si + 1}')
        gpos = st.index('values/_common.set.yaml.gotmpl')
        for pat, label in (
            (r'values/[\w-]+/[\w-]+/_common\.set\.yaml\.gotmpl', 'common сервиса'),
            (r'values/[\w-]+/[\w-]+/[^/"]*\.set\.yaml\.gotmpl', '<env> сервиса'),
        ):
            for mm in re.finditer(pat, st):
                if mm.start() < gpos:
                    problems.append(
                        f'values/_common.set.yaml.gotmpl идёт после {label} в setTemplate-блоке #{si + 1}'
                    )

    if problems:
        return 'FAIL', problems + notes
    detail = [f'chart={c} forms={f}' for c, f in checked_charts.items()] if checked_charts else []
    detail += notes
    if not detail:
        detail = ['внешний/без локального чарта']
    return 'OK', detail


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--group', default=None, help='фильтр по label group (напр. core)')
    args = ap.parse_args()

    results = []
    for path in sorted(SERVICES_DIR.rglob('*.yaml.gotmpl')):
        text = path.read_text()
        if args.group and f'group: {args.group}' not in text:
            continue
        status, details = check_service(path)
        results.append((str(path.relative_to(ROOT)), status, details))

    fails = 0
    counts = {}
    for rel, status, details in results:
        counts[status] = counts.get(status, 0) + 1
        print(f'{status:8s} {rel}')
        for d in details:
            print(f'         - {d}')
        if status == 'FAIL':
            fails += 1
    print(
        f'\nИтого: {len(results)} сервисов — '
        + ', '.join(f'{k}={v}' for k, v in sorted(counts.items()))
        + (f'; FAIL={fails}' if fails else '')
    )
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
