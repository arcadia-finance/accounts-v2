import functools
import hashlib
import json
import pathlib
import re
import sys

ROOT = pathlib.Path.cwd()
LEAN = ROOT / "test/symbolic/lean"
DIGESTS = LEAN / "references.json"

HEADER = re.compile(r"/-!(.*?)-/", re.DOTALL)
COMMENT = re.compile(r"/-.*?-/|--[^\n]*", re.DOTALL)
DEFINITION = re.compile(
    r"^(?:\w+ )*(?:def|structure|inductive|abbrev) .*?(?=\n\n\S|\nend |\Z)", re.DOTALL | re.MULTILINE
)
STATEMENT = re.compile(r"^(?:\w+ )*theorem .*?(?= := by\b| :=\n|\n  \| |\n\n|\Z)", re.DOTALL | re.MULTILINE)
FUNCTION = re.compile(r"\bfunction\s+(\w+)\s*\(")
IMPORT = re.compile(r"\bfrom\s+\"(\.[^\"]+)\"")
PROOF = re.compile(r"`(prove_\w+)`")
CITATION = re.compile(r"([\w/.\-]+\.(?:sol|lean)):(\d+) `([\w.]+)`")
CODE = re.compile(r"`([\w.\-]+/[\w/.\-]+\.sol)`|`(\w+)` \((:\d[^)]*)\)")
CONTRACT = re.compile(r"\b(?:contract|library)\s+(\w+)\s*(?:is\s+([^{]*))?(?={)")
CALLABLE = re.compile(r"\b(?:(?:function|modifier)\s+(\w+)|(constructor|receive|fallback)(?=\s*\())")
VARIABLE = re.compile(
    r"(?<=[;{}])\s*(?:mapping\s*\([^;]*\)|[\w.]+(?:\[\w*\])*)((?:\s+(?:public|internal|private|constant|immutable"
    r"|transient|override))*)\s+(\w+)\s*(?=[=;])"
)
INDEX = r"\[[^\[\]]*(?:\[[^\[\]]*\][^\[\]]*)*\]"
TARGET = rf"(?<![\w.])(\w+)((?:\([^()]*\))?(?:{INDEX}|\.\w+)*)"
WRITE = re.compile(
    rf"(?:\+\+|--|\bdelete\s+){TARGET}|{TARGET}(?:\s*(?:=(?![=>])|(?:[-+*/%|&^]|<<|>>)=|\+\+|--)|\.(?:push|pop)\()"
)
TUPLE = re.compile(r"\(([^()]*,[^()]*)\)\s*=(?!=)")
LOCAL = r"(?!return\b|delete\b|else\b|storage\b)\b[\w.]+(?:\[[^\]]*\])*(?:\s+(?:memory|calldata|payable))?"
OPCODE = re.compile(r"\b(sstore|tstore|delegatecall|callcode|selfdestruct)\b")
SOURCE = re.compile(r"`?((?:src|lib|test)/[\w/.\-]*\w)|`([A-Z]\w+)`|:(\d+)(?:-(\d+))?\b")


def read(path):
    text = re.sub(r"/\*.*?\*/", lambda match: "\n" * match[0].count("\n"), path.read_text(), flags=re.DOTALL)
    return re.sub(r"//[^\n]*", "", text)


def source(path, first, last):
    lines = read(path).split("\n")
    return "\n".join(lines[int(first) - 1 : int(last or first)]) if int(last or first) <= len(lines) else ""


def digest(*parts):
    return hashlib.sha256(re.sub(r"\s+", "", "".join(parts)).encode()).hexdigest()[:8]


def block(text, start):
    end = re.compile(r"[{;]").search(text, start).start()
    depth = int(text[end] == "{")
    while depth:
        end += 1
        depth += (text[end] == "{") - (text[end] == "}")
    return text[start : end + 1]


@functools.cache
def functions(path):
    text, found = read(path), {}
    for match in FUNCTION.finditer(text):
        found[match[1]] = found.get(match[1], "") + block(text, match.start())
    return found


@functools.cache
def imports(path):
    paths = [(path.parent / name).resolve() for name in IMPORT.findall(read(path))]
    return [path for path in paths if "symbolic" in path.parts]


def closure(path, name):
    paths = [path.resolve()]
    for file in paths:
        paths += [found for found in dict.fromkeys(imports(file)) if found not in paths]
    files = [functions(file) for file in paths]
    known, names, parts = set().union(*files), [name, "setUp"], []
    for called in names:
        parts.append("".join(found.get(called, "") for found in files))
        names += sorted(set(re.findall(r"\b(\w+)\s*\(", parts[-1])) & known - set(names))
    return "".join(parts)


