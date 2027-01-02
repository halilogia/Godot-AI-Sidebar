#!/usr/bin/env python3
"""Shared architecture fitness-function auditor for Godot 4 / GDScript projects.

Checks ONLY deterministic, zero-noise rules backed by real code structure
(comments, inline comments, and single/multiline string literals are properly
tokenized and ignored). No fixed line-count limits, no cross-module noise, and
no speculative unused-signal warnings.

Universal hard rules (exit code 1 on any violation):
  - relative-node-path: real get_node("..") navigation (use groups/signals).
  - private-access: real cross-object obj._member access (except self/super).
  - core-to-ui-coupling: core modules must not preload/load UI modules.
  - persist-contract: nodes calling add_to_group("persist") implement the
    project's persistence interface (auto-enabled only when the project
    defines func get_persist_key).

Opt-in project rules (via <project>/.arch_audit.json):
  - forbid_core_imports_all_other_modules: forbid any core -> non-core import.
  - forbid_core_symbols / allow_core_symbols: forbid project symbols in core.
  - forbid_direct_mutation: restrict direct state writes to an owner script.
  - forbid_patterns: custom forbidden regex rules.
  - arch_doc: verify architecture markdown documents matching script globs.

Usage:
  python tools/arch_audit.py --project .
  python tools/arch_audit.py --project . --quiet
  python tools/arch_audit.py --projects dir1,dir2 --with-gdlint --json
  python tools/arch_audit.py --scan-root path/to/projects --with-gdlint
  python tools/arch_audit.py --self-test
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path
from typing import Any

DEFAULT_CONFIG: dict[str, Any] = {
    "exclude_prefixes": ["scripts/debug/"],
    "core_modules": ["core", "sim", "cekirdek"],
    "ui_modules": ["ui", "interface", "view"],
    "ignored_private_receivers": [],
    "forbid_core_imports_all_other_modules": False,
    "forbid_core_symbols": [],
    "allow_core_symbols": [],
    "forbid_direct_mutation": [],
    "forbid_patterns": [],
    "persist_methods": None,
    "arch_doc": None,
}

DEFAULT_PERSIST_METHODS = ["func get_persist_key", "func save_state", "func load_state"]
SKIP_DIRS = {
    ".godot",
    "addons",
    "tests",
    "test",
    "archives",
    "archive",
    "build",
    "tools",
    ".agents",
    ".claude",
    "node_modules",
    ".git",
    "screenshots",
}
REL_NODE_PATH_RE = re.compile(r'\bget_node\s*\(\s*["\']\.\.')
PRIVATE_ACCESS_RE = re.compile(r"(?:\b([A-Za-z][A-Za-z0-9_]*)|([)\]]))\._([A-Za-z0-9_]+)")
PERSIST_GROUP_RE = re.compile(r'\badd_to_group\s*\(\s*["\']persist["\']\s*\)')


def tokenize_gd_lines(text: str) -> list[tuple[int, str, str]]:
    """Return (line_no, code_no_comments, code_no_strings) for every line.

    Correctly tracks triple-quoted multiline strings, single-quoted and
    double-quoted strings (with backslash escapes), and inline `#` comments.
    """
    result: list[tuple[int, str, str]] = []
    in_triple: str | None = None

    for idx, line in enumerate(text.splitlines(), 1):
        raw_chars: list[str] = []
        masked_chars: list[str] = []
        i = 0
        n = len(line)
        in_str: str | None = None

        while i < n:
            ch = line[i]
            if in_triple is not None:
                if line.startswith(in_triple, i):
                    raw_chars.append(in_triple)
                    masked_chars.append(in_triple)
                    i += 3
                    in_triple = None
                else:
                    raw_chars.append(" ")
                    masked_chars.append(" ")
                    i += 1
                continue

            if in_str is not None:
                if ch == "\\" and i + 1 < n:
                    raw_chars.append(line[i:i + 2])
                    masked_chars.append("  ")
                    i += 2
                    continue
                if ch == in_str:
                    raw_chars.append(ch)
                    masked_chars.append(ch)
                    in_str = None
                else:
                    raw_chars.append(ch)
                    masked_chars.append(" ")
                i += 1
                continue

            if ch == "#":
                break
            if line.startswith('"""', i) or line.startswith("'''", i):
                q = line[i:i + 3]
                raw_chars.append(q)
                masked_chars.append(q)
                in_triple = q
                i += 3
                continue
            if ch in ('"', "'"):
                raw_chars.append(ch)
                masked_chars.append(ch)
                in_str = ch
                i += 1
                continue

            raw_chars.append(ch)
            masked_chars.append(ch)
            i += 1

        raw_code = "".join(raw_chars)
        masked_code = "".join(masked_chars)
        if raw_code.strip():
            result.append((idx, raw_code, masked_code))
    return result


