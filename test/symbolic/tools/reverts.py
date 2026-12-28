import os
import pathlib
import re
import sys

ROOT = pathlib.Path.cwd()
PROOFS = ROOT / "test/symbolic"
OUT = ROOT / "out/reverts"

CONTRACT = re.compile(r"^(abstract\s+)?contract\s+(\w+)(?:\s+is\s+([^{]*))?\s*\{", re.MULTILINE)
PROOF = re.compile(r"function\s+(prove_\w+)\s*\((.*?)\)\s*(?:public|external)", re.DOTALL)
TYPE = re.compile(r"^(?:abstract\s+)?(?:struct|enum|contract|interface|library|type)\s+(\w+)", re.MULTILINE)
IMPORT = re.compile(r'import\s*\{([^}]*)\}\s*from\s*"([^"]+)"')


def split(parameters):
    parts, depth = [""], 0
    for char in re.sub(r"\s+", " ", parameters):
        depth += (char in "([") - (char in ")]")
        if char == "," and depth == 0:
            parts.append("")
        else:
            parts[-1] += char
    return [part.strip() for part in parts if part.strip()]


def types(path, text):
    found = {name: (name, os.path.relpath(path, OUT)) for name in TYPE.findall(text)}
    for names, source in IMPORT.findall(text):
        if source.startswith("."):
            source = os.path.relpath((path.parent / source).resolve(), OUT)
        for name in names.split(","):
            if name.strip():
                found[name.split()[-1]] = (name.strip(), source)
    return found


def lineage(name, contracts):
    parents = [parent for parent in contracts[name]["parents"] if parent in contracts]
    return [ancestor for parent in parents for ancestor in lineage(parent, contracts)] + [name]


def wrapper(name, contracts):
    family = [contracts[ancestor] for ancestor in lineage(name, contracts)]
    proofs = {proof: split(parameters) for contract in family for proof, parameters in contract["proofs"]}
    known = {alias: source for contract in family for alias, source in contract["types"].items()}
    used = {re.match(r"\w+", parameter).group() for parameters in proofs.values() for parameter in parameters}
    imports = {known[alias] for alias in used if alias in known} | {
        (name, os.path.relpath(contracts[name]["path"], OUT))
    }
    lines = [
        "pragma solidity ^0.8.0;",
        *(f'import {{ {alias} }} from "{source}";' for alias, source in sorted(imports)),
    ]
    lines.append(f"contract {name}_Reverts is {name} {{")
    for proof, parameters in proofs.items():
        declared = [
            re.sub(r"\bcalldata\b", "memory", re.sub(r"\s*\w+$", "", p)) + f" a{i}" for i, p in enumerate(parameters)
        ]
        arguments = ", ".join(f"a{i}" for i in range(len(parameters)))
        lines.append(f"    function {proof.replace('prove_', 'prove_reverts_', 1)}({', '.join(declared)}) public {{")
        lines.append(
            f"        (bool ok, bytes memory data) = address(this).call(abi.encodeCall(this.{proof}, ({arguments})));"
        )
        # A failed vm.assume reverts with 15 bytes.
        lines.append("        assert(ok || data.length == 15);\n    }")
    return proofs, "\n".join([*lines, "}", ""])


def main():
    contracts = {}
    for path in sorted(PROOFS.rglob("*.sol")):
        text = re.sub(r"//[^\n]*|/\*.*?\*/", "", path.read_text(), flags=re.DOTALL)
        heads = list(CONTRACT.finditer(text))
        for head, end in zip(heads, [*(head.start() for head in heads[1:]), len(text)]):
            contracts[head.group(2)] = {
                "abstract": bool(head.group(1)),
                "parents": re.findall(r"\w+", head.group(3) or ""),
                "path": path,
                "proofs": PROOF.findall(text[head.end() : end]),
                "types": types(path, text),
            }
    OUT.mkdir(parents=True, exist_ok=True)
    for path in OUT.glob("*.t.sol"):
        path.unlink()
    wrapped, count = set(), 0
    for name, contract in contracts.items():
        proofs, text = wrapper(name, contracts)
        if contract["abstract"] or not proofs:
            continue
        (OUT / f"{name}.t.sol").write_text(text)
        wrapped |= set(proofs)
        count += len(proofs)
    missing = {proof for contract in contracts.values() for proof, _ in contract["proofs"]} - wrapped
    print(f"{count} wrappers for {len(wrapped)} proofs, without a wrapper: {sorted(missing) or 'none'}")
    return bool(missing)


if __name__ == "__main__":
    sys.exit(main())