def references(text, proofs, contracts):
    code = COMMENT.sub("", text)
    found = {"definitions": digest(*DEFINITION.findall(code)), "statements": digest(*STATEMENT.findall(code))}
    for name in PROOF.findall(text):
        files = [path for path in proofs if name in functions(path)]
        found[name] = digest(*(closure(path, name) for path in files)) if files else None
    path = None
    for named, contract, first, last in SOURCE.findall("".join(HEADER.findall(text))):
        if first:
            lines = source(path, first, last)
            found[f"{path.relative_to(ROOT)}:{first}-{last or first}"] = digest(lines) if lines.strip() else None
        elif named:
            path = ROOT / named
            if named.startswith("test/"):
                files = sorted(path.rglob("*.sol")) if path.is_dir() else [path]
                found[named] = digest(*map(read, files)) if files else None
        elif contract in contracts:
            (path,) = contracts[contract]
    return found


def getters(body):
    while (flat := re.sub(r"(?<!^){[^{}]*}", ";", body)) != body:
        body = flat
    return {f"{name}()": " ".join(kind.split()) for kind, name in VARIABLE.findall(body) if "public" in kind}


def writes(code, body):
    pointers = dict(re.findall(r"\bstorage\s+(\w+)\s*=\s*(\w+)", body))
    body = re.sub(r"\bstorage\s+\w+\s*=", "", body)
    targets = [(a or c, b or d) for a, b, c, d in WRITE.findall(body)]
    targets += [found for tuple in TUPLE.findall(body) for found in re.findall(rf"(?:^|,)\s*{TARGET}\s*(?=,|$)", tuple)]
    for name, path in targets:
        if not re.search(rf"{LOCAL}\s+{name}\b", code):
            yield pointers.get(name, name) + re.sub(rf"\([^()]*\)|{INDEX}", "", path)
    yield from OPCODE.findall(body)


def surface(bases, body):
    found = ({"is": bases} if bases else {}) | getters(body)
    for match in CALLABLE.finditer(body):
        code, called = block(body, match.start()), match[1] or match[2]
        header = re.match(r"[^{;]*", code)[0]
        parts = re.match(r"[^(]*\(([^()]*)\)(.*?)(?:\breturns\b|$)", " ".join(header.split()))
        if parts and re.search(r"\b(external|public)\b", parts[2]):
            types = ",".join(part.split()[0] for part in parts[1].split(",") if part.strip())
            found[f"{called}({types})"] = parts[2].strip()
        for target in writes(code, code[len(header) :]):
            found.setdefault(target, []).append(called)
    return found


def cited(path, line, name):
    file = ROOT / path
    lines = file.read_text().split("\n") if file.is_file() else []
    return 0 < line <= len(lines) and re.search(
        rf"(function|theorem|lemma|def)\s+{name.split('.')[-1]}\b", lines[line - 1]
    )


def misplaced(line):
    path = None
    for named, name, ranges in CODE.findall(line):
        path = named or path
        for first, last in re.findall(r":(\d+)(?:-(\d+))?", ranges):
            if path and not re.search(rf"\b{name}\b", source(ROOT / path, first, last)):
                yield f"{path}:{first} is not {name}"


def main():
    proofs = sorted((ROOT / "test/symbolic").rglob("*.sol"))
    contracts = {}
    for path in sorted((ROOT / "src").rglob("*.sol")):
        contracts.setdefault(path.stem, []).append(path)
    modules = [path for path in sorted(LEAN.glob("*/*.lean")) if ".lake" not in path.parts]
    found = {f"{path.stem}.lean": references(path.read_text(), proofs, contracts) for path in modules}
    for path in sorted((ROOT / "src").rglob("*.sol")):
        text = read(path)
        for match in CONTRACT.finditer(text):
            if listed := surface(" ".join((match[2] or "").split()), block(text, match.end())):
                found[f"{path.relative_to(ROOT)} {match[1]}"] = listed
    if sys.argv[1:] == ["--write"]:
        DIGESTS.write_text(json.dumps(found, indent=2) + "\n")
    known = json.loads(DIGESTS.read_text())

    failures = []
    for module in sorted(set(found) | set(known)):
        now, then = found.get(module, {}), known.get(module, {})
        for name in sorted(set(now) | set(then)):
            if name in now and now[name] is None:
                failures.append(f"{module}: {name} does not exist")
            elif now.get(name) != then.get(name):
                failures.append(f"{module}: {name} changed")
    names = set().union(*map(functions, proofs))
    for path in sorted((ROOT / "docs").rglob("*.md")):
        text = path.read_text()
        failures += [f"{path.relative_to(ROOT)}: {wrong}" for line in text.split("\n") for wrong in misplaced(line)]
        failures += [
            f"{path.relative_to(ROOT)}: {name} does not exist" for name in PROOF.findall(text) if name not in names
        ]
        failures += [
            f"{path.relative_to(ROOT)}: {file}:{line} is not {name}"
            for file, line, name in CITATION.findall(text)
            if not cited(file, int(line), name)
        ]
    print("\n".join(failures) or f"{sum(map(len, found.values()))} references unchanged")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