def load_config(project_dir: Path, explicit_path: Path | None) -> tuple[dict[str, Any], Path | None]:
    cfg = dict(DEFAULT_CONFIG)
    cfg_path = explicit_path if explicit_path is not None else (project_dir / ".arch_audit.json")
    if cfg_path.is_file():
        raw = json.loads(cfg_path.read_text(encoding="utf-8"))
        if not isinstance(raw, dict):
            raise ValueError(f"Config must be a JSON object: {cfg_path}")
        cfg.update(raw)
        return cfg, cfg_path
    if explicit_path is not None:
        raise FileNotFoundError(f"Config file not found: {explicit_path}")
    return cfg, None


def detect_script_roots(project_dir: Path, cfg: dict[str, Any]) -> list[str]:
    roots = cfg.get("script_roots")
    if isinstance(roots, list) and roots:
        return [str(r).replace("\\", "/").strip("/") or "." for r in roots]
    if (project_dir / "scripts").is_dir():
        return ["scripts"]
    if (project_dir / "src").is_dir():
        return ["src"]
    return ["."]


def iter_project_scripts(
    project_dir: Path,
    script_roots: list[str],
    exclude_prefixes: list[str],
) -> tuple[list[tuple[str, Path]], list[tuple[str, Path]]]:
    all_seen: dict[str, Path] = {}
    for root_rel in script_roots:
        base = project_dir if root_rel == "." else (project_dir / root_rel)
        if not base.is_dir():
            continue
        for path in sorted(base.rglob("*.gd")):
            rel_parts = path.relative_to(project_dir).parts
            if any(part in SKIP_DIRS for part in rel_parts[:-1]):
                continue
            rel = path.relative_to(project_dir).as_posix()
            all_seen[rel] = path

    all_scripts = sorted(all_seen.items(), key=lambda item: item[0])
    norm_excludes = [p.replace("\\", "/") for p in exclude_prefixes]
    audited = [
        item for item in all_scripts
        if not any(item[0].startswith(prefix) for prefix in norm_excludes)
    ]
    return audited, all_scripts


def module_of(rel: str, script_roots: list[str]) -> str:
    for root_rel in script_roots:
        if root_rel == ".":
            parts = rel.split("/")
            return parts[0] if len(parts) > 1 else ""
        prefix = root_rel + "/"
        if rel.startswith(prefix):
            parts = rel[len(prefix):].split("/")
            return parts[0] if len(parts) > 1 else ""
    parts = rel.split("/")
    return parts[1] if len(parts) > 1 else ""


def compile_preload_re(script_roots: list[str]) -> re.Pattern[str]:
    named_roots = [re.escape(r) for r in script_roots if r != "."]
    if not named_roots:
        return re.compile(r'\b(?:preload|load)\s*\(\s*["\']res://([^/"\']+)/')
    if "scripts" not in script_roots:
        named_roots.append("scripts")
    if "src" not in script_roots:
        named_roots.append("src")
    joined = "|".join(sorted(set(named_roots)))
    return re.compile(rf'\b(?:preload|load)\s*\(\s*["\']res://(?:{joined})/([^/"\']+)/')


def _normalize_mutation_rules(raw: Any) -> list[dict[str, Any]]:
    if not raw:
        return []
    if isinstance(raw, dict):
        return [raw]
    if isinstance(raw, list):
        return [r for r in raw if isinstance(r, dict)]
    return []


def _record(
    bucket: list[dict[str, Any]],
    rule: str,
    rel: str | None,
    line: int | None,
    detail: str,
) -> None:
    bucket.append({"rule": rule, "file": rel, "line": line, "detail": detail})


