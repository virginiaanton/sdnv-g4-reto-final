#!/usr/bin/env python3
"""Marca una historia como Hecho (o la devuelve a Pendiente) en todos los sitios donde aparece.

Uso:
  python3 scripts/us-done.py 10            # US-10 -> Hecho
  python3 scripts/us-done.py US-10 21      # varias a la vez
  python3 scripts/us-done.py --undo 10     # vuelve a Pendiente

Sitios que actualiza:
- la fila de la historia en las tablas de tareas.md, fases.md e historias/persona-*.md (columna Estado);
- la línea "**Estado:**" que hay bajo el título de la historia (historias/*.md, o plan.md para US-33, US-40 y US-41).
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FILES = [ROOT / "tareas.md", ROOT / "fases.md", ROOT / "plan.md", *sorted((ROOT / "historias").glob("*.md"))]
DONE, TODO = "Hecho", "Pendiente"


def parse_id(arg: str) -> str:
    m = re.fullmatch(r"(?i)(?:us-?)?(\d{1,2})", arg.strip())
    if not m:
        sys.exit(f"Número de historia no válido: {arg!r} (usa 10, 02 o US-10)")
    return f"{int(m.group(1)):02d}"


def update(num: str, old: str, new: str) -> int:
    # Fila de tabla: empieza por "|", contiene "[US-NN · " y termina en "| Pendiente |"
    row = re.compile(rf"^(\|.*\[US-{num} · .*\| ){old}( \|)$", re.M)
    anchor = f'<a id="us-{num}"></a>'
    changes = 0
    for path in FILES:
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        new_text, n = row.subn(rf"\g<1>{new}\g<2>", text)
        changes += n
        # Línea de estado: la primera "**Estado:** ..." en las 4 líneas siguientes al ancla
        lines = new_text.split("\n")
        for i, line in enumerate(lines):
            if line.strip() == anchor:
                for j in range(i + 1, min(i + 5, len(lines))):
                    if lines[j].startswith(f"**Estado:** {old}"):
                        lines[j] = lines[j].replace(f"**Estado:** {old}", f"**Estado:** {new}", 1)
                        changes += 1
                        break
        new_text = "\n".join(lines)
        if new_text != text:
            path.write_text(new_text, encoding="utf-8")
            print(f"  {path.relative_to(ROOT)}")
    return changes


def main() -> None:
    args = sys.argv[1:]
    undo = "--undo" in args
    ids = [a for a in args if a != "--undo"]
    if not ids:
        sys.exit(__doc__)
    old, new = (DONE, TODO) if undo else (TODO, DONE)
    for num in map(parse_id, ids):
        print(f"US-{num}: {old} -> {new}")
        n = update(num, old, new)
        if n == 0:
            print(f"  no ha cambiado nada (US-{num} no existe o ya está en {new})")
        else:
            print(f"  {n} marcas actualizadas")
            if not undo:
                print("  recuerda: una o dos líneas para la memoria y las capturas en docs/capturas/")


if __name__ == "__main__":
    main()
