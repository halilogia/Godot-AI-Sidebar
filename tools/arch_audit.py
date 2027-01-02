#!/usr/bin/env python3
"""Shared architecture fitness-function auditor for Godot 4 / GDScript projects.

Enforces universal rules across any Godot project and supports optional
project-local overrides via ``<project>/.arch_audit.json``.

Universal hard rules (exit code 1 on any violation):
  - relative-node-path: no get_node("..") navigation (use groups/signals).
  - private-access: no cross-object obj._member access (except self/super).
  - core-to-ui-coupling: core modules must not import UI modules.
  - persist-contract: nodes joining group "persist" implement the project's
    persistence interface (default: get_persist_key/save_state/load_state,
    auto-enabled only when the project defines func get_persist_key).

Config-driven hard rules (via .arch_audit.json):
  - forbid_core_imports_all_other_modules: escalate any core -> non-core import.
  - forbid_core_symbols / allow_core_symbols: forbid project-specific symbols in core.
  - forbid_direct_mutation: restrict direct state writes to a single owner script.
  - forbid_patterns: custom forbidden regex rules.
  - arch_doc: verify architecture markdown documents matching script globs.

Informational warnings (--strict-warnings to fail):
  - size: scripts with line count >= warn_lines (default 500).
  - cross-module-preload: non-core module preloading another non-core module.
  - unused-signal-emit / unused-signal-listener: EventBus signal hygiene.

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
    "warn_lines": 500,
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
STRING_LITERAL_RE = re.compile(r'"""[\s\S]*?"""|\'\'\'[\s\S]*?\'\'\'|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')
REL_NODE_PATH_RE = re.compile(r'get_node\s*\(\s*["\']\.\.')
PRIVATE_ACCESS_RE = re.compile(r"\b([A-Za-z][A-Za-z0-9_]*)\._([A-Za-z0-9_]+)")
PERSIST_GROUP_RE = re.compile(r'add_to_group\s*\(\s*["\']persist["\']\s*\)')
SIGNAL_DECL_RE = re.compile(r"^signal\s+([a-zA-Z0-9_]+)", re.M)


def strip_strings(line: str) -> str:
    """Mask string literal contents so regex checks avoid false positives."""
    return STRING_LITERAL_RE.sub(lambda m: m.group(0)[0] + m.group(0)[-1], line)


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
    """Return (audited_scripts, all_scripts) as (posix_rel, path) tuples."""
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
        return re.compile(r'(?:preload|load)\s*\(\s*["\']res://([^/"\']+)/')
    if "scripts" not in script_roots:
        named_roots.append("scripts")
    if "src" not in script_roots:
        named_roots.append("src")
    joined = "|".join(sorted(set(named_roots)))
    return re.compile(rf'(?:preload|load)\s*\(\s*["\']res://(?:{joined})/([^/"\']+)/')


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
    loc = ""
    if item["file"]:
        loc = f"{item['file']}:{item['line']}" if item["line"] else item["file"]
        return f"{item['rule']}: {loc}: {item['detail']}"
    return f"{item['rule']}: {item['detail']}"


def audit_project(project_dir: Path, explicit_config: Path | None = None) -> dict[str, Any]:
    project_dir = project_dir.resolve()
    cfg, cfg_path = load_config(project_dir, explicit_config)
    script_roots = detect_script_roots(project_dir, cfg)
    exclude_prefixes = [str(p) for p in cfg.get("exclude_prefixes", [])]
    warn_lines = int(cfg.get("warn_lines", 500))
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

    file_texts: dict[str, str] = {}
    for rel, path in all_scripts:
        file_texts[rel] = path.read_text(encoding="utf-8", errors="replace")

    cfg_persist = cfg.get("persist_methods")
    if isinstance(cfg_persist, list):
        persist_methods: list[str] | None = [str(m) for m in cfg_persist]
    elif any("func get_persist_key" in txt for txt in file_texts.values()):
        persist_methods = list(DEFAULT_PERSIST_METHODS)
    else:
        persist_methods = None

    errors: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []
    max_lines = 0
    max_file = ""

    for rel, _path in audited:
        mod = module_of(rel, script_roots)
        text = file_texts[rel]
        lines = text.splitlines()
        line_count = len(lines)
        if line_count > max_lines:
            max_lines = line_count
            max_file = rel

        if line_count >= warn_lines:
            _record(warnings, "size", rel, None, f"{line_count} lines (>= {warn_lines})")

        for idx, line in enumerate(lines, 1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue
            code_line = strip_strings(line)

            # 1. Relative get_node("..")
            if REL_NODE_PATH_RE.search(line):
                _record(errors, "relative-node-path", rel, idx, stripped[:95])

            # 2. Cross-object private member access (string-stripped)
            for match in PRIVATE_ACCESS_RE.finditer(code_line):
                obj, member = match.group(1), match.group(2)
                if obj not in ignored_receivers and not member.startswith("_"):
                    _record(errors, "private-access", rel, idx, f"{obj}._{member}")

            # 3. Core coupling (preload/load)
            for match in preload_re.finditer(line):
                target_mod = match.group(1)
                if mod in core_modules and target_mod not in core_modules:
                    if forbid_core_all:
                        _record(errors, "core-coupling", rel, idx, f"core imports {target_mod}")
                    elif target_mod in ui_modules:
                        _record(errors, "core-to-ui-coupling", rel, idx, f"{mod} imports {target_mod}")
                elif mod and target_mod != mod and target_mod not in core_modules:
                    _record(warnings, "cross-module-preload", rel, idx, f"{mod} -> {target_mod}")

            # 3b. Project-specific forbidden core symbols
            if mod in core_modules and forbid_core_symbol_res:
                for sym_re in forbid_core_symbol_res:
                    if sym_re.search(line) and not any(allow_re.search(line) for allow_re in allow_core_symbol_res):
                        _record(errors, "core-coupling", rel, idx, stripped[:95])
                        break

            # 4. Direct state mutation outside owner script
            for rule_name, file_except, pat_list in compiled_mutations:
                if file_except and rel == file_except:
                    continue
                if any(pat.search(line) for pat in pat_list):
                    _record(errors, rule_name, rel, idx, stripped[:95])

            # 5. Custom forbidden patterns
            for rule_name, pat in forbid_pattern_res:
                if pat.search(line):
                    _record(errors, rule_name, rel, idx, stripped[:95])

        # 6. Persist contract
        if persist_methods and PERSIST_GROUP_RE.search(text):
            missing = [m.split()[-1] for m in persist_methods if m not in text]
            if missing:
                _record(errors, "persist-contract", rel, None, f"missing {', '.join(missing)}")

    # 7. Architecture doc sync check (config-driven)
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

    # EventBus signal hygiene (informational warnings)
    event_bus_paths = [
        path for rel, path in all_scripts
        if path.name == "event_bus.gd" and module_of(rel, script_roots) in core_modules
    ]
    if event_bus_paths:
        all_code = "\n".join(file_texts.values())
        for eb_path in event_bus_paths:
            eb_text = eb_path.read_text(encoding="utf-8", errors="replace")
            for sig in SIGNAL_DECL_RE.findall(eb_text):
                emitted = (
                    f"{sig}.emit" in all_code
                    or f'emit_signal("{sig}"' in all_code
                    or f"emit_signal('{sig}'" in all_code
                )
                connected = (
                    f"{sig}.connect" in all_code
                    or f'connect("{sig}"' in all_code
                    or f"connect('{sig}'" in all_code
                )
                if not emitted:
                    _record(warnings, "unused-signal-emit", None, None, f"EventBus.{sig} is never emitted")
                if not connected:
                    _record(warnings, "unused-signal-listener", None, None, f"EventBus.{sig} has no listeners")

    error_counts = dict(sorted(Counter(e["rule"] for e in errors).items()))
    warning_counts = dict(sorted(Counter(w["rule"] for w in warnings).items()))
    return {
        "project": project_dir.name,
        "path": str(project_dir),
        "config": str(cfg_path) if cfg_path else None,
        "script_roots": script_roots,
        "scripts_scanned": len(audited),
        "max_lines": max_lines,
        "max_file": max_file,
        "error_count": len(errors),
        "warning_count": len(warnings),
        "error_counts": error_counts,
        "warning_counts": warning_counts,
        "errors": errors,
        "warnings": warnings,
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


def print_single_report(report: dict[str, Any], quiet: bool, strict_warnings: bool) -> int:
    if not quiet:
        if report["warnings"]:
            print(f"ARCH AUDIT WARNINGS ({report['warning_count']}):")
            for item in report["warnings"]:
                print(f"  WARN  {_format_issue(item)}")
        if report["errors"]:
            print(f"ARCH AUDIT ERRORS ({report['error_count']}):")
            for item in report["errors"]:
                print(f"  ERROR {_format_issue(item)}")
    elif report["errors"]:
        for item in report["errors"]:
            print(f"  ERROR {_format_issue(item)}")

    gd = report.get("gdlint")
    if gd and gd.get("available"):
        gd_status = "OK" if gd["exit_code"] == 0 else f"FAIL ({gd['issue_count']} issues, {gd['parse_error_count']} parse)"
        print(f"GDLINT: {gd_status}")

    failed = report["error_count"] > 0 or (strict_warnings and report["warning_count"] > 0)
    if gd and gd.get("available") and gd["exit_code"] != 0:
        failed = True
    status = "FAIL" if failed else "OK"
    print(f"ARCH AUDIT {status}: {report['error_count']} error(s), {report['warning_count']} warning(s)")
    return 1 if failed else 0


def print_multi_report(reports: list[dict[str, Any]], summary_only: bool, strict_warnings: bool) -> int:
    header = f"{'Project':<20} {'GD':>4} {'MaxL':>5} {'Err':>4} {'Warn':>5} {'gdlint':<18} Error Breakdown"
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
        print(
            f"{r['project'][:20]:<20} {r['scripts_scanned']:>4} {r['max_lines']:>5} "
            f"{r['error_count']:>4} {r['warning_count']:>5} {gd_str:<18} {breakdown}"
        )
        if r["error_count"] > 0 or (strict_warnings and r["warning_count"] > 0):
            any_fail = True
        if gd and gd.get("available") and gd["exit_code"] != 0:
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
        (proj / "docs").mkdir(parents=True)
        (proj / "project.godot").write_text('config_version=5\n', encoding="utf-8")

        # Valid core file with string literal containing "foo._bar" (must NOT trigger private-access)
        (proj / "scripts" / "core" / "event_bus.gd").write_text(
            'extends Node\nsignal ready_ok\nsignal unused_sig\nfunc info() -> String:\n\treturn "helper._secret"\n',
            encoding="utf-8",
        )
        # Violating core file: ui import + private access + relative path + forbidden symbol
        (proj / "scripts" / "core" / "bad_core.gd").write_text(
            'extends Node\n'
            'const UiMod = preload("res://scripts/ui/panel.gd")\n'
            'var x = other._hidden\n'
            'var y = get_node("../Sibling")\n'
            'var z = AlphaWidget.new()\n'
            'var ok = self._mine + super._base + obj.__dunder\n'
            'var ok2 = WorldEnvironment.new()\n'
            'func emit_it() -> void:\n'
            '\tready_ok.emit()\n',
            encoding="utf-8",
        )
        # Persist contract violation + direct mutation + inline forbidden pattern
        (proj / "scripts" / "alpha" / "item.gd").write_text(
            'extends Node\n'
            'func _ready() -> void:\n'
            '\tadd_to_group("persist")\n'
            '\tState.score += 1\n'
            '\t_t("a", "b")\n'
            'func listen(eb: Node) -> void:\n'
            '\teb.ready_ok.connect(func(): pass)\n',
            encoding="utf-8",
        )
        # Valid persist owner
        (proj / "scripts" / "core" / "state.gd").write_text(
            'extends Node\nvar score := 0\nfunc get_persist_key() -> String:\n\treturn "k"\n'
            'func save_state() -> Dictionary:\n\treturn {}\nfunc load_state(_d: Dictionary) -> void:\n\tpass\n',
            encoding="utf-8",
        )
        (proj / "scripts" / "ui" / "panel.gd").write_text('extends Control\n', encoding="utf-8")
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
        counts = report["error_counts"]
        expected = {
            "relative-node-path": 1,
            "private-access": 1,
            "core-coupling": 2,
            "direct-state-mutation": 1,
            "inline-loc": 1,
            "persist-contract": 1,
            "arch-doc-drift": 1,
        }
        assert counts == expected, f"Expected {expected}, got {counts} | errors={report['errors']}"
        assert report["warning_counts"].get("unused-signal-emit") == 1, report["warnings"]
        assert report["warning_counts"].get("unused-signal-listener") == 1, report["warnings"]

        # Verify universal default (no .arch_audit.json) catches core -> ui without crashing
        (proj / ".arch_audit.json").unlink()
        univ = audit_project(proj)
        assert univ["error_counts"].get("core-to-ui-coupling") == 1, univ["error_counts"]
        assert univ["error_counts"].get("private-access") == 1, univ["error_counts"]
        assert univ["error_counts"].get("relative-node-path") == 1, univ["error_counts"]
        assert univ["error_counts"].get("persist-contract") == 1, univ["error_counts"]
        assert "direct-state-mutation" not in univ["error_counts"], univ["error_counts"]

    print("SELF-TEST OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Shared Godot 4 / GDScript architecture auditor")
    parser.add_argument("--project", default=".", help="Single project directory to audit")
    parser.add_argument("--config", default=None, help="Explicit .arch_audit.json path (single project)")
    parser.add_argument("--scan-root", action="append", default=[], help="Directory to scan for project.godot")
    parser.add_argument("--projects", action="append", default=[], help="Comma-separated project directories")
    parser.add_argument("--with-gdlint", action="store_true", help="Also run gdlint on script roots")
    parser.add_argument("--strict-warnings", action="store_true", help="Treat warnings as failures")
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
                or (args.strict_warnings and r["warning_count"] > 0)
                or (r.get("gdlint", {}).get("available") and r.get("gdlint", {}).get("exit_code") != 0)
                for r in reports
            )
            return 1 if has_err else 0
        return print_multi_report(reports, args.summary_only, args.strict_warnings)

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
            or (args.strict_warnings and rep["warning_count"] > 0)
            or (rep.get("gdlint", {}).get("available") and rep.get("gdlint", {}).get("exit_code") != 0)
        )
        return 1 if has_err else 0
    return print_single_report(rep, args.quiet, args.strict_warnings)


if __name__ == "__main__":
    sys.exit(main())