def _format_issue(item: dict[str, Any]) -> str:
    if item["file"]:
        loc = f"{item['file']}:{item['line']}" if item["line"] else item["file"]
        return f"{item['rule']}: {loc}: {item['detail']}"
    return f"{item['rule']}: {item['detail']}"


def audit_project(project_dir: Path, explicit_config: Path | None = None) -> dict[str, Any]:
    project_dir = project_dir.resolve()
    cfg, cfg_path = load_config(project_dir, explicit_config)
    script_roots = detect_script_roots(project_dir, cfg)
    exclude_prefixes = [str(p) for p in cfg.get("exclude_prefixes", [])]
    core_modules = set(str(m) for m in cfg.get("core_modules", []))
    ui_modules = set(str(m) for m in cfg.get("ui_modules", []))
    ignored_receivers = {"self", "super"} | set(str(r) for r in cfg.get("ignored_private_receivers", []))
    forbid_core_all = bool(cfg.get("forbid_core_imports_all_other_modules", False))
    forbid_core_symbol_res = [re.compile(str(p)) for p in cfg.get("forbid_core_symbols", [])]
    allow_core_symbol_res = [re.compile(str(p)) for p in cfg.get("allow_core_symbols", [])]
    mutation_rules = _normalize_mutation_rules(cfg.get("forbid_direct_mutation"))
    compiled_mutations = [
        (
            str(r.get("rule", "direct-state-mutation")),
            str(r.get("file_except", "")).replace("\\", "/"),
            [re.compile(str(p)) for p in r.get("patterns", [])],
        )
        for r in mutation_rules
    ]
    forbid_pattern_res = [
        (str(item.get("rule", "forbid-pattern")), re.compile(str(item["pattern"])))
        for item in cfg.get("forbid_patterns", [])
        if isinstance(item, dict) and item.get("pattern")
    ]

    audited, all_scripts = iter_project_scripts(project_dir, script_roots, exclude_prefixes)
    preload_re = compile_preload_re(script_roots)

    tokenized_all: dict[str, list[tuple[int, str, str]]] = {}
    for rel, path in all_scripts:
        tokenized_all[rel] = tokenize_gd_lines(path.read_text(encoding="utf-8", errors="replace"))

    cfg_persist = cfg.get("persist_methods")
    if isinstance(cfg_persist, list):
        persist_methods: list[str] | None = [str(m) for m in cfg_persist]
    elif any("func get_persist_key" in raw for lines in tokenized_all.values() for _, raw, _ in lines):
        persist_methods = list(DEFAULT_PERSIST_METHODS)
    else:
        persist_methods = None

    errors: list[dict[str, Any]] = []

    for rel, _path in audited:
        mod = module_of(rel, script_roots)
        tok_lines = tokenized_all[rel]
        joined_raw = "\n".join(raw for _, raw, _ in tok_lines)

        for idx, raw_code, masked_code in tok_lines:
            stripped = raw_code.strip()

            # 1. Real relative get_node("..") call (call keyword must be outside strings)
            if "get_node" in masked_code and REL_NODE_PATH_RE.search(raw_code):
                _record(errors, "relative-node-path", rel, idx, stripped[:95])

            # 2. Real cross-object private member access (comments + strings stripped)
            for match in PRIVATE_ACCESS_RE.finditer(masked_code):
                obj = match.group(1) or match.group(2)
                member = match.group(3)
                if obj not in ignored_receivers and not member.startswith("_"):
                    label = f"{obj}._{member}" if match.group(1) else f"<expr>{obj}._{member}"
                    _record(errors, "private-access", rel, idx, label)

            # 3. Real core coupling via preload/load (keyword must be outside strings)
            if mod in core_modules and ("preload" in masked_code or "load" in masked_code):
                for match in preload_re.finditer(raw_code):
                    target_mod = match.group(1)
                    if target_mod not in core_modules:
                        if forbid_core_all:
                            _record(errors, "core-coupling", rel, idx, f"core imports {target_mod}")
                        elif target_mod in ui_modules:
                            _record(errors, "core-to-ui-coupling", rel, idx, f"{mod} imports {target_mod}")

            # 3b. Opt-in forbidden symbols inside core (strings + comments stripped)
            if mod in core_modules and forbid_core_symbol_res:
                for sym_re in forbid_core_symbol_res:
                    if sym_re.search(masked_code) and not any(allow_re.search(masked_code) for allow_re in allow_core_symbol_res):
                        _record(errors, "core-coupling", rel, idx, stripped[:95])
                        break

            # 4. Opt-in direct state mutation outside owner script (strings + comments stripped)
            for rule_name, file_except, pat_list in compiled_mutations:
                if file_except and rel == file_except:
                    continue
                if any(pat.search(masked_code) for pat in pat_list):
                    _record(errors, rule_name, rel, idx, stripped[:95])

            # 5. Opt-in forbidden patterns (strings + comments stripped)
            for rule_name, pat in forbid_pattern_res:
                if pat.search(masked_code):
                    _record(errors, rule_name, rel, idx, stripped[:95])

        # 6. Persist contract (checked only against real tokenized code)
        if persist_methods and any("add_to_group" in masked and PERSIST_GROUP_RE.search(raw) for _, raw, masked in tok_lines):
            missing = [m.split()[-1] for m in persist_methods if not re.search(rf"\b{re.escape(m)}\b", joined_raw)]
            if missing:
                _record(errors, "persist-contract", rel, None, f"missing {', '.join(missing)}")

    # 7. Opt-in architecture doc sync check
    arch_cfg = cfg.get("arch_doc")
    if isinstance(arch_cfg, dict) and arch_cfg.get("path"):
        arch_path = project_dir / str(arch_cfg["path"])
        if arch_path.is_file():
            arch_text = arch_path.read_text(encoding="utf-8", errors="replace")
            arch_lower = arch_text.lower()
            for check in arch_cfg.get("checks", []):
                if not isinstance(check, dict) or not check.get("glob"):
                    continue
                mode = str(check.get("mode", "stem"))
                suffix = str(check.get("suffix", ""))
                ci = bool(check.get("case_insensitive", False))
                haystack = arch_lower if ci else arch_text
                for matched in sorted(project_dir.glob(str(check["glob"]))):
                    stem = matched.stem
                    if mode == "strip_suffix" and suffix:
                        token = stem.removesuffix(suffix)
                        cmp_tok = token.lower() if ci else token
                        if cmp_tok not in haystack:
                            _record(errors, "arch-doc-drift", None, None, f"'{token}' not documented in {arch_cfg['path']}")
                    else:
                        cmp_tok = stem.lower() if ci else stem
                        if cmp_tok not in haystack and cmp_tok.replace("_", "") not in haystack:
                            rel_m = matched.relative_to(project_dir).as_posix()
                            _record(errors, "arch-doc-drift", None, None, f"{rel_m} not documented in {arch_cfg['path']}")
        else:
            _record(errors, "arch-doc-drift", None, None, f"{arch_cfg['path']} is missing")

    error_counts = dict(sorted(Counter(e["rule"] for e in errors).items()))
    return {
        "project": project_dir.name,
        "path": str(project_dir),
        "config": str(cfg_path) if cfg_path else None,
        "script_roots": script_roots,
        "scripts_scanned": len(audited),
        "error_count": len(errors),
        "error_counts": error_counts,
        "errors": errors,
    }


def _collect_gd_targets(project_dir: Path, script_roots: list[str], exclude_prefixes: list[str], absolute: bool) -> list[list[str]]:
    if script_roots == ["."]:
        audited, _ = iter_project_scripts(project_dir, script_roots, exclude_prefixes)
        paths = [str(p) if absolute else rel for rel, p in audited]
        return [paths[i:i + 80] for i in range(0, len(paths), 80)]
    targets = []
    for r in script_roots:
        target = project_dir / r
        if target.is_dir():
            targets.append(str(target) if absolute else r)
    return [targets] if targets else []


def run_gdlint(project_dir: Path, script_roots: list[str], exclude_prefixes: list[str] | None = None) -> dict[str, Any]:
    gdlint_bin = shutil.which("gdlint")
    if not gdlint_bin:
        return {"available": False, "exit_code": None, "issue_count": 0, "parse_error_count": 0, "sample": []}

    project_dir = project_dir.resolve()
    local_rc = project_dir / ".gdlintrc"
    default_rc = Path(__file__).resolve().parent / "gdlintrc.default"
    excludes = exclude_prefixes or []

    def _exec(cwd: Path, batches: list[list[str]]) -> tuple[int, str]:
        combined = []
        worst_rc = 0
        for batch in batches:
            if not batch:
                continue
            proc = subprocess.run(
                [gdlint_bin, *batch],
                cwd=str(cwd),
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
            if proc.returncode != 0:
                worst_rc = proc.returncode
            if proc.stdout:
                combined.append(proc.stdout)
            if proc.stderr:
                combined.append(proc.stderr)
        return worst_rc, "\n".join(combined)

    if local_rc.is_file():
        batches = _collect_gd_targets(project_dir, script_roots, excludes, absolute=False)
        rc, output = _exec(project_dir, batches)
    elif default_rc.is_file():
        with tempfile.TemporaryDirectory(prefix="arch_audit_gdlint_") as tmp:
            tmp_path = Path(tmp)
            shutil.copy2(default_rc, tmp_path / ".gdlintrc")
            batches = _collect_gd_targets(project_dir, script_roots, excludes, absolute=True)
            rc, output = _exec(tmp_path, batches)
    else:
        batches = _collect_gd_targets(project_dir, script_roots, excludes, absolute=False)
        rc, output = _exec(project_dir, batches)

    lines = [ln.strip() for ln in output.splitlines() if ln.strip()]
    issue_lines = [
        ln for ln in lines
        if (": Error:" in ln or ": error:" in ln or "error:" in ln.lower())
        and not ln.lower().startswith("failure:")
    ]
    parse_lines = [
        ln for ln in lines
        if any(tok in ln for tok in ("Unexpected token", "UnexpectedToken", "UnexpectedCharacters", "Parse error", "IndentationError"))
    ]
    return {
        "available": True,
        "exit_code": rc,
        "issue_count": len(issue_lines),
        "parse_error_count": len(parse_lines),
        "sample": (issue_lines or parse_lines)[:5],
    }


def discover_projects(scan_roots: list[str], explicit_projects: list[str]) -> list[Path]:
    found: dict[str, Path] = {}
    for entry in explicit_projects:
        for part in entry.split(","):
            part = part.strip()
            if not part:
                continue
            p = Path(part).resolve()
            if (p / "project.godot").is_file():
                found[str(p)] = p
    for root_str in scan_roots:
        root = Path(root_str).resolve()
        if not root.is_dir():
            continue
        for pg in sorted(root.rglob("project.godot")):
            if any(part in SKIP_DIRS for part in pg.relative_to(root).parts[:-1]):
                continue
            p = pg.parent.resolve()
            found[str(p)] = p
    return list(found.values())


def print_single_report(report: dict[str, Any], quiet: bool) -> int:
    if report["errors"]:
        if not quiet:
            print(f"ARCH AUDIT ERRORS ({report['error_count']}):")
        for item in report["errors"]:
            print(f"  ERROR {_format_issue(item)}")

    gd = report.get("gdlint")
    if gd and gd.get("available"):
        gd_status = "OK" if gd["exit_code"] == 0 else f"FAIL ({gd['issue_count']} issues, {gd['parse_error_count']} parse)"
        print(f"GDLINT: {gd_status}")

    failed = report["error_count"] > 0 or bool(gd and gd.get("available") and gd["exit_code"] != 0)
    status = "FAIL" if failed else "OK"
    print(f"ARCH AUDIT {status}: {report['error_count']} error(s)")
    return 1 if failed else 0


def print_multi_report(reports: list[dict[str, Any]], summary_only: bool) -> int:
    header = f"{'Project':<20} {'GD':>4} {'Err':>4} {'gdlint':<18} Error Breakdown"
    print(header)
    print("-" * len(header))
    any_fail = False
    for r in reports:
        gd = r.get("gdlint")
        if gd is None:
            gd_str = "-"
        elif not gd.get("available"):
            gd_str = "missing"
        elif gd["exit_code"] == 0:
            gd_str = "OK"
        else:
            gd_str = f"ERR:{gd['issue_count']}/P:{gd['parse_error_count']}"
        breakdown = ", ".join(f"{k}={v}" for k, v in r["error_counts"].items()) or "-"
        print(f"{r['project'][:20]:<20} {r['scripts_scanned']:>4} {r['error_count']:>4} {gd_str:<18} {breakdown}")
        if r["error_count"] > 0 or (gd and gd.get("available") and gd["exit_code"] != 0):
            any_fail = True

    if not summary_only:
        for r in reports:
            if r["errors"]:
                print(f"\n[{r['project']}] errors ({r['error_count']}):")
                for item in r["errors"][:15]:
                    print(f"  ERROR {_format_issue(item)}")
                if r["error_count"] > 15:
                    print(f"  ... (+{r['error_count'] - 15} more)")
    return 1 if any_fail else 0


def run_self_test() -> int:
    with tempfile.TemporaryDirectory(prefix="arch_audit_selftest_") as tmp:
        proj = Path(tmp) / "sample_proj"
        (proj / "scripts" / "core").mkdir(parents=True)
        (proj / "scripts" / "ui").mkdir(parents=True)
        (proj / "scripts" / "alpha").mkdir(parents=True)
        (proj / "scripts" / "beta").mkdir(parents=True)
        (proj / "docs").mkdir(parents=True)
        (proj / "project.godot").write_text("config_version=5\n", encoding="utf-8")

        # Valid core file with strings, inline comments, and multiline docstrings (0 errors!)
        (proj / "scripts" / "core" / "event_bus.gd").write_text(
            'extends Node\n'
            'signal unused_sig\n'
            'func info() -> String:\n'
            '\tvar doc := """\n'
            '\tobj._secret\n'
            '\tget_node("../Doc")\n'
            '\tpreload("res://scripts/ui/panel.gd")\n'
            '\t"""\n'
            '\tvar s := "get_node(\'../Str\') helper._secret" # tail._comment\n'
            '\treturn doc + s\n',
            encoding="utf-8",
        )
        # Violating core file: ui import + private access + relative path + forbidden symbol
        (proj / "scripts" / "core" / "bad_core.gd").write_text(
            'extends Node\n'
            'const UiMod = preload("res://scripts/ui/panel.gd")\n'
            'var x = other._hidden # ignored._inline\n'
            'var y = get_node("../Sibling")\n'
            'var z = AlphaWidget.new()\n'
            'var ok = self._mine + super._base + obj.__dunder\n'
            'var expr_bad = preload("res://scripts/alpha/item.gd")._secret()\n'
            'var idx_bad = items[0]._hidden\n'
            'var ok2 = WorldEnvironment.new()\n',
            encoding="utf-8",
        )
        # Persist contract violation + direct mutation + inline forbidden pattern + large file (must NOT warn)
        filler = "\n".join(f"var _pad_{i} := {i}" for i in range(600))
        (proj / "scripts" / "alpha" / "item.gd").write_text(
            'extends Node\n'
            'const BetaRef = preload("res://scripts/beta/helper.gd")\n'
            'func _ready() -> void:\n'
            '\tadd_to_group("persist")\n'
            '\tState.score += 1\n'
            '\t_t("a", "b")\n'
            '\tvar _msg := "State.score += 2 _t(\'x\', \'y\')"\n'
            + filler + "\n",
            encoding="utf-8",
        )
        (proj / "scripts" / "beta" / "helper.gd").write_text("extends Node\n", encoding="utf-8")
        # Valid persist owner
        (proj / "scripts" / "core" / "state.gd").write_text(
            'extends Node\nvar score := 0\nfunc get_persist_key() -> String:\n\treturn "k"\n'
            'func save_state() -> Dictionary:\n\treturn {}\nfunc load_state(_d: Dictionary) -> void:\n\tpass\n',
            encoding="utf-8",
        )
        (proj / "scripts" / "ui" / "panel.gd").write_text("extends Control\n", encoding="utf-8")
        (proj / "docs" / "architecture.md").write_text("Documents event_bus and state.\n", encoding="utf-8")
        (proj / ".arch_audit.json").write_text(
            json.dumps({
                "core_modules": ["core"],
                "ui_modules": ["ui"],
                "forbid_core_imports_all_other_modules": True,
                "forbid_core_symbols": [r"\bAlphaWidget\b"],
                "allow_core_symbols": [r"\bWorldEnvironment\b"],
                "forbid_direct_mutation": {
                    "rule": "direct-state-mutation",
                    "file_except": "scripts/core/state.gd",
                    "patterns": [r"\bState\.score\s*\+?=(?!=)"],
                },
                "forbid_patterns": [
                    {"rule": "inline-loc", "pattern": r"\bfunc _t\s*\(|\b_t\s*\("},
                ],
                "persist_methods": ["func get_persist_key", "func save_state", "func load_state"],
                "arch_doc": {
                    "path": "docs/architecture.md",
                    "checks": [{"glob": "scripts/core/*.gd", "mode": "stem", "case_insensitive": True}],
                },
            }),
            encoding="utf-8",
        )

        report = audit_project(proj)
        assert "warnings" not in report and "warning_count" not in report, report
        expected = {
            "relative-node-path": 1,
            "private-access": 3,
            "core-coupling": 3,
            "direct-state-mutation": 1,
            "inline-loc": 1,
            "persist-contract": 1,
            "arch-doc-drift": 1,
        }
        assert report["error_counts"] == expected, f"Expected {expected}, got {report['error_counts']} | errors={report['errors']}"

        # Universal default (no .arch_audit.json) catches only 100% deterministic rules
        (proj / ".arch_audit.json").unlink()
        univ = audit_project(proj)
        expected_univ = {
            "core-to-ui-coupling": 1,
            "persist-contract": 1,
            "private-access": 3,
            "relative-node-path": 1,
        }
        assert univ["error_counts"] == expected_univ, f"Expected {expected_univ}, got {univ['error_counts']}"

    print("SELF-TEST OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Shared Godot 4 / GDScript architecture auditor")
    parser.add_argument("--project", default=".", help="Single project directory to audit")
    parser.add_argument("--config", default=None, help="Explicit .arch_audit.json path (single project)")
    parser.add_argument("--scan-root", action="append", default=[], help="Directory to scan for project.godot")
    parser.add_argument("--projects", action="append", default=[], help="Comma-separated project directories")
    parser.add_argument("--with-gdlint", action="store_true", help="Also run gdlint on script roots")
    parser.add_argument("--quiet", action="store_true", help="Single-project mode: print errors and summary only")
    parser.add_argument("--summary-only", action="store_true", help="Multi-project mode: print table only")
    parser.add_argument("--json", action="store_true", help="Output structured JSON report")
    parser.add_argument("--self-test", action="store_true", help="Run built-in auditor self-test")
    args = parser.parse_args()

    if args.self_test:
        return run_self_test()

    multi_mode = bool(args.scan_root or args.projects)
    if multi_mode:
        targets = discover_projects(args.scan_root, args.projects)
        if not targets:
            print("No Godot projects found.", file=sys.stderr)
            return 1
        reports: list[dict[str, Any]] = []
        for proj in targets:
            rep = audit_project(proj)
            if args.with_gdlint:
                cfg, _ = load_config(proj, None)
                rep["gdlint"] = run_gdlint(proj, rep["script_roots"], [str(p) for p in cfg.get("exclude_prefixes", [])])
            reports.append(rep)
        if args.json:
            print(json.dumps({"projects": reports}, ensure_ascii=False, indent=2))
            has_err = any(
                r["error_count"] > 0
                or (r.get("gdlint", {}).get("available") and r.get("gdlint", {}).get("exit_code") != 0)
                for r in reports
            )
            return 1 if has_err else 0
        return print_multi_report(reports, args.summary_only)

    proj_dir = Path(args.project)
    explicit_cfg = Path(args.config) if args.config else None
    rep = audit_project(proj_dir, explicit_cfg)
    if args.with_gdlint:
        cfg, _ = load_config(proj_dir.resolve(), explicit_cfg)
        rep["gdlint"] = run_gdlint(proj_dir, rep["script_roots"], [str(p) for p in cfg.get("exclude_prefixes", [])])
    if args.json:
        print(json.dumps(rep, ensure_ascii=False, indent=2))
        has_err = (
            rep["error_count"] > 0
            or (rep.get("gdlint", {}).get("available") and rep.get("gdlint", {}).get("exit_code") != 0)
        )
        return 1 if has_err else 0
    return print_single_report(rep, args.quiet)


if __name__ == "__main__":
    sys.exit(main())
